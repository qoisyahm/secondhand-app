import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:secondhand/core/ui.dart';

TextEditingValue type(String before, String after, int cursor) => RupiahInput().formatEditUpdate(
    TextEditingValue(text: before), TextEditingValue(text: after, selection: TextSelection.collapsed(offset: cursor)));

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  test('angka diberi titik ribuan', () {
    expect(type('18000', '180000', 6).text, '180.000');
    expect(parseRupiah('180.000'), 180000);
  });

  test('huruf dibuang, kosong tetap kosong', () {
    expect(type('', '12a3', 4).text, '123');
    expect(type('1', '', 0).text, '');
  });

  test('kursor tetap di tempat saat mengedit di tengah', () {
    // "1|80.000" → hapus 8 → "1|0.000" jadi "10.000", kursor setelah angka 1
    final v = type('180.000', '10.000', 1);
    expect(v.text, '10.000');
    expect(v.selection.end, 1);
  });
}
