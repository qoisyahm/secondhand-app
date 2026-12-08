import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide User;

import '../core/fuzzy.dart';
import 'models.dart';
import 'recommender.dart';
import 'taxonomy.dart';

/// Kesalahan yang pesannya aman ditampilkan ke pengguna.
class AppError implements Exception {
  final String message;
  AppError(this.message);
  @override
  String toString() => message;
}

/// Satu pintu data untuk semua layar (port `data/Repository.kt`).
///
/// Sumber kebenaran ada di Supabase (`SecondHand/supabase/migrations`). Repo menyimpan salinan di memori
/// supaya layar bisa membaca sinkron, lalu:
///  - [refresh] menarik ulang semua data yang boleh dilihat pengguna (RLS),
///  - perubahan ditulis lewat antrean berurutan dengan pembaruan optimistis, lalu sinkron ulang,
///  - Realtime memicu sinkron ulang saat ada pesan/pesanan/notifikasi baru.
/// Langkah sensitif (bayar, kirim, selesai, saldo, verifikasi) hanya lewat RPC server.
class Repo extends ChangeNotifier {
  Repo._();
  static final Repo I = Repo._();

  static const supabaseUrl = 'https://vqqfojsoaqapeqkxckkv.supabase.co';
  /// Anon key: publik, aman di aplikasi; hak akses diatur RLS di server.
  static const anonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InZxcWZvanNvYXFhcGVxa3hja2t2Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTYwNTA3NjUsImV4cCI6MjExMTYyNjc2NX0.haz534ckMU8-YhFdzGxQ09mzLCf4pE4_EK9rq8otmsw';
  static const serviceFee = 1000;
  static const photoBucket = 'listing-photos';
  static const avatarBucket = 'avatars';

  SupabaseClient get _db => Supabase.instance.client;
  late SharedPreferences prefs;

  /// Pesan galat terakhir dari server (ditampilkan sebagai snackbar oleh shell).
  final errors = StreamController<String>.broadcast();

  // ---------------------------------------------------------------- cache (diganti utuh tiap refresh)
  Map<String, User> _users = {};
  Map<String, Listing> _listings = {};
  Set<String> _likes = {};
  Map<String, int> _likeCounts = {};
  Set<(String, String)> _follows = {};
  List<UserEvent> _events = [];
  List<Conversation> _conversations = [];
  List<Order> _orders = [];
  List<WalletTx> _wallet = [];
  List<Withdrawal> _withdrawals = [];
  List<Review> _reviews = [];
  List<Report> _reports = [];
  List<Notif> _notifs = [];
  Set<String> _followedCollections = {};
  Map<String, String> _config = {};
  Map<String, Set<String>> _userInterests = {};
  List<String> _customCategories = [];
  final List<String> _recent = [];
  // Dibuat di layar tapi belum dikonfirmasi server: dipertahankan saat sinkron supaya layar tidak "hilang".
  final Map<String, Listing> _pendingListings = {};
  final Map<String, Conversation> _pendingConvs = {};
  final Map<String, Order> _pendingOrders = {};
  final Map<String, (String, Message)> _pendingMsgs = {};
  final _rec = Recommender();
  int _feedSeed = 7;
  RealtimeChannel? _realtime;

  /// true setelah sinkron pertama berhasil.
  bool loaded = false;

  Future<void> init() async {
    prefs = await SharedPreferences.getInstance();
    _recent..clear()..addAll((prefs.getString('recent') ?? '').split(',').where((s) => s.isNotEmpty));
  }

  void _changed() => notifyListeners();
  void _error(String msg) => errors.add(msg);

  // ---------------------------------------------------------------- akun
  String get me_ => _db.auth.currentUser?.id ?? '';
  // ignore: non_constant_identifier_names
  String get ME => me_;
  bool get isLoggedIn => _db.auth.currentSession != null;
  String? get email => _db.auth.currentUser?.email;
  Set<String> get interests => _userInterests[ME] ?? {};
  bool get hasInterests => interests.length >= 3;

  Future<String?> signIn(String email, String password) => _auth(() => _db.auth.signInWithPassword(email: email, password: password));

  Future<String?> signUp(SignUpForm f) => _auth(() async {
        final r = await _db.auth.signUp(email: f.email, password: f.password, data: {
          'name': f.name, 'username': f.username, 'phone': f.phone, 'campus': f.campus,
          'lat': (f.lat * 100).round() / 100, 'lng': (f.lng * 100).round() / 100,
        });
        if (r.session == null) {
          try {
            await _db.auth.signInWithPassword(email: f.email, password: f.password);
          } catch (_) {
            throw AppError('Akun dibuat. Server masih mewajibkan verifikasi email — cek inbox, atau minta admin mematikan "Confirm email".');
          }
        }
      });

  /// Cek username belum dipakai (boleh sebelum login). true = bisa dipakai, null = gagal cek.
  Future<bool?> usernameAvailable(String username) async {
    try {
      return await _db.rpc('username_available', params: {'p_username': username}) == true;
    } catch (_) {
      return null;
    }
  }

  Future<String?> _auth(Future<void> Function() block) async {
    try {
      // tanpa batas waktu, jaringan yang macet membuat tombol "Masuk…" berputar selamanya
      await block().timeout(const Duration(seconds: 20));
    } catch (e) {
      return friendly(e);
    }
    return refresh();
  }

  Future<void> logout() async {
    stopRealtime();
    loaded = false;
    _recent.clear();
    await prefs.remove('recent');
    try { await _db.auth.signOut(); } catch (_) {}
  }

  void saveInterests(Set<String> tags) {
    _userInterests[ME] = tags;
    _recomputeTaste(); _feedSeed++; _changed();
    _write(() => _db.from('profiles').update({'interests': tags.toList()}).eq('id', ME));
  }

  User me() => _users[ME] ?? User(ME, 'kamu', 'Kamu', '', '', 0);
  User user(String id) => _users[id] ?? User(id, 'pengguna', 'Pengguna', '', '', 0);
  bool get isAdmin => me().role == 'admin';

  /// Simpan profil lengkap. [avatarPath] = file lokal hasil pemilih foto → diunggah ke bucket `avatars/<uid>/`.
  Future<String?> saveProfile({required String name, required String username, required String bio, required String campus,
      required String phone, String? avatarPath, (double, double)? place}) async {
    try {
      String? avatar;
      if (avatarPath != null) {
        avatar = await _upload(avatarBucket, '$ME/avatar_${DateTime.now().millisecondsSinceEpoch}.jpg', avatarPath);
      }
      final row = <String, dynamic>{'name': name, 'username': username, 'bio': bio, 'campus': campus};
      if (avatar != null) row['avatar'] = avatar;
      if (place != null) { row['lat'] = (place.$1 * 100).round() / 100; row['lng'] = (place.$2 * 100).round() / 100; }
      await _db.from('profiles').update(row).eq('id', ME);
      await _db.from('profiles_private').upsert({'id': ME, 'phone': phone});
    } catch (e) {
      return friendly(e);
    }
    return refresh();
  }

  /// Simpan lokasi kira-kira (dibulatkan ±1 km demi privasi).
  void setLocation(double lat, double lng, [String? campus]) {
    final rl = (lat * 100).round() / 100, rg = (lng * 100).round() / 100;
    final m = me()..lat = rl..lng = rg;
    if (campus != null) m.campus = campus;
    _changed();
    _write(() => _db.from('profiles').update({'lat': rl, 'lng': rg, 'campus': ?campus}).eq('id', ME));
  }
  bool get hasLocation => me().lat != 0;

  bool isFollowing(String id) => _follows.contains((ME, id));
  bool toggleFollow(String id) {
    final p = (ME, id);
    final on = !_follows.remove(p);
    if (on) _follows.add(p);
    _changed();
    _write(() => on
        ? _db.from('follows').insert({'follower': ME, 'following': id})
        : _db.from('follows').delete().eq('follower', ME).eq('following', id));
    return on;
  }
  int followers(String id) => _follows.where((f) => f.$2 == id).length;
  int following(String id) => _follows.where((f) => f.$1 == id).length;
  List<User> followersOf(String id) => [for (final f in _follows) if (f.$2 == id) user(f.$1)]..removeWhere((u) => u.role == 'admin');
  List<User> followingOf(String id) => [for (final f in _follows) if (f.$1 == id) user(f.$2)];
  (double, int) rating(String id) {
    final r = _reviews.where((x) => x.revieweeId == id).toList();
    if (r.isEmpty) return (0, 0);
    return (r.fold<int>(0, (a, x) => a + x.rating) / r.length, r.length);
  }
  List<Review> reviewsFor(String id) => _reviews.where((r) => r.revieweeId == id).toList()..sort((a, b) => b.time.compareTo(a.time));

  // ---------------------------------------------------------------- barang
  Listing listing(String id) => _listings[id]!;
  Listing? findListing(String id) => _listings[id];
  Set<String> get _hidden => {for (final e in _events) if (e.type == EventType.TIDAK_TERTARIK) e.listingId};
  List<Listing> _public() {
    final h = _hidden;
    return _listings.values.where((l) => l.status == ListingStatus.AKTIF && !h.contains(l.id) && !(_users[l.sellerId]?.vacation ?? false)).toList();
  }

  List<FeedItem> forYou() {
    final candidates = _public().where((l) => l.sellerId != ME).toList();
    final counts = <Kategori, int>{};
    for (final id in _likes) { final c = _listings[id]?.category; if (c != null) counts[c] = (counts[c] ?? 0) + 1; }
    Kategori? fav;
    if (counts.isNotEmpty) fav = (counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
    return _rec.rank(candidates, _feedSeed, fav);
  }
  List<FeedItem> latest() => [for (final l in _byNewest(_public().where((l) => l.sellerId != ME))) FeedItem(l)];
  List<FeedItem> followingFeed() => [for (final l in _byNewest(_public().where((l) => isFollowing(l.sellerId)))) FeedItem(l)];
  List<Listing> recentlyViewed() => [for (final id in _recent) if (_listings[id] != null && _listings[id]!.status != ListingStatus.DITURUNKAN) _listings[id]!];
  List<Listing> similar(Listing l) =>
      _public().where((x) => x.id != l.id && (x.category == l.category || x.signals.any(l.signals.contains))).take(8).toList();
  /// Barang dengan tag gaya / kategori ini (tag & kategori diperlakukan sama).
  List<Listing> byTag(String tag) => _public().where((l) => l.signals.any((s) => s.toLowerCase() == tag.toLowerCase())).toList();
  List<Listing> listingsBy(String userId, {required bool includePrivate}) => _byNewest(_listings.values.where((l) =>
      l.sellerId == userId && (includePrivate || const {ListingStatus.AKTIF, ListingStatus.DIPESAN, ListingStatus.TERJUAL}.contains(l.status))));
  List<Listing> _byNewest(Iterable<Listing> it) => it.toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  List<Listing> search(String query, SearchFilter f) {
    final q = query.trim().toLowerCase();
    final exact = _public().where((l) =>
        q.isEmpty || l.title.toLowerCase().contains(q) || l.description.toLowerCase().contains(q) ||
        l.brand.toLowerCase().contains(q) || l.sub.toLowerCase().contains(q) ||
        l.signals.any((s) => s.toLowerCase().contains(q)) || l.category.label.toLowerCase().contains(q)).toList();
    if (exact.isNotEmpty || q.isEmpty) return _sortAndFilter(exact, f);
    // tidak ada yang cocok persis → anggap salah ketik ("jket" → "jaket").
    // Deskripsi tidak ikut dicocokkan fuzzy supaya hasilnya tidak melebar ke barang yang cuma kebetulan mirip.
    final qw = Fuzzy.words(q);
    return _sortAndFilter(_public().where((l) => Fuzzy.matches(qw,
        Fuzzy.words([l.title, l.brand, l.sub, l.category.label, ...l.signals].join(' ')))).toList(), f);
  }

  void refreshFeed() { _feedSeed++; refresh(); }

  Listing createListing({required Kategori category, required String title, required String description, required int price,
      required bool negotiable, required Handover handover, required String location, required List<Defect> defects,
      required bool isNew, String? size, required Map<String, String> photos, required List<String> categories}) {
    final tags = _autoTag(category, '$title $description');
    final flags = [
      if (defects.isEmpty && !isNew) 'Tidak ada minus dicentang — cek foto belakang & detail.',
      if (isNew) 'Penjual memilih "Baru" — pastikan label masih terpasang.',
      if (defects.any((d) => d.photoUri == null)) 'Ada minus tanpa foto.',
    ];
    final tax = switch (category) {
      Kategori.FASHION => 'Pria/Pakaian/Atasan', Kategori.SEPATU_TAS => 'Pria/Sepatu/Sneakers',
      Kategori.ELEKTRONIK => 'Hiburan/Elektronik/Audio', Kategori.BUKU => 'Hiburan/Buku/Buku kuliah',
      Kategori.HOBI => 'Hiburan/Olahraga & hobi/Semua', Kategori.FURNITUR => '//',
    }.split('/');
    final brand = Taxonomy.premiumBrands.firstWhere((b) => title.toLowerCase().contains(b.toLowerCase()), orElse: () => '');
    final now = DateTime.now();
    final l = Listing(
      id: _uuid(), sellerId: ME, category: category, title: title, description: description, price: price,
      negotiable: negotiable, handover: handover, location: location, status: ListingStatus.MENUNGGU_VERIFIKASI,
      defects: defects, isNew: isNew, tags: tags, createdAt: now, size: size, photos: photos, aiFlags: flags,
      shade: now.millisecondsSinceEpoch % 6, brand: brand, dept: tax[0], group: tax[1], sub: tax[2], categories: categories,
    );
    _listings[l.id] = l; _pendingListings[l.id] = l;
    _notifs.insert(0, Notif('Barang dikirim untuk verifikasi', '"$title" akan dicek admin maksimal 24 jam.'));
    _changed();
    _write(() async {
      final uploaded = await _uploadPhotos(l.id, photos);
      final d = await _uploadDefectPhotos(l.id, defects);
      final ai = await _assessWithAi(title, description, d);
      await _db.from('listings').insert(_listingRow(l, uploaded, ai?.$1 ?? d, ai?.$2 ?? tags)..addAll({'id': l.id, 'seller_id': ME}));
    }, settle: () => _pendingListings.remove(l.id));
    return l;
  }

  /// Edit barang. Aturan PRD (ubah foto/minus, atau harga turun > 50% → verifikasi ulang) dijalankan ulang oleh trigger server.
  bool editListing(String id, {required String title, required String description, required int price, required bool negotiable,
      required Handover handover, required String location, String? size, required List<Defect> defects, required bool isNew,
      required Map<String, String> photos, required List<String> categories}) {
    final l = listing(id);
    final reverify = l.status == ListingStatus.PERLU_PERBAIKAN || !mapEquals(l.photos, photos) || !listEquals(l.defects, defects) ||
        l.isNew != isNew || price < l.price / 2;
    l..title = title..description = description..price = price..negotiable = negotiable..handover = handover..location = location
      ..size = size..defects = defects..isNew = isNew..photos = photos..categories = categories;
    final wasLive = const {ListingStatus.AKTIF, ListingStatus.PERLU_PERBAIKAN, ListingStatus.DITOLAK}.contains(l.status);
    if (reverify && wasLive) { l..status = ListingStatus.MENUNGGU_VERIFIKASI..fixReason = null..scoreOverride = null; }
    _changed();
    _write(() async {
      final uploaded = await _uploadPhotos(l.id, photos);
      final row = _listingRow(l, uploaded, await _uploadDefectPhotos(l.id, defects), l.tags);
      if (reverify && wasLive) row['status'] = 'MENUNGGU_VERIFIKASI';
      await _db.from('listings').update(row).eq('id', id);
    });
    return reverify && wasLive;
  }
  void markSold(String id) { listing(id).status = ListingStatus.TERJUAL; _changed(); _write(() => _db.from('listings').update({'status': 'TERJUAL'}).eq('id', id)); }
  void deleteListing(String id) { _listings.remove(id); _changed(); _write(() => _db.from('listings').delete().eq('id', id)); }

  Map<String, dynamic> _listingRow(Listing l, Map<String, String> photos, List<Defect> defects, List<String> tags) => {
        'category': l.category.name, 'title': l.title, 'description': l.description, 'price': l.price,
        'negotiable': l.negotiable, 'handover': l.handover.name, 'location': l.location,
        'defects': [for (final d in defects) d.toJson()], 'is_new': l.isNew, 'tags': tags,
        'size': l.size, 'photos': photos, 'ai_flags': l.aiFlags, 'shade': l.shade, 'brand': l.brand,
        'dept': l.dept, 'grp': l.group, 'sub': l.sub, 'categories': l.categories,
      };

  /// Foto lokal (path file dari pemilih foto, sudah diperkecil) diunggah ke Storage; yang sudah URL dibiarkan.
  Future<Map<String, String>> _uploadPhotos(String listingId, Map<String, String> photos) async {
    final out = <String, String>{};
    for (final e in photos.entries) {
      final slot = e.key.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '_');
      out[e.key] = await _uploadIfLocal(e.value, '$ME/$listingId/$slot.jpg');
    }
    return out;
  }

  Future<List<Defect>> _uploadDefectPhotos(String listingId, List<Defect> defects) async => [
        for (var i = 0; i < defects.length; i++)
          defects[i].photoUri == null ? defects[i] : Defect(defects[i].type, defects[i].severity, defects[i].aiNote,
              await _uploadIfLocal(defects[i].photoUri!, '$ME/$listingId/minus_$i.jpg')),
      ];

  Future<String> _uploadIfLocal(String src, String path) => src.startsWith('http') ? Future.value(src) : _upload(photoBucket, path, src);

  Future<String> _upload(String bucket, String path, String file) async {
    final f = File(file);
    if (!await f.exists()) throw AppError('Foto tidak bisa dibaca, coba pilih ulang.');
    await _db.storage.from(bucket).uploadBinary(path, await f.readAsBytes(),
        fileOptions: const FileOptions(upsert: true, contentType: 'image/jpeg'));
    return _db.storage.from(bucket).getPublicUrl(path);
  }

  /// Gemini lewat Edge Function `ai-assess` bila sudah dikonfigurasi; kalau tidak, aturan lokal.
  Future<(List<Defect>, List<String>)?> _assessWithAi(String title, String desc, List<Defect> defects) async {
    if (_config['gemini_enabled'] != 'true') return null;
    try {
      final res = await _db.functions.invoke('ai-assess', body: {'title': title, 'description': desc, 'defects': [for (final d in defects) d.type]});
      final data = res.data as Map<String, dynamic>?;
      final arr = data?['defects'] as List?;
      if (arr == null) return null;
      final out = [
        for (var i = 0; i < defects.length; i++)
          if (i < arr.length && arr[i] is Map)
            defects[i].copyWith(severity: Severity.parse(arr[i]['severity'] as String?), aiNote: (arr[i]['aiNote'] as String?) ?? defects[i].aiNote)
          else
            defects[i],
      ];
      final tags = [for (final t in (data?['tags'] as List? ?? [])) '$t'];
      return (out, tags.isEmpty ? _autoTag(Kategori.FASHION, title) : tags);
    } catch (_) {
      return null;
    }
  }

  /// Tag gaya otomatis (aturan kata kunci; diganti Gemini bila aktif).
  List<String> _autoTag(Kategori c, String text) {
    final t = text.toLowerCase();
    const kw = {
      'Streetwear': ['hoodie', 'oversize', 'cargo', 'sneaker', 'carhartt', 'stussy', 'varsity'],
      'Cleanlook': ['kemeja', 'loafer', 'bahan', 'oxford', 'polo'],
      'Simple outfit': ['kaos polos', 'jeans', 'basic', 'crewneck'],
      'Grunge': ['flanel', 'band', 'boots', 'ripped'],
      'Vintage': ['vintage', 'retro', 'jadul', '90', 'film', 'vinyl', 'kaset'],
      'Y2K': ['baby tee', 'y2k', 'low-rise', 'glitter'],
      'Korean style': ['cardigan', 'wide', 'rajut', 'korea'],
      'Sporty': ['jersey', 'training', 'futsal', 'running', 'olahraga'],
      'Modest': ['gamis', 'tunik', 'hijab', 'khimar'],
      'Gaming gear': ['keyboard', 'mouse', 'headset', 'controller', 'gaming', 'ps4', 'ps5'],
      'Gadget & aksesoris': ['hp', 'earphone', 'tws', 'powerbank', 'charger', 'monitor', 'headphone'],
      'Furnitur': ['rak', 'meja', 'kasur', 'lemari', 'kursi'],
      'Kebutuhan kos': ['rice cooker', 'kipas', 'dispenser', 'setrika'],
      'Buku & kuliah': ['buku', 'modul', 'kalkulator', 'kalkulus'],
      'Hobi & olahraga': ['raket', 'gitar', 'kamera', 'bola', 'skate'],
    };
    final hits = [for (final e in kw.entries) if (e.value.any(t.contains)) e.key].take(3).toList();
    if (hits.isNotEmpty) return hits;
    return switch (c) {
      Kategori.FASHION => ['Simple outfit'], Kategori.SEPATU_TAS => ['Streetwear'], Kategori.ELEKTRONIK => ['Gadget & aksesoris'],
      Kategori.FURNITUR => ['Kebutuhan kos'], Kategori.BUKU => ['Buku & kuliah'], Kategori.HOBI => ['Hobi & olahraga'],
    };
  }

  // ---------------------------------------------------------------- kategori (bawaan + buatan penjual)
  /// Semua pilihan kategori di form Jual: bawaan dulu, lalu buatan penjual (urut abjad).
  List<String> categoryNames() => [
        for (final c in Kategori.values) c.label,
        for (final c in _customCategories) if (!Kategori.values.any((b) => b.label.toLowerCase() == c.toLowerCase())) c,
      ];
  List<String> customCategoryNames() => [..._customCategories];

  /// Kategori baru langsung bisa dipakai semua penjual. Kembalikan nama yang dipakai.
  String createCategory(String name) {
    var clean = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (clean.isNotEmpty) clean = clean[0].toUpperCase() + clean.substring(1);
    for (final n in categoryNames()) { if (n.toLowerCase() == clean.toLowerCase()) return n; }
    _customCategories..add(clean)..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    _changed();
    _write(() => _db.from('custom_categories').insert({'name': clean}));
    return clean;
  }
  void deleteCategory(String name) {
    _customCategories.remove(name); _changed();
    _write(() => _db.from('custom_categories').delete().eq('name', name));
  }

  // ---------------------------------------------------------------- like, riwayat, selera
  bool isLiked(String id) => _likes.contains(id);
  int likeCount(String id) => (_likeCounts[id] ?? 0) + (isLiked(id) ? 1 : 0);
  List<Listing> liked() => [for (final id in _likes) if (_listings[id] != null) _listings[id]!].reversed.toList();
  bool toggleLike(String id, [Source source = Source.LAINNYA]) {
    final on = !_likes.remove(id);
    if (on) { _likes.add(id); log(id, EventType.LIKE, source); }
    _changed();
    _write(() => on
        ? _db.from('likes').insert({'user_id': ME, 'listing_id': id})
        : _db.from('likes').delete().eq('user_id', ME).eq('listing_id', id));
    return on;
  }

  void viewed(String id, Source source) {
    _recent..remove(id)..insert(0, id);
    while (_recent.length > 12) { _recent.removeLast(); }
    prefs.setString('recent', _recent.join(','));
    log(id, EventType.LIHAT, source);
  }

  void notInterested(String id) { log(id, EventType.TIDAK_TERTARIK, Source.UNTUKMU); _recomputeTaste(); _changed(); }

  void log(String listingId, EventType type, Source source) {
    _events.insert(0, UserEvent(listingId, type, source));
    if (_rec.onEvent()) _recomputeTaste();
    _write(() => _db.from('user_events').insert({'user_id': ME, 'listing_id': listingId, 'type': type.name, 'source': source.name}),
        refreshAfter: false);
  }
  void _recomputeTaste() => _rec.rebuild(interests, _events, (id) => _listings[id], _listings.values);
  int get tasteEventsPending => _rec.eventsSinceUpdate;
  double similarity(Listing l) => _rec.similarity(l);

  // ---------------------------------------------------------------- chat & tawaran
  List<Conversation> conversations() =>
      _conversations.where((c) => c.buyerId == ME || c.sellerId == ME).toList()..sort((a, b) => b.lastAt.compareTo(a.lastAt));
  Conversation conversation(String id) => _conversations.firstWhere((c) => c.id == id);
  Conversation? findConversation(String id) { for (final c in _conversations) { if (c.id == id) return c; } return null; }
  int get unreadCount => conversations().where((c) => c.unread).length;

  /// Satu percakapan per pembeli per barang. Dibuat langsung di layar, disimpan server di latar.
  Conversation conversationBetween(String listingId, String buyerId) {
    for (final c in _conversations) { if (c.listingId == listingId && c.buyerId == buyerId) return c; }
    final l = listing(listingId);
    final c = Conversation(_uuid(), listingId, buyerId, l.sellerId);
    c.messages.add(Message(_uuid(), 'system', 'Chat soal "${l.title}". Jaga transaksi tetap di aplikasi biar uangmu aman lewat rekber.', type: MsgType.SYSTEM));
    _conversations.add(c); _pendingConvs[c.id] = c;
    _write(() => _db.rpc('start_conversation', params: {'p_listing': listingId, 'p_buyer': buyerId, 'p_id': c.id}),
        settle: () => _pendingConvs.remove(c.id));
    return c;
  }
  Conversation conversationFor(String listingId) => conversationBetween(listingId, ME);

  void markRead(String convId) {
    final c = findConversation(convId);
    if (c == null || !c.unread) return;
    c.unread = false; _changed();
    _write(() => _db.rpc('mark_read', params: {'p_conv': convId}), refreshAfter: false);
  }

  void send(String convId, String text) {
    final c = conversation(convId);
    // sinyal selera: pertama kali bertanya ke penjual soal barang ini (bobot 4)
    if (c.buyerId == ME && !c.messages.any((m) => m.senderId == ME)) log(c.listingId, EventType.CHAT, Source.LAINNYA);
    final m = Message(_uuid(), ME, text);
    c.messages.add(m); _pendingMsgs[m.id] = (convId, m);
    _changed();
    _write(() => _db.from('messages').insert({'id': m.id, 'conversation_id': convId, 'sender_id': ME, 'body': text}),
        settle: () => _pendingMsgs.remove(m.id));
  }

  void offer(String convId, int amount) {
    final c = conversation(convId);
    if (c.buyerId == ME) log(c.listingId, EventType.TAWAR, Source.LAINNYA);
    for (final m in c.messages) {
      if (m.type == MsgType.OFFER && m.offerStatus == OfferStatus.MENUNGGU && m.senderId == ME) m.offerStatus = OfferStatus.KEDALUWARSA;
    }
    c.messages.add(Message(_uuid(), ME, 'Tawaran', type: MsgType.OFFER, amount: amount, offerStatus: OfferStatus.MENUNGGU));
    _changed();
    _rpc('send_offer', {'p_conv': convId, 'p_amount': amount});
  }

  void respondOffer(String convId, String msgId, bool accept) {
    for (final m in conversation(convId).messages) { if (m.id == msgId) m.offerStatus = accept ? OfferStatus.DITERIMA : OfferStatus.DITOLAK; }
    _changed();
    _rpc('respond_offer', {'p_msg': msgId, 'p_accept': accept});
  }

  /// Harga tawaran yang diterima, dipakai saat checkout (server menghitung ulang).
  int? acceptedOffer(String listingId) {
    Message? last;
    for (final c in _conversations.where((c) => c.listingId == listingId && c.buyerId == ME)) {
      for (final m in c.messages) { if (m.type == MsgType.OFFER && m.offerStatus == OfferStatus.DITERIMA) last = m; }
    }
    return last?.amount;
  }

  // ---------------------------------------------------------------- pesanan & rekber
  List<Order> orders() => _orders.where((o) => o.buyerId == ME || o.sellerId == ME).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  Order order(String id) => _orders.firstWhere((o) => o.id == id);
  Order? findOrder(String id) { for (final o in _orders) { if (o.id == id) return o; } return null; }
  List<Review> reviewsOf(String orderId) => _reviews.where((r) => r.orderId == orderId).toList();
  bool get midtransEnabled => _config['midtrans_enabled'] == 'true';
  int get fee => int.tryParse(_config['service_fee'] ?? '') ?? serviceFee;

  Order createOrder(String listingId, Handover handover, String payMethod, String address) {
    final l = listing(listingId);
    final price = acceptedOffer(listingId) ?? l.price;
    final o = Order(_uuid(), listingId, ME, l.sellerId, price, fee, handover, payMethod, address, OrderStatus.MENUNGGU_BAYAR);
    o.history.add((OrderStatus.MENUNGGU_BAYAR, DateTime.now()));
    _orders.add(o); _pendingOrders[o.id] = o;
    log(listingId, EventType.BELI, Source.LAINNYA);
    _changed();
    _write(() => _db.rpc('create_order', params: {'p_listing': listingId, 'p_handover': handover.name, 'p_pay': payMethod, 'p_address': address, 'p_id': o.id}),
        settle: () => _pendingOrders.remove(o.id));
    return o;
  }

  /// Bayar pesanan. COD / Midtrans belum aktif → RPC `pay_order` (simulasi Sandbox).
  /// Midtrans aktif → Edge Function `midtrans-snap` mengembalikan URL Snap; status lalu diubah webhook.
  /// Kembalian: (error, snapUrl).
  Future<(String?, String?)> payOrder(String orderId) {
    final o = order(orderId);
    final done = Completer<(String?, String?)>();
    _queue = _queue.then((_) async {
      try {
        if (midtransEnabled && !o.payMethod.startsWith('COD')) {
          try {
            final r = await _db.functions.invoke('midtrans-snap', body: {'order_id': orderId});
            final url = (r.data as Map?)?['redirect_url'] as String?;
            if (url != null && url.isNotEmpty) { done.complete((null, url)); return; }
          } on FunctionException catch (e) {
            if (e.status != 503) rethrow;
          }
        }
        await _db.rpc('pay_order', params: {'p_order': orderId});
        done.complete((null, null));
      } catch (e) {
        done.complete((friendly(e), null));
      }
      await refresh();
    });
    return done.future;
  }

  void ship(String orderId, String? courier, String? tracking) => _rpc('ship_order', {'p_order': orderId, 'p_courier': courier, 'p_tracking': tracking});
  void confirmReceived(String orderId) => _rpc('confirm_received', {'p_order': orderId});
  /// Non-COD → Edge Function `midtrans-cancel` menutup transaksi Midtrans dulu (VA/QRIS tidak bisa dibayar lagi).
  /// Tanpa server key (503) → RPC biasa.
  void cancelOrder(String orderId) {
    final o = findOrder(orderId);
    if (o == null || o.payMethod.startsWith('COD')) { _rpc('cancel_order', {'p_order': orderId}); return; }
    _write(() async {
      try {
        await _db.functions.invoke('midtrans-cancel', body: {'order_id': orderId});
      } on FunctionException catch (e) {
        if (e.status == 503) { await _db.rpc('cancel_order', params: {'p_order': orderId}); return; }
        final msg = (e.details as Map?)?['error'] as String?;
        throw AppError(msg ?? 'Gagal membatalkan pesanan. Coba lagi.');
      }
    });
  }
  void complain(String orderId, String reason) => _rpc('complain', {'p_order': orderId, 'p_reason': reason});
  void review(String orderId, int rating, String comment) {
    final o = findOrder(orderId);
    if (o != null) { if (o.buyerId == ME) { o.buyerReviewed = true; } else { o.sellerReviewed = true; } }
    _rpc('submit_review', {'p_order': orderId, 'p_rating': rating, 'p_comment': comment});
  }

  // ---------------------------------------------------------------- saldo
  int balance([String? userId]) {
    final u = userId ?? ME;
    return _wallet.where((t) => t.userId == u).fold<int>(0, (a, t) => a + (t.credit ? t.amount : -t.amount));
  }
  List<WalletTx> walletHistory() => _wallet.where((t) => t.userId == ME).toList()..sort((a, b) => b.time.compareTo(a.time));

  void withdraw(int amount, String bank, String name, String no) {
    _wallet.add(WalletTx(_uuid(), ME, false, amount, 'Tarik dana ke $bank', DateTime.now()));
    me()..bankName = bank..bankNo = no;
    _rpc('withdraw', {'p_amount': amount, 'p_bank': bank, 'p_name': name, 'p_no': no});
  }

  // ---------------------------------------------------------------- lapor
  void report(String? listingId, String? userId, String reason) =>
      _write(() => _db.from('reports').insert({'reporter_id': ME, 'listing_id': listingId, 'user_id': userId, 'reason': reason}));

  // ---------------------------------------------------------------- admin (semua dicek is_admin() di server)
  List<Listing> pendingVerification() =>
      _listings.values.where((l) => l.status == ListingStatus.MENUNGGU_VERIFIKASI).toList()..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  void verify(String id, String decision, String? reason, int? correctedScore) {
    _listings[id]?.status = switch (decision) { 'setujui' => ListingStatus.AKTIF, 'perbaiki' => ListingStatus.PERLU_PERBAIKAN, _ => ListingStatus.DITOLAK };
    _changed();
    _rpc('verify_listing', {'p_id': id, 'p_decision': decision, 'p_reason': reason, 'p_score': correctedScore});
  }
  List<Order> complaints() => _orders.where((o) => o.status == OrderStatus.KOMPLAIN).toList();
  void resolveComplaint(String orderId, bool refund) => _rpc('resolve_complaint', {'p_order': orderId, 'p_refund': refund});
  List<Withdrawal> pendingWithdrawals() => _withdrawals.where((w) => !w.transferred).toList();
  void markTransferred(String id) {
    for (final w in _withdrawals) { if (w.id == id) w.transferred = true; }
    _changed(); _rpc('mark_transferred', {'p_id': id});
  }
  List<Report> openReports() => _reports.where((r) => !r.resolved).toList();
  void resolveReport(String id, bool takeDown) {
    for (final r in _reports) { if (r.id == id) r.resolved = true; }
    _changed(); _rpc('resolve_report', {'p_id': id, 'p_take_down': takeDown});
  }
  int get adminQueue => pendingVerification().length + complaints().length + pendingWithdrawals().length + openReports().length;

  List<Notif> notifications() => _notifs;

  // ---------------------------------------------------------------- jarak penjual
  /// Jarak garis lurus (haversine) dari lokasimu ke penjual, dalam km. NaN = salah satu belum punya lokasi.
  double distanceKm(String userId) {
    final a = me(), b = user(userId);
    if (a.lat == 0 || b.lat == 0) return double.nan;
    const r = 6371.0;
    double rad(double d) => d * math.pi / 180;
    final dLat = rad(b.lat - a.lat), dLng = rad(b.lng - a.lng);
    final h = math.pow(math.sin(dLat / 2), 2) + math.cos(rad(a.lat)) * math.cos(rad(b.lat)) * math.pow(math.sin(dLng / 2), 2);
    return 2 * r * math.asin(math.sqrt(h));
  }
  /// "650 m", "1,2 km", "14 km".
  String distanceLabel(String userId) {
    final km = distanceKm(userId);
    if (km.isNaN) return '';
    if (km < 1) return '${math.max(1, (km * 1000 / 50).floor()) * 50} m';
    if (km < 10) return '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
    return '${km.floor()} km';
  }
  double _distOrMax(Listing l) { final d = distanceKm(l.sellerId); return d.isNaN ? double.maxFinite : d; }
  List<FeedItem> nearby() => [for (final l in _public().where((l) => l.sellerId != ME).toList()..sort((a, b) => _distOrMax(a).compareTo(_distOrMax(b)))) FeedItem(l)];

  // ---------------------------------------------------------------- jelajah
  List<Listing> browse(String dept, String? group, String? sub, [SearchFilter f = const SearchFilter()]) =>
      _sortAndFilter(_public().where((l) => Taxonomy.matches(l, dept, group, sub)).toList(), f);
  int countIn(String dept, String? group, String? sub) => _public().where((l) => Taxonomy.matches(l, dept, group, sub)).length;

  List<Listing> _sortAndFilter(List<Listing> list, SearchFilter f) {
    final out = list.where((l) =>
        l.price >= f.minPrice && l.price <= f.maxPrice && l.score >= f.minScore &&
        (f.maxKm == null || distanceKm(l.sellerId) <= f.maxKm!) && (f.category == null || l.category == f.category)).toList();
    switch (f.sort) {
      case Sort.TERBARU: out.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      case Sort.TERDEKAT: out.sort((a, b) => _distOrMax(a).compareTo(_distOrMax(b)));
      case Sort.TERMURAH: out.sort((a, b) => a.price.compareTo(b.price));
      case Sort.TERMAHAL: out.sort((a, b) => b.price.compareTo(a.price));
      case Sort.POPULER: out.sort((a, b) => likeCount(b.id).compareTo(likeCount(a.id)));
    }
    return out;
  }

  List<FeedItem> popular() => [for (final l in _public().where((l) => l.sellerId != ME).toList()..sort((a, b) => likeCount(b.id).compareTo(likeCount(a.id)))) FeedItem(l)];

  static final collections = <Curation>[
    Curation('jersey', 'Baju jersey', 'Secondhand',
        'Jersey season is back. Sporty, santai, dan gampang dipakai sehari-hari — jersey sekarang jadi andalan buat nongkrong, nonton bareng, sampai ke kampus. Dari kit klub Eropa sampai jersey futsal custom, semuanya sudah dicek kondisinya.',
        'b_jersey', 'flame', (l) => l.sub == 'Jersey'),
    Curation('street', 'Streetwear harian', 'Secondhand',
        'Hoodie tebal, varsity, cargo, dan sneakers yang masih layak tampil. Kurasi mingguan dari penjual sekitar kampus.',
        'b_street', 'zap', (l) => l.tags.contains('Streetwear')),
    Curation('vintage', 'Thrift vintage', 'Secondhand',
        'Barang lama yang ceritanya masih panjang: denim pudar, flanel, jam klasik, sampai kamera film.',
        'b_sweaters', 'clock', (l) => l.tags.contains('Vintage')),
    Curation('analog', 'Analog club', 'Secondhand',
        'Piringan hitam, kaset, dan kamera film buat yang kangen suara dan warna analog.',
        'b_cassettes', 'music', (l) => l.group == 'Musik' || l.sub == 'Kamera'),
    Curation('gaming', 'Setup gaming hemat', 'Secondhand',
        'Controller, keyboard mekanik, dan headphone second yang sudah dites fungsi.',
        'p_keyboard_coral', 'gamepad', (l) => l.tags.contains('Gaming gear') || l.sub == 'Audio'),
    Curation('lokal', 'Lokal brands', 'Secondhand',
        'Dukung brand lokal: kaos, hoodie, dan aksesori dari label dalam negeri.',
        'b_boutique', 'store', (l) => l.brand == 'Lokal' || l.brand == 'Thanksinsomnia'),
  ];
  Curation collection(String id) => collections.firstWhere((c) => c.id == id);
  List<Listing> collectionItems(Curation c) => _byNewest(_public().where(c.match));
  bool isFollowingCollection(String id) => _followedCollections.contains(id);
  bool toggleFollowCollection(String id) {
    final on = !_followedCollections.remove(id);
    if (on) _followedCollections.add(id);
    _changed();
    _write(() => on
        ? _db.from('collection_follows').insert({'user_id': ME, 'collection_id': id})
        : _db.from('collection_follows').delete().eq('user_id', ME).eq('collection_id', id));
    return on;
  }

  List<String> brandsForYou([int n = 8]) {
    final g = <String, List<Listing>>{};
    for (final l in _public()) { if (l.brand.isNotEmpty && l.brand != 'Lokal') (g[l.brand] ??= []).add(l); }
    double s(List<Listing> ls) => ls.fold<double>(0, (a, l) => a + _rec.similarity(l)) * 10 + ls.length;
    final e = g.entries.toList()..sort((a, b) => s(b.value).compareTo(s(a.value)));
    return e.take(n).map((x) => x.key).toList();
  }
  List<Listing> byBrand(String brand) => _byNewest(_public().where((l) => l.brand == brand));

  List<User> recommendedSellers() {
    final pub = _public();
    final rows = [
      for (final u in _users.values)
        if (u.id != ME && !u.vacation && u.role != 'admin') (u, pub.where((l) => l.sellerId == u.id).toList()),
    ]..removeWhere((r) => r.$2.length < 2);
    double s((User, List<Listing>) r) => r.$2.fold<double>(0, (a, l) => a + _rec.similarity(l)) + rating(r.$1.id).$1;
    rows.sort((a, b) => s(b).compareTo(s(a)));
    return [for (final r in rows) r.$1];
  }
  List<Listing> showcase(String userId) => _public().where((l) => l.sellerId == userId && (l.photoRes.isNotEmpty || l.photos.isNotEmpty)).take(3).toList();

  List<User> searchUsers(String q) {
    final t = q.trim().toLowerCase();
    if (t.length < 2) return [];
    return _users.values.where((u) => u.id != ME && u.role != 'admin' && (u.username.toLowerCase().contains(t) || u.name.toLowerCase().contains(t))).toList();
  }

  void setVacation(bool on) { me().vacation = on; _changed(); _write(() => _db.from('profiles').update({'vacation': on}).eq('id', ME)); }

  // ---------------------------------------------------------------- antrean tulis & sinkron
  Future<void> _queue = Future.value();

  void _rpc(String fn, Map<String, dynamic> args) => _write(() => _db.rpc(fn, params: args));

  void _write(Future<dynamic> Function() block, {bool refreshAfter = true, void Function()? settle}) {
    _queue = _queue.then((_) async {
      try {
        await block();
      } catch (e) {
        settle?.call();
        _error(friendly(e));
        await refresh();
        return;
      }
      // lepas status "pending" baru setelah sinkron berikutnya sudah memuat data dari server
      if (refreshAfter) {
        await refresh();
        settle?.call();
      } else {
        settle?.call();
      }
    });
  }

  Future<String?>? _refreshing;
  bool _refreshAgain = false;
  Timer? _debounce;

  /// Sinkron ulang dari server. Kembalian: pesan galat atau null.
  Future<String?> refresh() {
    if (!isLoggedIn) return Future.value('Belum masuk');
    if (_refreshing != null) { _refreshAgain = true; return _refreshing!; }
    final f = _load().then((_) => null as String?, onError: (Object e) => friendly(e)).whenComplete(() {
      _refreshing = null;
      if (_refreshAgain) { _refreshAgain = false; refresh(); }
    });
    _refreshing = f;
    return f;
  }

  /// Dipanggil Realtime: kumpulkan perubahan beruntun jadi satu sinkron.
  void _scheduleRefresh() { _debounce?.cancel(); _debounce = Timer(const Duration(milliseconds: 400), refresh); }

  void startRealtime() {
    if (_realtime != null || !isLoggedIn) return;
    var ch = _db.channel('realtime:secondhand');
    for (final t in const ['messages', 'conversations', 'orders', 'notifications', 'listings']) {
      ch = ch.onPostgresChanges(event: PostgresChangeEvent.all, schema: 'public', table: t, callback: (_) => _scheduleRefresh());
    }
    _realtime = ch..subscribe();
  }
  void stopRealtime() { final r = _realtime; _realtime = null; if (r != null) _db.removeChannel(r); }

  Future<void> _load() async {
    final me = ME;
    Future<List<Map<String, dynamic>>> q(PostgrestTransformBuilder<List<Map<String, dynamic>>> b) => b;
    final r = await Future.wait([
      q(_db.from('profiles').select()),                                                                   // 0
      q(_db.from('listings').select().order('created_at', ascending: false).limit(1000)),                 // 1
      q(_db.from('likes').select('user_id,listing_id')),                                                  // 2
      q(_db.from('follows').select('follower,following')),                                                // 3
      q(_db.from('user_events').select('listing_id,type,source,created_at').eq('user_id', me).order('created_at', ascending: false).limit(500)), // 4
      q(_db.from('conversations').select()),                                                              // 5
      q(_db.from('messages').select().order('created_at', ascending: false).limit(3000)),                 // 6 (terbaru dulu; dibalik per percakapan)
      q(_db.from('orders').select().order('created_at', ascending: false)),                               // 7
      q(_db.from('wallet_transactions').select().eq('user_id', me)),                                      // 8
      q(_db.from('withdrawals').select().order('created_at', ascending: false)),                          // 9
      q(_db.from('reviews').select().order('created_at', ascending: false)),                              // 10
      q(_db.from('reports').select().order('created_at', ascending: false)),                              // 11
      q(_db.from('notifications').select().eq('user_id', me).order('created_at', ascending: false).limit(50)), // 12
      q(_db.from('collection_follows').select('collection_id')),                                          // 13
      q(_db.from('app_config').select()),                                                                 // 14
      q(_db.from('profiles_private').select().eq('id', me)),                                              // 15
      q(_db.from('custom_categories').select('name').order('name', ascending: true)),                                      // 16
    ]);
    DateTime ts(Object? s) => s is String ? DateTime.parse(s).toLocal() : DateTime.now();
    List<String> strs(Object? a) => a is List ? [for (final x in a) '$x'] : const [];
    double dbl(Object? v) => v is num ? v.toDouble() : 0;

    final users = <String, User>{};
    final interests = <String, Set<String>>{};
    for (final o in r[0]) {
      final u = User(o['id'], o['username'] ?? '', o['name'] ?? '', o['bio'] ?? '', o['campus'] ?? '', (o['shade'] as num?)?.toInt() ?? 0,
          role: o['role'] ?? 'user', lat: dbl(o['lat']), lng: dbl(o['lng']), avatar: o['avatar'],
          vacation: o['vacation'] == true, verified: o['verified'] == true);
      users[u.id] = u;
      interests[u.id] = strs(o['interests']).toSet();
    }
    for (final o in r[15]) {
      final m = users[me];
      if (m == null) continue;
      if (o['bank_name'] != null) { m.bankName = o['bank_name']; m.bankNo = o['bank_no']; }
      m.phone = o['phone'];
    }
    final listings = <String, Listing>{};
    final likeCounts = <String, int>{};
    for (final o in r[1]) {
      final photosRaw = o['photos'];
      final l = Listing(
        id: o['id'], sellerId: o['seller_id'], category: Kategori.parse(o['category']), title: o['title'] ?? '',
        description: o['description'] ?? '', price: (o['price'] as num).toInt(), negotiable: o['negotiable'] ?? true,
        handover: Handover.parse(o['handover']), location: o['location'] ?? '', status: ListingStatus.parse(o['status']),
        defects: [
          for (final d in (o['defects'] as List? ?? []))
            if (d is Map) Defect('${d['type'] ?? ''}', Severity.parse(d['severity'] as String?), '${d['aiNote'] ?? ''}', d['photoUri'] as String?),
        ],
        isNew: o['is_new'] == true, tags: strs(o['tags']), createdAt: ts(o['created_at']), size: o['size'],
        photos: photosRaw is Map ? {for (final e in photosRaw.entries) '${e.key}': '${e.value}'} : {},
        aiFlags: strs(o['ai_flags']), fixReason: o['fix_reason'], scoreOverride: (o['score_override'] as num?)?.toInt(),
        shade: (o['shade'] as num?)?.toInt() ?? 0, brand: o['brand'] ?? '', originalPrice: (o['original_price'] as num?)?.toInt(),
        photoRes: strs(o['photo_res']), dept: o['dept'] ?? '', group: o['grp'] ?? '', sub: o['sub'] ?? '',
        categories: strs(o['categories']),
      );
      listings[l.id] = l;
      likeCounts[l.id] = (o['like_base'] as num?)?.toInt() ?? 0;
    }
    final likes = <String>{};
    for (final o in r[2]) {
      final lid = o['listing_id'] as String;
      if (o['user_id'] == me) { likes.add(lid); } else { likeCounts[lid] = (likeCounts[lid] ?? 0) + 1; }
    }
    final follows = {for (final o in r[3]) (o['follower'] as String, o['following'] as String)};
    final events = <UserEvent>[];
    for (final o in r[4]) {
      final t = EventType.values.where((e) => e.name == o['type']);
      if (t.isEmpty) continue;
      events.add(UserEvent(o['listing_id'], t.first, Source.values.firstWhere((s) => s.name == o['source'], orElse: () => Source.LAINNYA), ts(o['created_at'])));
    }
    final byConv = <String, List<Message>>{};
    for (final o in r[6]) {
      final m = Message(o['id'], o['sender_id'] ?? 'system', o['body'] ?? '',
          type: MsgType.values.firstWhere((t) => t.name == o['type'], orElse: () => MsgType.TEXT),
          amount: (o['amount'] as num?)?.toInt() ?? 0,
          offerStatus: OfferStatus.values.where((s) => s.name == o['offer_status']).firstOrNull,
          time: ts(o['created_at']));
      (byConv[o['conversation_id'] as String] ??= []).add(m);
    }
    // order() di supabase-dart defaultnya menurun; layar chat butuh urutan lama → baru
    byConv.updateAll((_, v) => v.reversed.toList());
    final convs = <Conversation>[];
    for (final o in r[5]) {
      final c = Conversation(o['id'], o['listing_id'], o['buyer_id'], o['seller_id'], messages: byConv[o['id']] ?? []);
      c.unread = c.buyerId == me ? o['unread_buyer'] == true : o['unread_seller'] == true;
      if (listings.containsKey(c.listingId)) convs.add(c);
    }
    final orders = <Order>[];
    for (final o in r[7]) {
      final st = OrderStatus.tryParse(o['status']);
      if (st == null || !listings.containsKey(o['listing_id'])) continue;
      orders.add(Order(o['id'], o['listing_id'], o['buyer_id'], o['seller_id'], (o['price'] as num).toInt(),
          (o['fee'] as num?)?.toInt() ?? serviceFee, Handover.parse(o['handover']), o['pay_method'] ?? '', o['address'] ?? '', st,
          createdAt: ts(o['created_at']), courier: o['courier'], tracking: o['tracking'], complaint: o['complaint'],
          buyerReviewed: o['buyer_reviewed'] == true, sellerReviewed: o['seller_reviewed'] == true,
          history: [
            for (final h in (o['history'] as List? ?? []))
              if (h is Map && OrderStatus.tryParse(h['status'] as String?) != null) (OrderStatus.tryParse(h['status'] as String?)!, ts(h['at'])),
          ],
          no: (o['no'] as num?)?.toInt() ?? 0));
    }
    final wallet = [for (final o in r[8]) WalletTx(o['id'], o['user_id'], o['credit'] == true, (o['amount'] as num).toInt(), o['note'] ?? '', ts(o['created_at']))];
    final wds = [
      for (final o in r[9])
        Withdrawal(o['id'], o['user_id'], (o['amount'] as num).toInt(), o['bank'] ?? '', o['account_name'] ?? '', o['account_no'] ?? '',
            transferred: o['transferred'] == true, time: ts(o['created_at'])),
    ];
    final reviews = [
      for (final o in r[10])
        Review(o['order_id'] ?? '', o['reviewer_id'], o['reviewee_id'], (o['rating'] as num).toInt(), o['comment'] ?? '', ts(o['created_at'])),
    ];
    final reports = [for (final o in r[11]) Report(o['id'], o['reporter_id'], o['listing_id'], o['user_id'], o['reason'] ?? '', resolved: o['resolved'] == true)];
    final notifs = [for (final o in r[12]) Notif(o['title'] ?? '', o['body'] ?? '', ts(o['created_at']))];

    // pasang utuh
    _users = users; _listings = listings; _likes = likes; _likeCounts = likeCounts; _follows = follows; _events = events;
    _conversations = convs; _orders = orders; _wallet = wallet; _withdrawals = wds; _reviews = reviews; _reports = reports;
    _notifs = notifs; _followedCollections = {for (final o in r[13]) o['collection_id'] as String};
    _config = {for (final o in r[14]) '${o['key']}': '${o['value']}'};
    _userInterests = interests;
    _customCategories = [for (final o in r[16]) o['name'] as String];
    for (final l in _pendingListings.values) { _listings.putIfAbsent(l.id, () => l); }
    for (final c in _pendingConvs.values) { if (!_conversations.any((x) => x.id == c.id)) _conversations.add(c); }
    for (final o in _pendingOrders.values) { if (!_orders.any((x) => x.id == o.id)) _orders.add(o); }
    for (final (cid, m) in _pendingMsgs.values) {
      final c = findConversation(cid);
      if (c != null && !c.messages.any((x) => x.id == m.id)) c.messages.add(m);
    }
    _recomputeTaste();
    loaded = true;
    _changed();
  }

  // ---------------------------------------------------------------- util
  static final _rnd = math.Random.secure();
  static String _uuid() {
    final b = List<int>.generate(16, (_) => _rnd.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40; b[8] = (b[8] & 0x3f) | 0x80;
    String h(int i) => b[i].toRadixString(16).padLeft(2, '0');
    final s = List.generate(16, h).join();
    return '${s.substring(0, 8)}-${s.substring(8, 12)}-${s.substring(12, 16)}-${s.substring(16, 20)}-${s.substring(20)}';
  }

  /// Pesan galat ramah (padanan `Supa.errorMessage`).
  static String friendly(Object e) {
    String raw;
    if (e is AppError) return e.message;
    // error jaringan bisa datang terbungkus (mis. AuthRetryableFetchException berisi HandshakeException)
    final s = '$e${e is AuthException ? e.message : ''}';
    if (e is SocketException || e is TimeoutException || e is AuthRetryableFetchException ||
        const ['SocketException', 'ClientException', 'HandshakeException', 'TlsException', 'Failed host lookup', 'Connection closed', 'Connection reset']
            .any(s.contains)) {
      return 'Tidak ada koneksi internet. Coba lagi.';
    }
    if (e is AuthException) {
      raw = e.message;
    } else if (e is PostgrestException) {
      raw = e.message;
    } else if (e is StorageException) {
      raw = e.message;
    } else if (e is SocketException || e.toString().contains('SocketException') || e.toString().contains('ClientException')) {
      return 'Tidak ada koneksi internet. Coba lagi.';
    } else {
      raw = e.toString();
    }
    final l = raw.toLowerCase();
    if (l.contains('invalid login credentials')) return 'Email atau password salah.';
    if (l.contains('already registered')) return 'Email ini sudah terdaftar. Silakan masuk.';
    if (l.contains('email not confirmed')) return 'Email belum diverifikasi.';
    if (l.contains('rate limit')) return 'Terlalu banyak percobaan. Tunggu sebentar.';
    if (l.contains('password should be')) return 'Password minimal 6 karakter.';
    if (l.contains('jwt')) return 'Sesi berakhir, silakan masuk lagi.';
    if (l.contains('profiles_username_key') || (l.contains('duplicate key') && l.contains('username'))) return 'Username sudah dipakai.';
    if (l.contains('custom_categories_name_ci')) return 'Kategori itu sudah ada.';
    return raw;
  }
}
