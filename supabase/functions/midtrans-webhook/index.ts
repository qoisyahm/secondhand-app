// Notifikasi pembayaran Midtrans → satu-satunya jalan status pesanan non-COD menjadi DIBAYAR.
// Set "Payment Notification URL" di dashboard Midtrans ke URL fungsi ini (verify_jwt mati: Midtrans tidak kirim JWT).
// Keamanan: isi notifikasi tidak dipercaya begitu saja. Kalau signature_key
// (sha512(order_id + status_code + gross_amount + server_key)) tidak cocok — misalnya server key model baru
// yang punya izin per produk — status ditanyakan langsung ke API Midtrans pakai server key.
// Nominal juga harus sama dengan total pesanan di database.
const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const SERVER_KEY = Deno.env.get("MIDTRANS_SERVER_KEY");
const SNAP_URL = Deno.env.get("MIDTRANS_SNAP_URL") ?? "https://app.sandbox.midtrans.com/snap/v1/transactions";
const API_BASE = SNAP_URL.includes("sandbox") ? "https://api.sandbox.midtrans.com" : "https://api.midtrans.com";

/// Status transaksi langsung dari Midtrans (sumber kebenaran), atau null kalau tidak bisa dicek.
async function fetchStatus(orderId: string) {
  const r = await fetch(`${API_BASE}/v2/${encodeURIComponent(orderId)}/status`, {
    headers: { Authorization: "Basic " + btoa(SERVER_KEY + ":"), Accept: "application/json" },
  });
  const s = await r.json().catch(() => null);
  if (!r.ok || s?.status_code === "401" || s?.status_code === "403") {
    console.error("midtrans status check gagal", r.status, s?.status_code, s?.status_message);
    return null;
  }
  // 404 transaksi tidak dikenal tetap dijawab 200 dengan status_code "404"
  return s?.transaction_status && String(s.order_id) === orderId ? s : null;
}

async function sha512(s: string) {
  const buf = await crypto.subtle.digest("SHA-512", new TextEncoder().encode(s));
  return [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

const REASONS: Record<string, string> = {
  expire: "batas waktu bayar habis",
  cancel: "transaksi dibatalkan",
  deny: "pembayaran ditolak bank/penyedia",
};

Deno.serve(async (req) => {
  if (!SERVER_KEY) return new Response("not configured", { status: 503 });
  const raw = await req.json().catch(() => null);
  if (!raw?.order_id) return new Response("bad request", { status: 400 });

  const svc = { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "application/json" };
  const rpc = (fn: string, body: unknown) =>
    fetch(`${SUPABASE_URL}/rest/v1/rpc/${fn}`, { method: "POST", headers: svc, body: JSON.stringify(body) });

  // Pesanan tidak dikenal (mis. tombol "Test notification URL" di dashboard) tidak mengubah apa pun → cukup jawab ok.
  const o = (await (await fetch(`${SUPABASE_URL}/rest/v1/orders?id=eq.${encodeURIComponent(raw.order_id)}&select=price,fee`, { headers: svc })).json()
    .catch(() => null))?.[0];
  if (!o) return new Response("ok (order tidak dikenal)");

  const expected = await sha512(`${raw.order_id}${raw.status_code}${raw.gross_amount}${SERVER_KEY}`);
  let n = raw;
  if (expected !== raw.signature_key) {
    const s = await fetchStatus(String(raw.order_id));
    if (!s) return new Response("unverified", { status: 403 });
    n = s; // pakai data dari API Midtrans, bukan dari body notifikasi
  }

  const paid = n.transaction_status === "settlement" ||
    (n.transaction_status === "capture" && (n.fraud_status ?? "accept") === "accept");
  const failed = Object.hasOwn(REASONS, n.transaction_status);

  if (paid) {
    if (Math.round(Number(n.gross_amount)) !== o.price + o.fee) return new Response("amount mismatch", { status: 400 });
    const r = await rpc("_mark_paid", { p_order: n.order_id });
    if (!r.ok) return new Response(await r.text(), { status: 500 }); // Midtrans akan mengirim ulang
  } else if (failed) {
    const r = await rpc("_cancel_unpaid", { p_order: n.order_id, p_reason: REASONS[n.transaction_status] });
    if (!r.ok) return new Response(await r.text(), { status: 500 });
  }
  // pending / authorize: tunggu notifikasi berikutnya
  return new Response("ok");
});
