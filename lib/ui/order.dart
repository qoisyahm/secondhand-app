import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/tokens.dart';
import '../core/ui.dart';
import '../data/models.dart';
import 'chat.dart';
import 'common.dart';
import 'misc.dart';
import 'nav.dart';

// Midtrans aktif = Sandbox asli (bayar lewat simulator Midtrans); belum aktif = simulasi di aplikasi saja.
String get _sandboxBanner => repo.midtransEnabled
    ? 'MODE UJI · Midtrans Sandbox. Bayar pakai simulator Midtrans, tidak ada uang asli. Mau transaksi beneran? Pilih COD bayar di tempat.'
    : 'MODE UJI · Pembayaran simulasi (Midtrans Sandbox). Mau transaksi beneran? Pilih COD bayar di tempat.';
const _methods = ['VA BCA', 'VA Mandiri', 'QRIS', 'GoPay', 'ShopeePay', 'COD bayar di tempat'];

/// Layar 11: Checkout (T3, T4).
class CheckoutScreen extends StatefulWidget {
  final String listingId;
  const CheckoutScreen({super.key, required this.listingId});
  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  late final l = repo.listing(widget.listingId);
  late final options = switch (l.handover) { Handover.COD => [Handover.COD], Handover.KURIR => [Handover.KURIR], Handover.KEDUANYA => [Handover.COD, Handover.KURIR] };
  late Handover handover = options.first;
  String method = 'QRIS';
  final _address = TextEditingController();
  final _addrShake = GlobalKey<ShakeState>();
  String? _addrErr;
  int _addrAnim = 0;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final price = repo.acceptedOffer(l.id) ?? l.price;
    final seller = repo.user(l.sellerId);
    final fee = repo.fee;
    final cod = method.startsWith('COD');
    Widget line(String a, String b) => Row(children: [Expanded(child: Text(a, style: T.body(c.slate))), Text(b, style: T.body(c.slate))]);
    return Scaffold(
      backgroundColor: c.white,
      body: SafeArea(child: Column(children: [
        SizedBox(height: 56, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Row(children: [
          IconBtn('back', label: 'Kembali', box: 44, onTap: () => Navigator.maybePop(context)),
          const SizedBox(width: 8),
          Text('Checkout', style: T.h1(c.ink)),
        ]))),
        Expanded(child: SingleChildScrollView(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          RiseIn(delayMs: 100, dy: 8, child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: c.volt, borderRadius: BorderRadius.circular(10)),
            child: Text(_sandboxBanner, style: T.label(c.ink, size: 12)),
          )),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: c.white, borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              SizedBox(width: 64, height: 64, child: Photo(l.photoAt(), placeholderIcon: l.category.icon, cacheWidth: 70)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l.title, style: T.title(c.ink, size: 14)),
                Text('@${seller.username} · ${l.conditionLabel} ${l.score}%', style: T.caption(c.steel)),
                const SizedBox(height: 2),
                Text(rupiah(price), style: T.price(c.ink)),
              ])),
            ]),
          ),
          const SizedBox(height: 20),
          Text('Serah terima', style: T.section(c.ink)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final h in options) ChoiceChipX(h.label, selected: h == handover, onTap: () { tap(); setState(() { handover = h; _addrAnim++; }); }),
          ]),
          const SizedBox(height: 8),
          RiseIn(key: ValueKey(_addrAnim), dy: 6, child: Shake(key: _addrShake, child: TextField(
            controller: _address, minLines: 1, maxLines: 3, textCapitalization: TextCapitalization.sentences,
            onChanged: (v) { if (_addrErr != null && v.trim().length >= 4) setState(() => _addrErr = null); },
            decoration: InputDecoration(
              labelText: handover == Handover.COD ? 'Titik COD (mis. Stasiun UI, jam 4 sore)' : 'Alamat lengkap pengiriman', errorText: _addrErr,
              prefixIcon: Padding(padding: const EdgeInsets.all(12), child: Ic('pin', size: 22, color: c.steel)),
            ),
          ))),
          const SizedBox(height: 20),
          Text('Bayar pakai', style: T.section(c.ink)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final m in _methods)
              if (!m.startsWith('COD') || options.contains(Handover.COD))
                ChoiceChipX(m, selected: m == method, onTap: () {
                  tap();
                  // COD bayar di tempat → serah terima harus COD
                  setState(() { method = m; if (m.startsWith('COD')) handover = Handover.COD; });
                }),
          ]),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: c.white, borderRadius: BorderRadius.circular(16)),
            child: Column(children: [
              line(price != l.price ? 'Harga tawaran diterima' : 'Harga barang', rupiah(price)),
              const SizedBox(height: 6),
              line('Biaya layanan', rupiah(fee)),
              Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Container(height: 1, color: c.mist)),
              Row(children: [
                Expanded(child: Text('Total', style: T.title(c.ink))),
                CountUp(price + fee, ms: 600, format: rupiah, style: T.price(c.ink, size: 18)),
              ]),
            ]),
          ),
          const SizedBox(height: 12),
          Row(children: [
            const Ic('shield', size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text('Rekber: uangmu ditahan Secondhand dan baru diteruskan ke penjual setelah kamu konfirmasi barang diterima.',
                style: T.caption(c.steel))),
          ]),
        ]))),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Btn(cod ? 'Buat pesanan COD' : 'Bayar ${rupiah(price + fee)}', onTap: () {
            final address = _address.text.trim();
            if (address.length < 4) { setState(() => _addrErr = 'Isi dulu ya'); _addrShake.currentState?.shake(); return; }
            setState(() => _addrErr = null);
            if (l.status != ListingStatus.AKTIF) { snack(context, 'Barang sudah tidak tersedia'); return; }
            final o = repo.createOrder(l.id, handover, method, address);
            final nav = Navigator.of(context);
            paySheet(context, o, () { nav.pop(); nav.push(SlideRoute(OrderScreen(id: o.id))); });
          }),
        ),
      ])),
    );
  }
}

/// Layar 12: pembayaran. COD atau Midtrans belum dikonfigurasi → simulasi Sandbox (RPC `pay_order`).
/// Midtrans aktif → buka halaman Snap; status `DIBAYAR` diubah webhook, layar ikut lewat Realtime.
Future<void> paySheet(BuildContext context, Order order, VoidCallback onDone) async {
  final cod = order.payMethod.startsWith('COD');
  final started = DateTime.now();
  final result = ValueNotifier<(String?, String?)?>(null);
  repo.payOrder(order.id).then((r) async {
    // tahan minimal 1,2 dtk supaya animasi tidak "kedip"
    final wait = 1200 - DateTime.now().difference(started).inMilliseconds;
    if (wait > 0) await Future.delayed(Duration(milliseconds: wait));
    result.value = r;
  });
  await showModalBottomSheet(
    context: context, isDismissible: false, enableDrag: false, isScrollControlled: true,
    builder: (ctx) => ValueListenableBuilder(valueListenable: result, builder: (ctx, r, _) {
      final c = ctx.c;
      final done = r != null;
      final err = r?.$1, url = r?.$2;
      final status = !done ? (cod ? 'Mengonfirmasi pesanan…' : 'Memproses pembayaran…')
          : err != null ? 'Pembayaran gagal' : url != null ? 'Lanjutkan di Midtrans'
          : cod ? 'Pesanan COD dibuat' : 'Pembayaran berhasil';
      final hint = !done ? 'Tidak ada uang asli yang berpindah.'
          : err ?? (url != null ? 'Selesaikan pembayaran di halaman Midtrans. Status pesanan berubah otomatis setelah dibayar.'
              : cod ? 'Transaksi COD di luar rekber — cek barang sebelum bayar.' : 'Dana ditahan Secondhand sampai kamu konfirmasi barang diterima.');
      return SafeArea(child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(color: c.volt, borderRadius: BorderRadius.circular(99)),
            child: Text(repo.midtransEnabled && !cod ? 'MIDTRANS SANDBOX' : 'SANDBOX · SIMULASI', style: T.label(c.ink, size: 11)),
          ),
          const SizedBox(height: 14),
          Text(cod ? 'Bayar tunai saat ketemu' : repo.midtransEnabled ? '${order.payMethod} · Midtrans Snap' : '${order.payMethod} · mode uji (simulasi)',
              style: T.caption(c.steel)),
          const SizedBox(height: 2),
          Text(rupiah(cod ? order.price : order.total), style: T.h1(c.ink).copyWith(fontSize: 30)),
          const SizedBox(height: 20),
          SizedBox(width: 88, height: 88, child: Center(child: !done || err != null || url != null
              ? (done ? const SizedBox() : SizedBox(width: 80, height: 80, child: CircularProgressIndicator(strokeWidth: 6, color: c.ink, backgroundColor: c.mist)))
              : PopIn(child: Container(width: 80, height: 80, padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(color: c.volt, shape: BoxShape.circle), child: Ic('check', size: 44, color: c.ink))))),
          const SizedBox(height: 16),
          Text(status, style: T.title(c.ink)),
          const SizedBox(height: 4),
          Text(hint, textAlign: TextAlign.center, style: T.caption(c.steel)),
          const SizedBox(height: 20),
          AnimatedOpacity(
            opacity: done ? 1 : 0, duration: const Duration(milliseconds: 200),
            child: done ? RiseIn(dy: 10, child: SizedBox(width: double.infinity, child: Btn(
              err != null ? 'Tutup' : url != null ? 'Buka halaman bayar' : 'Lihat pesanan',
              onTap: () {
                // Custom Tab di atas aplikasi: tutup tab → balik ke layar pesanan, yang ikut berubah lewat Realtime
                if (url != null) launchUrl(Uri.parse(url), mode: LaunchMode.inAppBrowserView);
                Navigator.pop(ctx);
                onDone();
              },
            ))) : const SizedBox(height: 50),
          ),
        ]),
      ));
    }),
  );
}

/// Layar 13: Detail pesanan (T5, T6, T7).
class OrderScreen extends StatefulWidget {
  final String id;
  const OrderScreen({super.key, required this.id});
  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> with RepoListener {
  final _fmt = DateFormat('d MMM, HH:mm', 'id');
  final _courier = TextEditingController(), _tracking = TextEditingController();
  final _shipShake = GlobalKey<ShakeState>();
  String? _trackErr;
  OrderStatus? _last;

  String _title(Order o, bool buyer) => switch (o.status) {
        OrderStatus.MENUNGGU_BAYAR => 'Menunggu pembayaran',
        OrderStatus.DIBAYAR => buyer ? 'Pembayaran berhasil' : 'Pesanan baru masuk',
        OrderStatus.DIKIRIM => o.handover == Handover.KURIR ? 'Barang dalam perjalanan' : 'Siap ketemuan COD',
        OrderStatus.SELESAI => 'Pesanan selesai',
        OrderStatus.BATAL => 'Pesanan dibatalkan',
        OrderStatus.KOMPLAIN => 'Komplain ditinjau admin',
      };

  String _hint(Order o, bool buyer) => switch (o.status) {
        OrderStatus.MENUNGGU_BAYAR => repo.midtransEnabled && !o.payMethod.startsWith('COD')
            ? 'Selesaikan di halaman Midtrans dalam 24 jam. Status berubah sendiri setelah pembayaran masuk.'
            : 'Selesaikan pembayaran supaya penjual bisa memproses pesananmu.',
        OrderStatus.DIBAYAR => buyer
            ? (o.handover == Handover.KURIR ? 'Menunggu penjual mengirim barang (maks. 2 hari).' : 'Menunggu penjual siap ketemuan COD (maks. 2 hari).')
            : (o.handover == Handover.KURIR ? 'Kirim barang & isi nomor resi maksimal 2 hari, ya.' : 'Atur ketemuan lewat chat, lalu tandai siap COD maksimal 2 hari.'),
        OrderStatus.DIKIRIM => buyer
            ? 'Cek barangnya dulu. Tekan "Barang diterima" kalau sesuai, atau komplain kalau ada masalah.'
            : 'Menunggu pembeli konfirmasi barang diterima. Dana masuk saldo setelah itu.',
        OrderStatus.SELESAI => buyer ? 'Dana sudah diteruskan ke penjual.' : 'Dana sudah masuk saldo kamu',
        OrderStatus.BATAL => o.history.any((h) => h.$1 == OrderStatus.DIBAYAR)
            ? 'Pesanan batal. Dana dikembalikan ke pembeli.'
            : 'Pesanan batal sebelum dibayar, jadi tidak ada dana yang ditarik.',
        OrderStatus.KOMPLAIN => 'Admin sedang meninjau komplain. Dana tetap ditahan.',
      };

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final o = repo.findOrder(widget.id);
    final l = o == null ? null : repo.findListing(o.listingId);
    // pesanan gagal dibuat di server (mis. barang keburu dipesan orang) → hilang setelah sinkron
    if (o == null || l == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) Navigator.maybePop(context); });
      return Scaffold(backgroundColor: c.paper);
    }
    final buyer = o.buyerId == repo.ME;
    final other = repo.user(buyer ? o.sellerId : o.buyerId);
    final cod = o.payMethod.startsWith('COD');
    final kurir = o.handover == Handover.KURIR;
    final changed = _last != null && _last != o.status;
    if (changed) tap();
    _last = o.status;

    return Scaffold(
      backgroundColor: c.paper,
      body: SafeArea(child: Column(children: [
        Container(height: 56, color: c.white, padding: const EdgeInsets.symmetric(horizontal: 4), child: Row(children: [
          IconBtn('back', label: 'Kembali', onTap: () => Navigator.maybePop(context)),
          Expanded(child: Text('Lacak pesanan', textAlign: TextAlign.center, style: T.title(c.ink, size: 17))),
          const SizedBox(width: 48),
        ])),
        Expanded(child: SingleChildScrollView(padding: const EdgeInsets.only(bottom: 24), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // Bagian atas: stepper + nomor pesanan
          Container(
            decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [c.mist, c.paper])),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
            child: Column(children: [
              _Stepper(o),
              const SizedBox(height: 22),
              Text('Nomor pesanan', style: T.label(c.ink, size: 15)),
              Text(o.no > 0 ? '${o.no}'.padLeft(3, '0') : '···',
                  style: TextStyle(fontFamily: 'Archivo', fontWeight: FontWeight.w800, fontSize: 40, letterSpacing: 0.8, color: c.ink)),
            ]),
          ),
          // Kartu status
          Transform.translate(offset: const Offset(0, -24), child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(color: c.white, border: Border.all(color: c.mist), borderRadius: BorderRadius.circular(16)),
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              const SizedBox(height: 16),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: PopIn(trigger: o.status, onMount: false,
                  child: Text(_title(o, buyer), textAlign: TextAlign.center, style: T.title(c.ink)))),
              Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                  child: Text(_hint(o, buyer), textAlign: TextAlign.center, style: T.caption(c.steel).copyWith(height: 1.5))),
              TweenAnimationBuilder<double>(
                tween: Tween(end: switch (o.status) {
                  OrderStatus.MENUNGGU_BAYAR => 0.08, OrderStatus.DIBAYAR => 0.35, OrderStatus.DIKIRIM || OrderStatus.KOMPLAIN => 0.7,
                  OrderStatus.SELESAI => 1.0, OrderStatus.BATAL => 0.0 }),
                duration: const Duration(milliseconds: 500),
                builder: (_, v, __) => LinearProgressIndicator(value: v, minHeight: 4, color: c.ink, backgroundColor: c.mist),
              ),
            ]),
          )),
          Transform.translate(offset: const Offset(0, -24), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // Resi / COD
            if (o.tracking != null || (!kurir && (o.status == OrderStatus.DIBAYAR || o.status == OrderStatus.DIKIRIM)))
              _card(Row(children: [
                Ic(kurir ? 'truck' : 'pin', size: 24),
                const SizedBox(width: 14),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(kurir ? 'No. resi ${o.courier ?? ''}'.trim() : 'Titik COD', style: T.caption(c.steel, size: 12)),
                  Text(kurir ? o.tracking ?? '-' : o.address, style: T.label(c.ink, size: 15)),
                ])),
                if (kurir && o.tracking != null) IconBtn('copy', label: 'Salin nomor resi', box: 44, onTap: () {
                  Clipboard.setData(ClipboardData(text: o.tracking!));
                  tap(); snack(context, 'Nomor resi disalin');
                }),
              ])),
            // Input resi (penjual, kurir)
            if (!buyer && o.status == OrderStatus.DIBAYAR && kurir)
              Shake(key: _shipShake, child: _card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('Kirim barang', style: T.label(c.ink))),
                TextField(controller: _courier, textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(labelText: 'Kurir (JNE, J&T, SiCepat…)')),
                const SizedBox(height: 8),
                TextField(controller: _tracking, textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(labelText: 'Nomor resi', errorText: _trackErr)),
              ]))),
            // Detail pesanan
            _card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                const Ic('receipt', size: 20),
                const SizedBox(width: 10),
                Expanded(child: Text('Detail pesanan', style: T.label(c.ink, size: 14))),
                Text(_fmt.format(o.createdAt), style: T.caption(c.steel, size: 12)),
              ]),
              const SizedBox(height: 14),
              InkWell(
                onTap: () => openDetail(context, o.listingId, Source.LAINNYA),
                child: Row(children: [
                  ClipRRect(borderRadius: BorderRadius.circular(10), child: SizedBox(width: 64, height: 80,
                      child: Photo(l.photoAt(), placeholderIcon: l.category.icon, cacheWidth: 70))),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(l.title, maxLines: 2, style: TextStyle(fontFamily: 'Inter', fontSize: 14, color: c.ink)),
                    const SizedBox(height: 2),
                    Text('${buyer ? 'Penjual · ' : 'Pembeli · '}${other.username}${buyer ? ' · ${repo.distanceLabel(other.id)}' : ''}', style: T.caption(c.steel, size: 12)),
                    const SizedBox(height: 4),
                    Text(rupiah(buyer ? o.total : o.price), style: T.price(c.ink)),
                  ])),
                ]),
              ),
              Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Container(height: 1, color: c.mist)),
              Text([
                '${kurir ? 'Kurir · ' : 'COD · '}${o.address}',
                if (o.courier != null) '${o.courier} · resi ${o.tracking}',
                'Bayar: ${o.payMethod}${cod ? ' (di luar rekber)' : ''}',
                if (o.complaint != null) '\nKomplain: ${o.complaint}',
              ].join('\n'), style: T.body(c.slate, size: 13)),
              Padding(padding: const EdgeInsets.only(top: 16, bottom: 8), child: Text('Riwayat', style: T.label(c.ink))),
              _Timeline(o, _fmt),
            ])),
          ])),
        ]))),
        _actions(o, buyer),
      ])),
    );
  }

  Widget _card(Widget child) => Container(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0), padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: context.c.white, borderRadius: BorderRadius.circular(16)),
        child: child,
      );

  Widget _actions(Order o, bool buyer) {
    void chat() => push(context, ChatScreen(convId: repo.conversationBetween(o.listingId, o.buyerId).id));
    (String?, String?, VoidCallback?, VoidCallback?) a;
    if (buyer && o.status == OrderStatus.MENUNGGU_BAYAR) {
      a = ('Bayar sekarang', 'Batalkan', () => paySheet(context, o, () {}), () => repo.cancelOrder(o.id));
    } else if (buyer && o.status == OrderStatus.DIBAYAR) {
      a = ('Menunggu dikirim', 'Chat penjual', null, chat);
    } else if (buyer && o.status == OrderStatus.DIKIRIM) {
      a = ('Barang diterima', 'Komplain', () async {
        if (await confirm(context, 'Barang sudah diterima?', 'Dana ${rupiah(o.price)} akan diteruskan ke penjual. Pastikan kondisinya sesuai.',
            ok: 'Ya, sesuai', cancel: 'Cek lagi') && mounted) {
          repo.confirmReceived(o.id);
          reviewDialog(context, o);
        }
      }, () async {
        final r = await promptText(context, 'Ajukan komplain',
            message: 'Dana tetap ditahan sampai admin memutuskan: refund ke kamu atau diteruskan ke penjual.', hint: 'Apa masalahnya?');
        if (r != null) repo.complain(o.id, r.trim().isEmpty ? 'Barang tidak sesuai' : r.trim());
      });
    } else if (!buyer && o.status == OrderStatus.DIBAYAR && o.handover == Handover.KURIR) {
      a = ('Kirim resi', 'Chat pembeli', () {
        final courier = _courier.text.trim(), no = _tracking.text.trim();
        if (courier.isEmpty || no.length < 6) { setState(() => _trackErr = 'Isi kurir & nomor resi'); _shipShake.currentState?.shake(); }
        else { setState(() => _trackErr = null); repo.ship(o.id, courier, no); }
      }, chat);
    } else if (!buyer && o.status == OrderStatus.DIBAYAR) {
      a = ('Tandai siap COD', 'Chat pembeli', () => repo.ship(o.id, null, null), chat);
    } else if (o.status == OrderStatus.SELESAI && (buyer ? !o.buyerReviewed : !o.sellerReviewed)) {
      a = (buyer ? 'Beri ulasan' : 'Ulas pembeli', 'Chat', () => reviewDialog(context, o), chat);
    } else if (o.status == OrderStatus.KOMPLAIN || o.status == OrderStatus.BATAL) {
      a = (null, null, null, null);
    } else {
      a = (null, 'Chat', null, chat);
    }
    final (p, s, onP, onS) = a;
    if (p == null && s == null) return const SizedBox();
    return Container(
      color: context.c.white, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(children: [
        // saat ketemuan COD / menunggu barang, pembeli tetap butuh jalan cepat ke chat
        if (buyer && o.status == OrderStatus.DIKIRIM) ...[IconBtn('chat', label: 'Chat penjual', box: 48, onTap: chat), const SizedBox(width: 6)],
        if (s != null) Expanded(child: Btn(s, outline: true, onTap: onS)),
        if (s != null && p != null) const SizedBox(width: 10),
        if (p != null) Expanded(child: Btn(p, onTap: onP == null ? null : () { tap(); onP(); })),
      ]),
    );
  }
}

/// Stepper 3 langkah: Diproses → Dikirim/COD → Selesai, langkah aktif berdenyut.
class _Stepper extends StatelessWidget {
  final Order o;
  const _Stepper(this.o);
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final kurir = o.handover == Handover.KURIR;
    final steps = [('Diproses', 'refresh'), (kurir ? 'Dikirim' : 'Siap COD', kurir ? 'truck' : 'box'), ('Selesai', 'check')];
    final current = switch (o.status) {
      OrderStatus.MENUNGGU_BAYAR || OrderStatus.BATAL => -1, OrderStatus.DIBAYAR => 0,
      OrderStatus.DIKIRIM || OrderStatus.KOMPLAIN => 1, OrderStatus.SELESAI => 2,
    };
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (var i = 0; i < steps.length; i++)
        Expanded(child: Column(children: [
          SizedBox(height: 52, child: Stack(alignment: Alignment.center, children: [
            Row(children: [
              Expanded(child: Container(height: 3, color: i == 0 ? Colors.transparent : (i <= current ? c.ink : c.fog))),
              const SizedBox(width: 52),
              Expanded(child: Container(height: 3, color: i == steps.length - 1 ? Colors.transparent : (i < current ? c.ink : c.fog))),
            ]),
            if (i == current && o.status != OrderStatus.SELESAI)
              Pulse(child: Container(width: 52, height: 52, decoration: const BoxDecoration(color: Color(0x33111827), shape: BoxShape.circle))),
            Container(
              width: 44, height: 44, padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(shape: BoxShape.circle, color: i <= current ? c.ink : c.white,
                  border: i <= current ? null : Border.all(color: c.fog, width: 1.5)),
              child: Ic(steps[i].$2, size: 22, color: i <= current ? c.white : c.steel),
            ),
          ])),
          const SizedBox(height: 6),
          Text(steps[i].$1, textAlign: TextAlign.center, maxLines: 2,
              style: TextStyle(fontFamily: 'Inter', fontSize: 12, color: i <= current ? c.ink : c.steel, fontWeight: i == current ? FontWeight.w600 : FontWeight.w400)),
        ])),
    ]);
  }
}

class _Timeline extends StatelessWidget {
  final Order o;
  final DateFormat fmt;
  const _Timeline(this.o, this.fmt);
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final cod = o.payMethod.startsWith('COD');
    final reached = {for (final (s, t) in o.history) s: t};
    final steps = [OrderStatus.MENUNGGU_BAYAR, OrderStatus.DIBAYAR, OrderStatus.DIKIRIM, OrderStatus.SELESAI];
    // pesanan batal: tampilkan langkah yang benar-benar terjadi saja, lalu Batal
    if (o.status == OrderStatus.BATAL) { steps.retainWhere(reached.containsKey); steps.add(OrderStatus.BATAL); }
    if (o.status == OrderStatus.KOMPLAIN || reached.containsKey(OrderStatus.KOMPLAIN)) steps.insert(steps.indexOf(OrderStatus.SELESAI), OrderStatus.KOMPLAIN);
    return Column(children: [
      for (var i = 0; i < steps.length; i++)
        Builder(builder: (_) {
          final st = steps[i];
          final done = reached.containsKey(st);
          final current = st == o.status;
          final label = switch (st) {
            OrderStatus.DIBAYAR => cod ? 'Pesanan COD dikonfirmasi' : 'Dibayar · dana ditahan',
            OrderStatus.DIKIRIM => o.handover == Handover.KURIR ? 'Dikirim' : 'Siap COD',
            _ => st.label,
          };
          final last = i == steps.length - 1;
          return IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(width: 24, child: Column(children: [
              Container(
                width: 20, height: 20, padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(shape: BoxShape.circle, color: done ? c.ink : c.white, border: done ? null : Border.all(color: c.fog, width: 1.5)),
                child: done && !current ? Ic('check', size: 14, color: c.white) : null,
              ),
              if (!last) Expanded(child: Container(width: 2, constraints: const BoxConstraints(minHeight: 18),
                  color: done && reached.containsKey(steps[i + 1]) ? c.ink : c.mist)),
            ])),
            const SizedBox(width: 12),
            Expanded(child: Padding(padding: const EdgeInsets.only(bottom: 14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: TextStyle(fontFamily: 'Inter', fontSize: 14, color: done ? c.ink : c.steel, fontWeight: current ? FontWeight.w700 : FontWeight.w400)),
              if (done) Text(fmt.format(reached[st]!), style: T.caption(c.steel)),
            ]))),
          ]));
        }),
    ]);
  }
}

/// Layar 18: Ulasan bintang 1–5 (T7).
Future<void> reviewDialog(BuildContext context, Order o) {
  final buyer = o.buyerId == repo.ME;
  var rating = 0;
  var wave = 0;
  final comment = TextEditingController();
  final starShake = GlobalKey<ShakeState>();
  const labels = ['', 'Kecewa', 'Kurang', 'Oke', 'Bagus', 'Mantap!'];
  return sheet(context, (ctx) => StatefulBuilder(builder: (ctx, set) {
        final c = ctx.c;
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(children: [
            Text(buyer ? 'Gimana penjualnya?' : 'Gimana pembelinya?', style: T.h1(c.ink)),
            const SizedBox(height: 16),
            Shake(key: starShake, child: Row(mainAxisSize: MainAxisSize.min, children: [
              for (var n = 1; n <= 5; n++)
                Semantics(button: true, label: '$n bintang', child: GestureDetector(
                  onTap: () { tap(); set(() { rating = n; wave++; }); },
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey('s$n-$wave-${n <= rating}'),
                    tween: Tween(begin: n <= rating && wave > 0 ? 0.6 : 1, end: 1),
                    duration: Duration(milliseconds: 420 + n * 45), curve: overshoot5,
                    builder: (_, s, child) => Transform.scale(scale: s, child: child),
                    child: Padding(padding: const EdgeInsets.all(4), child: Ic('star', size: 36, color: n <= rating ? c.ink : c.mist)),
                  ),
                )),
            ])),
            const SizedBox(height: 6),
            Text(rating == 0 ? 'Tap bintang' : labels[rating], style: T.caption(c.steel)),
            const SizedBox(height: 12),
            TextField(controller: comment, minLines: 2, maxLines: 4, textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Ceritain pengalamanmu (opsional)')),
            const SizedBox(height: 16),
            SizedBox(width: double.infinity, child: Btn('Kirim ulasan', onTap: () {
              if (rating == 0) { starShake.currentState?.shake(); return; }
              repo.review(o.id, rating, comment.text.trim());
              Navigator.pop(ctx);
              snack(context, 'Makasih ulasannya!');
            })),
          ]),
        );
      }));
}
