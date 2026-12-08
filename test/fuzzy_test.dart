import 'package:flutter_test/flutter_test.dart';
import 'package:secondhand/core/fuzzy.dart';

bool hit(String query, String text) => Fuzzy.matches(Fuzzy.words(query), Fuzzy.words(text));

void main() {
  test('salah ketik satu huruf tetap ketemu', () {
    expect(hit('jket', 'Jaket kulit hitam'), isTrue); // huruf hilang
    expect(hit('jakte', 'Jaket kulit hitam'), isTrue); // dua huruf tertukar
    expect(hit('hodie', 'Hoodie Uniqlo oversize'), isTrue);
    expect(hit('sepatuu', 'Sepatu Nike Air'), isTrue); // huruf lebih
    expect(hit('kaus', 'Kaos polos'), isTrue); // huruf beda
  });

  test('kata yang baru setengah diketik (dengan typo) tetap ketemu', () {
    expect(hit('jket kul', 'Jaket kulit hitam'), isTrue);
  });

  test('semua kata kueri harus cocok', () {
    expect(hit('jket merah', 'Jaket kulit hitam'), isFalse);
  });

  test('kata pendek harus persis supaya tidak asal cocok', () {
    expect(hit('tas', 'Tas ransel'), isTrue);
    expect(hit('tes', 'Tas ransel'), isFalse);
  });

  test('kata yang memang beda tidak dianggap typo', () {
    expect(hit('sepeda', 'Sepatu Nike Air'), isFalse);
    expect(hit('jaket', 'Celana jeans'), isFalse);
  });
}
