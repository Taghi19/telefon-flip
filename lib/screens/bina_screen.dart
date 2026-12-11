import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../avto/car_models.dart' show fmtNum;
import '../bina/bina.dart';
import '../location_card.dart';
import '../metro.dart';
import '../share.dart';
import '../ui.dart';
import 'results_screen.dart' show GlassBackButton;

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

  @override
  void initState() {
    super.initState();
    HomeStore.instance.load();
    _load();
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

  Future<void> _search() async {
    final f = _f!
      ..priceFrom = _int(_pFrom)
      ..priceTo = _int(_pTo)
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
      backgroundColor: AppColors.bg2,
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
      backgroundColor: AppColors.bg2,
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

  Widget _card(String title, IconData icon, Widget child, {Widget? trailing}) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(gradient: AppColors.accent, borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, size: 16, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
              if (trailing != null) trailing,
            ]),
            const SizedBox(height: 12),
            child,
          ]),
        ),
      );

  Widget _two(TextEditingController a, TextEditingController b) => Row(children: [
        Expanded(
          child: TextField(
              controller: a, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'min')),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: TextField(
              controller: b, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'maks')),
        ),
      ]);

  Widget _selector(String text, bool empty, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: fade(Colors.white, .06),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: fade(Colors.white, .12)),
          ),
          child: Row(children: [
            Expanded(
              child: Text(text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: empty ? AppColors.muted : AppColors.text, fontWeight: FontWeight.w600)),
            ),
            const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.muted),
          ]),
        ),
      );

  Widget _shortcut(IconData icon, String label, int n, Color c, VoidCallback onTap) =>
      ShortcutTile(icon: icon, label: label, count: n, onTap: onTap);

  @override
  Widget build(BuildContext context) {
    final f = _f;
    final bottom = MediaQuery.paddingOf(context).bottom;
    if (f == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final isLand = f.categoryId == '9';
    return Scaffold(
      body: Stack(children: [
        ListView(
          padding: EdgeInsets.fromLTRB(18, MediaQuery.paddingOf(context).top + 8, 18, 190 + bottom),
          children: [
            const FadeSlideIn(
              child: Row(children: [
                Icon(Icons.home_work_rounded, size: 64, color: AppColors.cyan),
                SizedBox(width: 16),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    GradientText('Bina',
                        style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: -.5)),
                    SizedBox(height: 4),
                    Text('bina.az elanları — satış, kirayə, günlük.',
                        style: TextStyle(color: AppColors.muted, height: 1.35)),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 14),
            ListenableBuilder(
              listenable: HomeStore.instance,
              builder: (context, _) {
                final st = HomeStore.instance;
                return Row(children: [
                  Expanded(
                    child: _shortcut(Icons.bookmark_rounded, 'Saxlanılan', st.favorites.length, AppColors.pink,
                        () => Navigator.of(context).push(fadeScaleRoute(const HomeListScreen(favorites: true)))),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _shortcut(Icons.history_rounded, 'Baxılan', st.recent.length, AppColors.cyan,
                        () => Navigator.of(context).push(fadeScaleRoute(const HomeListScreen(favorites: false)))),
                  ),
                ]);
              },
            ),
            _card(
              'Elan növü',
              Icons.swap_horiz_rounded,
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final d in Deal.values)
                  GlowChip(label: d.label, selected: f.deal == d, onTap: () => setState(() => f.deal = d)),
              ]),
            ),
            _card(
              'Əmlak',
              Icons.apartment_rounded,
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final c in binaCategories)
                  GlowChip(label: c.$2, selected: f.categoryId == c.$1, onTap: () => setState(() => f.categoryId = c.$1)),
              ]),
            ),
            _card(
              'Yer',
              Icons.place_rounded,
              Column(children: [
                _selector(f.cityName, false, _pickCity),
                if (f.cityId == '1') ...[
                  const SizedBox(height: 10),
                  _selector(
                    f.locationIds.isEmpty ? 'Rayon / metro / qəsəbə (boş = hamısı)' : f.locationNames.values.join(', '),
                    f.locationIds.isEmpty,
                    _pickPlaces,
                  ),
                ],
              ]),
              trailing: f.locationIds.isEmpty
                  ? null
                  : GestureDetector(
                      onTap: () => setState(() {
                        f
                          ..locationIds = {}
                          ..locationNames = {};
                      }),
                      child: const Pill('Təmizlə', color: AppColors.muted, icon: Icons.close_rounded),
                    ),
            ),
            if (!isLand)
              _card(
                'Otaq sayı',
                Icons.meeting_room_rounded,
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final r in ['1', '2', '3', '4', '5+'])
                    GlowChip(
                      label: r,
                      selected: f.roomIds.contains(r),
                      onTap: () => setState(() => f.roomIds.contains(r) ? f.roomIds.remove(r) : f.roomIds.add(r)),
                    ),
                ]),
              ),
            _card('Qiymət (₼${f.deal.suffix})', Icons.payments_rounded, _two(_pFrom, _pTo)),
            _card(isLand ? 'Sahə (sot)' : 'Sahə (m²)', Icons.square_foot_rounded, _two(_aFrom, _aTo)),
            if (!isLand)
              _card(
                'Təmir',
                Icons.format_paint_rounded,
                Wrap(spacing: 8, runSpacing: 8, children: [
                  GlowChip(label: 'Fərqi yoxdur', selected: f.hasRepair == null, onTap: () => setState(() => f.hasRepair = null)),
                  GlowChip(label: 'Təmirli', selected: f.hasRepair == true, onTap: () => setState(() => f.hasRepair = true)),
                  GlowChip(label: 'Təmirsiz', selected: f.hasRepair == false, onTap: () => setState(() => f.hasRepair = false)),
                ]),
              ),
            _card(
              'Sıralama',
              Icons.sort_rounded,
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final s in binaSorts)
                  GlowChip(label: s.$2, selected: f.sort == s.$1, onTap: () => setState(() => f.sort = s.$1)),
              ]),
            ),
          ],
        ),
        Positioned(
          left: 22,
          right: 22,
          bottom: bottom + 96,
          child: GradientButton(label: 'Elan axtar', icon: Icons.search_rounded, onTap: _search),
        ),
      ]),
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
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .8,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
            child: Row(children: [
              Expanded(child: Text(widget.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
              if (multi != null) TextButton(onPressed: () => Navigator.pop(context), child: const Text('Hazır')),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Axtar...',
                prefixIcon: Icon(Icons.search_rounded, color: AppColors.muted),
              ),
              onChanged: (v) => setState(() => _q = v.trim()),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView.builder(
              itemCount: items.length,
              itemBuilder: (_, i) {
                final it = items[i];
                final g = widget.group?.call(it);
                final header = g != null && (i == 0 || widget.group!(items[i - 1]) != g)
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(18, 14, 18, 4),
                        child: Text(g.toUpperCase(),
                            style: const TextStyle(color: AppColors.cyan, fontWeight: FontWeight.w800, fontSize: 12)),
                      )
                    : null;
                final Widget tile = multi == null
                    ? ListTile(title: Text(widget.label(it)), onTap: () => Navigator.pop(context, it))
                    : CheckboxListTile(
                        value: multi.contains(widget.idOf!(it)),
                        title: Text(widget.label(it)),
                        onChanged: (v) =>
                            setState(() => v == true ? multi.add(widget.idOf!(it)) : multi.remove(widget.idOf!(it))),
                      );
                return header == null ? tile : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [header, tile]);
              },
            ),
          ),
        ]),
      ),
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
  bool _loading = false;
  String? _error;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _more();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 600) _more();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _more() async {
    if (_loading || !_hasNext) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final p = await BinaAz.search(widget.filters, cursor: _cursor);
      _total = p.total;
      _cursor = p.cursor;
      _hasNext = p.hasNext && p.items.isNotEmpty;
      _items.addAll(p.items.where((l) => _seen.add(l.id)));
      HomeStore.instance.refreshFrom(p.items);
    } catch (e) {
      _error = '$e'.replaceFirst('Exception: ', '');
    }
    if (mounted) setState(() => _loading = false);
  }

  void _resort(String s) {
    if (widget.filters.sort == s) return;
    widget.filters.sort = s;
    setState(() {
      _items.clear();
      _seen.clear();
      _cursor = null;
      _hasNext = true;
    });
    _more();
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.filters;
    final top = MediaQuery.paddingOf(context).top;
    final where = [f.cityName, ...f.locationNames.values.take(2), if (f.locationNames.length > 2) '…'].join(', ');
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          _items.clear();
          _seen.clear();
          _cursor = null;
          _hasNext = true;
          await _more();
        },
        child: ListView.builder(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(16, top + 8, 16, 40),
          itemCount: _items.length + 2,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const GlassBackButton(),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        GradientText(_total == 0 && _loading ? 'Axtarılır...' : '${fmtNum(_total)} elan',
                            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                        Text('${f.deal.label} · $where', style: const TextStyle(color: AppColors.muted)),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final s in binaSorts) GlowChip(label: s.$2, selected: f.sort == s.$1, onTap: () => _resort(s.$1)),
                  ]),
                ]),
              );
            }
            if (i == _items.length + 1) {
              if (_error != null) {
                return Column(children: [
                  Pill(_error!, color: AppColors.orange, icon: Icons.warning_amber_rounded),
                  TextButton.icon(
                      onPressed: _more, icon: const Icon(Icons.refresh_rounded), label: const Text('Yenidən cəhd et')),
                ]);
              }
              if (_loading) {
                return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
              }
              if (_items.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.only(top: 40),
                  child: Text('Uyğun elan yoxdur.', style: TextStyle(color: AppColors.muted)),
                );
              }
              return const SizedBox(height: 20);
            }
            final l = _items[i - 1];
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: FadeSlideIn(delay: Duration(milliseconds: 30 * (i % 10)), child: HomeCard(l: l)),
            );
          },
        ),
      ),
    );
  }
}

// ───────────────────────── Sevimlilər / son baxılanlar ─────────────────────────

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
            padding: EdgeInsets.fromLTRB(16, top + 8, 16, 40),
            itemCount: list.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const GlassBackButton(),
                      const SizedBox(width: 14),
                      Expanded(
                        child: GradientText(favorites ? 'Sevimli evlər' : 'Son baxdıqlarım',
                            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                      ),
                      if (!favorites && list.isNotEmpty)
                        GestureDetector(
                          onTap: st.clearRecent,
                          child: const Pill('Təmizlə', color: AppColors.muted, icon: Icons.delete_outline_rounded),
                        ),
                    ]),
                    if (list.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 40),
                        child: Text(
                          favorites ? 'Hələ sevimli elan yoxdur.\nElanda ♥ düyməsinə toxun.' : 'Hələ heç bir elana baxmamısan.',
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ),
                  ]),
                );
              }
              final l = list[i - 1];
              final drop = favorites ? st.dropOf(l) : null;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  HomeCard(l: l),
                  if (drop != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6, left: 8),
                      child: Pill('Saxlayandan bəri −${fmtNum(drop)} ${l.cur}',
                          color: AppColors.green, icon: Icons.south_rounded),
                    ),
                ]),
              );
            },
          );
        },
      ),
    );
  }
}

// ───────────────────────── Kart ─────────────────────────

class HomeCard extends StatelessWidget {
  const HomeCard({super.key, required this.l});
  final HomeListing l;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).push(fadeScaleRoute(BinaDetailScreen(listing: l))),
      onLongPress: () {
        HapticFeedback.mediumImpact();
        showHomeShare(context, l);
      },
      child: Glass(
        padding: const EdgeInsets.all(10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(width: 112, height: 90, child: netImage(l.thumb)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Text(l.priceText, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                ),
                HomeFavButton(l: l, size: 20),
              ]),
              if (l.title.isNotEmpty)
                Text(l.title,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
              if (l.subtitle.isNotEmpty)
                Text(l.subtitle,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
              const SizedBox(height: 4),
              Wrap(spacing: 4, runSpacing: 4, children: [
                if (l.perM2 != null) Pill('${fmtNum(l.perM2!)} ${l.cur}/m²', color: AppColors.cyan),
                if (l.hasRepair) const Pill('təmirli', color: AppColors.green),
                if (l.hasBillOfSale) const Pill('kupça', color: AppColors.blue),
                if (l.hasMortgage) const Pill('ipoteka', color: AppColors.violet),
                if (l.agency != null) const Pill('agentlik', color: AppColors.pink),
                if (l.dateText.isNotEmpty) Pill(l.dateText, color: AppColors.muted),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

class HomeFavButton extends StatelessWidget {
  const HomeFavButton({super.key, required this.l, this.size = 22});
  final HomeListing l;
  final double size;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: HomeStore.instance,
        builder: (context, _) {
          final on = HomeStore.instance.isFavorite(l.id);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () async {
              HapticFeedback.lightImpact();
              final saved = await HomeStore.instance.toggleFavorite(l);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(SnackBar(
                  content: Text(saved ? 'Sevimlilərə əlavə olundu' : 'Sevimlilərdən silindi'),
                  duration: const Duration(seconds: 2),
                ));
            },
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: Icon(
                on ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                size: size,
                color: on ? AppColors.pink : AppColors.muted,
              ),
            ),
          );
        },
      );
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
  int _page = 0;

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

  void _openPhoto(int i) {
    Navigator.of(context).push(PageRouteBuilder(
      opaque: false,
      barrierColor: Colors.black,
      pageBuilder: (_, __, ___) => Scaffold(
        backgroundColor: Colors.black,
        body: Stack(children: [
          PageView(
            controller: PageController(initialPage: i),
            children: [
              for (final u in l.photos) InteractiveViewer(maxScale: 5, child: Center(child: Image.network(u))),
            ],
          ),
          Positioned(top: MediaQuery.paddingOf(context).top + 8, left: 16, child: const GlassBackButton()),
        ]),
      ),
      transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
    ));
  }

  Widget _iconBtn(IconData icon, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Glass(blur: true, radius: 16, padding: const EdgeInsets.all(10), child: Icon(icon, size: 20, color: AppColors.text)),
      );

  /// Ən yaxın 2 metro stansiyası: məsafə və piyada vaxtı. Toxunanda piyada marşrut açılır.
  Widget? _metroRows() {
    if (!l.hasCoords || (l.city.isNotEmpty && l.city != 'Bakı')) return null;
    final near = nearestMetro(l.lat!, l.lng!);
    if (near.isEmpty) return null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(children: [
        for (final m in near)
          InkWell(
            onTap: () => _open(m.walkUrl(l.lat!, l.lng!)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.lg, 8, AppSpace.lg, 8),
              child: Row(children: [
                Container(
                  width: 20,
                  height: 20,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: AppColors.red, borderRadius: BorderRadius.circular(5)),
                  child: const Text('M',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 11, height: 1)),
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Text('${m.station.name} m.',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.callout),
                ),
                Text(
                  m.walkable ? '${m.distanceText} · ~${m.walkMinutes} dəq' : m.distanceText,
                  style: AppText.callout.copyWith(
                    color: m.walkMinutes <= 10 ? AppColors.green : AppColors.muted,
                    fontFeatures: AppText.tab,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(m.walkable ? Icons.directions_walk_rounded : Icons.directions_bus_outlined,
                    size: 16, color: AppColors.faint),
              ]),
            ),
          ),
      ]),
    );
  }

  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 110, child: Text(k, style: const TextStyle(color: AppColors.muted))),
          Expanded(child: Text(v, style: const TextStyle(fontWeight: FontWeight.w600))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final photos = l.photos.isEmpty ? [if (l.thumb != null) l.thumb!] : l.photos;
    final desc = (l.description ?? '').trim();
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          SizedBox(
            height: 300 + top,
            child: Stack(children: [
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(34)),
                  child: photos.isEmpty
                      ? Container(color: Colors.black26)
                      : PageView.builder(
                          itemCount: photos.length,
                          onPageChanged: (i) => setState(() => _page = i),
                          itemBuilder: (_, i) => GestureDetector(
                            onTap: l.photos.isEmpty ? null : () => _openPhoto(i),
                            child: netImage(photos[i]),
                          ),
                        ),
                ),
              ),
              Positioned(
                top: top + 8,
                left: 16,
                right: 16,
                child: Row(children: [
                  const GlassBackButton(),
                  const Spacer(),
                  Glass(blur: true, radius: 16, padding: const EdgeInsets.all(8), child: HomeFavButton(l: l)),
                  const SizedBox(width: 8),
                  _iconBtn(Icons.ios_share_rounded, () => showHomeShare(context, l)),
                  const SizedBox(width: 8),
                  _iconBtn(Icons.open_in_new_rounded, () => _open(l.url)),
                ]),
              ),
              if (photos.length > 1)
                Positioned(bottom: 14, right: 18, child: Pill('${_page + 1}/${photos.length}', color: AppColors.text)),
              if (_loading) const Center(child: CircularProgressIndicator()),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 40),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Glass(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if ((l.h1 ?? '').isNotEmpty)
                    Text(l.h1!, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))
                  else if (l.title.isNotEmpty)
                    Text(l.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  if (l.subtitle.isNotEmpty) Text(l.subtitle, style: const TextStyle(color: AppColors.muted)),
                  const SizedBox(height: 10),
                  GradientText(l.priceText, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900)),
                  if (l.perM2 != null)
                    Text('1 m² ≈ ${fmtNum(l.perM2!)} ${l.cur}', style: const TextStyle(color: AppColors.muted)),
                  const SizedBox(height: 10),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    Pill(l.deal.label, color: AppColors.violet),
                    if (l.contactType != null)
                      Pill(l.contactType!, color: AppColors.pink, icon: Icons.person_rounded)
                    else if (l.agency != null)
                      const Pill('agentlik', color: AppColors.pink, icon: Icons.person_rounded),
                    if (l.dateText.isNotEmpty) Pill(l.dateText, color: AppColors.blue, icon: Icons.schedule_rounded),
                    if (l.views != null) Pill('${l.views} baxış', color: AppColors.cyan, icon: Icons.visibility_rounded),
                    if (l.isVipped) const Pill('VIP', color: AppColors.orange),
                  ]),
                ]),
              ),
              if (_error != null) ...[
                const SizedBox(height: 14),
                Glass(
                  borderColor: fade(AppColors.orange, .5),
                  child: Row(children: [
                    Expanded(
                      child: Text('Detallar yüklənmədi: $_error', style: const TextStyle(color: AppColors.orange)),
                    ),
                    if (!_error!.contains('silinib'))
                      TextButton.icon(
                          onPressed: _loadDetails,
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: const Text('Yenidən')),
                  ]),
                ),
              ],
              const SizedBox(height: 14),
              Glass(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Məlumat', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  const SizedBox(height: 6),
                  if (l.category != null) _row('Kateqoriya', l.category!),
                  if (l.rooms != null) _row('Otaq', '${l.rooms}'),
                  if (l.area != null) _row('Sahə', l.areaText),
                  if (l.floor != null && l.floors != null) _row('Mərtəbə', '${l.floor} / ${l.floors}'),
                  _row('Təmir', l.hasRepair ? 'var' : 'yoxdur'),
                  if (l.deal == Deal.sale) _row('Kupça', l.hasBillOfSale ? 'var' : 'yoxdur'),
                  if (l.deal == Deal.sale) _row('İpoteka', l.hasMortgage ? 'mümkündür' : 'yox'),
                  if (l.residence != null && l.residence!.isNotEmpty) _row('Kompleks', l.residence!),
                  if (l.agency != null && l.agency!.isNotEmpty) _row('Agentlik', l.agency!),
                ]),
              ),
              const SizedBox(height: 14),
              LocationCard(
                mapsUrl: l.mapsUrl,
                lat: l.lat,
                lng: l.lng,
                title: l.address,
                subtitle: [l.location, if (l.city.isNotEmpty) l.city].where((e) => e.isNotEmpty).join(', '),
                loading: _loading,
                extra: _metroRows(),
              ),
              const SizedBox(height: 14),
              Glass(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Təsvir', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  const SizedBox(height: 8),
                  SelectableText(
                    desc.isNotEmpty ? desc : (_loading ? 'Yüklənir...' : '(təsvir yoxdur)'),
                    style: const TextStyle(height: 1.45, color: AppColors.text),
                  ),
                ]),
              ),
              const SizedBox(height: 20),
              GradientButton(
                label: 'bina.az-da aç (zəng / mesaj)',
                icon: Icons.call_rounded,
                onTap: () => _open(l.url),
              ),
            ]),
          ),
        ],
      ),
    );
  }
}
