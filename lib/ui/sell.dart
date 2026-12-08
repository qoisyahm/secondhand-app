import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../core/tokens.dart';
import '../core/ui.dart';
import '../data/models.dart';
import 'common.dart';

/// Pilih satu foto (Photo Picker Android / galeri iOS), sudah diperkecil ke sisi terpanjang [max] px, JPEG 82%.
Future<String?> pickPhoto({double max = 1280}) async {
  final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: max, maxHeight: max, imageQuality: 82);
  return x?.path;
}

/// Layar 7: form Jual (J1). Dipakai juga untuk Edit (J2).
class SellScreen extends StatefulWidget {
  final String? editId;
  const SellScreen({super.key, this.editId});
  @override
  State<SellScreen> createState() => _SellScreenState();
}

class _SellScreenState extends State<SellScreen> {
  bool _sent = false;
  static const maxPhotos = 10;
  Kategori category = Kategori.HOBI; // jenis umum sampai penjual memilih kategori
  final photos = <String, String>{}; // slot → path/URL
  final defects = <Defect>[];
  bool isNew = false, nego = true, locked = false;
  Handover handover = Handover.KEDUANYA;
  /// Kategori terpilih (bawaan + buatan penjual), urut sesuai urutan dipilih.
  final selected = <String>{};
  int lastScore = 98, _slotsKey = 0;
  String? popSlot;
  String? _titleErr, _priceErr;

  final _title = TextEditingController(), _desc = TextEditingController(), _price = TextEditingController(),
      _size = TextEditingController(), _location = TextEditingController(), _custom = TextEditingController();
  final _scroll = ScrollController();
  final _submitShake = GlobalKey<ShakeState>(), _titleShake = GlobalKey<ShakeState>(), _priceShake = GlobalKey<ShakeState>(),
      _customShake = GlobalKey<ShakeState>(), _slotsKeyG = GlobalKey(), _titleKey = GlobalKey(), _priceKey = GlobalKey(), _catKey = GlobalKey();
  final _slotShakes = <String, GlobalKey<ShakeState>>{};

  @override
  void initState() {
    super.initState();
    final l = widget.editId == null ? null : repo.findListing(widget.editId!);
    if (l == null) {
      // sengaja tidak ada kategori terpilih: dulu Fashion terpilih diam-diam dan slot foto ikut Fashion
      _location.text = repo.me().campus;
    } else {
      category = l.category; photos.addAll(l.photos); defects.addAll(l.defects); isNew = l.isNew;
      selected..add(l.category.label)..addAll(l.categories);
      locked = true;
      _title.text = l.title; _desc.text = l.description; _price.text = ribuan(l.price); _size.text = l.size ?? '';
      nego = l.negotiable; _location.text = l.location; handover = l.handover;
    }
    lastScore = _score;
    _orig = (_title.text, parseRupiah(_price.text), _desc.text, photos.length, defects.length);
  }

  int get _score => Condition.score(defects, isNew);
  bool get _dirty => widget.editId != null
      ? _title.text != _orig.$1 || parseRupiah(_price.text) != _orig.$2 || _desc.text != _orig.$3 || photos.length != _orig.$4 || defects.length != _orig.$5
      : photos.isNotEmpty || defects.isNotEmpty || selected.isNotEmpty ||
          [_title, _desc, _price, _size].any((t) => t.text.trim().isNotEmpty);
  (String, int, String, int, int) _orig = ('', 0, '', 0, 0);
  List<String> get _missing => [for (final s in category.slots) if (!photos.containsKey(s)) s];
  int get _photoCount => photos.length + defects.where((d) => d.photoUri != null).length;

  /// Kategori bawaan pertama yang dipilih menentukan slot foto & daftar minus; tanpa itu → "Hobi & praktikum" (umum).
  Kategori _primary() {
    if (locked) return category;
    for (final n in selected) { for (final k in Kategori.values) { if (k.label == n) return k; } }
    return Kategori.HOBI;
  }

  void _toggleCategory(String name, bool on) {
    if (!on && selected.length == 1 && selected.contains(name)) { thud(); return; }
    setState(() {
      if (on) { selected.add(name); } else { selected.remove(name); }
      final p = _primary();
      if (p != category) {
        category = p;
        photos.removeWhere((k, _) => !p.slots.contains(k));
        defects.clear();
        _slotsKey++;
      }
    });
  }

  List<String> get _categoriesForSave => {category.label, ...selected}.toList();

  Future<void> _pick(String key) async {
    final isNewKey = !photos.containsKey(key) && !key.startsWith('minus:');
    if (isNewKey && _photoCount >= maxPhotos) { snack(context, 'Maksimal $maxPhotos foto'); return; }
    final path = await pickPhoto();
    if (path == null || !mounted) return;
    setState(() {
      if (key.startsWith('minus:')) {
        final type = key.substring(6);
        final i = defects.indexWhere((d) => d.type == type);
        if (i >= 0) defects[i] = defects[i].copyWith(photoUri: path);
      } else {
        photos[key] = path; popSlot = key;
      }
    });
  }

  void _toggleDefect(String type, bool on) {
    setState(() {
      if (on && !defects.any((d) => d.type.toLowerCase() == type.toLowerCase())) defects.add(Condition.assess(type));
      if (!on) defects.removeWhere((d) => d.type.toLowerCase() == type.toLowerCase());
    });
  }

  void _addCustom() {
    final t = _custom.text.trim();
    if (t.isEmpty) { _customShake.currentState?.shake(); return; }
    _toggleDefect(t, true);
    _custom.clear();
  }

  Future<void> _newCategory() async {
    final t = await promptText(context, 'Kategori baru',
        message: 'Contoh: Perlengkapan lab, Merchandise K-pop. Kategori baru bisa dipakai semua penjual.',
        hint: 'Nama kategori', ok: 'Tambah', maxLength: 24);
    if (t == null || !mounted) return;
    if (t.trim().length < 2) { snack(context, 'Minimal 2 huruf'); return; }
    final name = repo.createCategory(t);
    _toggleCategory(name, true);
    snack(context, 'Kategori "$name" ditambahkan');
  }

  void _scrollTo(GlobalKey k) {
    final ctx = k.currentContext;
    if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 300), alignment: 0.1);
  }

  Future<void> _submit() async {
    if (selected.isEmpty) {
      _submitShake.currentState?.shake(); _scrollTo(_catKey);
      snack(context, 'Pilih kategori barangnya dulu');
      return;
    }
    final missing = _missing;
    if (missing.isNotEmpty) {
      _submitShake.currentState?.shake();
      _scrollTo(_slotsKeyG);
      Future.delayed(const Duration(milliseconds: 320), () => _slotShakes[missing.first]?.currentState?.shake());
      return;
    }
    final title = _title.text.trim();
    final price = parseRupiah(_price.text);
    setState(() { _titleErr = null; _priceErr = null; });
    if (title.length < 5) { setState(() => _titleErr = 'Judul minimal 5 huruf'); _titleShake.currentState?.shake(); _scrollTo(_titleKey); return; }
    if (price < 1000) { setState(() => _priceErr = 'Isi harga (min. Rp1.000)'); _priceShake.currentState?.shake(); _scrollTo(_priceKey); return; }
    final desc = _desc.text.trim().isEmpty ? title : _desc.text.trim();
    final size = _size.text.trim().isEmpty ? null : _size.text.trim();
    final loc = _location.text.trim().isEmpty ? repo.me().campus : _location.text.trim();
    final nav = Navigator.of(context);
    if (widget.editId != null) {
      final reverify = repo.editListing(widget.editId!, title: title, description: desc, price: price, negotiable: nego, handover: handover,
          location: loc, size: size, defects: [...defects], isNew: isNew, photos: {...photos}, categories: _categoriesForSave);
      nav.pop();
      snack(context, reverify ? 'Perubahan dikirim untuk verifikasi ulang' : 'Perubahan disimpan');
      return;
    }
    final noPhoto = defects.where((d) => d.photoUri == null).toList();
    if (noPhoto.isNotEmpty) {
      final ok = await confirm(context, 'Minus belum difoto',
          '${noPhoto.map((d) => d.type).join(', ')} belum ada fotonya. Admin bisa minta perbaikan. Tetap kirim?', ok: 'Tetap kirim', cancel: 'Foto dulu');
      if (!ok || !mounted) return;
    }
    if (_sent) return; // ketukan ganda jangan bikin barang dobel
    _sent = true;
    repo.createListing(category: category, title: title, description: desc, price: price, negotiable: nego, handover: handover,
        location: loc, defects: [...defects], isNew: isNew, size: size, photos: {...photos}, categories: _categoriesForSave);
    nav.pop(true); // openSell yang pindah ke Profil & menampilkan "Terkirim!"
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final editing = widget.editId != null;
    final missing = _missing;
    final ready = missing.isEmpty && selected.isNotEmpty;
    final s = _score;
    final from = lastScore;
    lastScore = s;
    final filled = category.slots.where(photos.containsKey).length;

    Widget section(String t, {double top = 20}) => Padding(padding: EdgeInsets.only(top: top), child: Text(t, style: T.section(c.ink)));
    Widget caption(String t, {double top = 2}) => Padding(padding: EdgeInsets.only(top: top), child: Text(t, style: T.caption(c.steel)));

    return PopScope(
      // isian yang belum dikirim jangan hilang diam-diam (tombol Tutup atau Back)
      canPop: _sent || !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        if (await confirm(context, editing ? 'Buang perubahan?' : 'Buang isian?',
            editing ? 'Perubahan yang belum disimpan akan hilang.' : 'Foto dan isian barang ini belum dikirim dan akan hilang.',
            ok: 'Buang', cancel: 'Lanjut isi') && mounted) {
          setState(() => _sent = true);
          nav.pop();
        }
      },
      child: Scaffold(
      backgroundColor: c.white,
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          SizedBox(height: 56, child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(children: [
              IconBtn('close', label: 'Tutup', box: 44, onTap: () => Navigator.maybePop(context)),
              const SizedBox(width: 4),
              Text(editing ? 'Edit barang' : 'Jual barang', style: T.h1(c.ink)),
            ]),
          )),
          Expanded(
            child: SingleChildScrollView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(key: _catKey, padding: const EdgeInsets.only(top: 8), child: Text('Kategori', style: T.section(c.ink))),
                caption('Pilih satu atau lebih, seperti tag. Belum ada? Tap + buat kategori baru.'),
                const SizedBox(height: 6),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final name in {...repo.categoryNames(), ...selected})
                    ChoiceChipX(name, selected: selected.contains(name), enabled: !(locked && name == category.label),
                        onTap: () { tap(); _toggleCategory(name, !selected.contains(name)); }),
                  ChoiceChipX('Kategori baru', icon: 'plus', onTap: () { tap(); _newCategory(); }),
                ]),
                Padding(padding: const EdgeInsets.only(top: 4),
                    child: Text(selected.isEmpty ? 'Pilih kategori dulu supaya slot foto wajibnya sesuai.'
                        : 'Foto wajib mengikuti ${category.label}: ${category.slots.length} foto', style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: c.slate))),
                const SizedBox(height: 20),
                Row(key: _slotsKeyG, children: [
                  Expanded(child: Text('Foto wajib', style: T.section(c.ink))),
                  if (selected.isNotEmpty) PopIn(trigger: filled, onMount: false, child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(color: c.ink, borderRadius: BorderRadius.circular(99)),
                    child: Text('$filled/${category.slots.length}', style: T.label(c.volt, size: 12)),
                  )),
                ]),
                caption('Semua slot wajib diisi supaya admin bisa cek kondisi asli. Maks. 10 foto termasuk foto minus.'),
                const SizedBox(height: 8),
                // slot baru muncul setelah kategori dipilih, supaya foto yang sudah diisi tidak terbuang saat kategori berubah
                if (selected.isNotEmpty) GridView.count(
                  key: ValueKey(_slotsKey),
                  crossAxisCount: 3, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), padding: EdgeInsets.zero,
                  children: [
                    for (var i = 0; i < category.slots.length; i++)
                      FallIn(index: i, child: _slot(category.slots[i])),
                  ],
                ),
                section('Detail'),
                const SizedBox(height: 8),
                Shake(key: _titleShake, child: TextField(key: _titleKey, controller: _title, maxLength: 60, textCapitalization: TextCapitalization.sentences,
                    // error hilang begitu isiannya sudah benar, tidak menunggu tombol kirim
                    onChanged: (v) { if (_titleErr != null && v.trim().length >= 5) setState(() => _titleErr = null); },
                    decoration: InputDecoration(labelText: 'Judul (mis. Hoodie oversize abu)', errorText: _titleErr))),
                const SizedBox(height: 4),
                TextField(controller: _desc, maxLength: 500, minLines: 3, maxLines: 8, textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(labelText: 'Deskripsi: bahan, ukuran, alasan jual', alignLabelWithHint: true)),
                const SizedBox(height: 4),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(flex: 3, child: Shake(key: _priceShake, child: TextField(key: _priceKey, controller: _price, keyboardType: TextInputType.number,
                      inputFormatters: [RupiahInput()],
                      onChanged: (v) { if (_priceErr != null && parseRupiah(v) >= 1000) setState(() => _priceErr = null); },
                      style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w700, fontSize: 16, color: c.ink),
                      decoration: InputDecoration(labelText: 'Harga', prefixText: 'Rp ', errorText: _priceErr)))),
                  const SizedBox(width: 8),
                  Expanded(flex: 2, child: TextField(controller: _size, textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(labelText: 'Ukuran'))),
                ]),
                const SizedBox(height: 8),
                InkWell(
                  onTap: () { tap(); setState(() => nego = !nego); },
                  child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(children: [
                    Expanded(child: Text('Bisa nego', style: T.label(c.ink, size: 14))),
                    Switch(value: nego, onChanged: (v) { tap(); setState(() => nego = v); }),
                  ])),
                ),
                caption('Serah terima', top: 8),
                const SizedBox(height: 6),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final h in Handover.values) ChoiceChipX(h.label, selected: h == handover, onTap: () { tap(); setState(() => handover = h); }),
                ]),
                const SizedBox(height: 12),
                TextField(controller: _location, textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(labelText: 'Lokasi / titik COD',
                        prefixIcon: Padding(padding: const EdgeInsets.all(12), child: Ic('pin', size: 22, color: c.steel)))),
                // Minus & skor kondisi AI
                section('Minus barang', top: 24),
                caption('Centang semua minus dan foto masing-masing. AI menilai tingkatnya, skor dihitung otomatis. Jujur = cepat lolos verifikasi.'),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final t in category.defectOptions)
                    ChoiceChipX(t, selected: defects.any((d) => d.type.toLowerCase() == t.toLowerCase()), onTap: () {
                      tap(); _toggleDefect(t, !defects.any((d) => d.type.toLowerCase() == t.toLowerCase()));
                    }),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: Shake(key: _customShake, child: TextField(controller: _custom, textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.done, onSubmitted: (_) => _addCustom(),
                      decoration: const InputDecoration(labelText: 'Minus lain (tulis sendiri)')))),
                  const SizedBox(width: 8),
                  Btn('Tambah', small: true, onTap: _addCustom),
                ]),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  child: Column(children: [for (final d in defects) _defectRow(d)]),
                ),
                const SizedBox(height: 8),
                InkWell(
                  onTap: () { tap(); setState(() => isNew = !isNew); },
                  child: Row(children: [
                    Checkbox(value: isNew, onChanged: (v) { tap(); setState(() => isNew = v ?? false); }),
                    Expanded(child: Text('Baru, label masih ada (dicek admin)', style: TextStyle(fontFamily: 'Inter', fontSize: 14, color: c.ink))),
                  ]),
                ),
                const SizedBox(height: 8),
                // kartu skor gelap: angka berjalan + kartu berdenyut kecil saat skor berubah
                TweenAnimationBuilder<double>(
                  key: ValueKey('pulse$s'),
                  tween: Tween(begin: s != from ? 1.02 : 1, end: 1), duration: const Duration(milliseconds: 300),
                  builder: (_, k, child) => Transform.scale(scale: k, child: child),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: c.ink, borderRadius: BorderRadius.circular(16)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        CountUp(s, from: from, ms: 500, format: (v) => '$v%',
                            style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w700, fontSize: 40, height: 1, color: c.volt)),
                        const SizedBox(width: 12),
                        Expanded(child: Padding(padding: const EdgeInsets.only(bottom: 4), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(Condition.label(s), style: T.title(c.white, size: 16)),
                          Text('Skor dari AI · ubah lewat daftar minus', style: TextStyle(fontFamily: 'Inter', fontSize: 11, color: c.steel)),
                        ]))),
                      ]),
                      const SizedBox(height: 12),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: from / 100, end: s / 100), duration: const Duration(milliseconds: 400),
                        builder: (_, v, __) => ClipRRect(borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(value: v, minHeight: 6, color: c.volt, backgroundColor: c.slate)),
                      ),
                      const SizedBox(height: 8),
                      for (final (n, cut) in Condition.breakdown(defects, isNew))
                        Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Row(children: [
                          Expanded(child: Text(n, style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: c.white))),
                          Text(cut == 0 ? '—' : '$cut%', style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w700, fontSize: 13, color: c.fog)),
                        ])),
                    ]),
                  ),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Ic('shield', size: 20, color: c.steel),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Setiap barang dicek admin dulu sebelum tayang (maks. 24 jam). Barang terlarang: obat, senjata, akun digital, joki tugas.',
                      style: T.caption(c.steel))),
                ]),
              ]),
            ),
          ),
          Container(
            decoration: BoxDecoration(color: c.white, boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 8, offset: const Offset(0, -2))]),
            padding: EdgeInsets.fromLTRB(12, 12, 12, 12 + MediaQuery.paddingOf(context).bottom),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(selected.isEmpty ? 'Pilih kategori dulu' : ready ? 'Semua foto wajib lengkap' : 'Lengkapi foto: ${missing.join(', ')}',
                  textAlign: TextAlign.center, style: T.caption(c.steel))),
              Shake(key: _submitShake, child: AnimatedOpacity(
                opacity: ready ? 1 : 0.45, duration: const Duration(milliseconds: 150),
                child: Btn(editing ? 'Simpan perubahan' : 'Kirim untuk verifikasi', onTap: _submit),
              )),
            ]),
          ),
        ]),
      ),
    ));
  }

  Widget _slot(String slot) {
    final c = context.c;
    final src = photos[slot];
    final key = _slotShakes.putIfAbsent(slot, () => GlobalKey<ShakeState>());
    final box = Padding(
      padding: const EdgeInsets.all(4),
      child: Pressable(
        scale: 0.94,
        onTap: () => _pick(slot),
        child: Semantics(
          button: true, label: src == null ? 'Tambah foto $slot' : 'Ganti foto $slot',
          child: CustomPaint(
            foregroundPainter: src == null ? DashedRRect(c.fog) : null,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Container(
                color: c.paper,
                child: src == null
                    ? Padding(
                        padding: const EdgeInsets.all(6),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Ic('camera', size: 24, color: c.steel),
                          const SizedBox(height: 4),
                          Text(slot, textAlign: TextAlign.center, maxLines: 2, style: T.label(c.slate, size: 11)),
                        ]),
                      )
                    : Stack(fit: StackFit.expand, children: [
                        Photo(src, cacheWidth: 150),
                        Positioned(left: 5, bottom: 5, child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(color: K.scrimPill, borderRadius: BorderRadius.circular(99)),
                          child: Text(slot, style: const TextStyle(fontFamily: 'Inter', fontSize: 10, color: K.white)),
                        )),
                        Positioned(right: 5, top: 5, child: Container(
                          width: 20, height: 20, padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(color: c.volt, shape: BoxShape.circle),
                          child: Ic('check', size: 14, color: c.ink),
                        )),
                      ]),
              ),
            ),
          ),
        ),
      ),
    );
    return Shake(key: key, child: popSlot == slot ? PopIn(trigger: src, child: box) : box);
  }

  Widget _defectRow(Defect d) {
    final c = context.c;
    return Container(
      margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: c.white, border: Border.all(color: c.mist), borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        Pressable(
          onTap: () => _pick('minus:${d.type}'),
          child: CustomPaint(
            foregroundPainter: d.photoUri == null ? DashedRRect(c.fog) : null,
            child: ClipRRect(borderRadius: BorderRadius.circular(14), child: Container(
              width: 52, height: 52, color: c.paper, alignment: Alignment.center,
              child: d.photoUri == null ? Ic('camera', size: 22, color: c.ink) : Photo(d.photoUri, cacheWidth: 60),
            )),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Flexible(child: Text(d.type, style: T.title(c.ink, size: 14))),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: c.ink, borderRadius: BorderRadius.circular(99)),
              child: Text('${d.severity.label} · −${d.severity.deduction}%', style: T.label(c.volt, size: 10)),
            ),
          ]),
          const SizedBox(height: 2),
          Text(d.photoUri == null ? 'Tap kotak untuk foto minusnya' : 'AI: ${d.aiNote}', style: T.caption(c.steel)),
        ])),
        IconBtn('close', label: 'Hapus minus', box: 32, size: 20, color: c.steel, onTap: () => _toggleDefect(d.type, false)),
      ]),
    );
  }
}

/// Garis putus-putus bersudut (bg_slot: 1.5dp, dash 6, gap 4, radius 14).
class DashedRRect extends CustomPainter {
  final Color color;
  DashedRRect(this.color);
  @override
  void paint(Canvas c, Size s) {
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(14)).deflate(0.75));
    final p = Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 1.5;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 10) { c.drawPath(m.extractPath(d, d + 6), p); }
    }
  }
  @override
  bool shouldRepaint(DashedRRect o) => o.color != color;
}
