import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../avto/car_analysis.dart';
import '../avto/car_models.dart';
import '../avto/car_store.dart';
import '../avto/turbo.dart';
import '../ui.dart';
import 'avto_detail_screen.dart';
import 'compare_screen.dart';
import 'detail_parts.dart';

class AvtoScreen extends StatefulWidget {
  const AvtoScreen({super.key});

  @override
  State<AvtoScreen> createState() => _AvtoScreenState();
}

class _AvtoScreenState extends State<AvtoScreen> {
  CarFilters? _f;
  bool _busy = false;
  String _progress = '';
  final _yFrom = TextEditingController();
  final _yTo = TextEditingController();
  final _pFrom = TextEditingController();
  final _pTo = TextEditingController();
  final _km = TextEditingController();

  static const _prefsKey = 'car_filters_v2';

  @override
  void initState() {
    super.initState();
    _load();
    CarStore.instance.load();
  }

  @override
  void dispose() {
    for (final c in [_yFrom, _yTo, _pFrom, _pTo, _km]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final s = (await SharedPreferences.getInstance()).getString(_prefsKey);
    CarFilters f;
    try {
      f = s == null ? CarFilters() : CarFilters.fromJson(jsonDecode(s) as Map<String, dynamic>);
    } catch (_) {
      f = CarFilters();
    }
    _yFrom.text = f.yearFrom?.toString() ?? '';
    _yTo.text = f.yearTo?.toString() ?? '';
    _pFrom.text = f.priceFrom?.toString() ?? '';
    _pTo.text = f.priceTo?.toString() ?? '';
    _km.text = f.mileageTo?.toString() ?? '';
    if (mounted) setState(() => _f = f);
  }

  Future<void> _save(CarFilters f) async =>
      (await SharedPreferences.getInstance()).setString(_prefsKey, jsonEncode(f.toJson()));

  int? _int(TextEditingController c) => int.tryParse(c.text.replaceAll(RegExp(r'[^\d]'), ''));

  Future<void> _search() async {
    FocusScope.of(context).unfocus();
    final f = _f!;
    f
      ..yearFrom = _int(_yFrom)
      ..yearTo = _int(_yTo)
      ..priceFrom = _int(_pFrom)
      ..priceTo = _int(_pTo)
      ..mileageTo = _int(_km);
    await _save(f);
    setState(() {
      _busy = true;
      _progress = 'Başlayır...';
    });
    try {
      final res = await searchCars(f, onProgress: (p) {
        if (mounted) setState(() => _progress = p);
      });
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      Navigator.of(context).push(fadeScaleRoute(AvtoResultsScreen(result: res, filters: f)));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'.replaceFirst('Exception: ', ''))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  // ───────────── Marka / model seçimi ─────────────

  Future<void> _pickMake() async {
    List<CarMake> makes;
    try {
      makes = await TurboAz.makes();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'.replaceFirst('Exception: ', ''))));
      }
      return;
    }
    if (!mounted) return;
    final picked = await showModalBottomSheet<CarMake>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _PickerSheet<CarMake>(
        title: 'Marka',
        items: makes,
        label: (m) => m.name,
      ),
    );
    if (picked == null) return;
    setState(() {
      _f!
        ..make = picked
        ..modelIds = {}
        ..modelNames = {};
    });
  }

  Future<void> _pickModels() async {
    final f = _f!;
    if (f.make == null) return _pickMake();
    List<CarModel> models;
    try {
      models = await TurboAz.models(f.make!.id);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'.replaceFirst('Exception: ', ''))));
      }
      return;
    }
    if (!mounted) return;
    final selected = {...f.modelIds};
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _PickerSheet<CarModel>(
        title: '${f.make!.name} — model',
        items: models,
        label: (m) => m.isGroup ? '${m.name} (hamısı)' : m.name,
        multi: selected,
        idOf: (m) => m.id,
      ),
    );
    setState(() {
      f.modelIds = selected;
      f.modelNames = {
        for (final m in models)
          if (selected.contains(m.id)) m.id: m.name,
      };
    });
  }

  // ───────────── Seçim pəncərələri ─────────────

  void _editYears() =>
      showFilterSheet(context, 'Buraxılış ili', (_) => rangeFields(_yFrom, _yTo), onClosed: _refresh);

  void _editPrice() => showFilterSheet(context, 'Qiymət (₼)', (_) => rangeFields(_pFrom, _pTo), onClosed: _refresh);

  void _editKm() => showFilterSheet(
        context,
        'Yürüş',
        (_) => TextField(
          controller: _km,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(labelText: 'maks km'),
        ),
        onClosed: _refresh,
      );

  void _editDiscount() {
    final f = _f!;
    showFilterSheet(
      context,
      'Bazardan ucuzluq',
      (ss) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(f.minDiscount == 0 ? 'Hamısı' : '≥ ${f.minDiscount}%', style: context.type.priceL),
        const SizedBox(height: 4),
        Text('Elan bazar ortasından ən azı bu qədər ucuz olmalıdır.', style: context.type.footnote),
        Slider(
          value: f.minDiscount.toDouble(),
          min: 0,
          max: 40,
          divisions: 8,
          onChanged: (v) {
            if (v.round() != f.minDiscount) HapticFeedback.selectionClick();
            ss(() => f.minDiscount = v.round());
          },
        ),
      ]),
      onClosed: _refresh,
    );
  }

  void _editPages() {
    final f = _f!;
    showFilterSheet(
      context,
      'Axtarış dərinliyi',
      (ss) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        chipWrap<int>(const [3, 5, 10, 20], (p) => f.pages == p, (p) => '~${p * 30} elan', (p) => ss(() => f.pages = p)),
        const SizedBox(height: AppSpace.md),
        Text('Çox elan — daha dəqiq bazar ortası, amma axtarış uzun çəkir.', style: context.type.caption),
      ]),
      onClosed: _refresh,
    );
  }

  // ───────────── UI ─────────────

  @override
  Widget build(BuildContext context) {
    final f = _f;
    final pad = MediaQuery.paddingOf(context);
    if (f == null) return const PageSkeleton();
    final on = !_busy;
    return Scaffold(
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Stack(children: [
          ListView(
            padding: EdgeInsets.fromLTRB(AppSpace.lg, pad.top + AppSpace.md, AppSpace.lg, pad.bottom + 120),
            children: [
              const TabHeader(
                icon: Icons.directions_car_filled_rounded,
                title: 'Avto',
                subtitle: 'turbo.az elanları — qiymət və bazar ortası ilə',
              ),
              const SizedBox(height: AppSpace.lg),
              ListenableBuilder(
                listenable: Listenable.merge([CarStore.instance, carCompare]),
                builder: (context, _) {
                  final st = CarStore.instance;
                  return Row(children: [
                    Expanded(
                      child: ShortcutTile(
                        icon: Icons.bookmark_rounded,
                        label: 'Saxlanılan',
                        count: st.favorites.length,
                        onTap: () => Navigator.of(context).push(fadeScaleRoute(const CarListScreen(favorites: true))),
                      ),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: ShortcutTile(
                        icon: Icons.history_rounded,
                        label: 'Baxılan',
                        count: st.recent.length,
                        onTap: () => Navigator.of(context).push(fadeScaleRoute(const CarListScreen(favorites: false))),
                      ),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: ShortcutTile(
                        icon: Icons.compare_arrows_rounded,
                        label: 'Müqayisə',
                        count: carCompare.count,
                        onTap: () => Navigator.of(context).push(fadeScaleRoute(const CarCompareScreen())),
                      ),
                    ),
                  ]);
                },
              ),

              // ── Maşın ──
              const SectionHeader('Maşın'),
              Glass(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  FilterRow(
                    icon: Icons.directions_car_outlined,
                    label: 'Marka',
                    value: f.make?.name ?? 'Hamısı',
                    accent: f.make != null,
                    enabled: on,
                    onTap: _pickMake,
                    onClear: f.make == null
                        ? null
                        : () => setState(() {
                              f
                                ..make = null
                                ..modelIds = {}
                                ..modelNames = {};
                            }),
                  ),
                  filterDivider,
                  FilterRow(
                    icon: Icons.category_outlined,
                    label: 'Model',
                    value: f.make == null
                        ? 'Əvvəl marka seç'
                        : (f.modelIds.isEmpty ? 'Hamısı' : f.modelNames.values.join(', ')),
                    accent: f.modelIds.isNotEmpty,
                    enabled: on,
                    onTap: _pickModels,
                    onClear: f.modelIds.isEmpty
                        ? null
                        : () => setState(() {
                              f
                                ..modelIds = {}
                                ..modelNames = {};
                            }),
                  ),
                  filterDivider,
                  FilterRow(
                    icon: Icons.calendar_month_outlined,
                    label: 'Buraxılış ili',
                    value: rangeSummary(_yFrom.text, _yTo.text),
                    enabled: on,
                    onTap: _editYears,
                  ),
                  filterDivider,
                  FilterRow(
                    icon: Icons.speed_rounded,
                    label: 'Yürüş',
                    value: _km.text.trim().isEmpty ? 'İstənilən' : '≤ ${_km.text.trim()} km',
                    enabled: on,
                    onTap: _editKm,
                  ),
                ]),
              ),

              // ── Qiymət ──
              const SectionHeader('Qiymət'),
              Glass(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  FilterRow(
                    icon: Icons.payments_outlined,
                    label: 'Qiymət',
                    value: rangeSummary(_pFrom.text, _pTo.text, unit: '₼'),
                    enabled: on,
                    onTap: _editPrice,
                  ),
                  filterDivider,
                  FilterRow(
                    icon: Icons.trending_down_rounded,
                    label: 'Bazardan ucuz',
                    value: f.minDiscount == 0 ? 'Hamısı' : '≥ ${f.minDiscount}%',
                    accent: f.minDiscount > 0,
                    enabled: on,
                    onTap: _editDiscount,
                  ),
                  filterDivider,
                  FilterRow(
                    icon: Icons.layers_outlined,
                    label: 'Axtarış dərinliyi',
                    value: '~${f.pages * 30} elan',
                    enabled: on,
                    onTap: _editPages,
                  ),
                ]),
              ),

              // ── Satıcı və vəziyyət ──
              const SectionHeader('Satıcı və vəziyyət'),
              Glass(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  FilterSwitchRow(
                    label: 'Vuruğu yoxdur',
                    sub: 'turbo.az filtri',
                    value: f.notCrashed,
                    enabled: on,
                    onChanged: (v) => setState(() => f.notCrashed = v),
                  ),
                  const Divider(indent: AppSpace.lg),
                  FilterSwitchRow(
                    label: 'Rənglənməyib',
                    sub: 'turbo.az filtri',
                    value: f.notPainted,
                    enabled: on,
                    onChanged: (v) => setState(() => f.notPainted = v),
                  ),
                  const Divider(indent: AppSpace.lg),
                  FilterSwitchRow(
                    label: 'Yalnız şəxsi satıcılar',
                    sub: 'Salonları gizlət',
                    value: f.onlyPrivate,
                    enabled: on,
                    onChanged: (v) => setState(() => f.onlyPrivate = v),
                  ),
                  const Divider(indent: AppSpace.lg),
                  FilterSwitchRow(
                    label: '"Sifarişlə" elanları gizlət',
                    sub: 'Hələ Azərbaycanda olmayan maşınlar',
                    value: f.hideToOrder,
                    enabled: on,
                    onChanged: (v) => setState(() => f.hideToOrder = v),
                  ),
                ]),
              ),
            ],
          ),

          // ── Axtar düyməsi ──
          Positioned(
            left: AppSpace.lg,
            right: AppSpace.lg,
            bottom: pad.bottom + AppSpace.md,
            child: SearchBarButton(
              label: 'Maşın axtar',
              icon: Icons.search_rounded,
              busy: _busy,
              progress: _progress,
              onTap: _search,
            ),
          ),
        ]),
      ),
    );
  }
}

// ───────────────────────── Seçim pəncərəsi ─────────────────────────

class _PickerSheet<T> extends StatefulWidget {
  const _PickerSheet({
    required this.title,
    required this.items,
    required this.label,
    this.multi,
    this.idOf,
  });
  final String title;
  final List<T> items;
  final String Function(T) label;
  final Set<String>? multi; // verilibsə çoxlu seçim
  final String Function(T)? idOf;

  @override
  State<_PickerSheet<T>> createState() => _PickerSheetState<T>();
}

class _PickerSheetState<T> extends State<_PickerSheet<T>> {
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
            width: 36,
            height: 4,
            margin: const EdgeInsets.only(top: AppSpace.sm, bottom: AppSpace.md),
            decoration: BoxDecoration(color: context.palette.border, borderRadius: BorderRadius.circular(2)),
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
              prefixIcon: Icon(Icons.search_rounded, size: 20),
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
              if (multi == null) {
                return ListTile(
                  title: Text(widget.label(it), style: context.type.callout),
                  trailing: Icon(Icons.chevron_right_rounded, size: 18, color: context.palette.faint),
                  onTap: () => Navigator.pop(context, it),
                );
              }
              final id = widget.idOf!(it);
              return CheckboxListTile(
                value: multi.contains(id),
                activeColor: context.palette.green,
                checkColor: context.palette.onGreen,
                title: Text(widget.label(it), style: context.type.callout),
                onChanged: (v) => setState(() => v == true ? multi.add(id) : multi.remove(id)),
              );
            },
          ),
        ),
      ]),
    );
  }
}

// ───────────────────────── Nəticələr ─────────────────────────

class AvtoResultsScreen extends StatefulWidget {
  const AvtoResultsScreen({super.key, required this.result, required this.filters});
  final CarSearchResult result;
  final CarFilters filters;

  @override
  State<AvtoResultsScreen> createState() => _AvtoResultsScreenState();
}

class _AvtoResultsScreenState extends State<AvtoResultsScreen> {
  String _view = 'all'; // all | new | cheap
  String _sort = 'default'; // default | cheap | price

  static const _sorts = <(String, String)>[
    ('default', 'Ən təzə'),
    ('cheap', 'Bazardan ən ucuz'),
    ('price', 'Qiymət: ucuzdan bahaya'),
  ];

  Future<void> _pickSort() async {
    final s = await showChoiceSheet<String>(context, title: 'Sırala', options: _sorts, selected: _sort);
    if (s != null && mounted) setState(() => _sort = s);
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.result.items;
    final newCount = all.where((l) => l.isNew).length;
    final cheapCount = all.where((l) => (l.discount ?? 0) >= .1).length;
    final items = switch (_view) {
      'new' => all.where((l) => l.isNew).toList(),
      'cheap' => all.where((l) => (l.discount ?? 0) >= .1).toList(),
      _ => [...all],
    };
    if (_sort == 'cheap') {
      items.sort((a, b) => (b.discount ?? -1).compareTo(a.discount ?? -1));
    } else if (_sort == 'price') {
      items.sort((a, b) => a.price.compareTo(b.price));
    }
    final sortLabel = _sorts.firstWhere((s) => s.$1 == _sort).$2;
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      body: ListView.builder(
        padding: EdgeInsets.fromLTRB(AppSpace.lg, top + AppSpace.sm, AppSpace.lg, 40),
        itemCount: items.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ResultsHeader(
                title: '${all.length} elan',
                subtitle: [
                  '${widget.result.scanned} elana baxıldı',
                  if (newCount > 0) '$newCount yeni',
                  if (cheapCount > 0) '$cheapCount-i bazardan ≥10% ucuz',
                ].join(' · '),
                errors: widget.result.errors,
              ),
              const SizedBox(height: AppSpace.md),
              ChipStrip(children: [
                GlowChip(label: 'Hamısı', selected: _view == 'all', onTap: () => setState(() => _view = 'all')),
                GlowChip(
                    label: 'Yeni ($newCount)', selected: _view == 'new', onTap: () => setState(() => _view = 'new')),
                GlowChip(
                    label: 'Ucuz ≥10% ($cheapCount)',
                    selected: _view == 'cheap',
                    onTap: () => setState(() => _view = 'cheap')),
              ]),
              SectionHeader('${items.length} elan', trailing: SortControl(label: sortLabel, onTap: _pickSort)),
              if (items.isEmpty)
                EmptyState(
                  icon: Icons.search_off_rounded,
                  title: 'Uyğun elan yoxdur',
                  message: _view == 'all'
                      ? 'Filtrləri genişləndir: başqa marka, geniş qiymət və ya il aralığı.'
                      : 'Bu bölmədə elan yoxdur — "Hamısı"-nı seç.',
                ),
            ]);
          }
          final l = items[i - 1];
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.sm),
            child: FadeSlideIn(
              delay: Duration(milliseconds: 25 * (i < 8 ? i : 0)),
              child: CarCard(l: l),
            ),
          );
        },
      ),
    );
  }
}

// ───────────────────────── Saxlanılan / Baxılan ─────────────────────────

class CarListScreen extends StatelessWidget {
  const CarListScreen({super.key, required this.favorites});
  final bool favorites;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      body: ListenableBuilder(
        listenable: CarStore.instance,
        builder: (context, _) {
          final st = CarStore.instance;
          final fav = st.favorites;
          final cars = favorites ? fav.map((e) => e.car).toList() : st.recent;
          return ListView.builder(
            padding: EdgeInsets.fromLTRB(AppSpace.lg, top + AppSpace.sm, AppSpace.lg, 40),
            itemCount: cars.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.md),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    ResultsHeader(
                      title: favorites ? 'Saxlanılan' : 'Baxılan',
                      subtitle: cars.isEmpty ? null : '${cars.length} maşın',
                      trailing: !favorites && cars.isNotEmpty
                          ? TextButton(onPressed: st.clearRecent, child: const Text('Təmizlə'))
                          : null,
                    ),
                    if (cars.isEmpty)
                      EmptyState(
                        icon: favorites ? Icons.bookmark_border_rounded : Icons.history_rounded,
                        title: favorites ? 'Saxlanılan maşın yoxdur' : 'Hələ heç bir elana baxmamısan',
                        message: favorites ? 'Elanda "Saxla" düyməsinə bas — qiyməti düşəndə burada görünəcək.' : null,
                      ),
                  ]),
                );
              }
              final l = cars[i - 1];
              final drop = favorites ? fav[i - 1].drop : null;
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.sm),
                child: CarCard(
                  l: l,
                  extra: drop == null
                      ? null
                      : Pill('Saxlayandan bəri −${fmtNum(drop)} ₼', color: context.palette.green, icon: Icons.south_rounded),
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

/// Maşın kartı: şəkil, ad, qiymət + bazar fərqi, şəhər və vaxt, ən vacib siqnallar.
class CarCard extends StatelessWidget {
  const CarCard({super.key, required this.l, this.extra});
  final CarListing l;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final d = l.discount;
    final flags = <Widget>[
      if (l.isNew) Pill('yeni', color: context.palette.green),
      if (l.priceDrop != null) Pill('−${fmtNum(l.priceDrop!)} ₼ endirim', color: context.palette.green, icon: Icons.south_rounded),
      for (final r in l.redFlags) Pill(r, color: context.palette.red),
      for (final w in l.warnings) Pill(w, color: context.palette.orange),
    ];
    final meta = [if (l.city.isNotEmpty) l.city, if (l.dateText.isNotEmpty) l.dateText, if (l.isSalon) 'salon'];
    return GestureDetector(
      onLongPress: () {
        HapticFeedback.mediumImpact();
        showCarShare(context, l);
      },
      child: Tilt3D(
        onTap: () => Navigator.of(context).push(fadeScaleRoute(AvtoDetailScreen(listing: l))),
        child: Glass(
          padding: const EdgeInsets.all(AppSpace.md),
          borderColor: l.redFlags.isNotEmpty ? fade(context.palette.red, .35) : null,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: SizedBox(width: 104, height: 78, child: netImage(l.thumb)),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Text(l.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15, height: 1.25)),
                  ),
                  CardSaveButton(
                    listenable: CarStore.instance,
                    isSaved: () => CarStore.instance.isFavorite(l.id),
                    onToggle: () => CarStore.instance.toggleFavorite(l),
                  ),
                ]),
                if (l.subtitle.isNotEmpty)
                  Text(l.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.type.caption),
                const SizedBox(height: 4),
                Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  Text('${l.approxPrice ? '≈ ' : ''}${fmtNum(l.price)} ₼', style: context.type.priceM),
                  const SizedBox(width: AppSpace.sm),
                  if (l.median != null)
                    Flexible(
                      child: Text('bazar ~${fmtNum(l.median!.round())} ₼',
                          overflow: TextOverflow.ellipsis, style: context.type.caption.copyWith(fontFeatures: AppText.tab)),
                    ),
                  const Spacer(),
                  if (d != null) DiscountBadge(d),
                ]),
                if (meta.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(meta.join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: context.type.caption),
                ],
                if (flags.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Wrap(spacing: 4, runSpacing: 4, children: [
                      ...flags.take(2),
                      if (flags.length > 2) Pill('+${flags.length - 2}', color: context.palette.muted),
                    ]),
                  ),
                if (extra != null) Padding(padding: const EdgeInsets.only(top: 6), child: extra!),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
