import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/tokens.dart';
import '../core/ui.dart';
import 'admin.dart';
import 'chat.dart';
import 'common.dart';
import 'home.dart';
import 'location.dart';
import 'nav.dart';
import 'profile.dart';
import 'search.dart';
import 'start.dart';

/// Shell utama (MainActivity): 4 tab + tombol JUAL miring di tengah.
/// Akun admin memakai shell sendiri (tanpa jual-beli): Barang · Transaksi · Laporan · Akun.
class MainShell extends StatefulWidget {
  const MainShell({super.key});
  // c bisa context milik shell sendiri (mis. tombol JUAL) atau layar yang di-push di atasnya (bukan turunan shell),
  // jadi jatuh ke shell yang sedang hidup
  static _MainShellState? of(BuildContext c) =>
      c is StatefulElement && c.state is _MainShellState ? c.state as _MainShellState
          : c.findAncestorStateOfType<_MainShellState>() ?? _live;
  static _MainShellState? _live;
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  int tab = 0;
  int _bounce = 0;
  StreamSubscription<String>? _errs;
  bool get admin => repo.isAdmin;

  List<(String, String, String)> get _items => admin
      ? const [('shield', 'shield', 'Barang'), ('receipt', 'receipt', 'Transaksi'), ('flag', 'flag', 'Laporan'), ('person', 'person_filled', 'Akun')]
      : const [('home', 'home_filled', 'Home'), ('search', 'search', 'Cari'), ('chat', 'chat', 'Inbox'), ('person', 'person_filled', 'Profil')];

  @override
  void initState() {
    super.initState();
    MainShell._live = this;
    WidgetsBinding.instance.addObserver(this);
    repo.addListener(_onData);
    repo.startRealtime();
    repo.refresh();
    _errs = repo.errors.stream.listen((m) { if (mounted) snack(context, m); });
    if (!admin && !repo.hasLocation) {
      Future.delayed(const Duration(milliseconds: 900), () { if (mounted) askLocation(context); });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) { repo.startRealtime(); repo.refresh(); }
    if (s == AppLifecycleState.paused) repo.stopRealtime();
  }

  @override
  void dispose() {
    if (MainShell._live == this) MainShell._live = null;
    WidgetsBinding.instance.removeObserver(this);
    repo.removeListener(_onData);
    _errs?.cancel();
    super.dispose();
  }

  void _onData() { if (mounted) setState(() {}); }

  void selectTab(int i) {
    Navigator.of(context).popUntil((r) => r.isFirst);
    if (i == tab) return;
    setState(() { tab = i; _bounce++; });
  }

  Future<void> logout() async {
    await repo.logout();
    if (mounted) goStart(context, const OnboardingScreen());
  }

  Widget _page() {
    if (admin) return AdminScreen(section: tab, key: ValueKey('admin$tab'));
    return switch (tab) {
      0 => const HomeTab(key: ValueKey('home')),
      1 => const SearchTab(key: ValueKey('search')),
      2 => const InboxTab(key: ValueKey('inbox')),
      _ => const ProfileHubTab(key: ValueKey('hub')),
    };
  }

  int _badge(int i) {
    if (admin) {
      return switch (i) {
        0 => repo.pendingVerification().length,
        1 => repo.complaints().length + repo.pendingWithdrawals().length,
        2 => repo.openReports().length,
        _ => 0,
      };
    }
    return i == 2 ? repo.unreadCount : 0;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return PopScope(
      canPop: tab == 0,
      onPopInvokedWithResult: (didPop, _) { if (!didPop) selectTab(0); },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: (context.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
            .copyWith(statusBarColor: Colors.transparent, systemNavigationBarColor: c.white),
        child: Scaffold(
          backgroundColor: c.white,
          body: SafeArea(
            bottom: false,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              reverseDuration: const Duration(milliseconds: 180),
              child: _page(),
            ),
          ),
          bottomNavigationBar: Container(
            decoration: BoxDecoration(color: c.white, border: Border(top: BorderSide(color: c.mist))),
            child: SafeArea(
              top: false,
              child: SizedBox(
                height: 62,
                child: Row(children: [
                  _nav(0), _nav(1),
                  if (!admin) _sell(),
                  _nav(2), _nav(3),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _nav(int i) {
    final c = context.c;
    final on = tab == i;
    final (icon, iconOn, label) = _items[i];
    final n = _badge(i);
    return Expanded(
      flex: 100,
      child: Semantics(
        button: true, selected: on, label: label,
        child: InkResponse(
          onTap: () { tap(); selectTab(i); },
          radius: 36,
          child: Stack(alignment: Alignment.center, children: [
            Column(mainAxisSize: MainAxisSize.min, children: [
              // ikon tab baru "memantul" sekali
              TweenAnimationBuilder<double>(
                key: ValueKey(on ? 'on$_bounce' : 'off$i'),
                tween: Tween(begin: on ? 0.8 : 1, end: 1),
                duration: const Duration(milliseconds: 260),
                curve: overshoot3,
                builder: (_, s, child) => Transform.scale(scale: s, child: child),
                child: Ic(on ? iconOn : icon, size: 26, color: on ? c.ink : c.steel),
              ),
              const SizedBox(height: 3),
              Text(label, style: TextStyle(fontFamily: 'Inter', fontSize: 11, fontWeight: on ? FontWeight.w600 : FontWeight.w500, color: on ? c.ink : c.steel)),
            ]),
            if (n > 0)
              Positioned(
                top: 8, left: 0, right: 0,
                child: Center(child: Transform.translate(offset: const Offset(14, 0), child: Container(
                  height: 16, constraints: const BoxConstraints(minWidth: 16), padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(99)),
                  // Center(widthFactor: 1) supaya lencana selebar angkanya; alignment di Container membuatnya melebar penuh
                  child: Center(widthFactor: 1, child: Text('$n', style: T.label(c.white, size: 10))),
                ))),
              ),
          ]),
        ),
      ),
    );
  }

  /// JUAL: kotak gelap miring; ditekan → menyusut & miring −4°, lalu memantul.
  Widget _sell() => Expanded(
        flex: 115, // weight 1.15 vs 1 (100)
        child: _SellButton(onTap: () => openSell(context)),
      );
}

class _SellButton extends StatefulWidget {
  final VoidCallback onTap;
  const _SellButton({required this.onTap});
  @override
  State<_SellButton> createState() => _SellButtonState();
}

class _SellButtonState extends State<_SellButton> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
  @override
  void dispose() { _c.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      button: true, label: 'Jual barang',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () { tap(); _c.forward(from: 0); widget.onTap(); },
        child: Center(
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, child) {
              // 0–120ms: ke 0.86 & −4°; sisanya memantul balik (overshoot 2.5)
              final t = _c.value * 380;
              double s, r;
              if (t < 120) { final k = t / 120; s = 1 - 0.14 * k; r = -4 * k; }
              else { final k = const _OS(2.5).transform(((t - 120) / 260).clamp(0, 1)); s = 0.86 + 0.14 * k; r = -4 * (1 - k); }
              if (_c.value == 0 || _c.value == 1) { s = 1; r = 0; }
              return Transform.rotate(angle: r * 3.14159 / 180, child: Transform.scale(scale: s, child: child));
            },
            child: CustomPaint(
              painter: SkewBox(c.ink),
              child: Container(
                height: 40, padding: const EdgeInsets.symmetric(horizontal: 18), alignment: Alignment.center,
                child: Text('JUAL', style: TextStyle(fontFamily: 'Archivo', fontWeight: FontWeight.w800, fontStyle: FontStyle.italic,
                    fontSize: 14, letterSpacing: 0.56, color: c.white)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OS extends Curve {
  final double t;
  const _OS(this.t);
  @override
  double transformInternal(double x) { final v = x - 1; return v * v * ((t + 1) * v + t) + 1; }
}
