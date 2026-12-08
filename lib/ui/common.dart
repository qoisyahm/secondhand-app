import 'package:material_ui/material_ui.dart';

import '../core/tokens.dart';
import '../core/ui.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../data/taxonomy.dart';
import 'nav.dart';

Repo get repo => Repo.I;

// ---------------------------------------------------------------- tombol (Btn, Btn.Outline, Btn.Brand)
class Btn extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  final bool outline, small, brand;
  final String? icon;
  final Color? bg, fg;
  const Btn(this.text, {super.key, this.onTap, this.outline = false, this.small = false, this.brand = false, this.icon, this.bg, this.fg});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final h = small ? 40.0 : 50.0;
    final fs = small ? 13.0 : 15.0;
    final enabled = onTap != null;
    final Color background = brand ? (enabled ? K.accent : K.slate) : (bg ?? (outline ? Colors.transparent : (enabled ? c.ink : c.mist)));
    final Color foreground = brand ? K.white : (fg ?? (outline ? c.ink : (enabled ? c.white : c.steel)));
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        height: h,
        padding: EdgeInsets.symmetric(horizontal: small ? 14 : 22),
        decoration: ShapeDecoration(
          color: background,
          shape: StadiumBorder(side: outline ? BorderSide(color: enabled ? c.fog : c.mist) : BorderSide.none),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
          if (icon != null) ...[Ic(icon!, size: 18, color: foreground), const SizedBox(width: 8)],
          Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: fs, color: outline && !enabled ? c.fog : foreground))),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- bar atas (view_top_bar / header fragment_list)
class TopBar extends StatelessWidget {
  final String title;
  final bool big;
  final Widget? action;
  final VoidCallback? onBack;
  final bool showBack;
  const TopBar(this.title, {super.key, this.big = false, this.action, this.onBack, this.showBack = true});

  @override
  Widget build(BuildContext context) => Container(
        color: big ? null : context.c.white,
        constraints: const BoxConstraints(minHeight: 56),
        padding: EdgeInsets.symmetric(horizontal: big ? 8 : 4),
        child: Row(children: [
          if (showBack) IconBtn('back', label: 'Kembali', box: big ? 44 : 48, onTap: onBack ?? () => Navigator.maybePop(context)),
          SizedBox(width: big ? 8 : 4),
          Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: big ? T.h1(context.c.ink) : T.title(context.c.ink, size: 17))),
          ?action,
        ]),
      );
}

/// Layar daftar generik (fragment_list): judul besar, tab opsional, daftar, teks kosong.
class EmptyText extends StatelessWidget {
  final String text;
  const EmptyText(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(padding: const EdgeInsets.all(40), child: Text(text, textAlign: TextAlign.center, style: T.body(context.c.slate))),
      );
}

// ---------------------------------------------------------------- kartu barang (item_listing)
class ListingCard extends StatelessWidget {
  final Listing l;
  final Source source;
  final bool showStatus;
  const ListingCard(this.l, {super.key, this.source = Source.LAINNYA, this.showStatus = false});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final mine = l.sellerId == repo.ME;
    final dist = mine ? '' : repo.distanceLabel(l.sellerId);
    final n = l.photoCount.clamp(1, 5);
    final sold = l.status == ListingStatus.TERJUAL;
    final overlay = (showStatus && l.status != ListingStatus.AKTIF) || sold;
    final brand = l.brand.isNotEmpty ? l.brand : (l.sub.isNotEmpty && l.sub != Taxonomy.all ? l.sub : l.category.label);
    return Pressable(
      scale: 0.97,
      onTap: () => openDetail(context, l.id, source),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 0, 6, 22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AspectRatio(
            aspectRatio: 4 / 5,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Stack(fit: StackFit.expand, children: [
                ColoredBox(color: c.paper),
                Opacity(opacity: sold ? 0.6 : 1, child: Photo(l.photoAt(), placeholderIcon: l.category.icon, cacheWidth: 300)),
                if (overlay)
                  Positioned(left: 10, top: 10, child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: c.ink, borderRadius: BorderRadius.circular(99)),
                    child: Text(sold ? 'Terjual' : l.status.label, style: T.label(c.white, size: 11)),
                  )),
                if (n > 1) Positioned(left: 12, bottom: 16, child: Row(children: [
                  for (var i = 0; i < n; i++) Container(width: 6, height: 6, margin: const EdgeInsets.only(right: 4),
                      decoration: BoxDecoration(shape: BoxShape.circle, color: i == 0 ? K.white : K.scrimPill)),
                ])),
                if (!mine && !repo.isAdmin) Positioned(right: 10, bottom: 10, child: LikeButton(l.id, source: source)),
              ]),
            ),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: Text(brand, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.medium(c.steel, size: 13))),
            if (dist.isNotEmpty) ...[Ic('pin', size: 12, color: c.steel), const SizedBox(width: 3), Text(dist, style: T.caption(c.steel, size: 12))],
          ]),
          const SizedBox(height: 2),
          Text(l.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Inter', fontSize: 14, color: c.ink)),
          const SizedBox(height: 2),
          Text([?l.size, l.conditionLabel].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: T.caption(c.steel)),
          const SizedBox(height: 6),
          Row(children: [
            Text(rupiah(l.price), style: T.price(c.ink)),
            if (l.originalPrice != null) ...[
              const SizedBox(width: 6),
              Expanded(child: Text(rupiah(l.originalPrice!), maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: T.caption(c.steel).copyWith(decoration: TextDecoration.lineThrough, decorationColor: c.steel))),
            ],
          ]),
          // Rekomendasi bekerja diam-diam: alasan ("Karena kamu suka …") tidak ditampilkan.
        ]),
      ),
    );
  }
}

/// Tombol like bulat putih dengan efek "pop".
class LikeButton extends StatefulWidget {
  final String listingId;
  final Source source;
  final double size;
  const LikeButton(this.listingId, {super.key, this.source = Source.LAINNYA, this.size = 38});
  @override
  State<LikeButton> createState() => _LikeButtonState();
}

class _LikeButtonState extends State<LikeButton> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 420), value: 1);
  @override
  void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final on = repo.isLiked(widget.listingId);
    return Semantics(
      button: true,
      label: on ? 'Batal like' : 'Like',
      child: GestureDetector(
        onTap: () { repo.toggleLike(widget.listingId, widget.source); tap(); _c.forward(from: 0); setState(() {}); },
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, child) => Transform.rotate(
            angle: -14 * (1 - _c.value) * 3.14159 / 180,
            child: Transform.scale(scale: 0.6 + 0.4 * overshoot5.transform(_c.value), child: child),
          ),
          child: Container(
            width: widget.size, height: widget.size, alignment: Alignment.center,
            decoration: BoxDecoration(color: context.c.white, shape: BoxShape.circle),
            child: Ic(on ? 'heart' : 'heart_outline', size: widget.size - 18, color: context.c.ink),
          ),
        ),
      ),
    );
  }
}

/// Grid 2 kolom kartu barang dengan gutter 16dp di tepi & 12dp antarkartu.
class ListingGrid extends StatelessWidget {
  final List<Listing> items;
  final Source source;
  final bool showStatus;
  const ListingGrid(this.items, {super.key, this.source = Source.LAINNYA, this.showStatus = false});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: _TwoCol([for (var i = 0; i < items.length; i++) FallIn(index: i, child: ListingCard(items[i], source: source, showStatus: showStatus))]),
      );
}

class SliverListingGrid extends StatelessWidget {
  final List<Listing> items;
  final Source source;
  final bool showStatus;
  const SliverListingGrid(this.items, {super.key, this.source = Source.LAINNYA, this.showStatus = false});
  @override
  Widget build(BuildContext context) {
    final rows = (items.length + 1) ~/ 2;
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      sliver: SliverList.builder(
        itemCount: rows,
        itemBuilder: (_, r) => FallIn(index: r * 2, child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: ListingCard(items[r * 2], source: source, showStatus: showStatus)),
          Expanded(child: r * 2 + 1 < items.length ? ListingCard(items[r * 2 + 1], source: source, showStatus: showStatus) : const SizedBox()),
        ])),
      ),
    );
  }
}

class _TwoCol extends StatelessWidget {
  final List<Widget> children;
  const _TwoCol(this.children);
  @override
  Widget build(BuildContext context) => Column(children: [
        for (var i = 0; i < children.length; i += 2)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: children[i]),
            Expanded(child: i + 1 < children.length ? children[i + 1] : const SizedBox()),
          ]),
      ]);
}

/// Grid "jatuh masuk" (list_fall_in): tiap item turun sedikit sambil muncul, berurutan.
class FallIn extends StatefulWidget {
  final int index;
  final Widget child;
  const FallIn({super.key, required this.index, required this.child});
  @override
  State<FallIn> createState() => _FallInState();
}

class _FallInState extends State<FallIn> with SingleTickerProviderStateMixin {
  // item_fall_in: naik dari +18% tinggi, skala 0.96 → 1, muncul; 340 ms fast_out_slow_in, jeda 12% per item.
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 340));
  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: (widget.index.clamp(0, 10)) * 41), () { if (mounted) _c.forward(); });
  }
  @override
  void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, child) {
          final v = Curves.fastOutSlowIn.transform(_c.value);
          return Opacity(opacity: _c.value, child: FractionalTranslation(translation: Offset(0, 0.18 * (1 - v)),
              child: Transform.scale(scale: 0.96 + 0.04 * v, child: child)));
        },
        child: widget.child,
      );
}

// ---------------------------------------------------------------- kartu kecil (item_mini)
class MiniCard extends StatelessWidget {
  final Listing l;
  final Source source;
  const MiniCard(this.l, {super.key, this.source = Source.LAINNYA});
  @override
  Widget build(BuildContext context) => Pressable(
        scale: 0.96,
        onTap: () => openDetail(context, l.id, source),
        child: Container(
          width: 112, margin: const EdgeInsets.only(right: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClipRRect(borderRadius: BorderRadius.circular(12),
                child: SizedBox(width: 112, height: 112, child: Photo(l.photoAt(), placeholderIcon: l.category.icon, cacheWidth: 120))),
            const SizedBox(height: 6),
            Text(rupiah(l.price), style: T.price(context.c.ink, size: 13)),
            Text(l.brand.isNotEmpty ? l.brand : l.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.caption(context.c.steel)),
          ]),
        ),
      );
}

/// Baris horizontal dengan padding tepi 16dp.
class HRow extends StatelessWidget {
  final List<Widget> children;
  final double height;
  const HRow({super.key, required this.children, required this.height});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: children),
      );
}

// ---------------------------------------------------------------- kartu seller (item_seller)
class SellerCard extends StatelessWidget {
  final User u;
  const SellerCard(this.u, {super.key});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final items = repo.showcase(u.id);
    Widget p(int i) => ColoredBox(color: c.paper, child: SizedBox.expand(child: i < items.length ? Photo(items[i].photoAt(), cacheWidth: i == 2 ? 200 : 140) : null));
    final (rating, count) = repo.rating(u.id);
    final meta = [repo.distanceLabel(u.id), u.campus.split(',').first].where((s) => s.isNotEmpty).join(' · ');
    return Pressable(
      scale: 0.97,
      onTap: () => openProfile(context, u.id),
      child: Container(
        width: 288, margin: const EdgeInsets.only(right: 14),
        child: Column(children: [
          SizedBox(
            height: 228,
            child: Stack(clipBehavior: Clip.none, children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(height: 196, width: 288, child: Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(child: p(0)), const SizedBox(height: 3), Expanded(child: p(1))])),
                  const SizedBox(width: 3),
                  Expanded(child: p(2)),
                ])),
              ),
              Positioned(top: 164, left: 0, right: 0, child: Center(child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(color: c.white, shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 3, offset: const Offset(0, 1))]),
                child: Avatar(u.avatar, u.name, size: 58),
              ))),
            ]),
          ),
          const SizedBox(height: 8),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Text(u.username, style: T.medium(c.ink, size: 16)),
            if (u.verified) ...[const SizedBox(width: 4), Ic('verified', size: 16, color: c.accent, label: 'Penjual terverifikasi')],
          ]),
          const SizedBox(height: 2),
          Semantics(label: 'Rating ${rating.toStringAsFixed(1)} dari $count ulasan',
              child: Text(stars(rating), style: TextStyle(fontSize: 15, letterSpacing: 1.2, color: c.accent))),
          const SizedBox(height: 2),
          Text(meta, style: T.caption(c.steel, size: 12)),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- kartu koleksi (item_collection)
class CollectionCard extends StatelessWidget {
  final Curation col;
  final double width, height;
  const CollectionCard(this.col, {super.key, this.width = 280, this.height = 190});
  @override
  Widget build(BuildContext context) => Pressable(
        scale: 0.97,
        onTap: () => openCollection(context, col.id),
        child: Container(
          width: width, height: height, margin: const EdgeInsets.only(right: 12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(fit: StackFit.expand, children: [
              ColoredBox(color: context.c.paper),
              Photo(col.banner, cacheWidth: 300),
              const Positioned(left: 0, right: 0, bottom: 0, height: 96, child: DecoratedBox(
                decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter,
                    colors: [Color(0x99000000), Color(0x00000000)])),
              )),
              Positioned(left: 16, bottom: 16, right: 16, child: Text(col.title,
                  style: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 19, color: K.white))),
              Positioned(top: 12, right: 12, child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: context.c.white, borderRadius: BorderRadius.circular(99)),
                child: Text('${repo.collectionItems(col).length} barang', style: T.medium(context.c.ink, size: 12)),
              )),
            ]),
          ),
        ),
      );
}

// ---------------------------------------------------------------- baris menu (item_menu_row)
class MenuRow extends StatelessWidget {
  final String icon, label;
  final String? value;
  final int badge;
  final bool divider, chevron;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? color;
  const MenuRow(this.icon, this.label, {super.key, this.value, this.badge = 0, this.divider = true, this.chevron = true, this.trailing, this.onTap, this.color});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 60,
          child: Padding(
            padding: const EdgeInsets.only(left: 18, right: 14),
            child: Row(children: [
              Ic(icon, size: 24, color: color ?? c.ink),
              const SizedBox(width: 16),
              Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Inter', fontSize: 16, color: color ?? c.ink))),
              if (value != null && value!.isNotEmpty)
                ConstrainedBox(constraints: const BoxConstraints(maxWidth: 140), child: Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(value!, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.medium(c.steel, size: 14)),
                )),
              if (badge > 0) Padding(padding: const EdgeInsets.only(left: 8), child: Badge(badge)),
              ?trailing,
              if (chevron) Padding(padding: const EdgeInsets.only(left: 6), child: Ic('chevron', size: 22, color: c.steel)),
            ]),
          ),
        ),
      ),
      if (divider) Padding(padding: const EdgeInsets.only(left: 58), child: Container(height: 1, color: c.mist)),
    ]);
  }
}

class Badge extends StatelessWidget {
  final int n;
  const Badge(this.n, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        height: 20, constraints: const BoxConstraints(minWidth: 20), padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: context.c.accent, borderRadius: BorderRadius.circular(99)),
        child: Text('$n', style: T.label(context.c.white, size: 11)),
      );
}

/// Kartu putih berisi baris menu.
class MenuCard extends StatelessWidget {
  final List<Widget> children;
  const MenuCard(this.children, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(color: context.c.white, borderRadius: BorderRadius.circular(16)),
        clipBehavior: Clip.antiAlias,
        child: Material(type: MaterialType.transparency, child: Column(children: children)),
      );
}

// ---------------------------------------------------------------- baris serbaguna (item_row)
class RowCard extends StatelessWidget {
  final Widget thumb;
  final String title;
  final String? trailing, subtitle, pill, caption, flags;
  final bool dot;
  final List<(String, VoidCallback?, bool)>? buttons; // (label, aksi, primer?)
  final VoidCallback? onTap;
  final Color? titleColor;
  const RowCard({super.key, required this.thumb, required this.title, this.trailing, this.subtitle, this.pill, this.caption,
      this.flags, this.dot = false, this.buttons, this.onTap, this.titleColor});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final content = Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: c.white, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          SizedBox(width: 52, height: 52, child: thumb),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title(titleColor ?? c.ink, size: 14))),
              if (trailing != null && trailing!.isNotEmpty) Padding(padding: const EdgeInsets.only(left: 8), child: Text(trailing!, style: T.caption(c.steel))),
            ]),
            if (subtitle != null && subtitle!.isNotEmpty)
              Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: c.slate, height: 1.3)),
            if (pill != null || (caption != null && caption!.isNotEmpty) || dot)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(children: [
                  if (pill != null) Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: c.ink, borderRadius: BorderRadius.circular(99)),
                    child: Text(pill!, style: T.label(c.volt, size: 10)),
                  ),
                  Expanded(child: Padding(padding: EdgeInsets.only(left: pill != null ? 6 : 0),
                      child: Text(caption ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: T.caption(c.steel)))),
                  if (dot) Container(width: 10, height: 10, decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle,
                      border: Border.all(color: c.white, width: 1.5))),
                ]),
              ),
          ])),
        ]),
        if (flags != null)
          Container(
            margin: const EdgeInsets.only(top: 10), padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: const Color(0xFFFFF6D6), border: Border.all(color: const Color(0xFFE8C34A)), borderRadius: BorderRadius.circular(12)),
            child: Text(flags!, style: const TextStyle(fontFamily: 'Inter', fontSize: 12, color: K.ink, height: 1.35)),
          ),
        if (buttons != null && buttons!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(children: [
              for (var i = 0; i < buttons!.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(child: Btn(buttons![i].$1, small: true, outline: !buttons![i].$3, onTap: buttons![i].$2)),
              ],
            ]),
          ),
      ]),
    );
    return onTap == null ? content : Pressable(scale: 0.98, onTap: onTap, child: content);
  }
}

/// Thumbnail bulat berikon (notifikasi, saldo, pengaturan).
class IconThumb extends StatelessWidget {
  final String icon;
  final Color bg, fg;
  const IconThumb(this.icon, {super.key, required this.bg, required this.fg});
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: bg, shape: BoxShape.circle), alignment: Alignment.center,
        child: Ic(icon, size: 24, color: fg),
      );
}

/// Thumbnail foto barang bersudut.
class ListingThumb extends StatelessWidget {
  final Listing l;
  const ListingThumb(this.l, {super.key});
  @override
  Widget build(BuildContext context) => ClipRRect(borderRadius: BorderRadius.circular(10),
      child: Photo(l.photoAt(), placeholderIcon: l.category.icon, cacheWidth: 60));
}

// ---------------------------------------------------------------- pil urut (view_sort_pill) & sheet filter
class SortPill extends StatelessWidget {
  final String label;
  final void Function(BuildContext) onTap;
  const SortPill(this.label, {super.key, required this.onTap});
  @override
  Widget build(BuildContext context) => Builder(builder: (ctx) => Pressable(
        onTap: () => onTap(ctx),
        child: Semantics(
          button: true, label: 'Urutkan: $label',
          child: Container(
            height: 36, padding: const EdgeInsets.only(left: 14, right: 10),
            decoration: BoxDecoration(color: context.c.paper, borderRadius: BorderRadius.circular(99)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(label, style: T.medium(context.c.ink, size: 14)),
              const SizedBox(width: 4),
              Ic('chevron_down', size: 18, color: context.c.ink),
            ]),
          ),
        ),
      ));
}

/// Menu popup di bawah widget anchor (PopupMenu).
Future<int?> popupMenu(BuildContext anchor, List<String> items) {
  final box = anchor.findRenderObject() as RenderBox;
  final overlay = Overlay.of(anchor).context.findRenderObject() as RenderBox;
  final pos = RelativeRect.fromRect(
    Rect.fromPoints(box.localToGlobal(Offset(0, box.size.height), ancestor: overlay), box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay)),
    Offset.zero & overlay.size,
  );
  return showMenu<int>(context: anchor, position: pos, items: [
    for (var i = 0; i < items.length; i++) PopupMenuItem(value: i, child: Text(items[i])),
  ]);
}

Widget sortPill(Sort current, void Function(Sort) onPick) => SortPill(current.label, onTap: (ctx) async {
      final i = await popupMenu(ctx, [for (final s in Sort.values) s.label]);
      if (i != null) onPick(Sort.values[i]);
    });

/// Sheet filter: harga, kondisi minimal, jarak dari kamu.
Future<void> filterSheet(BuildContext context, SearchFilter f, void Function(SearchFilter) onApply) {
  const maxP = 2000000.0;
  var range = RangeValues(f.minPrice.toDouble().clamp(0, maxP), f.maxPrice >= SearchFilter.noMax ? maxP : f.maxPrice.toDouble().clamp(0, maxP));
  var cond = f.minScore;
  var km = f.maxKm ?? 0.0;
  return sheet(context, (ctx) => StatefulBuilder(builder: (ctx, set) {
        final c = ctx.c;
        Widget chips<V>(List<(V, String)> opts, V cur, void Function(V) pick) => Wrap(spacing: 8, runSpacing: 8, children: [
              for (final (v, t) in opts) ChoiceChipX(t, selected: v == cur, onTap: () { tap(); set(() => pick(v)); }),
            ]);
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Filter', style: T.h1(c.ink)),
            const SizedBox(height: 20),
            Text('Harga', style: T.label(c.ink)),
            const SizedBox(height: 4),
            Text('${rupiah(range.start.round())} – ${range.end >= maxP ? 'Rp2 jt+' : rupiah(range.end.round())}', style: T.caption(c.steel)),
            RangeSlider(values: range, min: 0, max: maxP, divisions: 40, onChanged: (v) { tap(); set(() => range = v); }),
            const SizedBox(height: 12),
            Text('Kondisi minimal', style: T.label(c.ink)),
            const SizedBox(height: 8),
            chips<int>(const [(0, 'Semua'), (95, 'Seperti baru'), (85, 'Baik ke atas'), (70, 'Cukup ke atas')], cond, (v) => cond = v),
            const SizedBox(height: 20),
            Text('Jarak dari kamu', style: T.label(c.ink)),
            const SizedBox(height: 8),
            chips<double>(const [(0, 'Semua'), (2, '≤ 2 km'), (5, '≤ 5 km'), (10, '≤ 10 km'), (25, '≤ 25 km')], km, (v) => km = v),
            const SizedBox(height: 24),
            Row(children: [
              Expanded(child: Btn('Reset', outline: true, onTap: () {
                onApply(SearchFilter(category: f.category, sort: f.sort)); Navigator.pop(ctx);
              })),
              const SizedBox(width: 10),
              Expanded(child: Btn('Terapkan', onTap: () {
                onApply(SearchFilter(category: f.category, sort: f.sort, minPrice: range.start.round(),
                    maxPrice: range.end >= maxP ? SearchFilter.noMax : range.end.round(), minScore: cond, maxKm: km > 0 ? km : null));
                Navigator.pop(ctx);
              })),
            ]),
          ]),
        );
      }));
}

/// Chip pilihan (ChipFilter): pil, garis 1dp; terpilih = latar ink.
class ChoiceChipX extends StatelessWidget {
  final String label;
  final bool selected, enabled;
  final VoidCallback? onTap;
  final String? icon;
  final bool dark;
  const ChoiceChipX(this.label, {super.key, this.selected = false, this.onTap, this.enabled = true, this.icon, this.dark = false});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final Color bg, fg, stroke;
    if (dark) {
      bg = selected ? K.volt : K.graphite; fg = selected ? K.ink : K.white; stroke = selected ? K.volt : K.slate;
    } else {
      bg = selected ? c.ink : c.paper; fg = selected ? c.white : c.ink; stroke = selected ? c.ink : Colors.transparent;
    }
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Pressable(
        scale: 0.94,
        onTap: enabled ? onTap : null,
        child: Semantics(
          button: true, selected: selected, label: label,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99), border: Border.all(color: stroke)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[Ic(icon!, size: 16, color: fg), const SizedBox(width: 6)],
              Text(label, style: T.medium(fg, size: 13).copyWith(fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- panduan (dulu di Beranda)
class Guide {
  final String title, subtitle;
  final List<String> steps;
  const Guide(this.title, this.subtitle, this.steps);
}

const guides = [
  Guide('Cara berbelanja', 'Uangmu ditahan sampai barang diterima', [
    'Cek skor kondisi & foto minus di halaman barang.',
    'Chat atau tawar langsung ke penjual.',
    'Bayar lewat aplikasi — dana ditahan Secondhand (rekber).',
    'Konfirmasi setelah barang diterima, baru dana diteruskan ke penjual.',
  ]),
  Guide('Mulai berjualan', 'Kosongkan lemari, jadi cuan', [
    'Tap JUAL, pilih kategori, lalu isi semua slot foto wajib.',
    'Centang minus yang ada — AI menghitung skor kondisi.',
    'Admin mengecek maksimal 24 jam sebelum tayang.',
    'Dana masuk saldo setelah pembeli konfirmasi.',
  ]),
  Guide('Aman pakai rekber', 'Tips COD & transaksi di kampus', [
    'Tetap bayar lewat aplikasi walau COD.',
    'Ketemu di tempat ramai: stasiun, kantin, perpustakaan.',
    'Periksa barang sebelum konfirmasi diterima.',
    'Ada masalah? Ajukan komplain dari halaman pesanan.',
  ]),
];

Future<void> guidesDialog(BuildContext context) async {
  final i = await pickItem(context, 'Panduan', [for (final g in guides) '${g.title} — ${g.subtitle}']);
  if (i != null && context.mounted) showGuide(context, guides[i]);
}

Future<void> showGuide(BuildContext context, Guide g) async {
  final sell = g.title == 'Mulai berjualan';
  final go = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(g.title),
      content: Text([for (var i = 0; i < g.steps.length; i++) '${i + 1}.  ${g.steps[i]}'].join('\n\n')),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, sell), child: Text(sell ? 'Jual sekarang' : 'Mengerti'))],
    ),
  );
  if (go == true && context.mounted) openSell(context);
}

/// Dialog lapor (barang / akun).
Future<void> reportDialog(BuildContext context, String what, void Function(String) onReport) async {
  const reasons = ['Penipuan / mencurigakan', 'Barang terlarang', 'Foto tidak sesuai', 'Spam', 'Lainnya'];
  final i = await pickSingle(context, 'Laporkan $what', reasons, 0, closeOnPick: false, ok: 'Kirim');
  if (i == null) return;
  onReport(reasons[i]);
  if (context.mounted) snack(context, 'Laporan terkirim ke admin. Makasih!');
}
