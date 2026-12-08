import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../core/tokens.dart';
import '../core/ui.dart';
import '../data/models.dart';
import 'chat.dart';
import 'common.dart';
import 'location.dart';
import 'misc.dart';
import 'nav.dart';
import 'order.dart';
import 'search.dart';
import 'sell.dart';
import 'start.dart';
import 'shell.dart';
import 'distance.dart';

/// Tab Profil: kartu profil, banner jual, lalu menu dalam grup.
class ProfileHubTab extends StatefulWidget {
  const ProfileHubTab({super.key});
  @override
  State<ProfileHubTab> createState() => _ProfileHubTabState();
}

class _ProfileHubTabState extends State<ProfileHubTab> with RepoListener {
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final me = repo.me();
    final toAct = repo.orders().where((o) => (o.sellerId == repo.ME && o.status == OrderStatus.DIBAYAR) || (o.buyerId == repo.ME && o.status == OrderStatus.DIKIRIM)).length;
    final likes = repo.liked().length;
    return ColoredBox(
      color: c.paper,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Padding(padding: const EdgeInsets.only(top: 8, bottom: 20), child: Text('Profil', textAlign: TextAlign.center, style: T.section(c.ink))),
        // Kartu profil
        Pressable(
          scale: 0.98,
          onTap: () => openProfile(context, repo.ME),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: c.white, borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              Avatar(me.avatar, me.name, size: 56),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(me.name, style: T.title(c.ink, size: 17)),
                const SizedBox(height: 2),
                Text('Lihat profil · @${me.username}', style: T.label(c.steel, size: 14)),
              ])),
              Ic('chevron', size: 22, color: c.steel),
            ]),
          ),
        ),
        if (me.vacation) Container(
          margin: const EdgeInsets.only(top: 12), padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: c.volt, borderRadius: BorderRadius.circular(10)),
          child: Text('Mode liburan aktif — barangmu disembunyikan dari pencarian & beranda.', style: T.medium(c.ink, size: 13)),
        ),
        // Banner jual
        const SizedBox(height: 16),
        Pressable(
          scale: 0.98,
          onTap: () => openSell(context),
          child: ClipRRect(borderRadius: BorderRadius.circular(16), child: SizedBox(height: 164, child: Stack(fit: StackFit.expand, children: [
            ColoredBox(color: c.graphite),
            const Photo('b_sell', cacheWidth: 500),
            const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xE6111827), Color(0x99111827), Color(0x00111827)]))),
            Padding(padding: const EdgeInsets.all(18), child: SizedBox(width: 200, child: Column(
              mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Mulai jual barangmu', style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 18, color: K.white)),
                const SizedBox(height: 4),
                const Text('Barang tidak terpakai bisa jadi cuan', style: TextStyle(fontFamily: 'Inter', fontSize: 14, color: Color(0xE6FFFFFF))),
                const SizedBox(height: 12),
                ConstrainedBox(constraints: const BoxConstraints(minWidth: 80), child: Btn('Jual', small: true, bg: c.white, fg: c.ink, onTap: () => openSell(context))),
              ],
            ))),
          ]))),
        ),
        const SizedBox(height: 16),
        _group([
          MenuRow('heart_outline', 'Favorit', value: likes > 0 ? '$likes' : '', onTap: () => push(context, const LikesScreen())),
          MenuRow('wallet', 'Saldo', value: rupiah(repo.balance()), onTap: () => push(context, const WalletScreen())),
          MenuRow('receipt', 'Pesanan', badge: toAct, onTap: () => push(context, const OrdersScreen())),
          MenuRow('bell', 'Notifikasi', badge: repo.notifications().length, divider: false, onTap: () => push(context, const NotificationsScreen())),
        ]),
        const SizedBox(height: 16),
        _group([
          MenuRow('settings', 'Pengaturan', onTap: () => push(context, const SettingsScreen())),
          MenuRow('tune', 'Minat', onTap: () => push(context, const InterestsScreen(fromSettings: true))),
          MenuRow('pin', 'Lokasi', value: repo.hasLocation ? (me.campus.isEmpty ? 'Tersimpan' : me.campus) : 'Belum diatur', onTap: () => askLocation(context)),
          MenuRow('receipt', 'Panduan', onTap: () => guidesDialog(context)),
          MenuRow('forward', 'Bagikan toko', onTap: () => SharePlus.instance.share(ShareParams(
              text: 'Cek lemari @${me.username} di Secondhand\nhttps://secondhand.app/u/${me.username}', subject: 'Bagikan toko'))),
          MenuRow('sun', 'Mode liburan', divider: false, chevron: false,
              trailing: Switch(value: me.vacation, onChanged: (on) {
                tap(); repo.setVacation(on); snack(context, on ? 'Mode liburan aktif' : 'Lemarimu tampil lagi');
              }),
              onTap: () { final on = !me.vacation; tap(); repo.setVacation(on); snack(context, on ? 'Mode liburan aktif' : 'Lemarimu tampil lagi'); }),
        ]),
        const SizedBox(height: 16),
        _group([MenuRow('logout', 'Keluar', divider: false, chevron: false, onTap: () => MainShell.of(context)?.logout())]),
        Padding(padding: const EdgeInsets.only(top: 20), child: Text('Secondhand · versi demo', textAlign: TextAlign.center, style: T.caption(c.steel, size: 12))),
      ]),
    );
  }

  Widget _group(List<Widget> rows) => Container(
        padding: const EdgeInsets.symmetric(vertical: 4),
        decoration: BoxDecoration(color: context.c.white, borderRadius: BorderRadius.circular(16)),
        clipBehavior: Clip.antiAlias,
        child: Material(type: MaterialType.transparency, child: Column(children: rows)),
      );
}

/// Layar 14 & 15: Profil sendiri (Lemari / Aktivitas) dan profil orang lain (Lemari / Ulasan).
class ProfileScreen extends StatefulWidget {
  final String userId;
  const ProfileScreen({super.key, required this.userId});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> with RepoListener, SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this)..addListener(() { if (!_tabs.indexIsChanging) setState(() => _listKey++); });
  bool _counted = false;
  int _listKey = 0;
  bool get isMe => widget.userId == repo.ME;

  @override
  void dispose() { _tabs.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final u = repo.user(widget.userId);
    final listings = repo.listingsBy(u.id, includePrivate: isMe);
    // sama dengan isi tab Lemari di bawahnya (milik sendiri ikut menghitung yang masih diverifikasi/terjual)
    final pub = listings.length;
    final (rating, count) = repo.rating(u.id);
    final dist = isMe ? '' : repo.distanceLabel(u.id);
    final admin = repo.isAdmin;
    final first = !_counted;
    _counted = true;
    Widget stat(String n, int v, VoidCallback? onTap) => Expanded(child: Material(type: MaterialType.transparency, child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 48), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            first ? CountUp(v, format: (x) => '$x', style: T.price(c.ink, size: 18)) : Text('$v', style: T.price(c.ink, size: 18)),
            Text(n, style: T.caption(c.steel)),
          ])),
        )));
    final following = repo.isFollowing(u.id);
    final anyListing = listings.where((l) => l.status == ListingStatus.AKTIF).firstOrNull;

    return Scaffold(
      backgroundColor: c.white,
      body: SafeArea(bottom: false, child: Column(children: [
        SizedBox(height: 56, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Row(children: [
          IconBtn('back', label: 'Kembali', box: 44, onTap: () => Navigator.maybePop(context)),
          const SizedBox(width: 8),
          Expanded(child: Text('@${u.username}', maxLines: 1, overflow: TextOverflow.ellipsis, style: T.h1(c.ink).copyWith(fontSize: 18))),
          Builder(builder: (bctx) => IconBtn('more', label: 'Lainnya', box: 44, onTap: () async {
            if (isMe) { push(context, const SettingsScreen()); return; }
            final i = await popupMenu(bctx, ['Laporkan akun']);
            if (i == 0 && context.mounted) reportDialog(context, 'akun', (r) => repo.report(null, u.id, r));
          })),
        ]))),
        Expanded(child: CustomScrollView(slivers: [
          SliverToBoxAdapter(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 0), child: Row(children: [
              Avatar(u.avatar, u.name, size: 76),
              stat('Listing', pub, null),
              stat('Followers', repo.followers(u.id), () { tap(); push(context, FollowListScreen(userId: u.id, following: false)); }),
              stat('Following', repo.following(u.id), () { tap(); push(context, FollowListScreen(userId: u.id, following: true)); }),
            ])),
            Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 0), child: Text(u.name, style: T.title(c.ink))),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(count == 0 ? 'Belum ada ulasan' : '${stars(rating)}  ${rating.toStringAsFixed(1)} ($count ulasan)', style: T.label(c.ink))),
            if (u.bio.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(u.bio, style: T.body(c.slate))),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
              child: GestureDetector(
                onTap: dist.isEmpty ? null : () { tap(); distanceSheet(context, u.id); },
                child: Row(children: [
                  Ic('pin', size: 18, color: c.steel),
                  const SizedBox(width: 4),
                  Expanded(child: Text([if (u.campus.isNotEmpty) u.campus, if (dist.isNotEmpty) '$dist dari kamu ›'].join(' · '), style: T.caption(c.steel))),
                ]),
              ),
            ),
            if (isMe || !admin) Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: Row(children: [
              Expanded(child: isMe
                  ? Btn('Edit profil', small: true, onTap: () => push(context, const EditProfileScreen()))
                  : PopIn(trigger: following, onMount: false, child: Btn(following ? 'Following' : 'Follow', small: true,
                      bg: following ? c.mist : c.ink, fg: following ? c.ink : c.white, onTap: () => repo.toggleFollow(u.id)))),
              const SizedBox(width: 8),
              Expanded(child: isMe
                  ? Btn('Saldo ${rupiah(repo.balance())}', small: true, outline: true, onTap: () => push(context, const WalletScreen()))
                  : Btn('Chat', small: true, outline: true, onTap: anyListing == null ? null
                      : () => push(context, ChatScreen(convId: repo.conversationFor(anyListing.id).id)))),
            ])),
            const SizedBox(height: 8),
            TabBar(controller: _tabs, isScrollable: false, tabAlignment: TabAlignment.fill, indicatorSize: TabBarIndicatorSize.label,
                tabs: [const Tab(text: 'Lemari'), Tab(text: isMe ? 'Aktivitas' : 'Ulasan')]),
          ])),
          ..._list(listings),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ])),
      ])),
    );
  }

  List<Widget> _list(List<Listing> listings) {
    final c = context.c;
    Widget empty(String t) => SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(32),
        child: Text(t, textAlign: TextAlign.center, style: T.body(c.slate))));
    if (_tabs.index == 0) {
      if (listings.isEmpty) return [empty(isMe ? 'Lemarimu masih kosong.\nTap JUAL buat pasang barang pertama.' : 'Belum ada barang.')];
      return [const SliverToBoxAdapter(child: SizedBox(height: 10)), SliverListingGrid(listings, key: ValueKey('p$_listKey'), showStatus: true)];
    }
    if (isMe) {
      final orders = repo.orders();
      if (orders.isEmpty) return [empty('Belum ada pesanan.')];
      return [SliverPadding(padding: const EdgeInsets.all(10), sliver: SliverList.builder(itemCount: orders.length, itemBuilder: (_, i) {
        final o = orders[i];
        final l = repo.findListing(o.listingId);
        if (l == null) return const SizedBox();
        final buyer = o.buyerId == repo.ME;
        return FallIn(index: i, child: RowCard(
          thumb: ListingThumb(l), title: l.title, trailing: timeAgo(o.createdAt), subtitle: rupiah(buyer ? o.total : o.price),
          pill: buyer ? 'BELI' : 'JUAL', caption: o.status.label,
          dot: (!buyer && o.status == OrderStatus.DIBAYAR) || (buyer && o.status == OrderStatus.DIKIRIM),
          onTap: () => push(context, OrderScreen(id: o.id)),
        ));
      }))];
    }
    final r = repo.reviewsFor(widget.userId);
    if (r.isEmpty) return [empty('Belum ada ulasan.')];
    return [SliverPadding(padding: const EdgeInsets.all(10), sliver: SliverList.builder(itemCount: r.length, itemBuilder: (_, i) {
      final u = repo.user(r[i].reviewerId);
      return FallIn(index: i, child: RowCard(thumb: Avatar(u.avatar, u.name, size: 52), title: '@${u.username}', trailing: timeAgo(r[i].time),
          subtitle: r[i].comment.isEmpty ? '—' : r[i].comment, pill: '★' * r[i].rating));
    }))];
  }
}

/// Daftar pesanan: Pembelian / Penjualan.
class OrdersScreen extends StatefulWidget {
  final int initialTab; // -1 = pilih otomatis
  const OrdersScreen({super.key, this.initialTab = -1});
  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> with RepoListener, SingleTickerProviderStateMixin {
  // buka tab Penjualan kalau ada penjualan yang menunggu dikirim/disiapkan
  late final TabController _tabs = TabController(length: 2, vsync: this,
      initialIndex: widget.initialTab >= 0 ? widget.initialTab
          : repo.orders().any((o) => o.sellerId == repo.ME && o.status == OrderStatus.DIBAYAR) ? 1 : 0)..addListener(() { if (!_tabs.indexIsChanging) setState(() {}); });
  @override
  void dispose() { _tabs.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final list = repo.orders().where((o) => _tabs.index == 0 ? o.buyerId == repo.ME : o.sellerId == repo.ME).toList();
    return ListScaffold(
      title: 'Pesanan',
      tabs: Align(alignment: Alignment.centerLeft, child: TabBar(controller: _tabs, isScrollable: true, tabs: const [Tab(text: 'Pembelian'), Tab(text: 'Penjualan')])),
      body: list.isEmpty ? EmptyText(_tabs.index == 0 ? 'Belum ada pembelian.' : 'Belum ada penjualan.') : ListView.builder(
        key: ValueKey(_tabs.index),
        padding: const EdgeInsets.all(10), itemCount: list.length,
        itemBuilder: (_, i) {
          final o = list[i];
          final l = repo.findListing(o.listingId);
          if (l == null) return const SizedBox();
          final buyer = o.buyerId == repo.ME;
          return FallIn(index: i, child: RowCard(
            thumb: ListingThumb(l), title: l.title, trailing: timeAgo(o.createdAt), subtitle: rupiah(buyer ? o.total : o.price),
            pill: o.status.label, caption: o.no > 0 ? 'No. ${'${o.no}'.padLeft(3, '0')}' : '',
            dot: (!buyer && o.status == OrderStatus.DIBAYAR) || (buyer && o.status == OrderStatus.DIKIRIM),
            onTap: () => push(context, OrderScreen(id: o.id)),
          ));
        },
      ),
    );
  }
}

/// Layar edit profil lengkap (ganti foto, nama, username, bio, kampus, No. HP).
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});
  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final me = repo.me();
  late final _name = TextEditingController(text: me.name), _user = TextEditingController(text: me.username),
      _bio = TextEditingController(text: me.bio), _campus = TextEditingController(text: me.campus),
      _phone = TextEditingController(text: phoneDigits(me.phone));
  final _nameShake = GlobalKey<ShakeState>(), _userShake = GlobalKey<ShakeState>(), _phoneShake = GlobalKey<ShakeState>();
  String? _avatarPath, _nameErr, _userErr, _phoneErr, _userHelper;
  (double, double)? _place;
  bool _userOk = true, _busy = false;
  int _pop = 0, _seq = 0;
  Timer? _debounce;

  @override
  void dispose() { _debounce?.cancel(); super.dispose(); }

  void _check(String u) {
    _debounce?.cancel();
    final my = ++_seq;
    setState(() => _userErr = null);
    if (u == me.username) { setState(() { _userOk = true; _userHelper = null; }); return; }
    if (u.length < 3) { setState(() { _userOk = false; _userHelper = 'Minimal 3 karakter'; }); return; }
    setState(() { _userOk = false; _userHelper = 'Mengecek…'; });
    _debounce = Timer(const Duration(milliseconds: 450), () async {
      final ok = await repo.usernameAvailable(u);
      if (!mounted || my != _seq) return;
      setState(() {
        _userOk = ok != false;
        if (ok == false) { _userErr = 'Username sudah dipakai'; } else { _userHelper = ok == true ? 'Bisa dipakai' : null; }
      });
    });
  }

  Future<void> _save() async {
    final name = _name.text.trim(), username = _user.text.trim().toLowerCase(), phone = phoneDigits(_phone.text);
    setState(() { _nameErr = null; _phoneErr = null; });
    if (name.length < 2) { setState(() => _nameErr = 'Isi nama'); _nameShake.currentState?.shake(); return; }
    if (username.length < 3 || !_userOk) { setState(() => _userErr ??= 'Cek lagi username'); _userShake.currentState?.shake(); return; }
    if (phone.isNotEmpty && (phone.length < 8 || phone.length > 13)) { setState(() => _phoneErr = 'Nomor belum valid'); _phoneShake.currentState?.shake(); return; }
    setState(() => _busy = true);
    final err = await repo.saveProfile(name: name, username: username, bio: _bio.text.trim(), campus: _campus.text.trim(),
        phone: phone.isEmpty ? '' : '+62$phone', avatarPath: _avatarPath, place: _place);
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) { snack(context, err); if (err.contains('Username')) setState(() => _userErr = err); return; }
    Navigator.pop(context);
    snack(context, 'Profil disimpan');
  }

  Future<void> _pickPhoto() async {
    final p = await pickPhoto(max: 512);
    if (p == null || !mounted) return;
    setState(() { _avatarPath = p; _pop++; });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    Widget label(String t, {double top = 12}) => Padding(padding: EdgeInsets.only(top: top, bottom: 8), child: Text(t, style: T.label(c.ink)));
    return Scaffold(
      backgroundColor: c.white,
      body: SafeArea(child: Column(children: [
        const TopBar('Edit profil'),
        Expanded(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SizedBox(height: 12),
          Center(child: Semantics(button: true, label: 'Ganti foto profil', child: Pressable(onTap: _pickPhoto, child: PopIn(trigger: _pop, onMount: false,
              child: SizedBox(width: 104, height: 104, child: Stack(children: [
                Center(child: Avatar(_avatarPath ?? me.avatar, me.name, size: 96)),
                Positioned(right: 0, bottom: 0, child: Container(width: 34, height: 34, padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: c.ink, shape: BoxShape.circle), child: Ic('camera', size: 18, color: c.white))),
              ])))))),
          Center(child: TextButton(onPressed: _pickPhoto,
              child: Text('Ganti foto', style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 14, color: c.accent)))),
          label('Tentang kamu'),
          Shake(key: _nameShake, child: TextField(controller: _name, maxLength: 40, textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: 'Nama', errorText: _nameErr))),
          const SizedBox(height: 4),
          Shake(key: _userShake, child: TextField(controller: _user, maxLength: 24, onChanged: _check,
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[a-z0-9._]'))],
              decoration: InputDecoration(labelText: 'Username', prefixText: '@', helperText: _userErr == null ? _userHelper : null, errorText: _userErr, counterText: ''))),
          const SizedBox(height: 8),
          TextField(controller: _bio, maxLength: 150, minLines: 3, maxLines: 5, textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Bio', hintText: 'Mis. Jual barang kos & sneakers, COD area kampus', alignLabelWithHint: true)),
          label('Lokasi & kontak', top: 16),
          TextField(controller: _campus, readOnly: true, showCursor: false,
              onTap: () async { final r = await pickCampus(context); if (r != null) setState(() { _campus.text = r.$1; _place = r.$2; }); },
              decoration: InputDecoration(labelText: 'Kampus / area', helperText: 'Dipakai untuk menghitung jarak ke pembeli (±1 km)',
                  suffixIcon: Padding(padding: const EdgeInsets.all(12), child: Ic('chevron_down', size: 22, color: c.steel)))),
          const SizedBox(height: 8),
          Shake(key: _phoneShake, child: TextField(controller: _phone, keyboardType: TextInputType.phone, maxLength: 14,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(labelText: 'No. HP / WhatsApp', prefixText: '+62 ', helperText: 'Privat. Tidak ditampilkan di profilmu.',
                  errorText: _phoneErr, counterText: ''))),
          const SizedBox(height: 8),
          TextField(controller: TextEditingController(text: repo.email), enabled: false,
              decoration: const InputDecoration(labelText: 'Email', helperText: 'Email tidak bisa diubah')),
        ]))),
        Container(height: 1, color: c.mist),
        Padding(padding: const EdgeInsets.all(16), child: SizedBox(width: double.infinity,
            child: Btn(_busy ? 'Menyimpan…' : 'Simpan', onTap: _busy ? null : _save))),
      ])),
    );
  }
}

/// Daftar Followers / Following, bisa follow balik langsung dari daftar.
class FollowListScreen extends StatefulWidget {
  final String userId;
  final bool following;
  const FollowListScreen({super.key, required this.userId, required this.following});
  @override
  State<FollowListScreen> createState() => _FollowListScreenState();
}

class _FollowListScreenState extends State<FollowListScreen> with RepoListener, SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this, initialIndex: widget.following ? 1 : 0)
    ..addListener(() { if (!_tabs.indexIsChanging) setState(() {}); });
  @override
  void dispose() { _tabs.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final id = widget.userId;
    final self = id == repo.ME;
    final list = _tabs.index == 0 ? repo.followersOf(id) : repo.followingOf(id);
    return ListScaffold(
      title: '@${repo.user(id).username}', bg: c.white,
      tabs: Align(alignment: Alignment.centerLeft, child: TabBar(controller: _tabs, isScrollable: true,
          tabs: [Tab(text: '${repo.followers(id)} Followers'), Tab(text: '${repo.following(id)} Following')])),
      body: list.isEmpty
          ? EmptyText(switch ((_tabs.index, self)) {
              (0, true) => 'Belum ada follower.\nPasang barang biar makin banyak yang follow.',
              (0, false) => 'Belum ada follower.',
              (_, true) => 'Kamu belum follow siapa-siapa.',
              _ => 'Belum follow siapa-siapa.',
            })
          : ListView.builder(
              key: ValueKey(_tabs.index), itemCount: list.length,
              itemBuilder: (_, i) {
                final u = list[i];
                final on = repo.isFollowing(u.id);
                return FallIn(index: i, child: UserRow(u, title: u.name.isEmpty ? u.username : u.name,
                    meta: ['@${u.username}', repo.distanceLabel(u.id), u.campus.split(',').first].where((s) => s.isNotEmpty && s != '@').join(' · '),
                    trailing: u.id == repo.ME ? null : PopIn(trigger: on, onMount: false, child: TextButton(
                      onPressed: () { tap(); repo.toggleFollow(u.id); },
                      child: Text(on ? 'Following' : 'Follow', style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: on ? c.steel : c.accent)),
                    ))));
              },
            ),
    );
  }
}
