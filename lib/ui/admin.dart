import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/tokens.dart';
import '../core/ui.dart';
import '../data/models.dart';
import '../main.dart';
import 'common.dart';
import 'misc.dart';
import 'nav.dart';
import 'shell.dart';

/// Layar 21: aplikasi admin (profiles.role = 'admin'). Admin tidak bisa jual-beli (dijaga server juga),
/// jadi shell admin punya 4 bagian: Barang · Transaksi · Laporan · Akun.
class AdminScreen extends StatefulWidget {
  static const barang = 0, transaksi = 1, laporan = 2, akun = 3;
  final int section;
  const AdminScreen({super.key, required this.section});
  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> with RepoListener, SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this)..addListener(() { if (!_tabs.indexIsChanging) setState(() {}); });
  @override
  void dispose() { _tabs.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = widget.section;
    final counts = [repo.pendingVerification().length, repo.complaints().length, repo.pendingWithdrawals().length, repo.openReports().length];
    const statLabels = ['Verifikasi', 'Komplain', 'Tarik dana', 'Laporan'];
    const targets = [AdminScreen.barang, AdminScreen.transaksi, AdminScreen.transaksi, AdminScreen.laporan];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: ColoredBox(
        color: c.paper,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // header gelap + angka antrean (sengaja beda dari tampilan pengguna)
          Container(
            color: K.ink, padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  height: 24, padding: const EdgeInsets.symmetric(horizontal: 10), alignment: Alignment.center,
                  decoration: BoxDecoration(color: K.volt, borderRadius: BorderRadius.circular(10)),
                  child: const Text('ADMIN', style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 11, letterSpacing: 1.3, color: K.ink)),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text('@${repo.me().username} · Secondhand', maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: K.fog))),
              ]),
              const SizedBox(height: 14),
              Text(const ['Verifikasi barang', 'Transaksi', 'Laporan', 'Akun admin'][s], style: T.display(K.white, size: 26)),
              const SizedBox(height: 4),
              Text(const [
                'Cek foto & minus, koreksi skor, lalu tayangkan. Target ≤ 24 jam.',
                'Putuskan komplain dan tandai transfer tarik dana.',
                'Laporan barang & akun dari pengguna.',
                'Kelola kategori buatan penjual dan tampilan aplikasi.',
              ][s], style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: K.fog)),
              const SizedBox(height: 16),
              Row(children: [
                for (var i = 0; i < 4; i++)
                  Expanded(child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      if (targets[i] == s && s == AdminScreen.transaksi) { _tabs.animateTo(i == 2 ? 1 : 0); }
                      else if (targets[i] != s) { MainShell.of(context)?.selectTab(targets[i]); }
                    },
                    child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${counts[i]}', style: const TextStyle(fontFamily: 'Archivo', fontWeight: FontWeight.w800, fontSize: 22, color: K.white)),
                      Text(statLabels[i], style: const TextStyle(fontFamily: 'Inter', fontSize: 12, color: K.fog)),
                    ])),
                  )),
              ]),
            ]),
          ),
          if (s == AdminScreen.transaksi) ColoredBox(color: c.white, child: Align(alignment: Alignment.centerLeft, child: TabBar(controller: _tabs, isScrollable: true, tabs: [
            Tab(text: counts[1] > 0 ? 'Komplain (${counts[1]})' : 'Komplain'),
            Tab(text: counts[2] > 0 ? 'Tarik dana (${counts[2]})' : 'Tarik dana'),
          ]))),
          Expanded(child: s == AdminScreen.akun ? _account() : _queue()),
        ]),
      ),
    );
  }

  Widget _queue() {
    final s = widget.section;
    final List<Object> items = switch (s) {
      AdminScreen.barang => repo.pendingVerification(),
      AdminScreen.transaksi => _tabs.index == 0 ? repo.complaints() : repo.pendingWithdrawals(),
      _ => repo.openReports(),
    };
    if (items.isEmpty) return const EmptyText('Antrean kosong. Santai dulu.');
    return ListView.builder(
      key: ValueKey('$s${_tabs.index}'),
      padding: const EdgeInsets.all(10), itemCount: items.length,
      itemBuilder: (_, i) => FallIn(index: i, child: _row(items[i])),
    );
  }

  Widget _row(Object item) {
    final c = context.c;
    switch (item) {
      case Listing l:
        final seller = repo.user(l.sellerId);
        return RowCard(
          thumb: ListingThumb(l), title: l.title, trailing: timeAgo(l.createdAt),
          subtitle: '@${seller.username} · ${rupiah(l.price)} · ${l.photos.length > l.category.slots.length ? l.photos.length : l.category.slots.length} foto',
          pill: '${l.score}% ${l.conditionLabel}', caption: l.defects.isEmpty ? 'Tanpa minus' : l.defects.map((d) => d.type).join(', '),
          flags: l.aiFlags.isEmpty ? null : ' Cek awal AI:\n${l.aiFlags.map((f) => '• $f').join('\n')}',
          onTap: () => openDetail(context, l.id, Source.LAINNYA),
          buttons: [
            ('Tolak', () => _reason('Tolak barang', 'Barang terlarang', (r) => repo.verify(l.id, 'tolak', r, null)), false),
            ('Perbaiki', () => _reason('Minta perbaiki', 'Tambah foto bagian belakang', (r) => repo.verify(l.id, 'perbaiki', r, null)), false),
            ('Setujui', () => _approve(l), true),
          ],
        );
      case Order o:
        final l = repo.findListing(o.listingId);
        return RowCard(
          thumb: l == null ? const SizedBox() : ListingThumb(l), title: 'Komplain · ${l?.title ?? ''}', subtitle: o.complaint ?? '-',
          trailing: rupiah(o.price), caption: '@${repo.user(o.buyerId).username} → @${repo.user(o.sellerId).username}',
          buttons: [
            ('Refund pembeli', () { repo.resolveComplaint(o.id, true); snack(context, 'Dana dikembalikan ke pembeli'); }, false),
            ('Selesai ke penjual', () { repo.resolveComplaint(o.id, false); snack(context, 'Dana diteruskan ke penjual'); }, true),
          ],
        );
      case Withdrawal w:
        final u = repo.user(w.userId);
        return RowCard(
          thumb: Avatar(u.avatar, u.name, size: 52), title: rupiah(w.amount), subtitle: '${w.bank} · ${w.accountNo} a.n. ${w.accountName}',
          trailing: timeAgo(w.time), caption: '@${u.username}',
          buttons: [('Tandai sudah ditransfer', () { repo.markTransferred(w.id); snack(context, 'Ditandai ditransfer'); }, true)],
        );
      case Report r:
        final l = r.listingId == null ? null : repo.findListing(r.listingId!);
        final u = r.userId == null ? null : repo.user(r.userId!);
        return RowCard(
          thumb: l != null ? ListingThumb(l) : (u != null ? Avatar(u.avatar, u.name, size: 52) : const SizedBox()),
          title: l?.title ?? 'Akun @${u?.username}', subtitle: r.reason, caption: 'Pelapor @${repo.user(r.reporterId).username}',
          buttons: [
            ('Abaikan', () => repo.resolveReport(r.id, false), false),
            (l != null ? 'Turunkan barang' : 'Blokir akun', () { repo.resolveReport(r.id, true); snack(context, 'Ditindak'); }, true),
          ],
        );
    }
    return Container(color: c.white);
  }

  Future<void> _reason(String title, String preset, void Function(String) ok) async {
    final r = await promptText(context, title, hint: 'Alasan untuk penjual', initial: preset);
    if (r != null) ok(r.trim().isEmpty ? preset : r.trim());
  }

  /// Setujui, sekaligus boleh mengoreksi skor kondisi.
  Future<void> _approve(Listing l) async {
    final r = await promptText(context, 'Setujui & tayangkan',
        message: 'Skor AI: ${l.score}% (${l.conditionLabel}). Koreksi kalau foto menunjukkan minus lain.',
        hint: 'Skor kondisi (%)', initial: '${l.score}', ok: 'Setujui', keyboard: TextInputType.number, suffix: '%');
    if (r == null || !mounted) return;
    final s = int.tryParse(r.trim());
    repo.verify(l.id, 'setujui', null, s != null && s != l.score ? s.clamp(Condition.min, 100) : null);
    snack(context, 'Barang tayang');
  }

  Widget _account() {
    final c = context.c;
    final cats = repo.customCategoryNames();
    Widget header(String t) => Padding(padding: const EdgeInsets.fromLTRB(20, 20, 20, 8), child: Text(t, style: T.label(c.ink)));
    return ListView(children: [
      header('Kategori buatan penjual (${cats.length})'),
      MenuCard([
        if (cats.isEmpty) const MenuRow('tag', 'Belum ada', divider: false, chevron: false),
        for (var i = 0; i < cats.length; i++)
          MenuRow('tag', cats[i], divider: i < cats.length - 1, chevron: false,
              trailing: Padding(padding: const EdgeInsets.only(left: 6), child: Ic('trash', size: 22, color: c.steel)),
              onTap: () async {
                if (await confirm(context, 'Hapus kategori "${cats[i]}"?',
                    'Kategori hilang dari pilihan form Jual. Barang yang sudah memakainya tidak berubah.', ok: 'Hapus') && mounted) {
                  repo.deleteCategory(cats[i]);
                  if (mounted) snack(context, 'Kategori dihapus');
                }
              }),
      ]),
      header('Aplikasi'),
      MenuCard([
        ValueListenableBuilder(valueListenable: AppTheme.mode, builder: (_, __, ___) =>
            MenuRow('sun', 'Tema', value: AppTheme.label, onTap: () => themeDialog(context))),
        MenuRow('logout', 'Keluar', divider: false, chevron: false, onTap: () => MainShell.of(context)?.logout()),
      ]),
    ]);
  }
}
