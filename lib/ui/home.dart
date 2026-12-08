import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/tokens.dart';
import '../core/ui.dart';
import '../data/models.dart';
import '../data/repository.dart';
import 'common.dart';
import 'misc.dart';
import 'nav.dart';
import 'shell.dart';

/// Mode feed. PRD: Untukmu / Terbaru / Following; ditambah Terdekat & Terpopuler.
enum FeedTab {
  UNTUKMU('Untukmu', Source.UNTUKMU), TERBARU('Terbaru', Source.TERBARU), FOLLOWING('Following', Source.FOLLOWING),
  TERDEKAT('Terdekat', Source.LAINNYA), HOT('Terpopuler', Source.LAINNYA);
  final String label;
  final Source source;
  const FeedTab(this.label, this.source);
}

/// Layar 4: Beranda — hero, rekomendasi seller, koleksi, terakhir dilihat, lalu feed.
class HomeTab extends StatefulWidget {
  const HomeTab({super.key});
  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  static FeedTab _tab = FeedTab.UNTUKMU;
  bool _loading = true;
  int _gridKey = 0;
  final _refreshKey = GlobalKey<RefreshIndicatorState>();

  @override
  void initState() {
    super.initState();
    repo.addListener(_on);
    _load();
  }

  @override
  void dispose() { repo.removeListener(_on); super.dispose(); }
  void _on() { if (mounted) setState(() {}); }

  /// Jeda singkat ala paging (20 barang per halaman di produksi) supaya skeleton terlihat.
  Future<void> _load({bool refresh = false}) async {
    setState(() => _loading = true);
    if (refresh) repo.refreshFeed();
    await Future.delayed(Duration(milliseconds: refresh ? 700 : 550));
    if (mounted) setState(() { _loading = false; _gridKey++; });
  }

  List<FeedItem> _items() => switch (_tab) {
        FeedTab.UNTUKMU => repo.forYou(),
        FeedTab.TERBARU => repo.latest(),
        FeedTab.FOLLOWING => repo.followingFeed(),
        FeedTab.TERDEKAT => repo.nearby(),
        FeedTab.HOT => repo.popular(),
      };

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final items = _items();
    final recent = repo.recentlyViewed();
    final sellers = repo.recommendedSellers();
    return ColoredBox(
      color: c.white,
      child: Column(children: [
        // Bar atas: cari + notifikasi + like
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
          child: Row(children: [
            Expanded(child: Pressable(
              scale: 0.98,
              onTap: () => MainShell.of(context)?.selectTab(1),
              child: Container(
                height: 46, padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(color: c.paper, borderRadius: BorderRadius.circular(99)),
                child: Row(children: [
                  Ic('search', size: 20, color: c.steel),
                  const SizedBox(width: 10),
                  Text('Cari barang dan pengguna', style: TextStyle(fontFamily: 'Inter', fontSize: 15, color: c.steel)),
                ]),
              ),
            )),
            const SizedBox(width: 4),
            Semantics(button: true, label: 'Notifikasi', child: Pressable(
              onTap: () => push(context, const NotificationsScreen()),
              child: SizedBox(width: 48, height: 48, child: Stack(alignment: Alignment.center, children: [
                Ic('bell', size: 26),
                if (repo.notifications().isNotEmpty)
                  Positioned(left: 25, top: 12, child: Container(width: 10, height: 10,
                      decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle, border: Border.all(color: c.white, width: 1.5)))),
              ])),
            )),
            IconBtn('heart_outline', label: 'Barang yang kamu like', size: 26, onTap: () => push(context, const LikesScreen())),
          ]),
        ),
        Expanded(
          child: RefreshIndicator(
            key: _refreshKey,
            color: c.ink,
            onRefresh: () => _load(refresh: true),
            child: CustomScrollView(slivers: [
              SliverToBoxAdapter(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(padding: EdgeInsets.fromLTRB(16, 4, 16, 0), child: HomeHero()),
                if (sellers.isNotEmpty) ...[
                  _section('Rekomendasi seller', top: 24),
                  const SizedBox(height: 14),
                  HRow(height: 300, children: [for (final u in sellers) SellerCard(u)]),
                ],
                // Koleksi pilihan
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 28, 16, 0),
                  child: Pressable(
                    onTap: () => MainShell.of(context)?.selectTab(1),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('Koleksi pilihan', style: T.section(c.ink)),
                      const SizedBox(width: 8),
                      Container(width: 28, height: 28, padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(color: c.paper, shape: BoxShape.circle), child: Ic('chevron', size: 18)),
                    ]),
                  ),
                ),
                const SizedBox(height: 14),
                HRow(height: 190, children: [for (final col in Repo.collections) CollectionCard(col)]),
                if (recent.isNotEmpty) ...[
                  _section('Terakhir dilihat', top: 28),
                  const SizedBox(height: 14),
                  HRow(height: 162, children: [for (final l in recent) MiniCard(l)]),
                ],
                // Feed: Untukmu / Terbaru / Following / Terdekat / Terpopuler
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 28, 16, 14),
                  child: Row(children: [
                    Text('Jelajahi', style: T.section(c.ink)),
                    const SizedBox(width: 12),
                    SortPill(_tab.label, onTap: (ctx) async {
                      tap();
                      final i = await popupMenu(ctx, [for (final t in FeedTab.values) t.label]);
                      if (i != null && FeedTab.values[i] != _tab) setState(() { _tab = FeedTab.values[i]; _gridKey++; });
                    }),
                  ]),
                ),
                if (_loading) const _Skeleton(),
              ])),
              if (!_loading) SliverListingGrid([for (final f in items) f.listing], key: ValueKey('grid$_gridKey'), source: _tab.source),
              if (!_loading && items.isEmpty)
                SliverToBoxAdapter(child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(_tab == FeedTab.FOLLOWING ? 'Belum follow siapa-siapa. Follow penjual dari halaman barang.' : 'Belum ada barang.',
                      textAlign: TextAlign.center, style: T.caption(c.steel)),
                )),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _section(String t, {double top = 28}) =>
      Padding(padding: EdgeInsets.fromLTRB(16, top, 16, 0), child: Text(t, style: T.section(context.c.ink)));
}

class _Skeleton extends StatelessWidget {
  const _Skeleton();
  @override
  Widget build(BuildContext context) {
    Widget box() => Expanded(child: Pulse(child: Container(height: 260,
        decoration: BoxDecoration(color: context.c.paper, borderRadius: BorderRadius.circular(12)))));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(children: [
        Row(children: [box(), const SizedBox(width: 12), box()]),
        const SizedBox(height: 16),
        Row(children: [box(), const SizedBox(width: 12), box()]),
      ]),
    );
  }
}

/// Hero: logo SECOND HAND + foto lifestyle yang berganti otomatis tiap 4 detik
/// (crossfade 700 ms + zoom pelan 1.0 → 1.08), logo masuk dari kiri, garis volt menyapu tiap ganti foto.
class HomeHero extends StatefulWidget {
  const HomeHero({super.key});
  @override
  State<HomeHero> createState() => _HomeHeroState();
}

class _HomeHeroState extends State<HomeHero> with TickerProviderStateMixin {
  static const _ms = 4000;
  static const _slides = [
    ('b_thrift', 'Barang bekas anak kampus.'),
    ('b_street', 'Streetwear, sneakers, jersey.'),
    ('b_cassettes', 'Analog, gaming, hobi.'),
    ('b_boutique', 'Dicek admin sebelum tayang.'),
    ('b_hangers', 'Kosongkan lemari, jadi cuan.'),
  ];
  static int _index = 0;
  late final _logo = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
  late final _stripe = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  late final _zoom = AnimationController(vsync: this, duration: const Duration(milliseconds: _ms + 800))..forward();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 120), () { if (mounted) _logo.forward(); });
    _sweep(380);
    _timer = Timer.periodic(const Duration(milliseconds: _ms), (_) {
      if (!mounted) return;
      setState(() => _index = (_index + 1) % _slides.length);
      _zoom.forward(from: 0);
      _sweep(150);
    });
  }

  void _sweep(int delay) {
    _stripe.value = 0;
    Future.delayed(Duration(milliseconds: delay), () { if (mounted) _stripe.forward(from: 0); });
  }

  @override
  void dispose() { _timer?.cancel(); _logo.dispose(); _stripe.dispose(); _zoom.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final (photo, text) = _slides[_index];
    return Semantics(
      button: true,
      label: 'Secondhand. Tap untuk panduan.',
      child: Pressable(
        scale: 0.98,
        onTap: () => guidesDialog(context),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(R.hero),
          child: SizedBox(
            height: 208,
            child: Stack(fit: StackFit.expand, children: [
              const ColoredBox(color: K.ink),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 700),
                // foto lama & baru sama-sama memenuhi kartu selama crossfade
                layoutBuilder: (cur, prev) => Stack(fit: StackFit.expand, children: [...prev, ?cur]),
                child: AnimatedBuilder(
                  key: ValueKey(photo),
                  animation: _zoom,
                  builder: (_, child) => Transform.scale(scale: 1 + 0.08 * _zoom.value, child: child),
                  child: Photo(photo, cacheWidth: 450),
                ),
              ),
              // gelap di kiri-bawah supaya logo & teks putih terbaca di atas foto apa pun
              const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
                begin: Alignment.bottomLeft, end: Alignment.topRight,
                colors: [Color(0xE6000000), Color(0x73000000), Color(0x14000000)],
              ))),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  AnimatedBuilder(
                    animation: _logo,
                    builder: (_, child) {
                      final v = Curves.easeOutCubic.transform(_logo.value);
                      return Opacity(opacity: _logo.value, child: Transform.translate(offset: Offset(-40 * (1 - v), 0), child: child));
                    },
                    child: Image.asset('assets/photos/logo_light.png', width: 190),
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.only(left: 70),
                    child: Transform.rotate(angle: -4 * math.pi / 180, child: ScaleTransition(
                      scale: CurvedAnimation(parent: _stripe, curve: Curves.decelerate), alignment: Alignment.centerLeft,
                      child: Container(width: 96, height: 5, color: K.volt),
                    )),
                  ),
                  const Spacer(),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    transitionBuilder: (child, a) => FadeTransition(opacity: a,
                        child: SlideTransition(position: Tween(begin: const Offset(0, -0.25), end: Offset.zero).animate(a), child: child)),
                    child: Text(text, key: ValueKey(text),
                        style: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 17, color: K.white)),
                  ),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(child: Align(alignment: Alignment.centerLeft, child: PhotoDots(count: _slides.length, index: _index))),
                    Container(
                      height: 32, padding: const EdgeInsets.only(left: 12, right: 8),
                      decoration: BoxDecoration(color: K.scrimPill, borderRadius: BorderRadius.circular(99)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Text('Cara pakai', style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w500, fontSize: 13, color: K.white)),
                        const SizedBox(width: 2),
                        const Ic('chevron', size: 18, color: K.white),
                      ]),
                    ),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
