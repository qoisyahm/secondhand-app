import 'models.dart';

/// Pohon kategori jelajah: Departemen (tab atas) → Grup (kolom kiri) → Sub (kolom kanan). Port `data/Taxonomy.kt`.
class Group {
  final String name, icon;
  final List<String> subs;
  const Group(this.name, this.icon, this.subs);
}

class Department {
  final String name, cover;
  final List<Group> groups;
  const Department(this.name, this.cover, this.groups);
}

class Taxonomy {
  static const all = 'Semua';
  static Group _g(String name, String icon, List<String> subs) => Group(name, icon, [all, ...subs]);

  static final departments = [
    Department('Wanita', 'p_skirt', [
      _g('Pakaian', 'shirt', ['Atasan', 'Bawahan', 'Outerwear', 'Kaos', 'Hoodie', 'Rok', 'Dress', 'Celana jeans']),
      _g('Sepatu', 'shoe', ['Sneakers', 'Boots', 'Sepatu kasual', 'Flat shoes', 'Sandal & selop']),
      _g('Tas', 'backpack', ['Ransel', 'Tas selempang', 'Tote bag']),
      _g('Aksesori', 'watch', ['Topi', 'Jam tangan', 'Kacamata', 'Perhiasan']),
    ]),
    Department('Pria', 'p_varsity', [
      _g('Pakaian', 'shirt', ['Atasan', 'Bawahan', 'Outerwear', 'Kaos', 'Hoodie', 'Jersey', 'Celana jeans',
          'Kemeja kasual', 'Jaket angin', 'Jaket olahraga', 'Jaket bomber', 'Celana pendek', 'Celana kasual']),
      _g('Sepatu', 'shoe', ['Sneakers', 'Boots', 'Sepatu kasual', 'Loafers', 'Sandal & selop', 'Chelsea boots', 'Sepatu formal']),
      _g('Perawatan pria', 'sparkles', ['Parfum', 'Skincare', 'Grooming']),
      _g('Aksesori', 'watch', ['Topi', 'Jam tangan', 'Tas', 'Ikat pinggang', 'Kacamata']),
    ]),
    Department('Branded', 'p_snk_black', [
      _g('Pakaian', 'shirt', ['Atasan', 'Outerwear', 'Jersey', 'Celana jeans']),
      _g('Sepatu', 'shoe', ['Sneakers', 'Boots']),
      _g('Aksesori', 'watch', ['Topi', 'Jam tangan', 'Tas']),
      _g('Elektronik', 'headphones', ['Audio', 'Kamera', 'Keyboard & mouse', 'Controller']),
    ]),
    Department('Anak', 'p_teddy', [
      _g('Anak laki-laki', 'shirt', ['Atasan', 'Outerwear', 'Sepatu', 'Bawahan', 'Setelan', 'Piyama']),
      _g('Anak perempuan', 'shirt', ['Atasan', 'Dress', 'Outerwear', 'Sepatu', 'Setelan']),
      _g('Perlengkapan bayi', 'baby', ['Stroller', 'Gendongan', 'Pakaian bayi']),
      _g('Mainan', 'sparkle', ['Boneka', 'Lego & balok', 'Puzzle']),
    ]),
    Department('Hiburan', 'p_vinyl_spines', [
      _g('Musik', 'music', ['Kaset audio', 'CD', 'Piringan hitam', 'MiniDisc']),
      _g('Buku', 'book', ['Novel', 'Komik', 'Buku kuliah', 'Majalah']),
      _g('Film & video', 'film', ['DVD', 'Blu-ray', 'VHS']),
      _g('Gaming', 'gamepad', ['Konsol', 'Controller', 'Game']),
      _g('Elektronik', 'headphones', ['Audio', 'Kamera', 'Keyboard & mouse']),
      _g('Olahraga & hobi', 'dumbbell', ['Skateboard', 'Alat musik', 'Raket']),
    ]),
  ];

  static Department department(String name) => departments.firstWhere((d) => d.name == name);

  /// Merek yang dihitung "Branded".
  static const premiumBrands = {'Nike', 'Adidas', "Levi's", 'Carhartt', 'Champion', 'Converse', 'Uniqlo', 'Zara',
    'Lee', 'Fossil', 'Seiko', 'Sony', 'Canon', 'Beats', 'Keychron', 'Herschel', 'Yamaha', 'H&M'};

  /// Apakah barang masuk ke departemen/grup/sub yang dipilih. `sub == Semua` berarti seluruh grup.
  static bool matches(Listing l, String dept, String? group, String? sub) {
    final inDept = dept == 'Branded' ? premiumBrands.contains(l.brand) : l.dept == dept;
    if (!inDept) return false;
    if (group == null) return true;
    if (dept == 'Branded') {
      final bg = switch (l.group) { 'Elektronik' || 'Gaming' || 'Musik' => 'Elektronik', 'Tas' => 'Aksesori', _ => l.group };
      if (bg != group) return false;
      return sub == null || sub == all || l.sub == sub || (sub == 'Tas' && l.group == 'Tas');
    }
    if (l.group != group) return false;
    return sub == null || sub == all || l.sub == sub;
  }
}

/// Koleksi pilihan (kurasi tim): banner + deskripsi + aturan barang yang masuk.
class Curation {
  final String id, title, by, description, banner, icon;
  final bool Function(Listing) match;
  const Curation(this.id, this.title, this.by, this.description, this.banner, this.icon, this.match);
}
