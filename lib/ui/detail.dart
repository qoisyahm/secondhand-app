import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../core/tokens.dart';
import '../core/ui.dart';
import '../data/models.dart';
import '../data/taxonomy.dart';
import 'chat.dart';
import 'common.dart';
import 'distance.dart';
import 'misc.dart';
import 'nav.dart';
import 'order.dart';

/// Layar 6: Detail barang.
class DetailScreen extends StatefulWidget {
  final String id;
  final Source source;
  const DetailScreen({super.key, required this.id, required this.source});
  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  int _page = 0;
  final _likeKey = GlobalKey<_HeartState>();

  @override
  void initState() {
    super.initState();
    repo.addListener(_on);
    if (repo.findListing(widget.id) != null) repo.viewed(widget.id, widget.source);
    WidgetsBinding.instance.addPostFrameCallback((_) { if (repo.findListing(widget.id) == null && mounted) Navigator.maybePop(context); });
  }

  @override
  void dispose() { repo.removeListener(_on); super.dispose(); }
  void _on() { if (mounted) setState(() {}); }

  /// Galeri: satu halaman per slot foto wajib (depan, belakang, label, …).
  List<(String, String?)> _pages(Listing l) {
    if (l.photos.isNotEmpty) return [for (final e in l.photos.entries) (e.key, e.value)];
    if (l.photoRes.isNotEmpty) {
      return [for (var i = 0; i < l.photoRes.length; i++) (i < l.category.slots.length ? l.category.slots[i] : 'Foto ${i + 1}', l.photoRes[i])];
    }
    return [(l.category.slots.first, null)];
  }

  @override
  Widget build(BuildContext context) {
    final l = repo.findListing(widget.id);
    final c = context.c;
    if (l == null) return Scaffold(backgroundColor: c.white);
    final mine = l.sellerId == repo.ME;
    final seller = repo.user(l.sellerId);
    final pages = _pages(l);
    final admin = repo.isAdmin;
    final available = l.status == ListingStatus.AKTIF;
    final offer = repo.acceptedOffer(l.id);
    final dist = repo.distanceLabel(l.sellerId);
    final (rating, count) = repo.rating(seller.id);
    final sim = repo.similar(l);
    final following = repo.isFollowing(seller.id);
    const topPad = 0.0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (context.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: c.white,
        body: SafeArea(bottom: false, child: Column(children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                // Galeri 4:5
                AspectRatio(
                  aspectRatio: 4 / 5,
                  child: Stack(fit: StackFit.expand, children: [
                    ColoredBox(color: c.paper),
                    PageView.builder(
                      itemCount: pages.length,
                      onPageChanged: (p) => setState(() => _page = p),
                      itemBuilder: (_, i) => Semantics(label: 'Foto barang', image: true,
                          child: Photo(pages[i].$2, placeholderIcon: l.category.icon, cacheWidth: 540)),
                    ),
                    Positioned(left: 16, top: 16 + topPad, child: _circleBtn('chevron_left', 'Kembali', () => Navigator.maybePop(context), pad: 9)),
                    Positioned(right: 16, top: 16 + topPad, child: Builder(builder: (bctx) => _circleBtn('more', 'Lainnya', () => _more(bctx, l)))),
                    Positioned(right: 64, top: 16 + topPad, child: _circleBtn('share', 'Bagikan', () => SharePlus.instance.share(
                        ShareParams(text: '${l.title} – ${rupiah(l.price)} di Secondhand\nhttps://secondhand.app/l/${l.id}', subject: 'Bagikan')))),
                    if (pages.length > 1) Positioned(left: 16, bottom: 16, child: ScrimPill(pages[_page].$1)),
                    if (pages.length > 1) Positioned(left: 0, right: 0, bottom: 22, child: Center(child: PhotoDots(count: pages.length, index: _page))),
                  ]),
                ),
                RiseIn(
                  delayMs: 80, dy: 16,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (l.status != ListingStatus.AKTIF)
                        Container(
                          margin: const EdgeInsets.only(bottom: 16), padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: const Color(0xFFFFF6D6), border: Border.all(color: const Color(0xFFE8C34A)), borderRadius: BorderRadius.circular(12)),
                          child: Text(_statusText(l), style: T.body(K.ink)),
                        ),
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          if (l.brand.isNotEmpty) Text(l.brand, style: T.label(c.steel, size: 14)),
                          const SizedBox(height: 2),
                          Text(l.title, style: T.title(c.ink, size: 20)),
                        ])),
                        if (!mine && !admin)
                          Semantics(
                            button: true, label: 'Like',
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                final on = repo.toggleLike(l.id);
                                _likeKey.currentState?.pop();
                                if (on) snack(context, 'Disimpan ke Like');
                              },
                              child: SizedBox(width: 48, child: Column(children: [
                                _Heart(key: _likeKey, on: repo.isLiked(l.id)),
                                Text('${repo.likeCount(l.id)}', style: T.caption(c.steel, size: 12)),
                              ])),
                            ),
                          ),
                      ]),
                      const SizedBox(height: 6),
                      Text([if (l.size != null) 'Ukuran ${l.size}', l.conditionLabel,
                        l.sub.isNotEmpty && l.sub != Taxonomy.all ? l.sub : l.category.label, timeAgo(l.createdAt)].join(' · '),
                          style: T.caption(c.steel)),
                      const SizedBox(height: 14),
                      Row(children: [
                        Text(rupiah(l.price), style: T.price(c.ink, size: 22).copyWith(fontWeight: FontWeight.w700)),
                        if (l.originalPrice != null) Padding(padding: const EdgeInsets.only(left: 10), child: Text(rupiah(l.originalPrice!),
                            style: T.caption(c.steel, size: 14).copyWith(decoration: TextDecoration.lineThrough, decorationColor: c.steel))),
                        const Spacer(),
                        if (l.negotiable) Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: c.paper, borderRadius: BorderRadius.circular(99)),
                          child: Text('Bisa nego', style: T.medium(c.slate, size: 12)),
                        ),
                      ]),
                      if (offer != null) Container(
                        margin: const EdgeInsets.only(top: 10), padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: c.volt, borderRadius: BorderRadius.circular(10)),
                        child: Text('Tawaranmu diterima: ${rupiah(offer)}', style: T.label(c.ink)),
                      ),
                      // Jarak & serah terima (tap → peta jarak)
                      const SizedBox(height: 16),
                      Pressable(
                        scale: 0.98,
                        onTap: mine ? null : () { tap(); distanceSheet(context, l.sellerId); },
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: c.paper, borderRadius: BorderRadius.circular(12)),
                          child: Row(children: [
                            const Ic('navigation', size: 20),
                            const SizedBox(width: 10),
                            Expanded(child: Text(mine ? '${l.handover.label} · ${l.location}'
                                : [if (dist.isNotEmpty) '$dist dari kamu', l.location, l.handover.label].join(' · '),
                                style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: c.slate))),
                            if (!mine) Ic('chevron', size: 18, color: c.steel),
                          ]),
                        ),
                      ),
                      // Kondisi
                      const SizedBox(height: 20),
                      _ConditionCard(l),
                      // kategori & tag gaya: tap → halaman barang dengan label yang sama
                      const SizedBox(height: 16),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final t in {...(l.categories.isEmpty ? [l.category.label] : l.categories), ...l.tags})
                          Semantics(button: true, label: 'Lihat barang $t', child: Pressable(
                            scale: 0.94,
                            onTap: () { tap(); push(context, ResultsScreen.tag(t)); },
                            child: Container(
                              height: 44, padding: const EdgeInsets.symmetric(horizontal: 18),
                              decoration: BoxDecoration(color: c.paper, borderRadius: BorderRadius.circular(99)),
                              child: Center(widthFactor: 1, child: Text(t, style: T.medium(c.ink, size: 13).copyWith(fontWeight: FontWeight.w600))),
                            ),
                          )),
                      ]),
                      const SizedBox(height: 20),
                      Text('Deskripsi', style: T.label(c.ink, size: 15)),
                      const SizedBox(height: 6),
                      Text(l.description, style: T.body(c.slate)),
                      // Penjual
                      const SizedBox(height: 24),
                      Pressable(
                        scale: 0.98,
                        onTap: () => openProfile(context, l.sellerId),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(color: c.white, border: Border.all(color: c.mist), borderRadius: BorderRadius.circular(16)),
                          child: Row(children: [
                            Avatar(seller.avatar, seller.name, size: 48),
                            const SizedBox(width: 12),
                            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(seller.username, style: T.title(c.ink, size: 15)),
                              const SizedBox(height: 2),
                              Text([if (count > 0) '★ ${rating.toStringAsFixed(1)} ($count)', if (dist.isNotEmpty && !mine) dist, if (seller.campus.isNotEmpty) seller.campus].join(' · '),
                                  style: T.caption(c.steel, size: 12)),
                            ])),
                            if (!mine && !admin)
                              PopIn(trigger: following, onMount: false, child: ConstrainedBox(
                                constraints: const BoxConstraints(minWidth: 88),
                                child: Btn(following ? 'Following' : 'Follow', small: true, bg: following ? c.mist : c.ink, fg: following ? c.ink : c.white,
                                    onTap: () { tap(); repo.toggleFollow(l.sellerId); }),
                              )),
                          ]),
                        ),
                      ),
                      if (sim.isNotEmpty) ...[
                        const SizedBox(height: 28),
                        Text('Mirip dengan ini', style: T.section(c.ink)),
                        const SizedBox(height: 12),
                        SizedBox(height: 162, child: ListView(scrollDirection: Axis.horizontal, children: [for (final s in sim) MiniCard(s)])),
                      ],
                    ]),
                  ),
                ),
              ]),
            ),
          ),
          if (!mine && !admin) Container(
            decoration: BoxDecoration(color: c.white, border: Border(top: BorderSide(color: c.mist))),
            padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.paddingOf(context).bottom),
            child: Row(children: [
              Semantics(button: true, label: 'Chat penjual', child: Pressable(
                onTap: () => push(context, ChatScreen(convId: repo.conversationFor(l.id).id)),
                child: Container(width: 50, height: 50, alignment: Alignment.center,
                    decoration: ShapeDecoration(shape: StadiumBorder(side: BorderSide(color: c.fog))), child: const Ic('message', size: 22)),
              )),
              const SizedBox(width: 10),
              Expanded(child: Btn(l.negotiable ? 'Tawar' : 'Harga pas', outline: true,
                  onTap: available && l.negotiable ? () => offerDialog(context, l, (cid) => push(context, ChatScreen(convId: cid))) : null)),
              const SizedBox(width: 10),
              Expanded(child: Btn('Beli', onTap: available ? () => push(context, CheckoutScreen(listingId: l.id)) : null)),
            ]),
          ),
        ])),
      ),
    );
  }

  String _statusText(Listing l) => switch (l.status) {
        ListingStatus.MENUNGGU_VERIFIKASI => 'Sedang diverifikasi admin (maks. 24 jam). Barang belum tampil ke publik.',
        ListingStatus.PERLU_PERBAIKAN => 'Perlu perbaikan: ${l.fixReason ?? '-'}',
        ListingStatus.DITOLAK => 'Ditolak: ${l.fixReason ?? '-'}',
        ListingStatus.DIPESAN => 'Barang sedang dipesan orang lain.',
        ListingStatus.TERJUAL => 'Barang sudah terjual.',
        ListingStatus.DITURUNKAN => 'Barang diturunkan admin.',
        _ => '',
      };

  Widget _circleBtn(String icon, String label, VoidCallback onTap, {double pad = 10}) => Semantics(
        button: true, label: label,
        child: Pressable(onTap: onTap, child: Container(
          width: 40, height: 40, padding: EdgeInsets.all(pad),
          decoration: BoxDecoration(color: context.c.white, shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 3, offset: const Offset(0, 1))]),
          child: Ic(icon, size: 40 - pad * 2),
        )),
      );

  Future<void> _more(BuildContext anchor, Listing l) async {
    final mine = l.sellerId == repo.ME;
    final opts = mine
        ? [l.status == ListingStatus.PERLU_PERBAIKAN ? 'Edit & kirim ulang' : 'Edit', if (l.status == ListingStatus.AKTIF) 'Tandai terjual', 'Hapus']
        : ['Tidak tertarik', 'Laporkan barang', 'Laporkan akun penjual'];
    final i = await popupMenu(anchor, opts);
    if (i == null || !mounted) return;
    switch (opts[i]) {
      case 'Edit' || 'Edit & kirim ulang': openSell(context, l.id);
      case 'Tandai terjual': repo.markSold(l.id); snack(context, 'Ditandai terjual');
      case 'Hapus':
        if (await confirm(context, 'Hapus barang?', '"${l.title}" akan dihapus permanen.', ok: 'Hapus') && mounted) {
          Navigator.maybePop(context); repo.deleteListing(l.id);
        }
      case 'Tidak tertarik': repo.notInterested(l.id); Navigator.maybePop(context);
      case 'Laporkan barang': reportDialog(context, 'barang', (r) => repo.report(l.id, null, r));
      case 'Laporkan akun penjual': reportDialog(context, 'akun', (r) => repo.report(null, l.sellerId, r));
    }
  }
}

/// Skor kondisi: angka berjalan + bar terisi (sekali saat dibuka) + rincian potongan.
class _ConditionCard extends StatelessWidget {
  final Listing l;
  const _ConditionCard(this.l);
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final rows = l.scoreOverride != null ? [('Dikoreksi admin saat verifikasi', 0)] : Condition.breakdown(l.defects, l.isNew);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: c.white, border: Border.all(color: c.mist), borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          CountUp(l.score, ms: 900, format: (v) => '$v%', style: const TextStyle(fontFamily: 'Archivo', fontWeight: FontWeight.w800, fontSize: 28).copyWith(color: c.ink)),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l.conditionLabel, style: T.title(c.ink, size: 15)),
            Text('Skor kondisi · dinilai AI, dicek admin', style: T.caption(c.steel, size: 12)),
          ])),
        ]),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: l.score / 100), duration: const Duration(milliseconds: 900), curve: Curves.easeOut,
            builder: (_, v, __) => ClipRRect(borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(value: v, minHeight: 4, color: c.ink, backgroundColor: c.mist)),
          ),
        ),
        for (var i = 0; i < rows.length; i++)
          RiseIn(delayMs: 200 + i * 70, dy: 8, child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(rows[i].$1, style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: c.ink))),
                Text(rows[i].$2 == 0 ? '—' : '${rows[i].$2}%', style: T.label(c.slate).copyWith(fontWeight: FontWeight.w700)),
              ]),
              if (l.scoreOverride == null && i > 0 && i - 1 < l.defects.length)
                Text('AI: ${l.defects[i - 1].aiNote}', style: TextStyle(fontFamily: 'Inter', fontSize: 11, color: c.steel)),
            ]),
          )),
      ]),
    );
  }
}

class _Heart extends StatefulWidget {
  final bool on;
  const _Heart({super.key, required this.on});
  @override
  State<_Heart> createState() => _HeartState();
}

class _HeartState extends State<_Heart> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 420), value: 1);
  void pop() { tap(); _c.forward(from: 0); }
  @override
  void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, child) => Transform.rotate(angle: -14 * (1 - _c.value) * 0.01745,
            child: Transform.scale(scale: 0.6 + 0.4 * overshoot5.transform(_c.value), child: child)),
        child: Ic(widget.on ? 'heart' : 'heart_outline', size: 26),
      );
}

/// Dialog tawar (T2), dipakai di Detail & Chat.
Future<void> offerDialog(BuildContext context, Listing l, void Function(String convId) onSent) {
  final ctl = TextEditingController();
  final shakeKey = GlobalKey<ShakeState>();
  String? err;
  int? chosen;
  return sheet(context, (ctx) => StatefulBuilder(builder: (ctx, set) {
        final c = ctx.c;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Ajukan tawaran', style: T.h1(c.ink)),
            const SizedBox(height: 4),
            Text('Harga asli ${rupiah(l.price)}', style: T.caption(c.steel)),
            const SizedBox(height: 16),
            Shake(key: shakeKey, child: TextField(
              controller: ctl, keyboardType: TextInputType.number, autofocus: true,
              inputFormatters: [RupiahInput()],
              style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w700, fontSize: 20, color: c.ink),
              decoration: InputDecoration(labelText: 'Harga tawaranmu', prefixText: 'Rp ', errorText: err),
            )),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final pct in const [5, 10, 15])
                Builder(builder: (_) {
                  final amt = (l.price * (100 - pct) ~/ 100 ~/ 1000) * 1000;
                  return ChoiceChipX('−$pct% · ${rupiah(amt)}', selected: chosen == pct, onTap: () {
                    tap(); set(() { chosen = pct; ctl.text = ribuan(amt); ctl.selection = TextSelection.collapsed(offset: ctl.text.length); });
                  });
                }),
            ]),
            const SizedBox(height: 8),
            Text('Kalau diterima, kamu bisa checkout pakai harga ini.', style: T.caption(c.steel)),
            const SizedBox(height: 16),
            Btn('Kirim tawaran', onTap: () {
              final amt = parseRupiah(ctl.text);
              String? e;
              if (amt <= 0) { e = 'Isi nominal tawaran'; }
              else if (amt >= l.price) { e = 'Tawaran harus di bawah harga asli'; }
              else if (amt < l.price * 4 / 10) { e = 'Terlalu rendah, minimal 40% dari harga'; }
              if (e != null) { set(() => err = e); shakeKey.currentState?.shake(); return; }
              final conv = repo.conversationFor(l.id);
              repo.offer(conv.id, amt);
              Navigator.pop(ctx);
              onSent(conv.id);
            }),
          ]),
        );
      }));
}
