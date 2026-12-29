import '../price_input.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../favorites.dart';
import '../models.dart';
import '../recent.dart';
import '../search_service.dart';
import '../settings.dart';
import '../ui.dart';
import 'compare_screen.dart';
import 'results_screen.dart';
import 'saved_screen.dart';
import 'detail_parts.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  SearchFilters? _f;
  bool _busy = false;
  Widget? _pendingResults;
  String _progress = '';
  final _minCtl = TextEditingController();
  final _maxCtl = TextEditingController();
  final _kwCtl = TextEditingController();

  static const _gens = ['13', '14', '15', '16', '17', '18'];
  static const _variants = {
    '': 'Adi',
    'Plus': 'Plus',
    'Pro': 'Pro',
    'Pro Max': 'Pro Max',
    'Air': 'Air',
    'mini': 'mini',
  };
  static const _storages = ['128GB', '256GB', '512GB', '1TB', '2TB'];
  static const _ages = {6: '6 saat', 24: '1 gün', 48: '2 gün', 168: '1 həftə', 0: 'Hamısı'};

  @override
  void initState() {
    super.initState();
    AppSettings.loadFilters().then((f) {
      if (!mounted) return;
      setState(() {
        _f = f;
        _minCtl.text = f.minPrice?.toString() ?? '';
        _maxCtl.text = f.maxPrice?.toString() ?? '';
        _kwCtl.text = f.keywords;
      });
    });
  }

  @override
  void dispose() {
    _minCtl.dispose();
    _maxCtl.dispose();
    _kwCtl.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    if (_busy || _f == null) return;
    final priceError = priceRangeError(_minCtl.text, _maxCtl.text);
    if (priceError != null) { _snack(priceError); return; }
    FocusScope.of(context).unfocus();
    final f = _f!;
    f.minPrice = parsePriceInput(_minCtl.text);
    f.maxPrice = parsePriceInput(_maxCtl.text);
    f.keywords = _kwCtl.text;
    if (f.sources.isEmpty) {
      _snack('Ən az bir sayt seç');
      return;
    }
    if (f.generations.isEmpty || f.variants.isEmpty) {
      _snack('Ən az bir model və növ seç');
      return;
    }
    setState(() {
      _busy = true;
      _pendingResults = null;
      _progress = 'Başlayır...';
    });
    try {
      await AppSettings.saveFilters(f);
      if (!mounted) return;
      final pages = await AppSettings.pages();
      final res = await SearchService.run(f, pages: pages, onProgress: (s) {
        if (mounted) setState(() => _progress = s);
      });
      await Favorites.instance.refreshFrom(res.observedItems);
      if (!mounted) return;
      setState(() => _pendingResults = ResultsScreen(result: res));
      if (TickerMode.of(context) && ModalRoute.of(context)?.isCurrent == true) _openResults();
    } catch (e) {
      if (mounted) _snack('Xəta: ${'$e'.replaceFirst('Exception: ', '')}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openResults() {
    final page = _pendingResults;
    if (page == null) return;
    setState(() => _pendingResults = null);
    Navigator.of(context).push(fadeScaleRoute(page));
  }

  void _snack(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  // ───────────── Xülasə mətnləri ─────────────

  String _sumGens(SearchFilters f) {
    final g = _gens.where(f.generations.contains).toList();
    if (g.isEmpty) return 'Seçilməyib';
    if (g.length == _gens.length) return 'Hamısı';
    final idx = g.map(_gens.indexOf).toList();
    final contiguous = idx.last - idx.first == idx.length - 1;
    return contiguous && g.length > 2 ? 'iPhone ${g.first}–${g.last}' : g.join(', ');
  }

  String _sumVariants(SearchFilters f) {
    final v = _variants.keys.where(f.variants.contains).map((k) => _variants[k]!).toList();
    if (v.isEmpty) return 'Seçilməyib';
    if (v.length == _variants.length) return 'Hamısı';
    return v.join(', ');
  }

  String _sumStorage(SearchFilters f) =>
      f.storages.isEmpty ? 'Hamısı' : _storages.where(f.storages.contains).join(', ');

  String _sumPrice() {
    final a = _minCtl.text.trim(), b = _maxCtl.text.trim();
    if (a.isEmpty && b.isEmpty) return 'İstənilən';
    if (a.isEmpty) return '≤ $b ₼';
    if (b.isEmpty) return '≥ $a ₼';
    return '$a – $b ₼';
  }

  // ───────────── Seçim pəncərələri ─────────────

  Future<void> _sheet(String title, Widget Function(StateSetter setSheet) body) =>
    showFilterSheet(context, title, body, onClosed: () {
      if (mounted) setState(() {});
    });

  Widget _chipSet<T>(StateSetter setSheet, Iterable<T> all, Set<T> sel, String Function(T) label) => Wrap(
        spacing: AppSpace.sm,
        runSpacing: AppSpace.sm,
        children: [
          for (final v in all)
            GlowChip(
              label: label(v),
              selected: sel.contains(v),
              onTap: () => setSheet(() => sel.contains(v) ? sel.remove(v) : sel.add(v)),
            ),
        ],
      );

  Widget _quickAll(StateSetter setSheet, VoidCallback all, VoidCallback none) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.md),
        child: Row(children: [
          TextButton(onPressed: () => setSheet(all), child: const Text('Hamısını seç')),
          TextButton(
            onPressed: () => setSheet(none),
            style: TextButton.styleFrom(foregroundColor: context.palette.muted),
            child: const Text('Təmizlə'),
          ),
        ]),
      );

  void _editGens() {
    final f = _f!;
    _sheet(
      'Model',
      (ss) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _chipSet(ss, _gens, f.generations, (g) => 'iPhone $g'),
        _quickAll(ss, () => f.generations.addAll(_gens), f.generations.clear),
      ]),
    );
  }

  void _editVariants() {
    final f = _f!;
    _sheet(
      'Növ',
      (ss) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _chipSet(ss, _variants.keys, f.variants, (v) => _variants[v]!),
        _quickAll(ss, () => f.variants.addAll(_variants.keys), f.variants.clear),
      ]),
    );
  }

  void _editStorage() {
    final f = _f!;
    _sheet(
      'Yaddaş',
      (ss) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _chipSet(ss, _storages, f.storages, (s) => s),
        const SizedBox(height: AppSpace.sm),
        Text('Heç biri seçilməsə — hamısı axtarılır.', style: context.type.caption),
      ]),
    );
  }

  void _editPrice() => _sheet(
        'Qiymət (₼)',
        (ss) => Row(children: [
          Expanded(
            child: TextField(
              controller: _minCtl,
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'min'),
            ),
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: TextField(
              controller: _maxCtl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'maks'),
            ),
          ),
        ]),
      );

  void _editDiscount() {
    final f = _f!;
    _sheet(
      'Bazardan ucuzluq',
      (ss) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(f.minDiscount == 0 ? 'Hamısı' : '≥ ${f.minDiscount}%', style: context.type.priceL),
        const SizedBox(height: AppSpace.xs),
        Text('Elan bazar ortasından ən azı bu qədər ucuz olmalıdır.', style: context.type.footnote),
        Slider(
          value: f.minDiscount.toDouble(),
          min: 0,
          max: 50,
          divisions: 10,
          onChanged: (v) {
            if (v.round() != f.minDiscount) HapticFeedback.selectionClick();
            ss(() => f.minDiscount = v.round());
          },
        ),
      ]),
    );
  }

  void _editAge() {
    final f = _f!;
    _sheet(
      'Elanın yaşı',
      (ss) => Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
        for (final e in _ages.entries)
          GlowChip(label: e.value, selected: f.maxAgeHours == e.key, onTap: () => ss(() => f.maxAgeHours = e.key)),
      ]),
    );
  }

  // ───────────── Sətirlər ─────────────

  Widget _row(IconData icon, String label, String value, VoidCallback onTap, {bool accent = false}) =>
      FilterRow(icon: icon, label: label, value: value, onTap: onTap, enabled: !_busy, accent: accent);

  Widget _switchRow(String label, String? sub, bool value, ValueChanged<bool> on) =>
      FilterSwitchRow(label: label, sub: sub, value: value, enabled: !_busy, onChanged: on);

  Widget _sourceToggle(SearchFilters f) => Row(children: [
        for (final s in Source.values) ...[
          Expanded(
            child: GestureDetector(
              onTap: _busy
                  ? null
                  : () {
                      HapticFeedback.selectionClick();
                      setState(() => f.sources.contains(s) ? f.sources.remove(s) : f.sources.add(s));
                    },
              child: AnimatedContainer(
                duration: AppMotion.of(context, AppMotion.toggle),
                constraints: const BoxConstraints(minHeight: AppSize.tap),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: f.sources.contains(s) ? fade(context.palette.green, .14) : context.palette.card,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(
                      color: f.sources.contains(s) ? fade(context.palette.green, .6) : context.palette.border, width: .8),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(
                    f.sources.contains(s) ? Icons.check_circle_rounded : Icons.circle_outlined,
                    size: AppSize.inlineIcon,
                    color: f.sources.contains(s) ? context.palette.green : context.palette.faint,
                  ),
                  const SizedBox(width: AppSpace.compact),
                  Flexible(child: Text(s.label, textAlign: TextAlign.center,
                      style: context.type.callout.copyWith(
                        fontWeight: FontWeight.w600,
                        color: f.sources.contains(s) ? context.palette.text : context.palette.muted,
                      ))),
                ]),
              ),
            ),
          ),
          if (s != Source.values.last) const SizedBox(width: AppSpace.sm),
        ],
      ]);

  @override
  Widget build(BuildContext context) {
    final f = _f;
    final pad = MediaQuery.paddingOf(context);
    if (f == null) {
      return const PageSkeleton();
    }
    return Scaffold(
      body: GestureDetector(
        excludeFromSemantics: true,
        onTap: () => FocusScope.of(context).unfocus(),
        child: Column(children: [
          Expanded(child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(AppSpace.lg, pad.top + AppSpace.md, AppSpace.lg, AppSpace.xl),
            children: [
              const TabHeader(
                icon: Icons.swap_vert_rounded, title: 'Telefon Flip',
                subtitle: 'tap.az və lalafo-da bazardan ucuz iPhone-lar',
              ),
              const SizedBox(height: AppSpace.lg),
              if (_pendingResults != null) ...[
                GradientButton(label: 'Hazır nəticələrə bax', icon: Icons.list_alt_rounded, onTap: _openResults),
                const SizedBox(height: AppSpace.md),
              ],
              ListenableBuilder(
                listenable: Listenable.merge([Favorites.instance, RecentPhones.instance, phoneCompare]),
                builder: (context, _) => Row(children: [
                  Expanded(
                    child: ShortcutTile(
                      icon: Icons.bookmark_rounded,
                      label: 'Saxlanılan',
                      count: Favorites.instance.count,
                      onTap: () => Navigator.of(context).push(fadeScaleRoute(const PhoneSavedScreen())),
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: ShortcutTile(
                      icon: Icons.history_rounded,
                      label: 'Baxılan',
                      count: RecentPhones.instance.items.length,
                      onTap: () => Navigator.of(context).push(fadeScaleRoute(const PhoneRecentScreen())),
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: ShortcutTile(
                      icon: Icons.compare_arrows_rounded,
                      label: 'Müqayisə',
                      count: phoneCompare.count,
                      onTap: () => Navigator.of(context).push(fadeScaleRoute(const PhoneCompareScreen())),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: AppSpace.lg),

              // ── Axtarış sətri ──
              TextField(
                controller: _kwCtl,
                enabled: !_busy,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _search(),
                decoration: InputDecoration(
                  hintText: 'Açar söz: zavod, qutusu, 100%...',
                  prefixIcon: const Icon(Icons.search_rounded, size: AppSize.icon),
                  suffixIcon: ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _kwCtl,
                    builder: (context, v, _) => v.text.isEmpty
                        ? const SizedBox.shrink()
                        : IconButton(
                            icon: const Icon(Icons.close_rounded, size: AppSize.compactIcon),
                            onPressed: _kwCtl.clear,
                          ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.md),
              _sourceToggle(f),

              // ── Filtrlər ──
              const SectionHeader('Filtrlər'),
              Glass(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  _row(Icons.phone_iphone_rounded, 'Model', _sumGens(f), _editGens),
                  const Divider(indent: AppSize.tap),
                  _row(Icons.layers_outlined, 'Növ', _sumVariants(f), _editVariants),
                  const Divider(indent: AppSize.tap),
                  _row(Icons.sd_storage_outlined, 'Yaddaş', _sumStorage(f), _editStorage),
                  const Divider(indent: AppSize.tap),
                  _row(Icons.payments_outlined, 'Qiymət', _sumPrice(), _editPrice),
                  const Divider(indent: AppSize.tap),
                  _row(Icons.trending_down_rounded, 'Bazardan ucuz',
                      f.minDiscount == 0 ? 'Hamısı' : '≥ ${f.minDiscount}%', _editDiscount,
                      accent: f.minDiscount > 0),
                  const Divider(indent: AppSize.tap),
                  _row(Icons.schedule_rounded, 'Elanın yaşı', _ages[f.maxAgeHours] ?? 'Hamısı', _editAge),
                ]),
              ),

              const SectionHeader('Satıcı və vəziyyət'),
              Glass(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  _switchRow('Yalnız şəxsi satıcılar', 'Mağazaları gizlət', f.onlyPrivate,
                      (v) => setState(() => f.onlyPrivate = v)),
                  const Divider(indent: AppSpace.lg),
                  _switchRow('Problemli elanları gizlət', 'Dəyişdirilmiş hissə, çat, kilid, replika...',
                      f.hideRedFlags, (v) => setState(() => f.hideRedFlags = v)),
                ]),
              ),
            ],
          )),

          BottomAction(
            child: SearchBarButton(label: 'Axtar', onTap: _search, busy: _busy, progress: _progress),
          ),
        ]),
      ),
    );
  }
}
