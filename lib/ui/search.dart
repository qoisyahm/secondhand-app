import 'package:material_ui/material_ui.dart';

import '../core/tokens.dart';
import '../core/ui.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../data/taxonomy.dart';
import 'common.dart';
import 'misc.dart';
import 'nav.dart';

/// Baris pengguna (item_user): avatar · nama · meta · trailing (bintang / tombol Follow).
class UserRow extends StatelessWidget {
  final User u;
  final String title, meta;
  final Widget? trailing;
  const UserRow(this.u, {super.key, required this.title, required this.meta, this.trailing});
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () => openProfile(context, u.id),
        child: SizedBox(height: 68, child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            Avatar(u.avatar, u.name, size: 44),
            const SizedBox(width: 12),
            Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title(context.c.ink, size: 15)),
              Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.caption(context.c.steel, size: 12)),
            ])),
            ?trailing,
          ]),
        )),
      );
}

/// Layar 5: Jelajah (baris cepat, kategori, merek, koleksi) + hasil cari & filter (J4).
class SearchTab extends StatefulWidget {
  const SearchTab({super.key});
  @override
  State<SearchTab> createState() => _SearchTabState();
}

class _SearchTabState extends State<SearchTab> {
  static String _query = '';
  static SearchFilter _filter = const SearchFilter();
  late final _ctl = TextEditingController(text: _query);
  final _focus = FocusNode();
  int _gridKey = 0;
  int _dotPop = 0;

  @override
  void initState() { super.initState(); repo.addListener(_on); }
  @override
  void dispose() { repo.removeListener(_on); _focus.dispose(); super.dispose(); }
  void _on() { if (mounted) setState(() {}); }

  bool get _filterActive => _filter.minPrice != 0 || _filter.maxPrice != SearchFilter.noMax || _filter.minScore != 0 || _filter.maxKm != null;
  List<Listing> _results() => repo.search(_query, _filter);

  SearchFilter _with({Kategori? category, bool clearCategory = false, Sort? sort}) => SearchFilter(
        category: clearCategory ? null : (category ?? _filter.category), minPrice: _filter.minPrice, maxPrice: _filter.maxPrice,
        minScore: _filter.minScore, maxKm: _filter.maxKm, sort: sort ?? _filter.sort);

  /// Sinyal selera "cari" (bobot 2) untuk hasil teratas.
  void _submit() {
    if (_query.trim().isNotEmpty) { for (final l in _results().take(3)) { repo.log(l.id, EventType.CARI, Source.CARI); } }
    _focus.unfocus();
    setState(() => _gridKey++);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final searching = _query.trim().isNotEmpty || _filterActive || _filter.category != null;
    return ColoredBox(
      color: c.white,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
          child: Row(children: [
            Expanded(child: Container(
              height: 46, padding: const EdgeInsets.only(left: 16, right: 6),
              decoration: BoxDecoration(color: c.paper, borderRadius: BorderRadius.circular(99)),
              child: Row(children: [
                Ic('search', size: 20, color: c.steel),
                const SizedBox(width: 10),
                Expanded(child: TextField(
                  controller: _ctl, focusNode: _focus, textInputAction: TextInputAction.search, maxLines: 1,
                  style: TextStyle(fontFamily: 'Inter', fontSize: 15, color: c.ink),
                  onChanged: (v) => setState(() => _query = v),
                  onSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    hintText: 'Cari barang dan pengguna', filled: false, isDense: true, contentPadding: EdgeInsets.zero,
                    border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none,
                    hintStyle: TextStyle(fontFamily: 'Inter', fontSize: 15, color: c.steel),
                  ),
                )),
                if (_query.isNotEmpty) IconBtn('close', label: 'Hapus pencarian', box: 36, size: 20, color: c.steel,
                    onTap: () => setState(() { _ctl.clear(); _query = ''; })),
              ]),
            )),
            const SizedBox(width: 4),
            Semantics(button: true, label: 'Filter', child: Pressable(
              onTap: () => filterSheet(context, _filter, (f) => setState(() { _filter = f; _gridKey++; _dotPop++; })),
              child: SizedBox(width: 48, height: 48, child: Stack(alignment: Alignment.center, children: [
                const Ic('tune', size: 24),
                if (_filterActive) Positioned(left: 29, top: 14, child: PopIn(trigger: _dotPop, child: Container(width: 10, height: 10,
                    decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle, border: Border.all(color: c.white, width: 1.5))))),
              ])),
            )),
          ]),
        ),
        Expanded(child: searching ? _resultsView() : _explore()),
      ]),
    );
  }

  Widget _explore() {
    final c = context.c;
    final depts = Taxonomy.departments.where((d) => d.name != 'Branded').toList();
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      Material(type: MaterialType.transparency, child: Column(children: [
        MenuRow('star_outline', 'Explore item terbaru', onTap: () => push(context, ResultsScreen.feed('Item terbaru', 'latest'))),
        MenuRow('heart_outline', 'Lihat item terpopuler', onTap: () => push(context, ResultsScreen.feed('Item terpopuler', 'popular'))),
        MenuRow('navigation', 'Barang di sekitarmu', divider: false, onTap: () => push(context, ResultsScreen.feed('Di sekitarmu', 'nearby'))),
      ])),
      Padding(padding: const EdgeInsets.fromLTRB(16, 24, 16, 0), child: Text('Kategori', style: T.section(c.ink))),
      const SizedBox(height: 14),
      // Kartu kategori 2 kolom (Wanita, Pria, Anak, Hiburan)
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Column(children: [
          for (var i = 0; i < depts.length; i += 2)
            Row(children: [
              for (final d in [depts[i], if (i + 1 < depts.length) depts[i + 1]])
                Expanded(child: Pressable(
                  scale: 0.97,
                  onTap: () => push(context, CategoryScreen(dept: d.name)),
                  child: Container(
                    height: 112, margin: const EdgeInsets.all(6),
                    child: ClipRRect(borderRadius: BorderRadius.circular(16), child: Stack(fit: StackFit.expand, children: [
                      ColoredBox(color: c.paper),
                      Photo(d.cover, cacheWidth: 200),
                      const Positioned(left: 0, right: 0, bottom: 0, height: 64, child: DecoratedBox(decoration: BoxDecoration(
                          gradient: LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [Color(0x99000000), Color(0x00000000)])))),
                      Positioned(left: 14, bottom: 14, child: Text(d.name,
                          style: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 17, color: K.white))),
                    ])),
                  ),
                )),
              if (i + 1 >= depts.length) const Expanded(child: SizedBox()),
            ]),
        ]),
      ),
      Padding(padding: const EdgeInsets.fromLTRB(16, 20, 16, 0), child: Text('Brands for you', style: T.section(c.ink))),
      const SizedBox(height: 12),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          for (final b in repo.brandsForYou(10))
            Pressable(
              scale: 0.95,
              onTap: () { tap(); push(context, ResultsScreen.brand(b)); },
              child: Container(
                height: 44, padding: const EdgeInsets.symmetric(horizontal: 18),
                decoration: BoxDecoration(color: c.ink, borderRadius: BorderRadius.circular(99)),
                child: Center(widthFactor: 1, child: Text(b, style: T.medium(c.white, size: 15))),
              ),
            ),
        ]),
      ),
      Padding(padding: const EdgeInsets.fromLTRB(16, 28, 16, 0), child: Text('Koleksi', style: T.section(c.ink))),
      const SizedBox(height: 14),
      HRow(height: 170, children: [for (final col in Repo.collections) CollectionCard(col, width: 260, height: 170)]),
    ]);
  }

  Widget _resultsView() {
    final c = context.c;
    final r = _results();
    final users = repo.searchUsers(_query);
    return CustomScrollView(slivers: [
      SliverToBoxAdapter(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (users.isNotEmpty) ...[
          Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: Text('Pengguna', style: T.label(c.ink))),
          for (final u in users.take(3))
            UserRow(u, title: u.username,
                meta: [u.name, repo.distanceLabel(u.id), '${repo.listingsBy(u.id, includePrivate: false).length} barang'].where((s) => s.isNotEmpty).join(' · '),
                trailing: Text(stars(repo.rating(u.id).$1), style: TextStyle(fontSize: 13, color: c.accent))),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final k in Kategori.values)
              ChoiceChipX(k.label, selected: _filter.category == k, onTap: () {
                tap();
                setState(() { _filter = _filter.category == k ? _with(clearCategory: true) : _with(category: k); _gridKey++; });
              }),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Row(children: [
            Expanded(child: Text('${r.length} barang', style: T.label(c.ink))),
            sortPill(_filter.sort, (s) => setState(() { _filter = _with(sort: s); _gridKey++; })),
          ]),
        ),
      ])),
      SliverListingGrid(r, key: ValueKey('s$_gridKey'), source: Source.CARI),
      if (r.isEmpty) SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(32),
          child: Text('Belum ketemu. Coba kata lain atau longgarkan filter.', textAlign: TextAlign.center, style: T.caption(c.steel)))),
      const SliverToBoxAdapter(child: SizedBox(height: 24)),
    ]);
  }
}
