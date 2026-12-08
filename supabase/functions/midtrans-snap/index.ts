// Buat (atau pakai ulang) transaksi Midtrans Snap untuk satu pesanan milik pembeli yang login.
// Secret: MIDTRANS_SERVER_KEY (Sandbox diawali "SB-Mid-server-"). Opsional MIDTRANS_SNAP_URL untuk production.
// Tanpa secret → 503 {configured:false}; aplikasi lalu memakai pembayaran simulasi selama midtrans_enabled = false.
const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const SERVER_KEY = Deno.env.get("MIDTRANS_SERVER_KEY");
const SNAP_URL = Deno.env.get("MIDTRANS_SNAP_URL") ?? "https://app.sandbox.midtrans.com/snap/v1/transactions";
// halaman bayar untuk token yang sudah ada (format sama dengan redirect_url dari Snap)
const REDIRECT_BASE = SNAP_URL.replace("/snap/v1/transactions", "/snap/v4/redirection/");

// Metode yang dipilih di aplikasi → kanal Snap, supaya pembeli tidak memilih ulang.
const CHANNELS: Record<string, string[]> = {
  "VA BCA": ["bca_va"],
  "VA Mandiri": ["echannel"],
  "QRIS": ["other_qris"],
  "GoPay": ["gopay"],
  "ShopeePay": ["shopeepay"],
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

Deno.serve(async (req) => {
  if (!SERVER_KEY) return json({ configured: false, error: "MIDTRANS_SERVER_KEY belum diisi" }, 503);
  const { order_id } = await req.json().catch(() => ({}));
  if (!order_id) return json({ error: "order_id wajib" }, 400);

  const userRes = await fetch(`${SUPABASE_URL}/auth/v1/user`, {
    headers: { apikey: SERVICE_KEY, Authorization: req.headers.get("Authorization") ?? "" },
  });
  if (!userRes.ok) return json({ error: "Harus login" }, 401);
  const user = await userRes.json();

  const svc = { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "application/json" };
  const rows = await (await fetch(
    `${SUPABASE_URL}/rest/v1/orders?id=eq.${encodeURIComponent(order_id)}&select=id,no,buyer_id,listing_id,price,fee,status,pay_method,midtrans_token`,
    { headers: svc },
  )).json();
  const o = rows?.[0];
  if (!o || o.buyer_id !== user.id) return json({ error: "Pesanan tidak ditemukan" }, 404);
  if (o.status !== "MENUNGGU_BAYAR") return json({ error: "Pesanan sudah dibayar/batal" }, 409);
  if (String(o.pay_method).startsWith("COD")) return json({ error: "Pesanan COD tidak dibayar lewat Midtrans" }, 400);

  // Midtrans menolak order_id yang sama dua kali, jadi "Bayar sekarang" berikutnya memakai token lama.
  if (o.midtrans_token) {
    return json({ configured: true, token: o.midtrans_token, redirect_url: REDIRECT_BASE + o.midtrans_token, reused: true });
  }

  const listing = (await (await fetch(`${SUPABASE_URL}/rest/v1/listings?id=eq.${o.listing_id}&select=title`, { headers: svc })).json())?.[0];
  const name = (s: string) => s.slice(0, 50); // batas panjang nama item Midtrans
  const body: Record<string, unknown> = {
    transaction_details: { order_id: o.id, gross_amount: o.price + o.fee },
    item_details: [
      { id: o.listing_id, name: name(listing?.title ?? "Barang Secondhand"), price: o.price, quantity: 1 },
      { id: "fee", name: "Biaya layanan", price: o.fee, quantity: 1 },
    ],
    customer_details: { email: user.email },
    // sama dengan batas bayar di aplikasi; kalau lewat, webhook "expire" membatalkan pesanan
    expiry: { unit: "hours", duration: 24 },
    credit_card: { secure: true },
  };
  const channels = CHANNELS[o.pay_method];
  if (channels) body.enabled_payments = channels;

  const call = (b: unknown) => fetch(SNAP_URL, {
    method: "POST",
    headers: { Authorization: "Basic " + btoa(SERVER_KEY + ":"), "Content-Type": "application/json", Accept: "application/json" },
    body: JSON.stringify(b),
  });
  let snap = await call(body);
  // kanal belum aktif di akun Midtrans → tampilkan semua kanal saja daripada gagal
  if (!snap.ok && channels) { delete body.enabled_payments; snap = await call(body); }
  const data = await snap.json();
  if (!snap.ok) return json({ error: "Midtrans menolak", detail: data }, 502);

  await fetch(`${SUPABASE_URL}/rest/v1/orders?id=eq.${o.id}`, {
    method: "PATCH", headers: svc, body: JSON.stringify({ midtrans_token: data.token }),
  });
  return json({ configured: true, token: data.token, redirect_url: data.redirect_url });
});
