import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/tokens.dart';
import '../core/ui.dart';
import '../data/models.dart';
import '../data/taxonomy.dart';
import '../main.dart';
import 'common.dart';
import 'nav.dart';
import 'profile.dart';
import 'shell.dart';
import 'start.dart';

/// Mixin: render ulang otomatis saat data Repo berubah (BaseFragment).
mixin RepoListener<W extends StatefulWidget> on State<W> {
  @override
  void initState() { super.initState(); repo.addListener(_rl); }
  @override
  void dispose() { repo.removeListener(_rl); super.dispose(); }
  void _rl() { if (mounted) setState(() {}); }
}

/// Kerangka layar daftar (fragment_list): judul besar + tab opsional + isi.
class ListScaffold extends StatelessWidget {
  final String title;
  final Widget? tabs;
  final Widget body;
  final Color? bg;
  const ListScaffold({super.key, required this.title, this.tabs, required this.body, this.bg});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: bg ?? context.c.white,
        body: SafeArea(bottom: false, child: Column(children: [
          TopBar(title, big: true),
          ?tabs,
          Expanded(child: body),
        ])),
      );
}

String _iconOr(String name) => const {
      'shirt', 'shoe', 'backpack', 'watch', 'sparkles', 'headphones', 'baby', 'sparkle', 'music', 'book', 'film', 'gamepad', 'dumbbell',
      'flame', 'clock', 'store', 'grid',
    }.contains(name) ? name : 'grid';

// ---------------------------------------------------------------- Like (layar 16)
class LikesScreen extends StatefulWidget {
  const LikesScreen({super.key});
  @override
  State<LikesScreen> createState() => _LikesScreenState();
}

class _LikesScreenState extends State<LikesScreen> with RepoListener {
  @override
  Widget build(BuildContext context) {
    final l = repo.liked();
    return ListScaffold(
      title: 'Like', bg: context.c.white,
      body: l.isEmpty ? const EmptyText('Belum ada yang di-like.\nTap di barang yang kamu incar.')
          : CustomScrollView(slivers: [const SliverToBoxAdapter(child: SizedBox(height: 10)), SliverListingGrid(l)]),
    );
  }
}

// ---------------------------------------------------------------- Notifikasi (layar 19)
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> with RepoListener {
  @override
  Widget build(BuildContext context) {
    final n = repo.notifications();
    final c = context.c;
    return ListScaffold(
      title: 'Notifikasi',
      body: n.isEmpty ? const EmptyText('Belum ada notifikasi.') : ListView.builder(
        padding: const EdgeInsets.all(10),
        itemCount: n.length,
        itemBuilder: (_, i) => FallIn(index: i, child: RowCard(
          thumb: IconThumb('bell', bg: c.volt, fg: c.ink),
          title: n[i].title, subtitle: n[i].body, trailing: timeAgo(n[i].time),
          onTap: _target(n[i].title),
        )),
      ),
    );
  }

  /// Tabel notifications tidak menyimpan tautan, jadi tujuan ditebak dari judulnya.
  VoidCallback? _target(String title) {
    final t = title.toLowerCase();
    if (t.contains('tawaran')) return () => MainShell.of(context)?.selectTab(2);
    if (t.contains('dana')) return () => push(context, const WalletScreen());
    if (t.contains('pesanan') || t.contains('pembayaran') || t.contains('cod') || t.contains('komplain')) {
      return () => push(context, const OrdersScreen());
    }
    if (t.contains('barang')) return () => push(context, ProfileScreen(userId: repo.ME));
    return null;
  }
}

// ---------------------------------------------------------------- Saldo (layar 17)
class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});
  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> with RepoListener {
  int _shown = 0;

  Future<void> _withdraw() async {
    final me = repo.me();
    final amount = TextEditingController(text: ribuan(repo.balance())), bank = TextEditingController(text: me.bankName ?? 'BCA'),
        name = TextEditingController(text: me.name), no = TextEditingController(text: me.bankNo ?? '');
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Tarik dana'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: amount, keyboardType: TextInputType.number, inputFormatters: [RupiahInput()],
            decoration: InputDecoration(labelText: 'Jumlah (maks ${rupiah(repo.balance())})')),
        const SizedBox(height: 10),
        TextField(controller: bank, decoration: const InputDecoration(labelText: 'Bank / e-wallet')),
        const SizedBox(height: 10),
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Nama pemilik')),
        const SizedBox(height: 10),
        TextField(controller: no, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Nomor rekening')),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ajukan')),
      ],
    ));
    if (ok != true || !mounted) return;
    final a = parseRupiah(amount.text);
    if (a < 10000 || a > repo.balance() || no.text.trim().isEmpty) { snack(context, 'Cek lagi jumlah & nomor rekening'); return; }
    repo.withdraw(a, bank.text, name.text, no.text);
    snack(context, 'Pengajuan dikirim ke admin');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final bal = repo.balance();
    final from = _shown;
    _shown = bal;
    final me = repo.me();
    final h = repo.walletHistory();
    return Scaffold(
      backgroundColor: c.white,
      body: SafeArea(bottom: false, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(height: 56, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Row(children: [
          IconBtn('back', label: 'Kembali', box: 44, onTap: () => Navigator.maybePop(context)),
          const SizedBox(width: 8),
          Text('Saldo', style: T.h1(c.ink)),
        ]))),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16), padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: c.ink, borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('SALDO PENJUAL', style: T.label(c.steel, size: 11)),
            CountUp(bal, from: from, format: (v) => rupiah(v), style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w700, fontSize: 34, color: c.white)),
            const SizedBox(height: 4),
            Text(me.bankName != null ? 'Rekening: ${me.bankName} · ${me.bankNo}' : 'Belum ada rekening tersimpan', style: TextStyle(fontFamily: 'Inter', fontSize: 12, color: c.fog)),
            const SizedBox(height: 16),
            Btn('Tarik dana', bg: c.accent, fg: c.white, onTap: bal >= 10000 ? _withdraw : null),
          ]),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text('Dana masuk saat pesanan selesai. Penarikan ditransfer manual oleh admin (1×24 jam kerja).', style: T.caption(c.steel))),
        Padding(padding: const EdgeInsets.fromLTRB(16, 20, 16, 0), child: Text('Riwayat', style: T.section(c.ink))),
        Expanded(child: ListView.builder(
          padding: const EdgeInsets.all(10),
          itemCount: h.length,
          itemBuilder: (_, i) {
            final t = h[i];
            return FallIn(index: i, child: RowCard(
              thumb: IconThumb(t.credit ? 'add' : 'wallet', bg: t.credit ? c.volt : c.fog, fg: c.ink),
              title: '${t.credit ? '+ ' : '− '}${rupiah(t.amount)}', subtitle: t.note, trailing: timeAgo(t.time),
            ));
          },
        )),
      ])),
    );
  }
}

// ---------------------------------------------------------------- Pengaturan (layar 20)
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> with RepoListener {
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final me = repo.me();
    Widget row(String icon, String title, String sub, VoidCallback onTap, {bool danger = false}) => RowCard(
          thumb: IconThumb(icon, bg: danger ? c.fog : c.ink, fg: danger ? c.danger : c.volt),
          title: title, titleColor: danger ? c.danger : c.ink, subtitle: sub, onTap: onTap,
        );
    return ListScaffold(
      title: 'Pengaturan',
      body: ListView(padding: const EdgeInsets.all(10), children: [
        row('person', 'Edit profil', '@${me.username} · ${me.campus}', () => push(context, const EditProfileScreen())),
        ValueListenableBuilder(valueListenable: AppTheme.mode, builder: (_, __, ___) => row('sun', 'Tema', AppTheme.label, () => themeDialog(context))),
        row('bolt', 'Ubah minat', repo.interests.isEmpty ? 'Belum dipilih' : repo.interests.join(', '),
            () => push(context, const InterestsScreen(fromSettings: true))),
        row('wallet', 'Rekening tarik dana', me.bankName != null ? '${me.bankName} · ${me.bankNo}' : 'Belum diatur', () => push(context, const WalletScreen())),
        row('receipt', 'Panduan', 'Cara belanja, jualan, dan aman pakai rekber', () => guidesDialog(context)),
        row('shield', 'Kebijakan privasi & syarat', 'Data yang dikumpulkan, Gemini API, barang terlarang', () => info(context, 'Kebijakan privasi', privacyText)),
        row('logout', 'Keluar', 'Masuk lagi kapan aja', () => MainShell.of(context)?.logout() ?? _logout(context)),
        row('close', 'Hapus akun', 'Semua data akunmu dihapus permanen', danger: true, () async {
          if (await confirm(context, 'Hapus akun?', 'Profil, barang, dan riwayat chat dihapus permanen. Saldo yang tersisa harus ditarik dulu.', ok: 'Hapus')
              && context.mounted) { _logout(context); }
        }),
      ]),
    );
  }
}

Future<void> _logout(BuildContext context) async {
  await repo.logout();
  if (context.mounted) goStart(context, const OnboardingScreen());
}

Future<void> themeDialog(BuildContext context) async {
  final cur = AppTheme.options.indexWhere((o) => o.$2 == AppTheme.mode.value);
  final i = await pickSingle(context, 'Tema', [for (final o in AppTheme.options) o.$1], cur);
  if (i != null) AppTheme.set(AppTheme.options[i].$2);
}

// ---------------------------------------------------------------- Kategori (departemen → grup → sub)
class CategoryScreen extends StatefulWidget {
  final String dept;
  const CategoryScreen({super.key, required this.dept});
  @override
  State<CategoryScreen> createState() => _CategoryScreenState();
}

class _CategoryScreenState extends State<CategoryScreen> with SingleTickerProviderStateMixin {
  late String dept = widget.dept;
  late Group? group = Taxonomy.department(dept).groups.first;
  late final _tabs = TabController(length: Taxonomy.departments.length, vsync: this,
      initialIndex: Taxonomy.departments.indexWhere((d) => d.name == widget.dept));
  int _subsKey = 0;

  @override
  void initState() {
    super.initState();
    _tabs.addListener(() {
      if (_tabs.indexIsChanging) return;
      setState(() { dept = Taxonomy.departments[_tabs.index].name; group = Taxonomy.department(dept).groups.first; _subsKey++; });
    });
  }

  @override
  void dispose() { _tabs.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final groups = <Group?>[null, ...Taxonomy.department(dept).groups];
    final g = group;
    return Scaffold(
      backgroundColor: c.white,
      body: SafeArea(bottom: false, child: Column(children: [
        const TopBar('Kategori'),
        Align(alignment: Alignment.centerLeft, child: TabBar(controller: _tabs, isScrollable: true,
            tabs: [for (final d in Taxonomy.departments) Tab(text: d.name)])),
        Container(height: 1, color: c.mist),
        Expanded(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(flex: 48, child: ListView(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10), children: [
            for (final x in groups)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Material(
                  color: x == g && x != null ? c.paper : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      tap();
                      if (x == null) { push(context, ResultsScreen.category(dept, null, null)); return; }
                      setState(() { group = x; _subsKey++; });
                    },
                    child: SizedBox(height: 52, child: Padding(
                      padding: const EdgeInsets.only(left: 12, right: 6),
                      child: Row(children: [
                        Ic(_iconOr(x?.icon ?? 'grid'), size: 22),
                        const SizedBox(width: 12),
                        Expanded(child: Text(x?.name ?? Taxonomy.all, maxLines: 2, overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontFamily: 'Inter', fontSize: 15, color: c.ink, fontWeight: x == g ? FontWeight.w600 : FontWeight.w400))),
                        if (x == g && x != null) Ic('chevron', size: 18, color: c.steel),
                      ]),
                    )),
                  ),
                ),
              ),
          ])),
          Container(width: 1, color: c.mist),
          Expanded(flex: 52, child: ListView(key: ValueKey(_subsKey), padding: const EdgeInsets.symmetric(vertical: 10), children: [
            if (g != null)
              for (var i = 0; i < g.subs.length; i++)
                FallIn(index: i, child: InkWell(
                  onTap: () => push(context, ResultsScreen.category(dept, g.name, g.subs[i])),
                  child: SizedBox(height: 50, child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Row(children: [
                      Expanded(child: Text(g.subs[i], maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Inter', fontSize: 15, color: c.slate))),
                      Builder(builder: (_) {
                        final n = repo.countIn(dept, g.name, g.subs[i]);
                        return Text(n == 0 ? '' : '$n', style: T.medium(c.steel, size: 12));
                      }),
                    ]),
                  )),
                )),
          ])),
        ])),
      ])),
    );
  }
}

// ---------------------------------------------------------------- Hasil jelajah: kategori, merek, tag, feed
class ResultsScreen extends StatefulWidget {
  final String mode;
  final Map<String, String?> args;
  const ResultsScreen._(this.mode, this.args);
  factory ResultsScreen.category(String dept, String? group, String? sub) => ResultsScreen._('category', {'dept': dept, 'group': group, 'sub': sub});
  factory ResultsScreen.brand(String brand) => ResultsScreen._('brand', {'brand': brand});
  /// Semua barang dengan tag gaya / kategori ini, mis. "Streetwear", "Vintage", "Sepatu & tas".
  factory ResultsScreen.tag(String tag) => ResultsScreen._('tag', {'tag': tag});
  factory ResultsScreen.feed(String title, String feed) => ResultsScreen._('feed', {'title': title, 'feed': feed});
  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> with RepoListener {
  late SearchFilter _filter = switch (widget.args['feed']) {
    'popular' => const SearchFilter(sort: Sort.POPULER),
    'nearby' => const SearchFilter(sort: Sort.TERDEKAT),
    _ => const SearchFilter(),
  };
  late String? _sub = widget.args['sub'];
  int _gridKey = 0;

  List<Listing> _items() {
    final a = widget.args;
    switch (widget.mode) {
      case 'category': return repo.browse(a['dept']!, a['group'], _sub, _filter);
      case 'brand': return repo.search('', _filter).where((l) => l.brand == a['brand']).toList();
      case 'tag':
        final ids = {for (final l in repo.byTag(a['tag']!)) l.id};
        return repo.search('', _filter).where((l) => ids.contains(l.id)).toList();
      default: return repo.search('', _filter).where((l) => l.sellerId != repo.ME).toList();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final a = widget.args;
    final title = switch (widget.mode) {
      'brand' => a['brand']!, 'tag' => a['tag']!, 'feed' => a['title']!,
      _ => [a['dept'], a['group']].whereType<String>().join(' · '),
    };
    // chip sub-kategori di grup yang sama, atau tag sejenis untuk mode tag
    List<String> chips = const [];
    String? current;
    if (widget.mode == 'category' && a['group'] != null) {
      chips = Taxonomy.department(a['dept']!).groups.firstWhere((g) => g.name == a['group'], orElse: () => const Group('', '', [])).subs;
      current = _sub ?? Taxonomy.all;
      if (chips.length <= 1) chips = const [];
    } else if (widget.mode == 'tag') {
      final t = a['tag']!;
      final g = StyleTags.groupOf(t);
      chips = {t, ...(g != null ? [for (final s in StyleTags.all) if (s.group == g) s.name] : repo.categoryNames())}.toList();
      current = t;
    }
    final r = _items();
    return Scaffold(
      backgroundColor: c.white,
      body: SafeArea(bottom: false, child: Column(children: [
        TopBar(title, action: IconBtn('tune', label: 'Filter', onTap: () => filterSheet(context, _filter, (f) => setState(() { _filter = f; _gridKey++; })))),
        Expanded(child: CustomScrollView(slivers: [
          SliverToBoxAdapter(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (chips.isNotEmpty) SizedBox(height: 44, child: ListView.separated(
              scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: chips.length, separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) => ChoiceChipX(chips[i], selected: chips[i] == current, onTap: () {
                tap();
                if (widget.mode == 'tag') { if (chips[i] != current) push(context, ResultsScreen.tag(chips[i])); }
                else { setState(() { _sub = chips[i]; _gridKey++; }); }
              }),
            )),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
              child: Row(children: [
                Expanded(child: Text('${r.length} barang', style: T.label(c.ink))),
                sortPill(_filter.sort, (s) => setState(() { _filter = _filter.copyWith(sort: s); _gridKey++; })),
              ]),
            ),
          ])),
          SliverListingGrid(r, key: ValueKey('r$_gridKey')),
          if (r.isEmpty) SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(32),
              child: Text('Belum ada barang di sini. Coba longgarkan filter.', textAlign: TextAlign.center, style: T.caption(c.steel)))),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ])),
      ])),
    );
  }
}

// ---------------------------------------------------------------- Koleksi pilihan
class CollectionScreen extends StatefulWidget {
  final String id;
  const CollectionScreen({super.key, required this.id});
  @override
  State<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends State<CollectionScreen> with RepoListener {
  late final col = repo.collection(widget.id);
  SearchFilter _filter = const SearchFilter();
  bool _expanded = false;
  int _gridKey = 0;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final sorted = [for (final l in repo.search('', _filter)) l.id];
    final items = repo.collectionItems(col)..sort((a, b) => sorted.indexOf(a.id).compareTo(sorted.indexOf(b.id)));
    final on = repo.isFollowingCollection(col.id);
    final full = col.description;
    final short = full.length <= 90 ? full : full.substring(0, 90).substring(0, full.substring(0, 90).lastIndexOf(' '));
    return Scaffold(
      backgroundColor: c.white,
      body: SafeArea(bottom: false, child: Stack(children: [
        CustomScrollView(slivers: [
          SliverToBoxAdapter(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(height: 220, child: ColoredBox(color: c.paper, child: Photo(col.banner, cacheWidth: 540))),
            Transform.translate(
              offset: const Offset(0, -48),
              child: Padding(padding: const EdgeInsets.only(left: 20), child: Align(alignment: Alignment.centerLeft, child: Container(
                width: 96, height: 96, padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(color: c.white, shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 3, offset: const Offset(0, 1))]),
                child: Container(decoration: BoxDecoration(color: c.paper, shape: BoxShape.circle), alignment: Alignment.center,
                    child: Ic(_iconOr(col.icon), size: 36)),
              ))),
            ),
            Transform.translate(
              offset: const Offset(0, -48),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                  child: Row(children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(col.title, style: T.title(c.ink, size: 24)),
                      const SizedBox(height: 2),
                      Text('By ${col.by}', style: T.label(c.steel, size: 15)),
                    ])),
                    PopIn(trigger: on, onMount: false, child: ConstrainedBox(constraints: const BoxConstraints(minWidth: 104),
                        child: Btn(on ? 'Following' : 'Follow', bg: on ? c.paper : c.ink, fg: on ? c.ink : c.white,
                            onTap: () => repo.toggleFollowCollection(col.id)))),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: GestureDetector(
                    onTap: () => setState(() => _expanded = !_expanded),
                    child: Text.rich(TextSpan(style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w500, fontSize: 15, color: c.ink, height: 1.55), children: [
                      TextSpan(text: _expanded || full.length <= 90 ? full : '$short… '),
                      if (!_expanded && full.length > 90) TextSpan(text: 'lihat semua',
                          style: TextStyle(color: c.accent, decoration: TextDecoration.underline, decorationColor: c.accent)),
                    ])),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 22, 16, 14),
                  child: Row(children: [
                    Expanded(child: Text('${items.length} barang', style: T.label(c.ink))),
                    sortPill(_filter.sort, (s) => setState(() { _filter = _filter.copyWith(sort: s); _gridKey++; })),
                  ]),
                ),
              ]),
            ),
          ])),
          SliverPadding(padding: const EdgeInsets.only(top: 0), sliver: SliverToBoxAdapter(child: Transform.translate(
            offset: const Offset(0, -48),
            child: ListingGrid(items, key: ValueKey('c$_gridKey')),
          ))),
        ]),
        Positioned(left: 16, top: 16, child: Semantics(button: true, label: 'Kembali', child: Pressable(
          onTap: () => Navigator.maybePop(context),
          child: Container(width: 40, height: 40, padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(color: c.white, shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 3, offset: const Offset(0, 1))]),
              child: const Ic('chevron_left', size: 22)),
        ))),
      ])),
    );
  }
}
