/// Model data — port 1:1 dari `data/Models.kt`.
library;

/// Kategori + foto wajib + daftar minus bawaan (PRD: "Foto wajib per kategori").
enum Kategori {
  FASHION('Fashion', 'shirt', ['Depan', 'Belakang', 'Label/ukuran', 'Close-up bahan'],
      ['Noda', 'Sobek', 'Kancing hilang', 'Pudar', 'Melar', 'Resleting rusak']),
  SEPATU_TAS('Sepatu & tas', 'shoe', ['Depan', 'Samping kiri', 'Samping kanan', 'Bawah/sol', 'Dalam'],
      ['Sol aus', 'Lecet', 'Noda', 'Sobek', 'Lem lepas']),
  ELEKTRONIK('Elektronik', 'headphones', ['Depan', 'Belakang', 'Menyala', 'Kelengkapan'],
      ['Lecet', 'Layar gores', 'Retak', 'Baterai drop', 'Tombol rusak']),
  FURNITUR('Perabot kos', 'sofa', ['Tampak utuh', 'Sudut lain', 'Detail permukaan'],
      ['Lecet', 'Goyang', 'Noda', 'Karat', 'Retak']),
  BUKU('Buku & modul', 'book', ['Sampul depan', 'Belakang', 'Isi'],
      ['Coretan', 'Lipatan', 'Noda', 'Sobek', 'Halaman hilang']),
  HOBI('Hobi & praktikum', 'dumbbell', ['Depan', 'Belakang', 'Detail/fungsi'],
      ['Lecet', 'Noda', 'Part hilang', 'Retak', 'Fungsi mati']);

  final String label, icon;
  final List<String> slots, defectOptions;
  const Kategori(this.label, this.icon, this.slots, this.defectOptions);

  static Kategori parse(String? s) => Kategori.values.firstWhere((e) => e.name == s, orElse: () => Kategori.HOBI);
}

class StyleTag {
  final String name, group;
  const StyleTag(this.name, this.group);
}

class StyleTags {
  static const all = [
    StyleTag('Streetwear', 'Fashion'), StyleTag('Cleanlook', 'Fashion'),
    StyleTag('Simple outfit', 'Fashion'), StyleTag('Grunge', 'Fashion'),
    StyleTag('Vintage', 'Fashion'), StyleTag('Y2K', 'Fashion'),
    StyleTag('Korean style', 'Fashion'), StyleTag('Sporty', 'Fashion'),
    StyleTag('Modest', 'Fashion'),
    StyleTag('Gaming gear', 'Elektronik'), StyleTag('Gadget & aksesoris', 'Elektronik'),
    StyleTag('Furnitur', 'Rumah & kos'), StyleTag('Kebutuhan kos', 'Rumah & kos'),
    StyleTag('Buku & kuliah', 'Kuliah & hobi'), StyleTag('Hobi & olahraga', 'Kuliah & hobi'),
  ];
  static Map<String, List<StyleTag>> get groups {
    final m = <String, List<StyleTag>>{};
    for (final t in all) { (m[t.group] ??= []).add(t); }
    return m;
  }
  /// Tag yang "sejenis" dalam satu grup (dipakai halaman tag).
  static String? groupOf(String tag) {
    for (final t in all) { if (t.name.toLowerCase() == tag.toLowerCase()) return t.group; }
    return null;
  }
}

enum Severity {
  RINGAN('Ringan', 3), SEDANG('Sedang', 7), BERAT('Berat', 20);
  final String label;
  final int deduction;
  const Severity(this.label, this.deduction);
  static Severity parse(String? s) => Severity.values.firstWhere((e) => e.name == s, orElse: () => Severity.RINGAN);
}

class Defect {
  final String type;
  final Severity severity;
  final String aiNote;
  final String? photoUri;
  const Defect(this.type, this.severity, this.aiNote, [this.photoUri]);
  Defect copyWith({Severity? severity, String? aiNote, String? photoUri}) =>
      Defect(type, severity ?? this.severity, aiNote ?? this.aiNote, photoUri ?? this.photoUri);
  Map<String, dynamic> toJson() => {'type': type, 'severity': severity.name, 'aiNote': aiNote, 'photoUri': photoUri};
  @override
  bool operator ==(Object o) => o is Defect && o.type == type && o.severity == severity && o.aiNote == aiNote && o.photoUri == photoUri;
  @override
  int get hashCode => Object.hash(type, severity, aiNote, photoUri);
}

enum ListingStatus {
  MENUNGGU_VERIFIKASI('Sedang diverifikasi'), PERLU_PERBAIKAN('Perlu perbaikan'), AKTIF('Aktif'),
  DIPESAN('Dipesan'), TERJUAL('Terjual'), DITOLAK('Ditolak'), DITURUNKAN('Diturunkan');
  final String label;
  const ListingStatus(this.label);
  static ListingStatus parse(String? s) => ListingStatus.values.firstWhere((e) => e.name == s, orElse: () => ListingStatus.MENUNGGU_VERIFIKASI);
}

enum Handover {
  COD('COD kampus'), KURIR('Kurir'), KEDUANYA('COD / Kurir');
  final String label;
  const Handover(this.label);
  static Handover parse(String? s) => Handover.values.firstWhere((e) => e.name == s, orElse: () => Handover.COD);
}

class User {
  final String id;
  String username, name, bio, campus;
  final int shade;
  String role;
  String? bankName, bankNo;
  /// Lokasi kira-kira (titik kampus/kos), dipakai menghitung jarak penjual.
  double lat, lng;
  /// Foto profil: nama aset contoh atau URL Storage.
  String? avatar;
  /// Mode liburan: barang disembunyikan sementara dari pencarian & beranda.
  bool vacation, verified;
  /// No. HP (privat, hanya terbaca pemilik akun).
  String? phone;

  User(this.id, this.username, this.name, this.bio, this.campus, this.shade,
      {this.role = 'user', this.bankName, this.bankNo, this.lat = 0, this.lng = 0, this.avatar,
      this.vacation = false, this.verified = false, this.phone});
}

class Listing {
  final String id, sellerId;
  Kategori category;
  String title, description;
  int price;
  bool negotiable;
  Handover handover;
  String location;
  ListingStatus status;
  List<Defect> defects;
  bool isNew;
  List<String> tags;
  final DateTime createdAt;
  String? size;
  Map<String, String> photos;
  List<String> aiFlags;
  String? fixReason;
  int? scoreOverride;
  final int shade;
  String brand;
  /// Harga asli/baru untuk dicoret di kartu (opsional).
  int? originalPrice;
  /// Foto contoh (nama aset). Foto unggahan ada di [photos].
  List<String> photoRes;
  String dept, group, sub;
  /// Kategori yang dipilih penjual (bawaan + buatan penjual), berlaku seperti tag.
  List<String> categories;

  Listing({
    required this.id, required this.sellerId, required this.category, required this.title, required this.description,
    required this.price, required this.negotiable, required this.handover, required this.location, required this.status,
    required this.defects, required this.isNew, required this.tags, required this.createdAt, this.size,
    this.photos = const {}, this.aiFlags = const [], this.fixReason, this.scoreOverride, this.shade = 0, this.brand = '',
    this.originalPrice, this.photoRes = const [], this.dept = '', this.group = '', this.sub = '', this.categories = const [],
  });

  /// Sinyal selera untuk rekomendasi: tag gaya + kategori.
  List<String> get signals => {...tags, ...categories}.toList();
  int get score => scoreOverride ?? Condition.score(defects, isNew);
  String get conditionLabel => Condition.label(score);
  int get photoCount => [photos.length, photoRes.length, 1].reduce((a, b) => a > b ? a : b);
  /// Sumber foto ke-i: URL/file unggahan dulu, lalu aset contoh.
  String? photoAt([int i = 0]) {
    final ps = photos.values.toList();
    if (ps.isNotEmpty) return i < ps.length ? ps[i] : ps.first;
    if (photoRes.isNotEmpty) return i < photoRes.length ? photoRes[i] : photoRes.first;
    return null;
  }
}

enum MsgType { TEXT, OFFER, SYSTEM }

enum OfferStatus {
  MENUNGGU('Menunggu'), DITERIMA('Diterima'), DITOLAK('Ditolak'), KEDALUWARSA('Diganti tawaran baru');
  final String label;
  const OfferStatus(this.label);
}

class Message {
  final String id, senderId, body;
  final MsgType type;
  final int amount;
  OfferStatus? offerStatus;
  final DateTime time;
  Message(this.id, this.senderId, this.body, {this.type = MsgType.TEXT, this.amount = 0, this.offerStatus, DateTime? time})
      : time = time ?? DateTime.now();
}

class Conversation {
  final String id, listingId, buyerId, sellerId;
  final List<Message> messages;
  bool unread;
  Conversation(this.id, this.listingId, this.buyerId, this.sellerId, {List<Message>? messages, this.unread = false})
      : messages = messages ?? [];
  DateTime get lastAt => messages.isEmpty ? DateTime.fromMillisecondsSinceEpoch(0) : messages.last.time;
}

enum OrderStatus {
  MENUNGGU_BAYAR('Menunggu bayar'), DIBAYAR('Dibayar'), DIKIRIM('Dikirim / siap COD'), SELESAI('Selesai'),
  BATAL('Batal'), KOMPLAIN('Komplain');
  final String label;
  const OrderStatus(this.label);
  static OrderStatus? tryParse(String? s) {
    for (final e in OrderStatus.values) { if (e.name == s) return e; }
    return null;
  }
}

class Order {
  final String id, listingId, buyerId, sellerId;
  final int price, fee;
  final Handover handover;
  final String payMethod, address;
  OrderStatus status;
  final DateTime createdAt;
  String? courier, tracking, complaint;
  bool buyerReviewed, sellerReviewed;
  final List<(OrderStatus, DateTime)> history;
  final int no;
  Order(this.id, this.listingId, this.buyerId, this.sellerId, this.price, this.fee, this.handover, this.payMethod, this.address,
      this.status, {DateTime? createdAt, this.courier, this.tracking, this.complaint, this.buyerReviewed = false,
      this.sellerReviewed = false, List<(OrderStatus, DateTime)>? history, this.no = 0})
      : createdAt = createdAt ?? DateTime.now(),
        history = history ?? [];
  int get total => price + fee;
}

class WalletTx {
  final String id, userId, note;
  final bool credit;
  final int amount;
  final DateTime time;
  WalletTx(this.id, this.userId, this.credit, this.amount, this.note, this.time);
}

class Withdrawal {
  final String id, userId, bank, accountName, accountNo;
  final int amount;
  bool transferred;
  final DateTime time;
  Withdrawal(this.id, this.userId, this.amount, this.bank, this.accountName, this.accountNo, {this.transferred = false, DateTime? time})
      : time = time ?? DateTime.now();
}

class Review {
  final String orderId, reviewerId, revieweeId, comment;
  final int rating;
  final DateTime time;
  Review(this.orderId, this.reviewerId, this.revieweeId, this.rating, this.comment, this.time);
}

class Report {
  final String id, reporterId, reason;
  final String? listingId, userId;
  bool resolved;
  Report(this.id, this.reporterId, this.listingId, this.userId, this.reason, {this.resolved = false});
}

class Notif {
  final String title, body;
  final DateTime time;
  Notif(this.title, this.body, [DateTime? time]) : time = time ?? DateTime.now();
}

/// Bobot aksi untuk selera (PRD: lihat 1, cari 2, like 3, chat/tawar 4, beli 5, tidak tertarik -3).
enum EventType {
  LIHAT(1), CARI(2), LIKE(3), CHAT(4), TAWAR(4), BELI(5), TIDAK_TERTARIK(-3);
  final double weight;
  const EventType(this.weight);
}

enum Source { UNTUKMU, TERBARU, FOLLOWING, CARI, LAINNYA }

class UserEvent {
  final String listingId;
  final EventType type;
  final Source source;
  final DateTime time;
  UserEvent(this.listingId, this.type, this.source, [DateTime? time]) : time = time ?? DateTime.now();
}

class FeedItem {
  final Listing listing;
  final String? reason;
  const FeedItem(this.listing, [this.reason]);
}

enum Sort {
  TERBARU('Terbaru'), TERDEKAT('Terdekat'), TERMURAH('Harga terendah'), TERMAHAL('Harga tertinggi'), POPULER('Terpopuler');
  final String label;
  const Sort(this.label);
}

class SearchFilter {
  final Kategori? category;
  final int minPrice, maxPrice, minScore;
  final String? location;
  /// Jarak maksimum dari lokasimu (km); null = semua.
  final double? maxKm;
  final Sort sort;
  const SearchFilter({this.category, this.minPrice = 0, this.maxPrice = 1 << 62, this.minScore = 0, this.location, this.maxKm, this.sort = Sort.TERBARU});
  SearchFilter copyWith({int? minPrice, int? maxPrice, int? minScore, double? maxKm, bool clearKm = false, Sort? sort}) => SearchFilter(
      category: category, minPrice: minPrice ?? this.minPrice, maxPrice: maxPrice ?? this.maxPrice, minScore: minScore ?? this.minScore,
      location: location, maxKm: clearKm ? null : (maxKm ?? this.maxKm), sort: sort ?? this.sort);
  static const noMax = 1 << 62;
}

/// Isian form daftar (semua dikirim sebagai metadata akun; profil dibuat trigger di server).
class SignUpForm {
  final String name, username, email, password, phone, campus;
  final double lat, lng;
  const SignUpForm(this.name, this.username, this.email, this.password, this.phone, this.campus, this.lat, this.lng);
}

/// Skor kondisi (%) dengan aturan tetap dari PRD (data/Condition.kt).
class Condition {
  static const wear = 2; // bekas pakai wajar, sekali saja
  static const min = 30;

  static int score(List<Defect> defects, bool isNew) {
    if (isNew && defects.isEmpty) return 100;
    final s = 100 - wear - defects.fold<int>(0, (a, d) => a + d.severity.deduction);
    return s < min ? min : s;
  }

  static String label(int score) {
    if (score >= 100) return 'Baru';
    if (score >= 95) return 'Seperti baru';
    if (score >= 85) return 'Baik';
    if (score >= 70) return 'Cukup';
    return 'Banyak minus';
  }

  /// Rincian potongan untuk ditampilkan ke pembeli & penjual.
  static List<(String, int)> breakdown(List<Defect> defects, bool isNew) {
    if (isNew && defects.isEmpty) return [('Baru, label masih ada', 0)];
    return [('Bekas pakai wajar', -wear), for (final d in defects) ('${d.type} · ${d.severity.label.toLowerCase()}', -d.severity.deduction)];
  }

  /// Penilai lokal: menebak tingkat minus dari jenisnya (diganti Gemini bila aktif).
  static Defect assess(String type) {
    final t = type.toLowerCase();
    final Severity sev;
    if (['retak', 'pecah', 'patah', 'mati', 'hilang halaman', 'halaman hilang', 'rusak total'].any(t.contains)) {
      sev = Severity.BERAT;
    } else if (['sobek', 'gores', 'aus', 'drop', 'rusak', 'goyang', 'karat', 'lepas', 'part hilang'].any(t.contains)) {
      sev = Severity.SEDANG;
    } else {
      sev = Severity.RINGAN;
    }
    final note = switch (sev) {
      Severity.RINGAN => 'Minus kecil, tidak mengganggu fungsi atau tampilan utama.',
      Severity.SEDANG => 'Terlihat jelas, tapi barang masih berfungsi normal.',
      Severity.BERAT => 'Memengaruhi fungsi atau tampilan secara signifikan.',
    };
    return Defect(type.isEmpty ? type : type[0].toUpperCase() + type.substring(1), sev, note);
  }
}
