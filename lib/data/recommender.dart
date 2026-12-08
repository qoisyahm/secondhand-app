import 'dart:math' as math;

import 'models.dart';

/// Beranda "Untukmu" versi lokal (port `data/Recommender.kt`).
///
/// Di produksi: embedding Gemini + pgvector. Di sini "vektor" = bobot per tag gaya, dengan aturan yang sama:
/// minat awal → vektor awal, aksi berbobot → selera, dihitung ulang tiap 10 aksi,
/// hasil 70% kemiripan + 30% barang terbaru acak.
class Recommender {
  static const _related = 0.35;

  Map<String, double> taste = {};
  int eventsSinceUpdate = 0;

  /// Selera = minat awal + aksi berbobot pada tag & kategori barang, lalu disebar ke tag "sejenis"
  /// (sering muncul bersama di barang lain).
  void rebuild(Iterable<String> interests, List<UserEvent> events, Listing? Function(String) listingOf, Iterable<Listing> all) {
    final t = <String, double>{};
    for (final i in interests) { t[i] = (t[i] ?? 0) + 3; }
    for (final e in events) {
      final l = listingOf(e.listingId);
      if (l == null) continue;
      final sig = l.signals;
      if (sig.isEmpty) continue;
      final share = e.type.weight / sig.length;
      for (final s in sig) { t[s] = (t[s] ?? 0) + share; }
    }
    // ko-okurensi tag antar barang → tag sejenis
    if (all.isNotEmpty) {
      final count = <String, int>{};
      final pair = <String, Map<String, int>>{};
      for (final l in all) {
        final sig = l.signals;
        for (final a in sig) {
          count[a] = (count[a] ?? 0) + 1;
          for (final b in sig) {
            if (a != b) { final m = pair[a] ??= {}; m[b] = (m[b] ?? 0) + 1; }
          }
        }
      }
      final spread = <String, double>{};
      t.forEach((a, w) {
        if (w <= 0) return;
        pair[a]?.forEach((b, n) => spread[b] = (spread[b] ?? 0) + _related * w * n / (count[a] ?? 1));
      });
      spread.forEach((k, v) => t[k] = (t[k] ?? 0) + v);
    }
    taste = t;
    eventsSinceUpdate = 0;
  }

  /// true kalau sudah 10 aksi baru dan selera perlu dihitung ulang.
  bool onEvent() => ++eventsSinceUpdate >= 10;

  double similarity(Listing l) {
    final sig = l.signals;
    if (sig.isEmpty) return 0;
    return sig.fold<double>(0, (a, s) => a + (taste[s] ?? 0)) / math.sqrt(sig.length);
  }

  String? topReason(Listing l) {
    final pos = l.signals.where((s) => (taste[s] ?? 0) > 0).toList();
    if (pos.isEmpty) return null;
    pos.sort((a, b) => (taste[b] ?? 0).compareTo(taste[a] ?? 0));
    return 'Karena kamu suka ${pos.first}';
  }

  List<FeedItem> rank(List<Listing> candidates, int seed, Kategori? fallbackCategory) {
    final scored = [for (final c in candidates) (c, similarity(c))]..removeWhere((e) => e.$2 <= 0);
    scored.sort((a, b) => b.$2.compareTo(a.$2));
    final similar = [for (final e in scored) e.$1];
    // Tagging gagal / selera kosong → kategori yang paling sering di-like jadi cadangan.
    if (similar.isEmpty && fallbackCategory != null) similar.addAll(candidates.where((c) => c.category == fallbackCategory));
    final fresh = ([...candidates]..sort((a, b) => b.createdAt.compareTo(a.createdAt))).take(12).toList()..shuffle(math.Random(seed));

    final out = <FeedItem>[];
    final used = <String>{};
    var i = 0;
    while (out.length < candidates.length && (similar.isNotEmpty || fresh.isNotEmpty)) {
      final wantFresh = const {2, 5, 8}.contains(i % 10); // 3 dari 10 slot = 30% acak terbaru
      final fromFresh = (wantFresh && fresh.isNotEmpty) || similar.isEmpty;
      final pool = fromFresh ? fresh : similar;
      final l = pool.removeAt(0);
      if (used.add(l.id)) {
        out.add(FeedItem(l, fromFresh ? 'Baru masuk' : topReason(l)));
        i++;
      }
    }
    // sisanya (tidak mirip & tidak baru) tetap boleh muncul di bawah
    for (final c in candidates) { if (!used.contains(c.id)) out.add(FeedItem(c)); }
    return out;
  }
}
