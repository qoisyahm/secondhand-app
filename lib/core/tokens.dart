import 'package:material_ui/material_ui.dart';

/// Token warna peran (lihat DESIGN.md). Nilai sama persis dengan versi Kotlin
/// (`values/colors.xml` & `values-night/colors.xml`). Ambil lewat `context.c`.
@immutable
class Palette extends ThemeExtension<Palette> {
  final Color ink, inkDeep, graphite, slate, steel, fog, mist, paper, white, accent, volt, success, danger;

  const Palette({
    required this.ink, required this.inkDeep, required this.graphite, required this.slate, required this.steel,
    required this.fog, required this.mist, required this.paper, required this.white, required this.accent,
    required this.volt, required this.success, required this.danger,
  });

  static const light = Palette(
    ink: Color(0xFF111827), inkDeep: Color(0xFF0B0F19), graphite: Color(0xFF1F2937), slate: Color(0xFF374151),
    steel: Color(0xFF6B7280), fog: Color(0xFFD1D5DB), mist: Color(0xFFE5E7EB), paper: Color(0xFFF3F4F6),
    white: Color(0xFFFFFFFF), accent: Color(0xFF4338CA), volt: Color(0xFFC7D2FE),
    success: Color(0xFF047857), danger: Color(0xFFDC2626),
  );

  static const dark = Palette(
    ink: Color(0xFFF3F4F6), inkDeep: Color(0xFFFFFFFF), graphite: Color(0xFFE5E7EB), slate: Color(0xFFD1D5DB),
    steel: Color(0xFF9CA3AF), fog: Color(0xFF4B5563), mist: Color(0xFF262C38), paper: Color(0xFF0B0F19),
    white: Color(0xFF151A23), accent: Color(0xFFA5B4FC), volt: Color(0xFF312E81),
    success: Color(0xFF34D399), danger: Color(0xFFF87171),
  );

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(ThemeExtension<Palette>? other, double t) {
    if (other is! Palette) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return Palette(
      ink: l(ink, other.ink), inkDeep: l(inkDeep, other.inkDeep), graphite: l(graphite, other.graphite),
      slate: l(slate, other.slate), steel: l(steel, other.steel), fog: l(fog, other.fog), mist: l(mist, other.mist),
      paper: l(paper, other.paper), white: l(white, other.white), accent: l(accent, other.accent),
      volt: l(volt, other.volt), success: l(success, other.success), danger: l(danger, other.danger),
    );
  }
}

/// Warna TETAP (tidak ikut mode gelap): layar pembuka yang selalu gelap, teks di atas foto, header admin.
class K {
  static const ink = Color(0xFF111827);
  static const inkDeep = Color(0xFF0B0F19);
  static const graphite = Color(0xFF1F2937);
  static const slate = Color(0xFF374151);
  static const steel = Color(0xFF6B7280);
  static const fog = Color(0xFFD1D5DB);
  static const white = Color(0xFFFFFFFF);
  static const volt = Color(0xFFC7D2FE);
  static const accent = Color(0xFF4338CA);
  static const scrim = Color(0x99000000);
  static const scrimPill = Color(0x99111827);
}

extension PaletteX on BuildContext {
  Palette get c => Theme.of(this).extension<Palette>()!;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}

/// Tipografi (sama dengan `themes.xml`): Archivo Expanded ExtraBold untuk judul, Inter untuk teks lain.
/// `height` Android lineSpacingMultiplier 1.3 ≈ 1.55 di Flutter untuk Inter.
class T {
  static const _archivo = 'Archivo';
  static const _inter = 'Inter';

  // Catatan: di APK Kotlin, style Display/H1/Section memakai android:fontFamily=Archivo, tapi tema meniban dengan Inter,
  // sehingga yang TAMPIL adalah Inter tebal. Flutter mengikuti tampilan nyata itu. Archivo hanya untuk teks yang di Kotlin
  // memasang font langsung (JUAL, angka admin, skor, nomor pesanan) → pakai [archivo].
  static TextStyle display(Color c, {double size = 30}) =>
      TextStyle(fontFamily: _inter, fontWeight: FontWeight.w600, fontSize: size, letterSpacing: -0.02 * size, color: c, height: 1.15);
  static TextStyle h1(Color c) =>
      TextStyle(fontFamily: _inter, fontWeight: FontWeight.w600, fontSize: 20, letterSpacing: -0.2, color: c, height: 1.2);
  static TextStyle section(Color c) =>
      TextStyle(fontFamily: _inter, fontWeight: FontWeight.w600, fontSize: 18, letterSpacing: -0.18, color: c, height: 1.2);
  static TextStyle archivo(Color c, double size) =>
      TextStyle(fontFamily: _archivo, fontWeight: FontWeight.w800, fontSize: size, color: c, height: 1.1);
  static TextStyle title(Color c, {double size = 16}) =>
      TextStyle(fontFamily: _inter, fontWeight: FontWeight.w600, fontSize: size, color: c, height: 1.25);
  static TextStyle body(Color c, {double size = 14}) =>
      TextStyle(fontFamily: _inter, fontWeight: FontWeight.w400, fontSize: size, color: c, height: 1.55);
  static TextStyle caption(Color c, {double size = 13}) =>
      TextStyle(fontFamily: _inter, fontWeight: FontWeight.w400, fontSize: size, color: c, height: 1.3);
  static TextStyle label(Color c, {double size = 13}) =>
      TextStyle(fontFamily: _inter, fontWeight: FontWeight.w600, fontSize: size, color: c, height: 1.3);
  static TextStyle medium(Color c, {double size = 14}) =>
      TextStyle(fontFamily: _inter, fontWeight: FontWeight.w500, fontSize: size, color: c, height: 1.3);
  static TextStyle price(Color c, {double size = 15}) => TextStyle(
      fontFamily: _inter, fontWeight: FontWeight.w600, fontSize: size, color: c, height: 1.3,
      fontFeatures: const [FontFeature.tabularFigures()]);
}

/// Jarak & radius (DESIGN.md §4).
class R {
  static const input = 12.0;
  static const card = 16.0;
  static const hero = 20.0;
  static const sheet = 24.0;
  static const edge = 16.0;
}
