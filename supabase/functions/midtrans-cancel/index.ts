// Pembeli membatalkan pesanan non-COD yang belum dibayar.
// Transaksi di Midtrans ditutup dulu (VA/QRIS tidak bisa dibayar lagi), baru pesanannya dibatalkan.
// Kalau ternyata uangnya sudah masuk, pesanan ditandai lunas dan tidak dibatalkan.
// Izin server key: Core API = Read (cek status), Cancel transaction = Write.
const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const SERVER_KEY = Deno.env.get("MIDTRANS_SERVER_KEY");
const SNAP_URL = Deno.env.get("MIDTRANS_SNAP_URL") ?? "https://app.sandbox.midtrans.com/snap/v1/transactions";
const API_BASE = SNAP_URL.includes("sandbox") ? "https://api.sandbox.midtrans.com" : "https://api.midtrans.com";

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
  const rpc = (fn: string, body: unknown) =>
    fetch(`${SUPABASE_URL}/rest/v1/rpc/${fn}`, { method: "POST", headers: svc, body: JSON.stringify(body) });
  const o = (await (await fetch(
    `${SUPABASE_URL}/rest/v1/orders?id=eq.${encodeURIComponent(order_id)}&select=id,buyer_id,price,fee,status,midtrans_token`,
    { headers: svc },
  )).json())?.[0];
  if (!o || o.buyer_id !== user.id) return json({ error: "Pesanan tidak ditemukan" }, 404);
  if (o.status !== "MENUNGGU_BAYAR") return json({ error: "Pesanan tidak bisa dibatalkan" }, 409);

  if (o.midtrans_token) {
    const mt = (path: string, method = "GET") => fetch(`${API_BASE}/v2/${encodeURIComponent(o.id)}/${path}`, {
      method,
      headers: { Authorization: "Basic " + btoa(SERVER_KEY + ":"), Accept: "application/json" },
    }).then((r) => r.json()).catch(() => null);

    // Halaman Snap dibuka tapi metode belum dipilih → transaksinya belum ada di Midtrans (404), aman dibatalkan.
    await mt("cancel", "POST");
    const s = await mt("status");
    const st = s?.transaction_status;
    if (st === "settlement" || (st === "capture" && (s.fraud_status ?? "accept") === "accept")) {
      if (Math.round(Number(s.gross_amount)) === o.price + o.fee) await rpc("_mark_paid", { p_order: o.id });
      return json({ paid: true, error: "Pembayaranmu sudah masuk, jadi pesanan tidak dibatalkan" }, 409);
    }
    const closed = s?.status_code === "404" || ["cancel", "expire", "deny", "failure"].includes(st);
    if (!closed) {
      console.error("midtrans cancel gagal", s?.status_code, st);
      return json({ error: "Midtrans belum bisa membatalkan transaksinya, coba lagi sebentar" }, 502);
    }
  }

  const r = await rpc("_cancel_unpaid", { p_order: o.id, p_reason: null });
  if (!r.ok) return json({ error: "Gagal membatalkan pesanan" }, 500);
  return json({ cancelled: true });
});
