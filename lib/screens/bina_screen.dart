import 'dart:convert';

import 'package:flutter/material.dart';
import '../price_input.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../avto/car_models.dart' show fmtNum;
import '../bina/bina.dart';
import '../location_card.dart';
import '../metro.dart';
import '../share.dart';
import '../ui.dart';
import 'detail_parts.dart';
import 'listing_parts.dart';

// ───────────────────────── Axtarış forması ─────────────────────────

class BinaScreen extends StatefulWidget {
  const BinaScreen({super.key});

  @override
  State<BinaScreen> createState() => _BinaScreenState();
}

class _BinaScreenState extends State<BinaScreen> {
  BinaFilters? _f;
  final _pFrom = TextEditingController();
  final _pTo = TextEditingController();
  final _aFrom = TextEditingController();
  final _aTo = TextEditingController();

  static const _prefsKey = 'bina_filters_v1';
  static const _rooms = ['1', '2', '3', '4', '5+'];

  @override
  void initState() {
    super.initState();
    HomeStore.instance.load();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_pFrom, _pTo, _aFrom, _aTo]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final s = (await SharedPreferences.getInstance()).getString(_prefsKey);
    BinaFilters f;
    try {
      f = s == null ? BinaFilters() : BinaFilters.fromJson(jsonDecode(s) as Map<String, dynamic>);
    } catch (_) {
      f = BinaFilters();
    }
    _pFrom.text = f.priceFrom?.toString() ?? '';
    _pTo.text = f.priceTo?.toString() ?? '';
    _aFrom.text = f.areaFrom?.toString() ?? '';
    _aTo.text = f.areaTo?.toString() ?? '';
    if (mounted) setState(() => _f = f);
  }

  int? _int(TextEditingController c) => int.tryParse(c.text.replaceAll(RegExp(r'[^\d]'), ''));

  void _snack(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'.replaceFirst('Exception: ', ''))));
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _search() async {
    final priceError = priceRangeError(_pFrom.text, _pTo.text);
    if (priceError != null) { _snack(priceError); return; }
    FocusScope.of(context).unfocus();
    final f = _f!
      ..priceFrom = parsePriceInput(_pFrom.text)
      ..priceTo = parsePriceInput(_pTo.text)
      ..areaFrom = _int(_aFrom)
      ..areaTo = _int(_aTo);
    await (await SharedPreferences.getInstance()).setString(_prefsKey, jsonEncode(f.toJson()));
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    Navigator.of(context).push(fadeScaleRoute(BinaResultsScreen(filters: BinaFilters.fromJson(f.toJson()))));
  }

  Future<void> _pickCity() async {
    List<(String, String)> cities;
    try {
      cities = await BinaAz.cities();
    } catch (e) {
      return _snack(e);
    }
    if (!mounted) return;
    final picked = await showModalBottomSheet<(String, String)>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _Picker<(String, String)>(title: 'Şəhər', items: cities, label: (c) => c.$2),
    );
    if (picked == null) return;
    setState(() {
      _f!
        ..cityId = picked.$1
        ..cityName = picked.$2
        ..locationIds = {}
        ..locationNames = {};
    });
  }

  Future<void> _pickPlaces() async {
    List<BinaPlace> places;
    try {
      places = await BinaAz.bakuPlaces();
    } catch (e) {
      return _snack(e);
    }
    if (!mounted) return;
    final f = _f!;
    final selected = {...f.locationIds};
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _Picker<BinaPlace>(
        title: 'Rayon, metro, qəsəbə',
        items: places,
        label: (p) => p.name,
        group: (p) => switch (p.group) { 1 => 'Metro', 2 => 'Rayon', 3 => 'Qəsəbə', _ => 'Nişangah' },
        multi: selected,
        idOf: (p) => p.id,
      ),
    );
    setState(() {
      f.locationIds = selected;
      f.locationNames = {for (final p in places) if (selected.contains(p.id)) p.id: p.name};
    });
  }

  // ───────────── Seçim pəncərələri ─────────────

  void _editCategory() {
    final f = _f!;
    showFilterSheet(
      context,
      'Əmlak',
      (ss) => chipWrap<(String, String)>(
        binaCategories,
        (c) => f.categoryId == c.$1,
        (c) => c.$2,
        (c) => ss(() => f.categoryId = c.$1),
      ),
      onClosed: _refresh,
    );
  }

  void _editRooms() {
    final f = _f!;
    showFilterSheet(
      context,
      'Otaq sayı',
      (ss) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        chipWrap<String>(
          _rooms,
          f.roomIds.contains,
          (r) => r,
          (r) => ss(() => f.roomIds.contains(r) ? f.roomIds.remove(r) : f.roomIds.add(r)),
        ),
        const SizedBox(height: AppSpace.sm),
        Text('Heç biri seçilməsə — hamısı axtarılır.', style: context.type.caption),
      ]),
      onClosed: _refresh,
    );
  }

  void _editPrice() {
    final f = _f!;
    showFilterSheet(context, 'Qiymət (₼${f.deal.suffix})', (_) => rangeFields(_pFrom, _pTo, price: true), onClosed: _refresh);
  }

  void _editArea(bool isLand) =>
      showFilterSheet(context, isLand ? 'Sahə (sot)' : 'Sahə (m²)', (_) => rangeFields(_aFrom, _aTo), onClosed: _refresh);

  void _editRepair() {
    final f = _f!;
    showFilterSheet(
      context,
      'Təmir',
      (ss) => chipWrap<bool?>(
        const [null, true, false],
        (v) => f.hasRepair == v,
        _repairLabel,
        (v) => ss(() => f.hasRepair = v),
      ),
      onClosed: _refresh,
    );
  }

  static String _repairLabel(bool? v) => v == null ? 'Fərqi yoxdur' : (v ? 'Təmirli' : 'Təmirsiz');

  Future<void> _editSort() async {
    final f = _f!;
    final s = await showChoiceSheet<String>(context, title: 'Sıralama', options: binaSorts, selected: f.sort);
    if (s != null && mounted) setState(() => f.sort = s);
  }

  // ───────────── UI ─────────────

  @override
  Widget build(BuildContext context) {
    final f = _f;
    final pad = MediaQuery.paddingOf(context);
    if (f == null) return const PageSkeleton();
    final isLand = f.categoryId == '9';
    final catName = binaCategories.where((c) => c.$1 == f.categoryId).map((c) => c.$2).firstOrNull ?? 'Mənzil';
    final sortName = binaSorts.where((s) => s.$1 == f.sort).map((s) => s.$2).firstOrNull ?? 'Ən təzə';
    final rooms = _rooms.where(f.roomIds.contains).toList();
    return Scaffold(
      body: GestureDetector(
        excludeFromSemantics: true,
        onTap: () => FocusScope.of(context).unfocus(),
        child: Column(children: [
          Expanded(child: ListView(
            padding: EdgeInsets.fromLTRB(AppSpace.lg, pad.top + AppSpace.md, AppSpace.lg, AppSpace.xl),
            children: [
              const TabHeader(
                icon: Icons.apartment_rounded,
                title: 'Bina',
                subtitle: 'bina.az elanları — satış, kirayə, günlük',
              ),
              const SizedBox(height: AppSpace.lg),
              ListenableBuilder(
                listenable: HomeStore.instance,
                builder: (context, _) {
                  final st = HomeStore.instance;
                  return Row(children: [
                    Expanded(
                      child: ShortcutTile(
                        icon: Icons.bookmark_rounded,
                        label: 'Saxlanılan',
                        count: st.favorites.length,
                        onTap: () => Navigator.of(context).push(fadeScaleRoute(const HomeListScreen(favorites: true))),
                      ),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: ShortcutTile(
                        icon: Icons.history_rounded,
                        label: 'Baxılan',
                        count: st.recent.length,
                        onTap: () => Navigator.of(context).push(fadeScaleRoute(const HomeListScreen(favorites: false))),
                      ),
                    ),
                  ]);
                },
              ),
              const SizedBox(height: AppSpace.lg),
              SegmentRow<Deal>(
                options: [for (final d in Deal.values) (d, d.label)],
                selected: f.deal,
                onChanged: (d) => setState(() => f.deal = d),
              ),

              // ── Əmlak və yer ──
              const SectionHeader('Əmlak və yer'),
              Glass(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  FilterRow(icon: Icons.apartment_outlined, label: 'Əmlak', value: catName, onTap: _editCategory),
                  filterDivider,
                  FilterRow(icon: Icons.location_city_outlined, label: 'Şəhər', value: f.cityName, onTap: _pickCity),
                  if (f.cityId == '1') ...[
                    filterDivider,
                    FilterRow(
                      icon: Icons.place_outlined,
                      label: 'Rayon, metro',
                      value: f.locationIds.isEmpty ? 'Hamısı' : f.locationNames.values.join(', '),
                      accent: f.locationIds.isNotEmpty,
                      onTap: _pickPlaces,
                      onClear: f.locationIds.isEmpty
                          ? null
                          : () => setState(() {
                                f
                                  ..locationIds = {}
                                  ..locationNames = {};
                              }),
                    ),
                  ],
                ]),
              ),

              // ── Filtrlər ──
              const SectionHeader('Filtrlər'),
              Glass(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  if (!isLand) ...[
                    FilterRow(
                      icon: Icons.meeting_room_outlined,
                      label: 'Otaq',
                      value: rooms.isEmpty ? 'Hamısı' : rooms.join(', '),
                      accent: rooms.isNotEmpty,
                      onTap: _editRooms,
                    ),
                    filterDivider,
                  ],
                  FilterRow(
                    icon: Icons.payments_outlined,
                    label: 'Qiymət',
                    value: rangeSummary(_pFrom.text, _pTo.text, unit: '₼${f.deal.suffix}'),
                    onTap: _editPrice,
                  ),
                  filterDivider,
                  FilterRow(
                    icon: Icons.square_foot_rounded,
                    label: 'Sahə',
                    value: rangeSummary(_aFrom.text, _aTo.text, unit: isLand ? 'sot' : 'm²'),
                    onTap: () => _editArea(isLand),
                  ),
                  if (!isLand) ...[
                    filterDivider,
                    FilterRow(
                      icon: Icons.format_paint_outlined,
                      label: 'Təmir',
                      value: _repairLabel(f.hasRepair),
                      accent: f.hasRepair != null,
                      onTap: _editRepair,
                    ),
                  ],
                  filterDivider,
                  FilterRow(icon: Icons.sort_rounded, label: 'Sıralama', value: sortName, onTap: _editSort),
                ]),
              ),
            ],
          )),

          // ── Axtar düyməsi ──
          BottomAction(
            child: SearchBarButton(label: 'Elan axtar', onTap: _search),
          ),
        ]),
      ),
    );
  }
}

// ───────────────────────── Seçim pəncərəsi ─────────────────────────

class _Picker<T> extends StatefulWidget {
  const _Picker({required this.title, required this.items, required this.label, this.group, this.multi, this.idOf});
  final String title;
  final List<T> items;
  final String Function(T) label;
  final String Function(T)? group;
  final Set<String>? multi;
  final String Function(T)? idOf;

  @override
  State<_Picker<T>> createState() => _PickerState<T>();
}

class _PickerState<T> extends State<_Picker<T>> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final items = widget.items
        .where((e) => _q.isEmpty || widget.label(e).toLowerCase().contains(_q.toLowerCase()))
        .toList();
    final multi = widget.multi;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .8,
      child: Column(children: [
        Center(
          child: Container(
            width: AppSize.handle,
            height: AppSpace.xs,
            margin: const EdgeInsets.only(top: AppSpace.sm, bottom: AppSpace.md),
            decoration: BoxDecoration(color: context.palette.border, borderRadius: BorderRadius.circular(AppRadius.indicator)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.sm, AppSpace.sm),
          child: Row(children: [
            Expanded(child: Text(widget.title, style: context.type.headline)),
            if (multi != null) TextButton(onPressed: () => Navigator.pop(context), child: const Text('Hazır')),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
          child: TextField(
            decoration: const InputDecoration(
              hintText: 'Axtar...',
              prefixIcon: Icon(Icons.search_rounded, size: AppSize.icon),
            ),
            onChanged: (v) => setState(() => _q = v.trim()),
          ),
        ),
        const SizedBox(height: AppSpace.sm),
        Expanded(
          child: ListView.builder(
            itemCount: items.length,
            itemBuilder: (_, i) {
              final it = items[i];
              final g = widget.group?.call(it);
              final header = g != null && (i == 0 || widget.group!(items[i - 1]) != g)
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.inset, AppSpace.lg, AppSpace.xs),
                      child: Text(g.toUpperCase(), style: context.type.overline),
                    )
                  : null;
              final Widget tile = multi == null
                  ? ListTile(
                      title: Text(widget.label(it), style: context.type.callout),
                      trailing: Icon(Icons.chevron_right_rounded, size: AppSize.compactIcon, color: context.palette.faint),
                      onTap: () => Navigator.pop(context, it),
                    )
                  : CheckboxListTile(
                      value: multi.contains(widget.idOf!(it)),
                      activeColor: context.palette.green,
                      checkColor: context.palette.onGreen,
                      title: Text(widget.label(it), style: context.type.callout),
                      onChanged: (v) =>
                          setState(() => v == true ? multi.add(widget.idOf!(it)) : multi.remove(widget.idOf!(it))),
                    );
              return header == null
                  ? tile
                  : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [header, tile]);
            },
          ),
        ),
      ]),
    );
  }
}

// ───────────────────────── Nəticələr ─────────────────────────

class BinaResultsScreen extends StatefulWidget {
  const BinaResultsScreen({super.key, required this.filters});
  final BinaFilters filters;

  @override
  State<BinaResultsScreen> createState() => _BinaResultsScreenState();
}

class _BinaResultsScreenState extends State<BinaResultsScreen> {
  final _items = <HomeListing>[];
  final _seen = <String>{};
  int _total = 0;
  String? _cursor;
  bool _hasNext = true;
  int _searchGeneration = 0;
  bool _loading = false;
  String? _error;
  bool _retryReset = false;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _more();
    _scroll.addListener(() {
      if (_error == null && _scroll.position.pixels > _scroll.position.maxScrollExtent - 600) _more();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _more({bool reset = false}) async {
    if (_loading || (!reset && !_hasNext)) return;
    final generation = _searchGeneration;
    setState(() {
      _loading = true;
      _error = null;
      _retryReset = reset;
    });
    try {
      final p = await BinaAz.search(BinaFilters.fromJson(widget.filters.toJson()), cursor: reset ? null : _cursor);
      if (!mounted || generation != _searchGeneration) return;
      if (reset) { _items.clear(); _seen.clear(); }
      _total = p.total;
      _cursor = p.cursor;
      final added = p.items.where((l) => _seen.add(l.id)).toList();
      _hasNext = p.hasNext && added.isNotEmpty;
      _items.addAll(added);
      HomeStore.instance.refreshFrom(p.items);
    } catch (e) {
      if (!mounted || generation != _searchGeneration) return;
      _error = '$e'.replaceFirst('Exception: ', '');
    }
    if (mounted && generation == _searchGeneration) setState(() => _loading = false);
  }

  void _resort(String s) {
    if (widget.filters.sort == s) return;
    widget.filters.sort = s;
    _reload();
  }

  Future<void> _reload() async {
    _searchGeneration++;
    _loading = false;
    await _more(reset: true);
  }

  Future<void> _pickSort() async {
    final s = await showChoiceSheet<String>(
      context,
      title: 'Sıralama',
      options: binaSorts,
      selected: widget.filters.sort,
    );
    if (s != null && mounted) _resort(s);
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.filters;
    final top = MediaQuery.paddingOf(context).top;
    final where = [f.cityName, ...f.locationNames.values.take(2), if (f.locationNames.length > 2) '…'].join(', ');
    final sortName = binaSorts.where((s) => s.$1 == f.sort).map((s) => s.$2).firstOrNull ?? 'Ən təzə';
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView.builder(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(AppSpace.lg, top + AppSpace.sm, AppSpace.lg, AppSpace.footer),
          itemCount: _items.length + 2,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                ResultsHeader(
                  title: _total == 0 && _loading ? 'Axtarılır...' : '${fmtNum(_total)} elan',
                  subtitle: '${f.deal.label} · $where',
                ),
                SectionHeader('Elanlar', trailing: SortControl(label: sortName, onTap: _pickSort)),
              ]);
            }
            if (i == _items.length + 1) {
              if (_error != null) {
                return Padding(
                  padding: const EdgeInsets.only(top: AppSpace.sm),
                  child: ErrorState(message: _error!, onRetry: () => _more(reset: _retryReset)),
                );
              }
              if (_loading) {
                return const LoadingRows(count: 2);
              }
              if (_items.isEmpty) {
                return const EmptyState(
                  icon: Icons.search_off_rounded,
                  title: 'Uyğun elan yoxdur',
                  message: 'Filtrləri genişləndir: başqa rayon, geniş qiymət və ya sahə aralığı.',
                );
              }
              if (_hasNext) return GradientButton(label: 'Daha çox göstər', icon: Icons.expand_more_rounded, onTap: _more);
              return const SizedBox(height: AppSpace.gutter);
            }
            final l = _items[i - 1];
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.sm),
              child: FadeSlideIn(delay: Duration(milliseconds: 25 * (i < 8 ? i : 0)), child: HomeCard(l: l)),
            );
          },
        ),
      ),
    );
  }
}

// ───────────────────────── Saxlanılan / Baxılan ─────────────────────────

class HomeListScreen extends StatelessWidget {
  const HomeListScreen({super.key, required this.favorites});
  final bool favorites;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      body: ListenableBuilder(
        listenable: HomeStore.instance,
        builder: (context, _) {
          final st = HomeStore.instance;
          final list = favorites ? st.favorites : st.recent;
          return ListView.builder(
            padding: EdgeInsets.fromLTRB(AppSpace.lg, top + AppSpace.sm, AppSpace.lg, AppSpace.footer),
            itemCount: list.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.md),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    ResultsHeader(
                      title: favorites ? 'Saxlanılan' : 'Baxılan',
                      subtitle: list.isEmpty ? null : '${list.length} elan',
                      trailing: !favorites && list.isNotEmpty
                          ? TextButton(onPressed: st.clearRecent, child: const Text('Təmizlə'))
                          : null,
                    ),
                    if (list.isEmpty)
                      EmptyState(
                        icon: favorites ? Icons.bookmark_border_rounded : Icons.history_rounded,
                        title: favorites ? 'Saxlanılan elan yoxdur' : 'Hələ heç bir elana baxmamısan',
                        message: favorites ? 'Elanda "Saxla" düyməsinə bas — qiyməti düşəndə burada görünəcək.' : null,
                      ),
                  ]),
                );
              }
              final l = list[i - 1];
              final drop = favorites ? st.dropOf(l) : null;
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.sm),
                child: HomeCard(
                  l: l,
                  extra: drop == null
                      ? null
                      : Pill('Saxlayandan bəri −${fmtNum(drop)} ${l.cur}', color: context.palette.green, icon: Icons.south_rounded),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// ───────────────────────── Kart ─────────────────────────

/// Ev kartı: şəkil, qiymət, başlıq, yer və vaxt, əsas xüsusiyyətlər.
class HomeCard extends StatelessWidget {
  const HomeCard({super.key, required this.l, this.extra});
  final HomeListing l;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final tags = <Widget>[
      if (l.perM2 != null) Pill('${fmtNum(l.perM2!)} ${l.cur}/m²', color: context.palette.muted),
      if (l.hasRepair) Pill('təmirli', color: context.palette.green),
      if (l.hasBillOfSale) Pill('kupça', color: context.palette.muted),
      if (l.hasMortgage) Pill('ipoteka', color: context.palette.muted),
      if (l.agency != null) Pill('agentlik', color: context.palette.muted),
    ];
    final meta = [l.subtitle, l.dateText].where((e) => e.isNotEmpty).join(' · ');
    return ListingTile(
      title: l.title.isNotEmpty ? l.title : l.h1 ?? 'bina.az',
      price: l.priceText, meta: meta, image: l.thumb, flags: tags, extra: extra,
      onLongPress: () { HapticFeedback.mediumImpact(); showHomeShare(context, l); },
      onTap: () => Navigator.of(context).push(fadeScaleRoute(BinaDetailScreen(listing: l))),
      save: CardSaveButton(
        listenable: HomeStore.instance, isSaved: () => HomeStore.instance.isFavorite(l.id),
        onToggle: () => HomeStore.instance.toggleFavorite(l)),
    );
  }
}

Future<void> showHomeShare(BuildContext context, HomeListing l) => showShareSheet(
      context,
      title: l.title.isEmpty ? (l.h1 ?? 'bina.az elanı') : l.title,
      subtitle: '${l.priceText}${l.subtitle.isNotEmpty ? ' · ${l.subtitle}' : ''}',
      text: homeShareText(l),
      url: l.url,
    );

// ───────────────────────── Elan səhifəsi ─────────────────────────

class BinaDetailScreen extends StatefulWidget {
  const BinaDetailScreen({super.key, required this.listing});
  final HomeListing listing;

  @override
  State<BinaDetailScreen> createState() => _BinaDetailScreenState();
}

class _BinaDetailScreenState extends State<BinaDetailScreen> {
  HomeListing get l => widget.listing;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    HomeStore.instance.addRecent(l);
    if (l.description == null || l.photos.isEmpty || !l.hasCoords) _loadDetails();
  }

  Future<void> _loadDetails() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await BinaAz.loadDetails(l);
    } catch (e) {
      _error = '$e'.replaceFirst('Exception: ', '');
    }
    if (mounted) setState(() => _loading = false);
  }

  void _open(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  /// Ən yaxın 2 metro stansiyası: məsafə və piyada vaxtı. Toxunanda piyada marşrut açılır.
  Widget? _metroRows() {
    if (!l.hasCoords || (l.city.isNotEmpty && l.city != 'Bakı')) return null;
    final near = nearestMetro(l.lat!, l.lng!);
    if (near.isEmpty) return null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.compact),
      child: Column(children: [
        for (final m in near)
          InkWell(
            onTap: () => _open(m.walkUrl(l.lat!, l.lng!)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.sm),
              child: Row(children: [
                Container(
                  width: AppSpace.gutter,
                  height: AppSpace.gutter,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: context.palette.red, borderRadius: BorderRadius.circular(AppRadius.tiny)),
                  child: const Text('M',
                      style: TextStyle(color: AppColors.onPhoto, fontWeight: FontWeight.w800, fontSize: AppFont.caption, height: 1)),
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Text('${m.station.name} m.',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: context.type.callout),
                ),
                Text(
                  m.walkable ? '${m.distanceText} · ~${m.walkMinutes} dəq' : m.distanceText,
                  style: context.type.callout.copyWith(
                    color: m.walkMinutes <= 10 ? context.palette.green : context.palette.muted,
                    fontFeatures: AppText.tab,
                  ),
                ),
                const SizedBox(width: AppSpace.xs),
                Icon(m.walkable ? Icons.directions_walk_rounded : Icons.directions_bus_outlined,
                    size: AppSize.inlineIcon, color: context.palette.faint),
              ]),
            ),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final photos = l.photos.isEmpty ? [if (l.thumb != null) l.thumb!] : l.photos;
    final desc = (l.description ?? '').trim();
    final title = (l.h1 ?? '').isNotEmpty ? l.h1! : l.title;
    final tiles = <StatTile>[
      if (l.rooms != null) StatTile(label: 'Otaq', value: '${l.rooms}'),
      if (l.area != null) StatTile(label: 'Sahə', value: l.areaText),
      if (l.floor != null && l.floors != null) StatTile(label: 'Mərtəbə', value: '${l.floor} / ${l.floors}'),
    ];
    final info = <Widget>[
      if (l.category != null) InfoRow('Kateqoriya', l.category!),
      InfoRow('Təmir', l.hasRepair ? 'var' : 'yoxdur'),
      if (l.deal == Deal.sale)
        InfoRow('Kupça', l.hasBillOfSale ? 'var' : 'yoxdur', color: l.hasBillOfSale ? context.palette.green : null),
      if (l.deal == Deal.sale) InfoRow('İpoteka', l.hasMortgage ? 'mümkündür' : 'yox'),
      if ((l.residence ?? '').isNotEmpty) InfoRow('Kompleks', l.residence!),
      if ((l.agency ?? '').isNotEmpty) InfoRow('Agentlik', l.agency!),
    ];
    return Scaffold(
      backgroundColor: context.palette.bg1,
      bottomNavigationBar: DetailBottomBar(
        listenable: HomeStore.instance,
        isSaved: () => HomeStore.instance.isFavorite(l.id),
        onToggleSave: () => HomeStore.instance.toggleFavorite(l),
        openLabel: 'bina.az-da aç',
        onOpen: () => _open(l.url),
      ),
      body: SafeArea(bottom: false, child: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.xs, AppSpace.lg, AppSpace.xl),
        children: [
          ListingOverview(
            title: title.isEmpty ? l.deal.label : title,
            meta: [l.deal.label, l.subtitle, 'bina.az'].where((s) => s.isNotEmpty).join(' · '),
            photos: photos, thumb: l.thumb, loading: _loading,
            onOpen: l.photos.isEmpty ? null : (i) => openPhotoViewer(context, l.photos, i),
            actions: [
              SquareIconButton(icon: Icons.ios_share_rounded, label: 'Paylaş', onTap: () => showHomeShare(context, l)),
            ],
            rows: [
              ('Elan qiyməti', l.priceText),
              if (l.perM2 != null) ('1 m²', '≈ ${fmtNum(l.perM2!)} ${l.cur}'),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
                    if (l.contactType != null)
                      Pill(l.contactType!, color: context.palette.muted, icon: Icons.person_outline_rounded)
                    else if (l.agency != null)
                      Pill('agentlik', color: context.palette.muted, icon: Icons.person_outline_rounded),
                    if (l.dateText.isNotEmpty) Pill(l.dateText, color: context.palette.muted, icon: Icons.schedule_rounded),
                    if (l.views != null) Pill('${l.views} baxış', color: context.palette.muted, icon: Icons.visibility_outlined),
                    if (l.isVipped) Pill('VIP', color: context.palette.orange),
          ]),
              if (tiles.isNotEmpty) ...[
                const SizedBox(height: AppSpace.md),
                FadeSlideIn(delay: const Duration(milliseconds: 40), child: StatsRow(tiles: tiles)),
              ],
              if (_error != null) ...[
                const SizedBox(height: AppSpace.md),
                ErrorState(
                  message: 'Detallar yüklənmədi: $_error',
                  onRetry: _error!.contains('silinib') ? null : _loadDetails,
                ),
              ],

              // ── Yer ──
              const SectionHeader('Yer'),
              LocationCard(
                mapsUrl: l.mapsUrl,
                lat: l.lat,
                lng: l.lng,
                title: l.address,
                subtitle: [l.location, if (l.city.isNotEmpty) l.city].where((e) => e.isNotEmpty).join(', '),
                loading: _loading,
                extra: _metroRows(),
              ),

              // ── Məlumat ──
              DetailSection('Məlumat', Icons.info_outline_rounded, InfoCard(rows: info), expanded: true),
              DetailSection('Təsvir', Icons.subject_rounded, TextCard(
                desc.isNotEmpty ? desc : (_loading ? 'Yüklənir...' : '(təsvir yoxdur)'),
                muted: desc.isEmpty,
              )),
        ],
      )),
    );
  }
}
