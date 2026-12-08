import 'package:material_ui/material_ui.dart';

import '../core/ui.dart';
import '../data/models.dart';
import 'detail.dart';
import 'misc.dart';
import 'profile.dart';
import 'sell.dart';
import 'shell.dart';

/// Transisi layar (res/anim): masuk = geser 22% dari kanan + muncul 280 ms (fast_out_slow_in);
/// layar di bawahnya mengecil ke 0.97 & redup ke 0.6 ("hold"). Keluar = kebalikannya, 220 ms.
class SlideRoute<T> extends PageRouteBuilder<T> {
  SlideRoute(Widget page)
      : super(
          transitionDuration: const Duration(milliseconds: 280),
          reverseTransitionDuration: const Duration(milliseconds: 220),
          pageBuilder: (_, __, ___) => page,
          transitionsBuilder: (_, a, s, child) {
            final inC = CurvedAnimation(parent: a, curve: Curves.fastOutSlowIn, reverseCurve: const Interval(0, 1, curve: Curves.easeIn));
            final hold = CurvedAnimation(parent: s, curve: Curves.fastOutSlowIn);
            return FadeTransition(
              opacity: Tween(begin: 1.0, end: 0.6).animate(hold),
              child: ScaleTransition(
                scale: Tween(begin: 1.0, end: 0.97).animate(hold),
                child: FadeTransition(
                  opacity: inC,
                  child: SlideTransition(position: Tween(begin: const Offset(0.22, 0), end: Offset.zero).animate(inC), child: child),
                ),
              ),
            );
          },
        );
}

/// Fade sederhana (fade_in / fade_out) untuk ganti tab & masuk aplikasi.
class FadeRoute<T> extends PageRouteBuilder<T> {
  FadeRoute(Widget page)
      : super(
          transitionDuration: const Duration(milliseconds: 220),
          reverseTransitionDuration: const Duration(milliseconds: 180),
          pageBuilder: (_, __, ___) => page,
          transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
        );
}

Future<T?> push<T>(BuildContext context, Widget page) => Navigator.of(context).push<T>(SlideRoute<T>(page));

void openDetail(BuildContext context, String id, Source source) => push(context, DetailScreen(id: id, source: source));
void openProfile(BuildContext context, String userId) => push(context, ProfileScreen(userId: userId));
void openCollection(BuildContext context, String id) => push(context, CollectionScreen(id: id));
Future<void> openSell(BuildContext context, [String? editId]) async {
  final sent = await push<bool>(context, SellScreen(editId: editId));
  if (sent != true || !context.mounted) return;
  MainShell.of(context)?.selectTab(3); // ke Profil, status "Sedang diverifikasi"
  snack(context, 'Terkirim! Admin cek maks. 24 jam');
}
