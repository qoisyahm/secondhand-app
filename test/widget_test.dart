import 'package:flutter_test/flutter_test.dart';
import 'package:secondhand/data/models.dart';

/// Aturan skor kondisi PRD (sama dengan Condition.kt).
void main() {
  test('barang baru tanpa minus = 100%', () {
    expect(Condition.score([], true), 100);
    expect(Condition.label(100), 'Baru');
  });

  test('bekas pakai wajar −2%, minus dipotong sesuai tingkat', () {
    expect(Condition.score([], false), 98);
    final d = [Condition.assess('noda'), Condition.assess('retak layar')];
    expect(d[0].severity, Severity.RINGAN);
    expect(d[1].severity, Severity.BERAT);
    expect(Condition.score(d, false), 100 - 2 - 3 - 20);
  });

  test('skor minimum 30%', () {
    expect(Condition.score(List.filled(10, Condition.assess('pecah')), false), Condition.min);
  });
}
