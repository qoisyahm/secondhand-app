import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../core/tokens.dart';
import '../core/ui.dart';
import '../data/models.dart';
import 'common.dart';
import 'location.dart';
import 'nav.dart';
import 'shell.dart';

const privacyText = 'Secondhand mengumpulkan data akun (email, nama, foto profil, kampus/kota), foto dan deskripsi barang, lokasi serah terima, '
    'riwayat pesanan, dan data pembayaran yang diproses Midtrans.\n\nAktivitas kamu di aplikasi (barang yang dilihat, dicari, di-like, ditawar, dibeli) '
    'dicatat untuk menyusun beranda Untukmu.\n\nFoto dan teks barang dikirim ke Gemini API (Google) untuk memberi tag gaya dan menilai minus. '
    'Di free tier, Google dapat memakai data yang dikirim untuk meningkatkan produknya.\n\nBarang terlarang: obat-obatan, senjata, akun digital, '
    'joki tugas, barang curian.\n\nKamu bisa menghapus akun kapan saja dari Pengaturan.';

/// Layar pembuka selalu gelap (warna tetap K), tidak ikut tema.
class StartTheme extends StatelessWidget {
  final Widget child;
  const StartTheme({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Theme(
        data: buildStartTheme(),
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent, systemNavigationBarColor: K.ink),
          child: Scaffold(backgroundColor: K.ink, body: child),
        ),
      );
}

void goMain(BuildContext context) =>
    Navigator.of(context).pushAndRemoveUntil(FadeRoute(const MainShell()), (_) => false);

void goStart(BuildContext context, Widget page) =>
    Navigator.of(context).pushAndRemoveUntil(FadeRoute(page), (_) => false);

// ---------------------------------------------------------------- splash (layar 1)
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  // wordmark meluncur dari kiri, garis volt "menyapu" dari kanan
  late final _logo = AnimationController(vsync: this, duration: const Duration(milliseconds: 520))..forward();
  late final _stripe = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 300), () { if (mounted) _stripe.forward(); });
    Future.delayed(const Duration(milliseconds: 1300), _route);
  }

  @override
  void dispose() { _logo.dispose(); _stripe.dispose(); super.dispose(); }

  Future<void> _route() async {
    if (!mounted) return;
    if (!repo.isLoggedIn) { goStart(context, const OnboardingScreen()); return; }
    final err = await repo.refresh();
    if (!mounted) return;
    if (err == null) {
      if (repo.hasInterests || repo.isAdmin) { goMain(context); } else { goStart(context, const InterestsScreen()); }
      return;
    }
    final retry = await showDialog<bool>(
      context: context, barrierDismissible: false,
      builder: (ctx) => Theme(data: buildStartTheme(), child: AlertDialog(
        title: const Text('Gagal memuat'), content: Text(err),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keluar')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Coba lagi')),
        ],
      )),
    );
    if (!mounted) return;
    if (retry == true) { _route(); } else { await repo.logout(); if (mounted) goStart(context, const OnboardingScreen()); }
  }

  @override
  Widget build(BuildContext context) => StartTheme(
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.center, children: [
            AnimatedBuilder(
              animation: _logo,
              builder: (_, child) {
                final v = Curves.easeOutCubic.transform(_logo.value);
                return Opacity(opacity: _logo.value, child: Transform.translate(offset: Offset(-60 * (1 - v), 0), child: child));
              },
              child: Image.asset('assets/photos/logo_light.png', width: 220, semanticLabel: 'Secondhand'),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: 220,
              child: Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: 0),
                  child: Transform.rotate(
                    angle: -4 * math.pi / 180,
                    child: ScaleTransition(
                      scale: _stripe, alignment: Alignment.centerRight,
                      child: Container(width: 140, height: 6, color: K.volt),
                    ),
                  ),
                ),
              ),
            ),
          ]),
        ),
      );
}

// ---------------------------------------------------------------- onboarding (layar 2)
class _Slide {
  final String a, b, badge, title, body;
  const _Slide(this.a, this.b, this.badge, this.title, this.body);
}

const _slides = [
  _Slide('p_jersey_red', 'p_snk_white', '98% · Seperti baru', 'Barang unik\nanak kampus',
      'Sneakers, jersey, gaming gear sampai rice cooker. Semua dari sesama mahasiswa di sekitar kampusmu.'),
  _Slide('b_sell', 'p_denim_jacket', 'Gratis pasang', 'Cuan dari\nlemarimu',
      'Foto, centang minusnya, AI hitung skor kondisi. Barangmu muncul di beranda orang yang seleranya cocok.'),
  _Slide('p_camera_canon', 'p_bag_brown', 'Rekber · COD kampus', 'Bayar aman,\nterima dulu',
      'Uangmu ditahan Secondhand sampai barang kamu terima. Tiap barang dicek admin sebelum tayang.'),
];

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pager = PageController();
  int _page = 0;

  @override
  void dispose() { _pager.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => StartTheme(
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(children: [
                Image.asset('assets/photos/logo_light.png', width: 96, semanticLabel: 'Secondhand'),
                const Spacer(),
                Pressable(
                  onTap: () => _pager.animateToPage(_slides.length - 1, duration: const Duration(milliseconds: 350), curve: Curves.easeOut),
                  child: const Padding(padding: EdgeInsets.all(8), child: Text('Lewati', style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, color: K.fog, fontSize: 14))),
                ),
              ]),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pager,
                itemCount: _slides.length,
                onPageChanged: (p) => setState(() => _page = p),
                itemBuilder: (_, i) => _SlideView(_slides[i], active: i == _page),
              ),
            ),
            // dot aktif memanjang jadi pil
            Row(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < _slides.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  width: i == _page ? 26 : 8, height: 8, margin: const EdgeInsets.only(right: 6),
                  decoration: BoxDecoration(color: i == _page ? K.white : const Color(0xFF4B5563), borderRadius: BorderRadius.circular(99)),
                ),
            ]),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: SizedBox(width: double.infinity, child: Btn(_page == _slides.length - 1 ? 'Daftar sekarang' : 'Lanjut', brand: true, onTap: () {
                tap();
                if (_page < _slides.length - 1) {
                  _pager.nextPage(duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
                } else {
                  push(context, const RegisterScreen());
                }
              })),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: TextButton(
                onPressed: () => push(context, const LoginScreen()),
                child: const Text('Sudah punya akun? Masuk', style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, color: K.white, fontSize: 15)),
              ),
            ),
          ]),
        ),
      );
}

class _SlideView extends StatelessWidget {
  final _Slide s;
  final bool active;
  const _SlideView(this.s, {required this.active});

  Widget _tile(String photo, double size, double deg) => Transform.rotate(
        angle: deg * math.pi / 180,
        child: Container(
          width: size, height: size,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(16),
              boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 12, offset: Offset(0, 4))]),
          child: ClipRRect(borderRadius: BorderRadius.circular(16), child: Photo(photo, cacheWidth: 200)),
        ),
      );

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: LayoutBuilder(builder: (_, cs) {
              final cx = cs.maxWidth / 2, cy = cs.maxHeight / 2;
              // ViewGroup Android memotong anak di batas padding (clipToPadding) — samakan.
              return ClipRect(child: Stack(clipBehavior: Clip.none, children: [
                // posisi sama dengan layout_gravity=center + margin di item_onboarding.xml
                // (FrameLayout menggeser anak sebesar margin PENUH: left = tengah + marginStart − marginEnd)
                Positioned(left: cx - 85 - 90, top: cy - 85 - 70, child: PopIn(trigger: active, onMount: active, child: _tile(s.a, 170, -8))),
                Positioned(left: cx - 75 + 110, top: cy - 75 + 40, child: PopIn(trigger: active, onMount: active, delayMs: 90, child: _tile(s.b, 150, 7))),
                Positioned(left: cx - 72 + 40, top: cy - 16 + 150, child: PopIn(trigger: active, onMount: active, delayMs: 180, child: Transform.rotate(
                  angle: -4 * math.pi / 180,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: K.volt, borderRadius: BorderRadius.circular(10)),
                    child: Text(s.badge, style: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w700, fontSize: 14, color: K.ink)),
                  ),
                ))),
              ]));
            }),
          ),
          Text(s.title, style: T.display(K.white)),
          const SizedBox(height: 12),
          Text(s.body, style: const TextStyle(fontFamily: 'Inter', fontSize: 15, color: K.fog, height: 1.45)),
        ]),
      );
}

// ---------------------------------------------------------------- masuk (layar 3)
/// Masuk. Akun admin masuk lewat form yang sama lalu diarahkan ke aplikasi admin.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController(), _pass = TextEditingController();
  final _emailShake = GlobalKey<ShakeState>(), _passShake = GlobalKey<ShakeState>();
  String? _emailErr, _passErr;
  bool _busy = false, _hide = true;

  Future<void> _submit() async {
    final email = _email.text.trim(), pass = _pass.text;
    setState(() { _emailErr = null; _passErr = null; });
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) { setState(() => _emailErr = 'Email belum valid'); _emailShake.currentState?.shake(); return; }
    if (pass.isEmpty) { setState(() => _passErr = 'Isi kata sandi'); _passShake.currentState?.shake(); return; }
    setState(() => _busy = true);
    final err = await repo.signIn(email, pass);
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) { setState(() => _passErr = err); _passShake.currentState?.shake(); return; }
    if (repo.hasInterests || repo.isAdmin) { goMain(context); } else { goStart(context, const InterestsScreen()); }
  }

  @override
  Widget build(BuildContext context) => StartTheme(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const SizedBox(height: 36),
              Align(alignment: Alignment.centerRight, child: RiseIn(dy: -16, child: Image.asset('assets/photos/logo_light.png', width: 200, semanticLabel: 'Secondhand'))),
              const SizedBox(height: 10),
              Align(alignment: Alignment.centerRight, child: Transform.rotate(angle: -4 * math.pi / 180, child: Container(width: 110, height: 5, color: K.volt))),
              const SizedBox(height: 48),
              Text('Masuk dulu, bro.', style: T.h1(K.white)),
              const SizedBox(height: 6),
              const Text('Satu akun buat beli dan jual. Kayak sosmed, tapi isinya cuan.', style: TextStyle(fontFamily: 'Inter', color: K.fog, fontSize: 14)),
              const SizedBox(height: 28),
              Shake(key: _emailShake, child: TextField(
                controller: _email, keyboardType: TextInputType.emailAddress, autofillHints: const [AutofillHints.email],
                style: const TextStyle(color: K.white, fontSize: 16), textInputAction: TextInputAction.next,
                decoration: InputDecoration(labelText: 'Email', errorText: _emailErr),
              )),
              const SizedBox(height: 12),
              Shake(key: _passShake, child: TextField(
                controller: _pass, obscureText: _hide, autofillHints: const [AutofillHints.password],
                style: const TextStyle(color: K.white, fontSize: 16), onSubmitted: (_) => _submit(),
                decoration: InputDecoration(labelText: 'Kata sandi', errorText: _passErr,
                    suffixIcon: IconButton(onPressed: () => setState(() => _hide = !_hide), tooltip: _hide ? 'Tampilkan' : 'Sembunyikan',
                        icon: Icon(_hide ? Icons.visibility : Icons.visibility_off, color: K.fog))),
              )),
              const SizedBox(height: 20),
              Btn(_busy ? 'Masuk…' : 'Masuk', brand: true, onTap: _busy ? null : _submit),
              const SizedBox(height: 20),
              Center(child: TextButton(
                onPressed: _busy ? null : () => Navigator.of(context).pushReplacement(SlideRoute(const RegisterScreen())),
                child: const Text('Belum punya akun? Daftar', style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, color: K.volt, fontSize: 14)),
              )),
            ]),
          ),
        ),
      );
}

// ---------------------------------------------------------------- daftar (layar 3)
/// Daftar dengan data lengkap; profil (nama, username, kampus + titik, No. HP) dibuat server dari metadata akun.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  /// Isian yang belum terkirim disimpan selama aplikasi hidup, supaya tidak hilang kalau layar tertutup (mis. tekan Back).
  /// Kata sandi sengaja tidak ikut disimpan.
  static Map<String, String> _draft = {};
  static bool _draftUserEdited = false;
  static (double, double)? _draftPlace;
  final _name = TextEditingController(), _user = TextEditingController(), _campus = TextEditingController(),
      _email = TextEditingController(), _phone = TextEditingController(), _pass = TextEditingController(), _pass2 = TextEditingController();
  final _keys = {for (final k in ['name', 'user', 'campus', 'email', 'phone', 'pass', 'pass2', 'agree']) k: GlobalKey<ShakeState>()};
  final _scroll = ScrollController();
  final Map<String, String?> _err = {};
  String? _userHelper = 'Huruf kecil, angka, titik, garis bawah';
  bool? _userOk;
  (double, double)? _place;
  bool _agree = false, _busy = false, _hide1 = true, _hide2 = true, _userEdited = false, _settingAuto = false;
  Timer? _debounce;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    if (_draft.isNotEmpty) {
      _userEdited = _draftUserEdited; _place = _draftPlace;
      _name.text = _draft['name'] ?? ''; _user.text = _draft['user'] ?? ''; _campus.text = _draft['campus'] ?? '';
      _email.text = _draft['email'] ?? ''; _phone.text = _draft['phone'] ?? '';
      if (_user.text.isNotEmpty) WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _check(_user.text); });
    }
    // username otomatis dari nama, sampai pengguna mengetiknya sendiri
    _name.addListener(() {
      if (_userEdited) return;
      final auto = _name.text.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '.').replaceAll(RegExp(r'^\.+|\.+$'), '');
      final v = auto.length > 20 ? auto.substring(0, 20) : auto;
      if (v == _user.text) return;
      _settingAuto = true; _user.text = v; _settingAuto = false;
      _check(v);
    });
  }

  @override
  void dispose() {
    if (!_done) {
      _draft = {'name': _name.text, 'user': _user.text, 'campus': _campus.text, 'email': _email.text, 'phone': _phone.text};
      _draftUserEdited = _userEdited; _draftPlace = _place;
    }
    _debounce?.cancel(); _scroll.dispose(); super.dispose();
  }
  bool _done = false;

  void _check(String u) {
    _debounce?.cancel();
    final my = ++_seq;
    setState(() => _err['user'] = null);
    if (u.length < 3) { setState(() { _userOk = false; _userHelper = 'Minimal 3 karakter'; }); return; }
    setState(() { _userOk = null; _userHelper = 'Mengecek…'; });
    _debounce = Timer(const Duration(milliseconds: 450), () async {
      final ok = await repo.usernameAvailable(u);
      if (!mounted || my != _seq) return;
      setState(() {
        _userOk = ok;
        if (ok == false) { _err['user'] = 'Username sudah dipakai'; } else { _userHelper = ok == true ? '@$u bisa dipakai' : 'Huruf kecil, angka, titik, garis bawah'; }
      });
    });
  }

  Future<void> _submit() async {
    setState(() { for (final k in ['name', 'campus', 'email', 'phone', 'pass', 'pass2']) { _err[k] = null; } if (_userOk != false) _err['user'] = null; });
    final name = _name.text.trim(), username = _user.text.trim(), email = _email.text.trim();
    final phone = phoneDigits(_phone.text), pass = _pass.text;
    final (String, String)? e = switch (true) {
      _ when name.length < 2 => ('name', 'Isi nama lengkap'),
      _ when username.length < 3 => ('user', 'Minimal 3 karakter'),
      _ when _userOk == false => ('user', 'Username sudah dipakai'),
      _ when _campus.text.trim().isEmpty => ('campus', 'Pilih kampus / area'),
      _ when !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email) => ('email', 'Email belum valid'),
      _ when phone.length < 8 || phone.length > 13 => ('phone', 'Nomor HP belum valid'),
      _ when pass.length < 8 || !pass.contains(RegExp(r'\d')) || !pass.contains(RegExp(r'[A-Za-z]')) => ('pass', 'Minimal 8 karakter, campur huruf & angka'),
      _ when pass != _pass2.text => ('pass2', 'Kata sandi tidak sama'),
      _ => null,
    };
    if (e != null) {
      setState(() => _err[e.$1] = e.$2);
      _keys[e.$1]!.currentState?.shake();
      final ctx = _keys[e.$1]!.currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 300), alignment: 0.2);
      return;
    }
    if (!_agree) { _keys['agree']!.currentState?.shake(); snack(context, 'Centang persetujuan Syarat & Kebijakan privasi dulu'); return; }
    setState(() => _busy = true);
    final (lat, lng) = _place ?? (0.0, 0.0);
    final err = await repo.signUp(SignUpForm(name, username, email, pass, '+62$phone', _campus.text.trim(), lat, lng));
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) {
      final k = err.contains('Username') ? 'user' : err.contains('Email') ? 'email' : 'pass';
      setState(() => _err[k] = err);
      _keys[k]!.currentState?.shake();
      return;
    }
    _done = true; _draft = {}; _draftUserEdited = false; _draftPlace = null;
    goStart(context, const InterestsScreen());
  }

  Widget _field(String key, TextEditingController c, String label,
      {String? helper, String? prefix, TextInputType? type, bool obscure = false, Widget? suffix, bool readOnly = false,
      VoidCallback? onTap, int? maxLength, List<TextInputFormatter>? fmt, TextCapitalization cap = TextCapitalization.none,
      ValueChanged<String>? onChanged, Iterable<String>? autofill}) =>
      Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Shake(key: _keys[key], child: TextField(
          controller: c, keyboardType: type, obscureText: obscure, readOnly: readOnly, onTap: onTap, maxLength: maxLength,
          inputFormatters: fmt, textCapitalization: cap, onChanged: onChanged, autofillHints: autofill,
          style: const TextStyle(color: K.white, fontSize: 16), showCursor: !readOnly,
          decoration: InputDecoration(labelText: label, helperText: _err[key] == null ? helper : null, errorText: _err[key],
              prefixText: prefix, suffixIcon: suffix, counterText: ''),
        )),
      );

  Widget _label(String t) => Padding(padding: const EdgeInsets.only(top: 20, bottom: 0),
      child: Text(t, style: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 13, color: K.fog)));

  Future<void> _pickCampus() async {
    final r = await pickCampus(context);
    if (r == null) return;
    setState(() { _campus.text = r.$1; _place = r.$2; _err['campus'] = null; });
  }

  @override
  Widget build(BuildContext context) => StartTheme(
        child: SafeArea(
          child: SingleChildScrollView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                IconBtn('back', label: 'Kembali', box: 44, color: K.white, onTap: () => Navigator.maybePop(context)),
                const Spacer(),
                RiseIn(dy: -12, child: Image.asset('assets/photos/logo_light.png', width: 130, semanticLabel: 'Secondhand')),
              ]),
              const SizedBox(height: 24),
              Text('Gas, bikin akun.', style: T.h1(K.white)),
              const SizedBox(height: 6),
              const Text('Isi sekali, langsung bisa beli dan jual di sekitar kampusmu.', style: TextStyle(fontFamily: 'Inter', color: K.fog, fontSize: 14)),
              const SizedBox(height: 4),
              _label('Profil'),
              _field('name', _name, 'Nama lengkap', type: TextInputType.name, cap: TextCapitalization.words, maxLength: 40, autofill: const [AutofillHints.name]),
              _field('user', _user, 'Username', helper: _userHelper, prefix: '@', maxLength: 24,
                  fmt: [FilteringTextInputFormatter.allow(RegExp(r'[a-z0-9._]'))],
                  onChanged: (v) { if (!_settingAuto) _userEdited = true; _check(v); }),
              _field('campus', _campus, 'Kampus / area', helper: 'Untuk menghitung jarak ke penjual (±1 km)', readOnly: true, onTap: _pickCampus,
                  suffix: Padding(padding: const EdgeInsets.all(12), child: Ic('chevron_down', size: 22, color: K.fog))),
              _label('Kontak & akun'),
              _field('email', _email, 'Email', type: TextInputType.emailAddress, autofill: const [AutofillHints.email]),
              _field('phone', _phone, 'No. HP / WhatsApp', helper: 'Privat, untuk koordinasi COD', prefix: '+62 ', type: TextInputType.phone,
                  maxLength: 14, fmt: [FilteringTextInputFormatter.digitsOnly], autofill: const [AutofillHints.telephoneNumberNational]),
              _field('pass', _pass, 'Kata sandi', helper: 'Minimal 8 karakter, campur huruf & angka', obscure: _hide1, autofill: const [AutofillHints.newPassword],
                  suffix: IconButton(onPressed: () => setState(() => _hide1 = !_hide1), icon: Icon(_hide1 ? Icons.visibility : Icons.visibility_off, color: K.fog))),
              _field('pass2', _pass2, 'Ulangi kata sandi', obscure: _hide2,
                  suffix: IconButton(onPressed: () => setState(() => _hide2 = !_hide2), icon: Icon(_hide2 ? Icons.visibility : Icons.visibility_off, color: K.fog))),
              const SizedBox(height: 12),
              Shake(key: _keys['agree'], child: InkWell(
                onTap: () => setState(() => _agree = !_agree),
                child: Row(children: [
                  Checkbox(value: _agree, onChanged: (v) => setState(() => _agree = v ?? false)),
                  const Expanded(child: Text('Saya setuju dengan Syarat & Kebijakan privasi Secondhand',
                      style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: K.fog))),
                ]),
              )),
              Padding(
                padding: const EdgeInsets.only(left: 40),
                child: Align(alignment: Alignment.centerLeft, child: TextButton(
                  onPressed: () async {
                    final ok = await showDialog<bool>(context: context, builder: (ctx) => Theme(data: buildStartTheme(), child: AlertDialog(
                      title: const Text('Syarat & kebijakan privasi'), content: const SingleChildScrollView(child: Text(privacyText)),
                      actions: [TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Setuju'))],
                    )));
                    if (ok == true) setState(() => _agree = true);
                  },
                  child: const Text('Baca syaratnya', style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 13, color: K.volt)),
                )),
              ),
              const SizedBox(height: 16),
              Btn(_busy ? 'Mendaftarkan…' : 'Daftar', brand: true, onTap: _busy ? null : _submit),
              const SizedBox(height: 12),
              Center(child: TextButton(
                onPressed: () => Navigator.of(context).pushReplacement(SlideRoute(const LoginScreen())),
                child: const Text('Sudah punya akun? Masuk', style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, color: K.volt, fontSize: 14)),
              )),
            ]),
          ),
        ),
      );
}

// ---------------------------------------------------------------- pilih minat (layar 8)
/// Pilih minimal 3 minat (J7). Dipakai juga dari Pengaturan untuk mengubah minat.
class InterestsScreen extends StatefulWidget {
  final bool fromSettings;
  const InterestsScreen({super.key, this.fromSettings = false});
  @override
  State<InterestsScreen> createState() => _InterestsScreenState();
}

class _InterestsScreenState extends State<InterestsScreen> {
  late final Set<String> _picked = {...repo.interests};

  @override
  Widget build(BuildContext context) {
    final ok = _picked.length >= 3;
    return StartTheme(
      child: SafeArea(
        bottom: false,
        child: Column(children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (widget.fromSettings) Padding(padding: const EdgeInsets.only(bottom: 0),
                    child: IconBtn('back', label: 'Kembali', box: 44, color: K.white, onTap: () => Navigator.maybePop(context))),
                const SizedBox(height: 24),
                Text('Gayamu\nyang mana?', style: T.display(K.white)),
                const SizedBox(height: 10),
                const Text('Pilih minimal 3. Beranda Untukmu langsung disusun dari sini, lalu makin pas seiring kamu like dan lihat barang.',
                    style: TextStyle(fontFamily: 'Inter', fontSize: 14, color: K.fog, height: 1.4)),
                const SizedBox(height: 8),
                for (final g in StyleTags.groups.entries) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 20, bottom: 12),
                    child: Text(g.key.toUpperCase(), style: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 1.2, color: K.steel)),
                  ),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final t in g.value)
                      _Bounce(child: ChoiceChipX(t.name, dark: true, selected: _picked.contains(t.name), onTap: () {
                        tap();
                        setState(() { if (!_picked.remove(t.name)) _picked.add(t.name); });
                      })),
                  ]),
                ],
              ]),
            ),
          ),
          Container(
            color: K.inkDeep,
            padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.paddingOf(context).bottom),
            child: Row(children: [
              Expanded(child: Text(ok ? '${_picked.length} dipilih' : '${_picked.length}/3 dipilih',
                  style: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w700, fontSize: 16, color: K.white))),
              PopIn(trigger: ok, onMount: false, child: Btn('Lanjut', brand: true, onTap: ok ? () {
                repo.saveInterests(_picked);
                if (widget.fromSettings) { Navigator.pop(context); } else { goMain(context); }
              } : null)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Chip memantul 1.08 saat dipilih.
class _Bounce extends StatefulWidget {
  final Widget child;
  const _Bounce({required this.child});
  @override
  State<_Bounce> createState() => _BounceState();
}

class _BounceState extends State<_Bounce> {
  int _n = 0;
  @override
  Widget build(BuildContext context) => Listener(
        onPointerUp: (_) => setState(() => _n++),
        child: TweenAnimationBuilder<double>(
          key: ValueKey(_n),
          tween: Tween(begin: _n == 0 ? 1 : 1.08, end: 1),
          duration: const Duration(milliseconds: 250),
          builder: (_, s, child) => Transform.scale(scale: s, child: child),
          child: widget.child,
        ),
      );
}
