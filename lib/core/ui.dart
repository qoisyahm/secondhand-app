import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'photo_index.dart';
import 'tokens.dart';

// ---------------------------------------------------------------- format
final _idr = NumberFormat.decimalPattern('id_ID');
String rupiah(num v) => 'Rp${_idr.format(v)}';
int parseRupiah(String? s) => int.tryParse((s ?? '').replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
/// Angka tanpa "Rp" untuk isi kolom harga: 180000 → "180.000".
String ribuan(num v) => _idr.format(v);

/// Kolom harga: hanya angka, otomatis diberi titik ribuan saat diketik.
class RupiahInput extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue now) {
    final digits = now.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return const TextEditingValue();
    final v = int.tryParse(digits.length > 12 ? digits.substring(0, 12) : digits) ?? 0;
    final t = ribuan(v);
    // kursor dijaga sejauh jumlah angka di kanannya, supaya tidak loncat ke ujung saat mengedit di tengah
    final right = now.text.substring(now.selection.end.clamp(0, now.text.length)).replaceAll(RegExp(r'[^0-9]'), '').length;
    var pos = t.length, seen = 0;
    while (pos > 0 && seen < right) { pos--; if (t[pos] != '.') seen++; }
    return TextEditingValue(text: t, selection: TextSelection.collapsed(offset: pos));
  }
}

String timeAgo(DateTime t) {
  final m = DateTime.now().difference(t).inMinutes;
  if (m < 1) return 'baru saja';
  if (m < 60) return '$m menit lalu';
  if (m < 60 * 24) return '${m ~/ 60} jam lalu';
  if (m < 60 * 24 * 30) return '${m ~/ 60 ~/ 24} hari lalu';
  return '${m ~/ 60 ~/ 24 ~/ 30} bulan lalu';
}

/// Bintang 5, dibulatkan: 4.6 → ★★★★★, 4.2 → ★★★★☆.
String stars(double rating) {
  final full = rating.round().clamp(0, 5);
  return '★' * full + '☆' * (5 - full);
}

// ---------------------------------------------------------------- ikon Lucide (SVG hasil konversi vector XML)
class Ic extends StatelessWidget {
  final String name;
  final double size;
  final Color? color;
  final String? label;
  const Ic(this.name, {super.key, this.size = 24, this.color, this.label});

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
        'assets/icons/$name.svg',
        width: size, height: size,
        colorFilter: ColorFilter.mode(color ?? context.c.ink, BlendMode.srcIn),
        semanticsLabel: label,
        excludeFromSemantics: label == null,
      );
}

/// Ikon yang bisa ditekan, target sentuh 48dp.
class IconBtn extends StatelessWidget {
  final String icon;
  final VoidCallback? onTap;
  final String label;
  final Color? color;
  final double size;
  final double box;
  final Decoration? decoration;
  const IconBtn(this.icon, {super.key, required this.onTap, required this.label, this.color, this.size = 24, this.box = 48, this.decoration});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: Pressable(
          onTap: onTap,
          child: Container(
            width: box, height: box, alignment: Alignment.center, decoration: decoration,
            child: Ic(icon, size: size, color: color),
          ),
        ),
      );
}

// ---------------------------------------------------------------- micro-interaction (util/Motion.kt)
void tap() => HapticFeedback.selectionClick();
void thud() => HapticFeedback.mediumImpact();

/// Tekan → mengecil, lepas → memantul (OvershootInterpolator(3)). Klik tetap jalan seperti biasa.
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final bool haptic;
  const Pressable({super.key, required this.child, this.onTap, this.onLongPress, this.scale = 0.95, this.haptic = false});

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 90), reverseDuration: const Duration(milliseconds: 260));
  late final _a = Tween(begin: 1.0, end: widget.scale)
      .animate(CurvedAnimation(parent: _c, curve: Curves.decelerate, reverseCurve: const _Overshoot(3)));

  @override
  void dispose() { _c.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => _c.forward() : null,
      onTapUp: enabled ? (_) => _c.reverse() : null,
      onTapCancel: enabled ? () => _c.reverse() : null,
      onTap: widget.onTap == null ? null : () { if (widget.haptic) tap(); widget.onTap!(); },
      onLongPress: widget.onLongPress,
      child: ScaleTransition(scale: _a, child: widget.child),
    );
  }
}

/// Kurva OvershootInterpolator Android (tension t).
class _Overshoot extends Curve {
  final double t;
  const _Overshoot(this.t);
  @override
  double transformInternal(double x) {
    final v = x - 1;
    return v * v * ((t + 1) * v + t) + 1;
  }
}
const overshoot2 = _Overshoot(2);
const overshoot3 = _Overshoot(3);
const overshoot5 = _Overshoot(5);

/// Geleng (input salah / tombol terkunci). Panggil `key.currentState?.shake()`.
class Shake extends StatefulWidget {
  final Widget child;
  const Shake({super.key, required this.child});
  @override
  State<Shake> createState() => ShakeState();
}

class ShakeState extends State<Shake> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
  void shake() { thud(); _c.forward(from: 0); }
  @override
  void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, child) {
          final f = _c.value;
          return Transform.translate(offset: Offset(math.sin(f * math.pi * 6) * (1 - f) * 10, 0), child: child);
        },
        child: widget.child,
      );
}

/// Muncul membesar dengan pantulan (popIn), dipicu ulang saat [trigger] berubah.
class PopIn extends StatefulWidget {
  final Widget child;
  final Object? trigger;
  final int delayMs;
  final bool onMount;
  const PopIn({super.key, required this.child, this.trigger, this.delayMs = 0, this.onMount = true});
  @override
  State<PopIn> createState() => _PopInState();
}

class _PopInState extends State<PopIn> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 320), value: widget.onMount ? 0 : 1);
  @override
  void initState() { super.initState(); if (widget.onMount) _run(); }
  void _run() => Future.delayed(Duration(milliseconds: widget.delayMs), () { if (mounted) _c.forward(from: 0); });
  @override
  void didUpdateWidget(PopIn old) { super.didUpdateWidget(old); if (old.trigger != widget.trigger) _run(); }
  @override
  void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, child) => Opacity(
          opacity: _c.value.clamp(0, 1),
          child: Transform.scale(scale: 0.7 + 0.3 * overshoot2.transform(_c.value), child: child),
        ),
        child: widget.child,
      );
}

/// Naik sambil muncul (riseIn).
class RiseIn extends StatefulWidget {
  final Widget child;
  final int delayMs;
  final double dy;
  const RiseIn({super.key, required this.child, this.delayMs = 0, this.dy = 24});
  @override
  State<RiseIn> createState() => _RiseInState();
}

class _RiseInState extends State<RiseIn> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: widget.delayMs), () { if (mounted) _c.forward(); });
  }
  @override
  void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, child) {
          final v = Curves.easeOutQuad.transform(_c.value);
          return Opacity(opacity: v, child: Transform.translate(offset: Offset(0, widget.dy * (1 - v)), child: child));
        },
        child: widget.child,
      );
}

/// Angka berjalan (countTo): skor kondisi, saldo, statistik.
class CountUp extends StatelessWidget {
  final num value;
  final num from;
  final String Function(int) format;
  final TextStyle style;
  final int ms;
  const CountUp(this.value, {super.key, required this.format, required this.style, this.from = 0, this.ms = 700});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: from.toDouble(), end: value.toDouble()),
        duration: Duration(milliseconds: ms),
        curve: Curves.decelerate,
        builder: (_, v, __) => Text(format(v.round()), style: style),
      );
}

/// Skeleton berdenyut.
class Pulse extends StatefulWidget {
  final Widget child;
  const Pulse({super.key, required this.child});
  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 650))..repeat(reverse: true);
  @override
  void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: Tween(begin: 1.0, end: 0.45).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)), child: widget.child);
}

// ---------------------------------------------------------------- foto
/// Placeholder netral: abu terang + ikon kategori di tengah (PlaceholderDrawable).
class PhotoPlaceholder extends StatelessWidget {
  final String icon;
  const PhotoPlaceholder({super.key, this.icon = 'box'});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, cs) {
        final s = (math.min(cs.maxWidth.isFinite ? cs.maxWidth : 100, cs.maxHeight.isFinite ? cs.maxHeight : 100) * 0.22);
        return Container(color: context.c.paper, alignment: Alignment.center, child: Ic(icon, size: s, color: context.c.fog));
      });
}

/// Satu foto dari salah satu sumber: nama aset contoh, URL Storage, atau path file lokal (baru dipilih).
class Photo extends StatelessWidget {
  final String? src;
  final BoxFit fit;
  final String placeholderIcon;
  final int? cacheWidth;
  const Photo(this.src, {super.key, this.fit = BoxFit.cover, this.placeholderIcon = 'box', this.cacheWidth});

  @override
  Widget build(BuildContext context) {
    final s = src;
    final ph = PhotoPlaceholder(icon: s == null ? placeholderIcon : 'camera');
    if (s == null || s.isEmpty) return PhotoPlaceholder(icon: placeholderIcon);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cw = cacheWidth == null ? null : (cacheWidth! * dpr).round();
    if (s.startsWith('http')) {
      return Image.network(s, fit: fit, cacheWidth: cw, gaplessPlayback: true,
          errorBuilder: (_, __, ___) => ph,
          frameBuilder: (_, child, frame, sync) => sync || frame != null ? child : ph);
    }
    final asset = photoFiles[s];
    if (asset != null) return Image.asset('assets/photos/$asset', fit: fit, cacheWidth: cw, gaplessPlayback: true);
    final f = File(s.startsWith('file://') ? Uri.parse(s).toFilePath() : s);
    return Image.file(f, fit: fit, cacheWidth: cw, gaplessPlayback: true, errorBuilder: (_, __, ___) => ph);
  }
}

/// Avatar bulat: foto (URL / aset / file) atau inisial putih di lingkaran abu gelap.
class Avatar extends StatelessWidget {
  final String? src;
  final String name;
  final double size;
  const Avatar(this.src, this.name, {super.key, this.size = 44});

  @override
  Widget build(BuildContext context) {
    final initial = Container(
      width: size, height: size, alignment: Alignment.center,
      decoration: const BoxDecoration(color: K.graphite, shape: BoxShape.circle),
      child: Text(name.isEmpty ? '?' : name.characters.first.toUpperCase(),
          style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w700, color: K.white, fontSize: size * 0.42)),
    );
    if (src == null || src!.isEmpty) return initial;
    return ClipOval(
      child: SizedBox(width: size, height: size, child: Stack(fit: StackFit.expand, children: [
        initial,
        Photo(src, cacheWidth: size.round()),
      ])),
    );
  }
}

// ---------------------------------------------------------------- bentuk
/// Kotak miring (jajar genjang) untuk tombol JUAL.
class SkewBox extends CustomPainter {
  final Color color;
  final double skew;
  final double radius;
  SkewBox(this.color, {this.skew = 10, this.radius = 6});
  @override
  void paint(Canvas c, Size s) {
    final p = Path()
      ..moveTo(skew, 0)..lineTo(s.width, 0)..lineTo(s.width - skew, s.height)..lineTo(0, s.height)..close();
    c.drawPath(p, Paint()..color = color..isAntiAlias = true);
  }
  @override
  bool shouldRepaint(SkewBox o) => o.color != color;
}

/// Pil kecil (scrim gelap) dipakai di atas foto: label slot, nomor halaman.
class ScrimPill extends StatelessWidget {
  final String text;
  const ScrimPill(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: K.scrimPill, borderRadius: BorderRadius.circular(99)),
        child: Text(text, style: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w500, fontSize: 12, color: K.white)),
      );
}

/// Titik indikator galeri/carousel di atas foto.
class PhotoDots extends StatelessWidget {
  final int count;
  final int index;
  final double size;
  const PhotoDots({super.key, required this.count, required this.index, this.size = 6});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < count; i++)
          AnimatedScale(
            scale: i == index ? 1.3 : 1,
            duration: const Duration(milliseconds: 180),
            child: Container(
              width: size, height: size, margin: const EdgeInsets.symmetric(horizontal: 2.5),
              decoration: BoxDecoration(shape: BoxShape.circle, color: i == index ? K.white : K.scrimPill),
            ),
          ),
      ]);
}

// ---------------------------------------------------------------- dialog & snackbar
void snack(BuildContext context, String msg, {String? action, VoidCallback? onAction}) {
  final m = ScaffoldMessenger.maybeOf(context);
  m?.hideCurrentSnackBar();
  m?.showSnackBar(SnackBar(
    content: Text(msg),
    duration: const Duration(milliseconds: 2200),
    action: action == null ? null : SnackBarAction(label: action, onPressed: onAction ?? () {}),
  ));
}

Future<bool> confirm(BuildContext context, String title, String message, {String ok = 'Oke', String cancel = 'Batal'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(cancel)),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(ok)),
      ],
    ),
  );
  return r ?? false;
}

Future<void> info(BuildContext context, String title, String message, {String ok = 'Oke'}) => showDialog(
      context: context,
      builder: (ctx) => AlertDialog(title: Text(title), content: SingleChildScrollView(child: Text(message)), actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(ok)),
      ]),
    );

/// Daftar pilihan (setItems).
Future<int?> pickItem(BuildContext context, String title, List<String> items) => showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        contentPadding: const EdgeInsets.only(top: 12, bottom: 12),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: items.length,
            itemBuilder: (_, i) => InkWell(
              onTap: () => Navigator.pop(ctx, i),
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14), child: Text(items[i], style: TextStyle(fontSize: 15, color: Theme.of(ctx).colorScheme.onSurface))),
            ),
          ),
        ),
      ),
    );

/// Satu pilihan (setSingleChoiceItems) — langsung tertutup saat dipilih bila [closeOnPick].
Future<int?> pickSingle(BuildContext context, String title, List<String> items, int selected,
    {bool closeOnPick = true, String? ok, String cancel = 'Batal'}) {
  var cur = selected;
  return showDialog<int>(
    context: context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, set) => AlertDialog(
          title: Text(title),
          contentPadding: const EdgeInsets.only(top: 12, bottom: 4),
          content: RadioGroup<int>(
            groupValue: cur,
            onChanged: (v) { if (v == null) return; set(() => cur = v); if (closeOnPick) Navigator.pop(ctx, v); },
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < items.length; i++)
                RadioListTile<int>(value: i, title: Text(items[i], style: TextStyle(fontSize: 16, color: Theme.of(ctx).colorScheme.onSurfaceVariant))),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(cancel)),
            if (ok != null) TextButton(onPressed: () => Navigator.pop(ctx, cur), child: Text(ok)),
          ],
        )),
  );
}

/// Dialog satu isian teks.
Future<String?> promptText(BuildContext context, String title,
    {String? message, String hint = '', String initial = '', String ok = 'Kirim', int? maxLength, TextInputType? keyboard, String? suffix}) {
  final ctl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (message != null) Padding(padding: const EdgeInsets.only(bottom: 16), child: Text(message)),
        TextField(controller: ctl, autofocus: true, maxLength: maxLength, keyboardType: keyboard,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: hint, suffixText: suffix)),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
        TextButton(onPressed: () => Navigator.pop(ctx, ctl.text), child: Text(ok)),
      ],
    ),
  );
}

/// Pegangan pil di atas bottom sheet.
class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});
  @override
  Widget build(BuildContext context) => Center(
        child: Container(width: 40, height: 4, margin: const EdgeInsets.only(top: 12, bottom: 14),
            decoration: BoxDecoration(color: context.c.mist, borderRadius: BorderRadius.circular(99))),
      );
}

Future<T?> sheet<T>(BuildContext context, Widget Function(BuildContext) builder) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom + MediaQuery.viewPaddingOf(ctx).bottom),
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SheetHandle(),
          builder(ctx),
        ])),
      ),
    );
