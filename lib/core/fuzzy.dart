/// Pencarian toleran salah ketik: "jket" tetap ketemu "jaket", "hodie" ketemu "hoodie".
/// Semua barang sudah dimuat di HP, jadi cukup dicocokkan di sini (tidak perlu server pencarian).
class Fuzzy {
  /// Huruf kecil, simbol jadi spasi, lalu dipecah per kata.
  static List<String> words(String s) =>
      s.toLowerCase().split(RegExp(r'[^a-z0-9]+')).where((w) => w.isNotEmpty).toList();

  /// Batas salah ketik per kata: kata pendek harus persis, supaya "tas" tidak ketemu "tes".
  static int allowed(String word) => word.length < 4 ? 0 : word.length < 8 ? 1 : 2;

  /// Jarak edit (sisip/hapus/ganti/tukar dua huruf bersebelahan) antara [q] dan awalan terbaik dari [w],
  /// jadi kata yang baru setengah diketik ("jket" → "jaket kulit") tetap cocok.
  static int prefixDistance(String q, String w) {
    final n = q.length, m = w.length;
    var prev2 = List<int>.filled(m + 1, 0);
    var prev = List<int>.generate(m + 1, (j) => j);
    for (var i = 1; i <= n; i++) {
      final cur = List<int>.filled(m + 1, 0)..[0] = i;
      for (var j = 1; j <= m; j++) {
        final cost = q.codeUnitAt(i - 1) == w.codeUnitAt(j - 1) ? 0 : 1;
        var d = [prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost].reduce((a, b) => a < b ? a : b);
        if (i > 1 && j > 1 && q.codeUnitAt(i - 1) == w.codeUnitAt(j - 2) && q.codeUnitAt(i - 2) == w.codeUnitAt(j - 1)) {
          d = d < prev2[j - 2] + 1 ? d : prev2[j - 2] + 1;
        }
        cur[j] = d;
      }
      prev2 = prev;
      prev = cur;
    }
    // baris terakhir = jarak q ke setiap awalan w; ambil yang terkecil
    return prev.reduce((a, b) => a < b ? a : b);
  }

  /// Satu kata kueri cocok dengan salah satu kata teks (boleh salah ketik sesuai [allowed]).
  static bool wordMatches(String q, List<String> textWords) {
    final max = allowed(q);
    if (max == 0) return textWords.any((w) => w.contains(q));
    return textWords.any((w) => w.contains(q) || prefixDistance(q, w) <= max);
  }

  /// Semua kata kueri harus cocok (fuzzy) dengan [textWords].
  static bool matches(List<String> queryWords, List<String> textWords) =>
      queryWords.every((q) => wordMatches(q, textWords));
}
