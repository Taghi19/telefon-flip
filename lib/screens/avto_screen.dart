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
import 'results_screen.dart' show GlassBackButton;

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
      backgroundColor: AppColors.bg2,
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
      backgroundColor: AppColors.bg2,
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

  // ───────────── UI ─────────────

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
              Expanded(
                child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              ),
              if (trailing != null) trailing,
            ]),
            const SizedBox(height: 12),
            child,
          ]),
        ),
      );

  Widget _shortcut(IconData icon, String label, int n, Color c, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Glass(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: Row(children: [
            Icon(icon, color: c, size: 18),
            const SizedBox(width: 6),
            Expanded(
              child: Text(label,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            Text('$n', style: TextStyle(color: c, fontWeight: FontWeight.w800)),
          ]),
        ),
      );

  Widget _two(TextEditingController a, String la, TextEditingController b, String lb) => Row(children: [
        Expanded(
          child: TextField(
            controller: a,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: la),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: TextField(
            controller: b,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: lb),
          ),
        ),
      ]);

  Widget _switch(String title, String? sub, bool value, ValueChanged<bool> on) => Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            if (sub != null) Text(sub, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
          ]),
        ),
        Switch(value: value, onChanged: on),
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

  @override
  Widget build(BuildContext context) {
    final f = _f;
    final bottom = MediaQuery.paddingOf(context).bottom;
    if (f == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return Scaffold(
      body: Stack(children: [
        ListView(
          padding: EdgeInsets.fromLTRB(18, MediaQuery.paddingOf(context).top + 8, 18, 190 + bottom),
          children: [
            const FadeSlideIn(
              child: Row(children: [
                Icon(Icons.directions_car_filled_rounded, size: 64, color: AppColors.cyan),
                SizedBox(width: 16),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    GradientText('Avto',
                        style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: -.5)),
                    SizedBox(height: 4),
                    Text('turbo.az elanları — qiymət və bazar ortası ilə.',
                        style: TextStyle(color: AppColors.muted, height: 1.35)),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 14),
            ListenableBuilder(
              listenable: Listenable.merge([CarStore.instance, carCompare]),
              builder: (context, _) {
                final st = CarStore.instance;
                return Row(children: [
                  Expanded(
                    child: _shortcut(Icons.favorite_rounded, 'Sevimli', st.favorites.length, AppColors.pink,
                        () => Navigator.of(context).push(fadeScaleRoute(const CarListScreen(favorites: true)))),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _shortcut(Icons.history_rounded, 'Baxılan', st.recent.length, AppColors.cyan,
                        () => Navigator.of(context).push(fadeScaleRoute(const CarListScreen(favorites: false)))),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _shortcut(Icons.compare_arrows_rounded, 'Müqayisə', carCompare.count, AppColors.orange,
                        () => Navigator.of(context).push(fadeScaleRoute(const CarCompareScreen()))),
                  ),
                ]);
              },
            ),
            _card(
              'Marka və model',
              Icons.directions_car_rounded,
              Column(children: [
                _selector(f.make?.name ?? 'Marka seç (boş = hamısı)', f.make == null, _pickMake),
                const SizedBox(height: 10),
                _selector(
                  f.modelIds.isEmpty ? 'Model seç (boş = hamısı)' : f.modelNames.values.join(', '),
                  f.modelIds.isEmpty,
                  _pickModels,
                ),
              ]),
              trailing: f.make == null
                  ? null
                  : GestureDetector(
                      onTap: () => setState(() {
                        f
                          ..make = null
                          ..modelIds = {}
                          ..modelNames = {};
                      }),
                      child: const Pill('Təmizlə', color: AppColors.muted, icon: Icons.close_rounded),
                    ),
            ),
            _card('Buraxılış ili', Icons.calendar_month_rounded, _two(_yFrom, 'min', _yTo, 'maks')),
            _card('Qiymət (₼)', Icons.payments_rounded, _two(_pFrom, 'min', _pTo, 'maks')),
            _card(
              'Yürüş',
              Icons.speed_rounded,
              TextField(
                controller: _km,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'maks km'),
              ),
            ),
            _card(
              'Yalnız bazardan ucuzlar',
              Icons.trending_down_rounded,
              Slider(
                value: f.minDiscount.toDouble(),
                min: 0,
                max: 40,
                divisions: 8,
                onChanged: (v) {
                  if (v.round() != f.minDiscount) HapticFeedback.selectionClick();
                  setState(() => f.minDiscount = v.round());
                },
              ),
              trailing: GradientText(f.minDiscount == 0 ? 'hamısı' : '≥ ${f.minDiscount}%',
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
            ),
            _card(
              'Nə qədər elana baxılsın',
              Icons.layers_rounded,
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final p in [3, 5, 10, 20])
                  GlowChip(
                    label: '~${p * 30} elan',
                    selected: f.pages == p,
                    onTap: () => setState(() => f.pages = p),
                  ),
              ]),
            ),
            _card(
              'Vəziyyət',
              Icons.shield_rounded,
              Column(children: [
                _switch('Vuruğu yoxdur', 'turbo.az filtri', f.notCrashed, (v) => setState(() => f.notCrashed = v)),
                _switch('Rənglənməyib', 'turbo.az filtri', f.notPainted, (v) => setState(() => f.notPainted = v)),
                _switch('Yalnız şəxsi satıcılar', 'salonları gizlət', f.onlyPrivate,
                    (v) => setState(() => f.onlyPrivate = v)),
                _switch('"Sifarişlə" elanları gizlət', 'hələ Azərbaycanda olmayan maşınlar', f.hideToOrder,
                    (v) => setState(() => f.hideToOrder = v)),
              ]),
            ),
          ],
        ),
        Positioned(
          left: 22,
          right: 22,
          bottom: bottom + 96,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (_busy)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Glass(
                  blur: true,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(children: [
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2.4, color: AppColors.cyan),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text(_progress)),
                  ]),
                ),
              ),
            GradientButton(
              label: _busy ? 'Axtarılır...' : 'Maşın axtar',
              icon: Icons.bolt_rounded,
              loading: _busy,
              onTap: _busy ? null : _search,
            ),
          ]),
        ),
      ]),
    );
  }
}

// ───────────────────────── Seçim pəncərəsi ─────────────────────────

class _PickerSheet<T> extends StatefulWidget {
  const _PickerSheet({
    super.key,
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
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .8,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
            child: Row(children: [
              Expanded(
                child: Text(widget.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              ),
              if (multi != null)
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Hazır')),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: TextField(
              autofocus: false,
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
                if (multi == null) {
                  return ListTile(
                    title: Text(widget.label(it)),
                    onTap: () => Navigator.pop(context, it),
                  );
                }
                final id = widget.idOf!(it);
                return CheckboxListTile(
                  value: multi.contains(id),
                  title: Text(widget.label(it)),
                  onChanged: (v) => setState(() => v == true ? multi.add(id) : multi.remove(id)),
                );
              },
            ),
          ),
        ]),
      ),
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

  @override
  Widget build(BuildContext context) {
    final all = widget.result.items;
    final newCount = all.where((l) => l.isNew).length;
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
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      body: ListView.builder(
        padding: EdgeInsets.fromLTRB(16, top + 8, 16, 40),
        itemCount: items.length + 1,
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
                      GradientText('${all.length} elan',
                          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                      Text(
                        newCount > 0
                            ? '$newCount yeni · ${widget.result.scanned} elana baxıldı'
                            : '${widget.result.scanned} elana baxıldı',
                        style: const TextStyle(color: AppColors.muted),
                      ),
                      for (final e in widget.result.errors)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Pill(e, color: AppColors.orange, icon: Icons.warning_amber_rounded),
                        ),
                    ]),
                  ),
                ]),
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  GlowChip(label: 'Hamısı', selected: _view == 'all', onTap: () => setState(() => _view = 'all')),
                  GlowChip(
                      label: 'Yeni ($newCount)', selected: _view == 'new', onTap: () => setState(() => _view = 'new')),
                  GlowChip(
                      label: 'Ucuz (≥10%)', selected: _view == 'cheap', onTap: () => setState(() => _view = 'cheap')),
                ]),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  GlowChip(
                      label: 'Ən təzə', selected: _sort == 'default', onTap: () => setState(() => _sort = 'default')),
                  GlowChip(
                      label: 'Ən ucuz %', selected: _sort == 'cheap', onTap: () => setState(() => _sort = 'cheap')),
                  GlowChip(
                      label: 'Qiymət ↑', selected: _sort == 'price', onTap: () => setState(() => _sort = 'price')),
                ]),
                if (items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 40),
                    child: Text('Uyğun elan yoxdur.', style: TextStyle(color: AppColors.muted)),
                  ),
              ]),
            );
          }
          final l = items[i - 1];
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: FadeSlideIn(
              delay: Duration(milliseconds: 40 * (i > 10 ? 10 : i)),
              child: CarCard(l: l),
            ),
          );
        },
      ),
    );
  }
}

// ───────────────────────── Sevimlilər / Son baxdıqlarım ─────────────────────────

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
            padding: EdgeInsets.fromLTRB(16, top + 8, 16, 40),
            itemCount: cars.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const GlassBackButton(),
                      const SizedBox(width: 14),
                      Expanded(
                        child: GradientText(favorites ? 'Sevimlilər' : 'Son baxdıqlarım',
                            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                      ),
                      if (!favorites && cars.isNotEmpty)
                        GestureDetector(
                          onTap: st.clearRecent,
                          child: const Pill('Təmizlə', color: AppColors.muted, icon: Icons.delete_outline_rounded),
                        ),
                    ]),
                    if (cars.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 40),
                        child: Text(
                          favorites
                              ? 'Hələ sevimli maşın yoxdur.\nElanda ♥ düyməsinə toxun.'
                              : 'Hələ heç bir elana baxmamısan.',
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ),
                  ]),
                );
              }
              final l = cars[i - 1];
              final drop = favorites ? fav[i - 1].drop : null;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  CarCard(l: l),
                  if (drop != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6, left: 8),
                      child: Pill('Saxlayandan bəri −${fmtNum(drop)} ₼',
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

class CarCard extends StatelessWidget {
  const CarCard({super.key, required this.l});
  final CarListing l;

  @override
  Widget build(BuildContext context) {
    final d = l.discount;
    return GestureDetector(
      onTap: () => Navigator.of(context).push(fadeScaleRoute(AvtoDetailScreen(listing: l))),
      onLongPress: () {
        HapticFeedback.mediumImpact();
        showCarShare(context, l);
      },
      child: Glass(
        padding: const EdgeInsets.all(10),
        glow: l.redFlags.isNotEmpty ? AppColors.red : ((d ?? 0) > .15 ? AppColors.green : null),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(width: 112, height: 86, child: netImage(l.thumb)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                if (l.isNew)
                  Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(gradient: AppColors.accent, borderRadius: BorderRadius.circular(6)),
                    child: const Text('YENİ',
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.white)),
                  ),
                Expanded(
                  child: Text(l.title,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                CarFavButton(l: l, size: 20),
              ]),
              Text(l.subtitle, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
              const SizedBox(height: 4),
              Row(children: [
                Text('${l.approxPrice ? '≈ ' : ''}${fmtNum(l.price)} ₼',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                const SizedBox(width: 8),
                if (l.median != null)
                  Text('~${fmtNum(l.median!.round())}',
                      style: const TextStyle(
                          color: AppColors.muted, decoration: TextDecoration.lineThrough, fontSize: 12)),
                const Spacer(),
                if (d != null) DiscountBadge(d),
              ]),
              const SizedBox(height: 4),
              Wrap(spacing: 4, runSpacing: 4, children: [
                if (l.priceDrop != null)
                  Pill('−${fmtNum(l.priceDrop!)} ₼ endirildi', color: AppColors.green, icon: Icons.south_rounded),
                if (l.city.isNotEmpty) Pill(l.city, color: AppColors.blue),
                if (l.dateText.isNotEmpty) Pill(l.dateText, color: AppColors.violet),
                if (l.isSalon) const Pill('salon', color: AppColors.pink),
                if (l.redFlags.isNotEmpty) Pill(l.redFlags.first, color: AppColors.red),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}
