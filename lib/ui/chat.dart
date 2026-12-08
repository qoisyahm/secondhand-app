import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/tokens.dart';
import '../core/ui.dart';
import '../data/models.dart';
import 'common.dart';
import 'detail.dart';
import 'misc.dart';
import 'nav.dart';
import 'order.dart';

/// Layar 9: daftar chat per barang.
class InboxTab extends StatefulWidget {
  const InboxTab({super.key});
  @override
  State<InboxTab> createState() => _InboxTabState();
}

class _InboxTabState extends State<InboxTab> with RepoListener {
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final list = repo.conversations();
    return ColoredBox(
      color: c.white,
      child: Column(children: [
        const TopBar('Inbox', big: true, showBack: false),
        Expanded(child: list.isEmpty
            ? const EmptyText('Belum ada chat.\nBuka barang lalu tap ikon chat buat tanya penjual.')
            : ListView.builder(
                padding: const EdgeInsets.all(10),
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final cv = list[i];
                  final l = repo.findListing(cv.listingId);
                  if (l == null) return const SizedBox();
                  final other = repo.user(cv.buyerId == repo.ME ? cv.sellerId : cv.buyerId);
                  final last = cv.messages.isEmpty ? null : cv.messages.last;
                  return FallIn(index: i, child: RowCard(
                    thumb: ListingThumb(l),
                    title: '@${other.username}',
                    subtitle: last == null ? '' : (last.type == MsgType.OFFER ? ' ${last.body}: ${rupiah(last.amount)}' : last.body),
                    trailing: timeAgo(cv.lastAt),
                    pill: cv.sellerId == repo.ME ? 'JUAL' : 'BELI',
                    caption: l.title, dot: cv.unread,
                    onTap: () => push(context, ChatScreen(convId: cv.id)),
                  ));
                },
              )),
      ]),
    );
  }
}

/// Layar 10: ruang chat + kartu tawaran (T1, T2).
class ChatScreen extends StatefulWidget {
  final String convId;
  const ChatScreen({super.key, required this.convId});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with RepoListener {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _inputShake = GlobalKey<ShakeState>();
  late int _shown = (repo.findConversation(widget.convId)?.messages.length ?? 0) - 1; // pesan lama tidak dianimasikan
  bool _typing = false;
  int _sendSpin = 0;
  Timer? _typingTimer;

  @override
  void dispose() { _typingTimer?.cancel(); _scroll.dispose(); super.dispose(); }

  void _showTyping(Conversation cv) {
    if (cv.sellerId == repo.ME) return;
    setState(() => _typing = true);
    _typingTimer?.cancel();
    _typingTimer = Timer(const Duration(milliseconds: 1700), () { if (mounted) setState(() => _typing = false); });
  }

  void _send(Conversation cv) {
    final t = _input.text.trim();
    if (t.isEmpty) { _inputShake.currentState?.shake(); return; }
    tap();
    repo.send(cv.id, t);
    _input.clear();
    setState(() => _sendSpin++);
    _showTyping(cv);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final cv = repo.findConversation(widget.convId);
    if (cv == null) return Scaffold(backgroundColor: c.white);
    final l = repo.findListing(cv.listingId);
    if (l == null) return Scaffold(backgroundColor: c.white);
    WidgetsBinding.instance.addPostFrameCallback((_) => repo.markRead(cv.id));
    final other = repo.user(cv.buyerId == repo.ME ? cv.sellerId : cv.buyerId);
    final price = repo.acceptedOffer(l.id) ?? l.price;
    final buyer = cv.buyerId == repo.ME;
    final active = l.status == ListingStatus.AKTIF;
    final msgs = cv.messages.reversed.toList();
    // setelah dibeli tombol Beli hilang; ganti dengan jalan ke pesanannya
    final order = repo.orders().where((o) => o.listingId == l.id && o.buyerId == cv.buyerId && o.status != OrderStatus.BATAL).firstOrNull;

    return Scaffold(
      backgroundColor: c.white,
      body: SafeArea(child: Column(children: [
        Container(
          height: 56, color: c.white, padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(children: [
            IconBtn('back', label: 'Kembali', box: 44, onTap: () => Navigator.maybePop(context)),
            const SizedBox(width: 4),
            Avatar(other.avatar, other.name, size: 36),
            const SizedBox(width: 10),
            Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('@${other.username}', style: T.title(c.ink, size: 15)),
              PopIn(trigger: _typing, onMount: false,
                  child: Text(_typing ? 'mengetik…' : 'Aktif', style: T.caption(_typing ? c.ink : c.steel))),
            ])),
          ]),
        ),
        // Barang yang dibahas
        InkWell(
          onTap: () => openDetail(context, l.id, Source.LAINNYA),
          child: Container(
            color: c.paper, padding: const EdgeInsets.all(10),
            child: Row(children: [
              SizedBox(width: 44, height: 44, child: Photo(l.photoAt(), placeholderIcon: l.category.icon, cacheWidth: 50)),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: c.ink)),
                Text(rupiah(price), style: T.price(c.ink, size: 14)),
              ])),
              if (buyer && active) Btn('Beli', small: true, onTap: () => push(context, CheckoutScreen(listingId: l.id)))
              else if (order != null) Btn('Lihat pesanan', small: true, outline: true, onTap: () => push(context, OrderScreen(id: order.id))),
            ]),
          ),
        ),
        Expanded(child: ListView.builder(
          controller: _scroll, reverse: true,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          itemCount: msgs.length,
          itemBuilder: (_, i) {
            final pos = msgs.length - 1 - i;
            final m = msgs[i];
            // foto profil hanya di bubble terakhir dari rangkaian pesan pengirim yang sama (list terbalik: i-1 = pesan sesudahnya)
            final lastOfRun = i == 0 || msgs[i - 1].senderId != m.senderId || msgs[i - 1].type == MsgType.SYSTEM;
            final bubble = _message(cv, m, lastOfRun);
            if (pos > _shown) { _shown = pos; return RiseIn(dy: 12, child: bubble); }
            return bubble;
          },
        )),
        Container(
          color: c.white, padding: const EdgeInsets.all(8),
          child: Row(children: [
            if (buyer && l.negotiable && active) ...[
              Btn('Tawar', small: true, outline: true, onTap: () => offerDialog(context, l, (_) => _showTyping(cv))),
              const SizedBox(width: 8),
            ],
            Expanded(child: Shake(key: _inputShake, child: Container(
              height: 44, padding: const EdgeInsets.symmetric(horizontal: 14), alignment: Alignment.centerLeft,
              decoration: BoxDecoration(color: c.paper, borderRadius: BorderRadius.circular(99)),
              child: TextField(
                controller: _input, textCapitalization: TextCapitalization.sentences, textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(cv),
                style: TextStyle(fontFamily: 'Inter', fontSize: 14, color: c.ink),
                decoration: InputDecoration(hintText: 'Tulis pesan…', filled: false, isDense: true, contentPadding: EdgeInsets.zero,
                    border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none,
                    hintStyle: TextStyle(fontFamily: 'Inter', fontSize: 14, color: c.steel)),
              ),
            ))),
            const SizedBox(width: 8),
            Semantics(button: true, label: 'Kirim', child: Pressable(
              scale: 0.85, onTap: () => _send(cv),
              child: TweenAnimationBuilder<double>(
                key: ValueKey(_sendSpin), tween: Tween(begin: _sendSpin == 0 ? 0 : -30, end: 0), duration: const Duration(milliseconds: 320),
                builder: (_, a, child) => Transform.rotate(angle: a * 0.01745, child: child),
                child: Container(width: 44, height: 44, padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(color: c.ink, shape: BoxShape.circle), child: Ic('send', size: 22, color: c.volt)),
              ),
            )),
          ]),
        ),
      ])),
    );
  }

  static const _avatar = 28.0;

  /// Bubble + foto profil pengirim di sampingnya (kiri untuk lawan chat, kanan untuk kamu).
  Widget _withAvatar(Message m, bool mine, bool showAvatar, Widget bubble) {
    final u = mine ? repo.me() : repo.user(m.senderId);
    final pic = showAvatar ? Avatar(u.avatar, u.name, size: _avatar) : const SizedBox(width: _avatar);
    return Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Row(
      mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (!mine) ...[pic, const SizedBox(width: 8)],
        Flexible(child: bubble),
        if (mine) ...[const SizedBox(width: 8), pic],
      ],
    ));
  }

  Widget _message(Conversation cv, Message m, bool showAvatar) {
    final c = context.c;
    final mine = m.senderId == repo.ME;
    switch (m.type) {
      case MsgType.SYSTEM:
        return Center(child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 9),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(color: c.white, borderRadius: BorderRadius.circular(99)),
          child: Text(m.body, textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Inter', fontSize: 12, color: c.steel)),
        ));
      case MsgType.TEXT:
        return _withAvatar(m, mine, showAvatar, Container(
          constraints: const BoxConstraints(maxWidth: 280),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(color: mine ? c.ink : c.paper, borderRadius: BorderRadius.circular(18)),
          child: Text(m.body, style: TextStyle(fontFamily: 'Inter', fontSize: 14, color: mine ? c.white : c.ink, height: 1.35)),
        ));
      case MsgType.OFFER:
        final st = m.offerStatus ?? OfferStatus.MENUNGGU;
        final struck = st == OfferStatus.DITOLAK || st == OfferStatus.KEDALUWARSA;
        return _withAvatar(m, mine, showAvatar, Container(
          width: 230, padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: c.ink, borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(mine ? 'Tawaranmu' : m.body, style: T.label(c.steel, size: 11)),
            Text(rupiah(m.amount), style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w700, fontSize: 22, color: c.white,
                decoration: struck ? TextDecoration.lineThrough : null, decorationColor: c.white)),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: st == OfferStatus.DITERIMA ? c.volt : c.white, borderRadius: BorderRadius.circular(99)),
              child: Text(st.label, style: T.label(c.ink, size: 11)),
            ),
            if (!mine && st == OfferStatus.MENUNGGU) ...[
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: Btn('Tolak', small: true, outline: true, fg: c.white, onTap: () => repo.respondOffer(cv.id, m.id, false))),
                const SizedBox(width: 6),
                Expanded(child: Btn('Terima', small: true, bg: c.accent, fg: c.white, onTap: () { tap(); repo.respondOffer(cv.id, m.id, true); })),
              ]),
            ],
          ]),
        ));
    }
  }
}
