import '../price_input.dart';
import 'package:flutter/material.dart';

import '../models.dart';
import '../product_search.dart';
import '../ui.dart';
import 'detail_parts.dart';
import 'results_screen.dart' show ListingCard;

/// "Axtar" tabı: istənilən məhsulu tap.az və lalafo-da axtarır,
/// bütün elanları göstərir və ortaq qiyməti hesablayır.
class ProductScreen extends StatefulWidget {
  const ProductScreen({super.key, this.initialQuery = ''});
  final String initialQuery;

  @override
  State<ProductScreen> createState() => _ProductScreenState();
}

enum _Sort { cheap, expensive, newest, discount }

const _sortNames = {
  _Sort.cheap: 'Ucuzdan bahaya',
  _Sort.expensive: 'Bahadan ucuza',
  _Sort.newest: 'Ən yeni',
  _Sort.discount: 'Ortaq qiymətdən ən ucuz',
};

class _ProductScreenState extends State<ProductScreen> {
  final _ctl = TextEditingController();
  bool _busy = false;
  bool _loadedTap = false, _loadedLal = false;
  String? _query;
  List<Listing> _raw = [];
  List<String> _errors = [];
  List<String> _recent = [];

  // Süzgəclər (lokal, yenidən çəkmədən)
  bool _tap = true, _lal = true;
  bool _exact = true, _noAcc = true, _onlyPrivate = false;
  int? _min, _max;
  _Sort _sort = _Sort.cheap;

  List<Listing> _items = [];
  PriceStats? _stats;

  static const _examples = ['AirPods Pro 3', 'PlayStation 5', 'MacBook Air M2', 'Apple Watch', 'Dyson'];

  @override
  void initState() {
    super.initState();
    _ctl.text = widget.initialQuery;
    if (widget.initialQuery.trim().length >= 2) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _search(widget.initialQuery);
      });
    }
    ProductSearch.recent().then((r) {
      if (mounted) setState(() => _recent = r);
    });
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  Future<void> _search([String? q]) async {
    final query = (q ?? _ctl.text).trim();
    if (query.length < 2) return;
    FocusScope.of(context).unfocus();
    _ctl.text = query;
    setState(() {
      _busy = true;
      _query = query;
      _errors = [];
    });
    _loadedTap = _tap;
    _loadedLal = _lal;
    final res = await ProductSearch.fetch(query, tap: _tap, lal: _lal);
    final recent = await ProductSearch.addRecent(query);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _raw = res.items;
      _errors = res.errors;
      _recent = recent;
    });
    _apply();
  }

  /// Süzgəcləri tətbiq edir, statistikanı yenidən hesablayır.
  void _apply() {
    final toks = ProductSearch.tokens(_query ?? '');
    var list = _raw.where((l) {
      if (!_tap && l.source == Source.tapaz) return false;
      if (!_lal && l.source == Source.lalafo) return false;
      if (_exact && !ProductSearch.titleMatches(l, toks)) return false;
      if (_noAcc && ProductSearch.isAccessory(l, toks)) return false;
      if (_onlyPrivate && l.isShop) return false;
      return true;
    }).toList();
    // Statistika qiymət süzgəcindən əvvəl: ortaq qiymət bütün bazara görədir
    bool comparable(Listing l) => ProductSearch.titleMatches(l, toks) &&
        !ProductSearch.isAccessory(l, toks) && !l.warnings.contains(warnCopy);
    final stats = PriceStats.of(list.where(comparable).toList());
    for (final l in list) {
      l.median = stats != null && comparable(l) && l.price >= stats.min && l.price <= stats.max
          ? stats.median : null;
    }
    list = list.where((l) => (_min == null || l.price >= _min!) && (_max == null || l.price <= _max!)).toList();
    switch (_sort) {
      case _Sort.cheap:
        list.sort((a, b) => a.price.compareTo(b.price));
      case _Sort.expensive:
        list.sort((a, b) => b.price.compareTo(a.price));
      case _Sort.newest:
        list.sort((a, b) => (b.updatedAt ?? DateTime(2000)).compareTo(a.updatedAt ?? DateTime(2000)));
      case _Sort.discount:
        list.sort((a, b) => (b.discount ?? -9).compareTo(a.discount ?? -9));
    }
    setState(() {
      _items = list;
      _stats = stats;
    });
  }

  void _toggle(VoidCallback f) {
    final oldTap = _tap;
    final oldLal = _lal;
    f();
    if (!_tap && !_lal) {
      _tap = oldTap;
      _lal = oldLal;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ən azı bir sayt seç.')));
      return;
    }
    if (_query != null && ((_tap && !_loadedTap) || (_lal && !_loadedLal))) {
      _search(_query);
      return;
    }
    _apply();
  }

  Future<void> _sheet(String title, Widget Function(BuildContext ctx, StateSetter setSheet) body) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setSheet) => SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
                AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.lg + MediaQuery.viewInsetsOf(ctx).bottom),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(
                child: Container(
                  width: AppSize.handle,
                  height: AppSpace.xs,
                  margin: const EdgeInsets.only(bottom: AppSpace.md),
                  decoration: BoxDecoration(color: context.palette.border, borderRadius: BorderRadius.circular(AppRadius.indicator)),
                ),
              ),
              Text(title, style: context.type.headline),
              const SizedBox(height: AppSpace.md),
              body(ctx, setSheet),
            ]),
          ),
        ),
      );

  void _priceSheet() {
    final minC = TextEditingController(text: _min?.toString() ?? '');
    final maxC = TextEditingController(text: _max?.toString() ?? '');
    String? priceError;
    _sheet(
      'Qiymət aralığı',
      (ctx, setSheet) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: TextField(
              controller: minC,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(hintText: 'Min ₼'),
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: TextField(
              controller: maxC,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(hintText: 'Max ₼'),
            ),
          ),
        ]),
        if (priceError != null) ...[
          const SizedBox(height: AppSpace.sm),
          Semantics(liveRegion: true, child: Text(priceError!)),
        ],
        const SizedBox(height: AppSpace.lg),
        Row(children: [
          Expanded(
            child: GradientButton(
              label: 'Sıfırla',
              icon: Icons.close_rounded,
              secondary: true,
              onTap: () {
                Navigator.pop(ctx);
                _toggle(() => _min = _max = null);
              },
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: GradientButton(
              label: 'Tətbiq et',
              icon: Icons.check_rounded,
              onTap: () {
                final error = priceRangeError(minC.text, maxC.text);
                if (error != null) {
                  setSheet(() => priceError = error);
                  return;
                }
                Navigator.pop(ctx);
                _toggle(() {
                  _min = parsePriceInput(minC.text);
                  _max = parsePriceInput(maxC.text);
                });
              },
            ),
          ),
        ]),
      ]),
    );
  }

  void _sortSheet() => _sheet(
        'Sırala',
        (ctx, _) => Glass(
          padding: EdgeInsets.zero,
          child: Column(children: [
            for (final s in _Sort.values) ...[
              if (s != _Sort.values.first) const Divider(indent: AppSpace.lg),
              ListTile(
                title: Text(_sortNames[s]!, style: context.type.callout),
                trailing: s == _sort ? Icon(Icons.check_rounded, color: context.palette.green, size: AppSize.icon) : null,
                onTap: () {
                  Navigator.pop(ctx);
                  _toggle(() => _sort = s);
                },
              ),
            ],
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final hasResults = _query != null && !_busy;
    return Scaffold(
      body: GestureDetector(
        excludeFromSemantics: true,
        onTap: () => FocusScope.of(context).unfocus(),
        child: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(AppSpace.lg, pad.top + AppSpace.md, AppSpace.lg, AppSpace.md),
              sliver: SliverToBoxAdapter(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const TabHeader(icon: Icons.search_rounded, title: 'Axtar',
                    subtitle: 'İstənilən məhsul · tap.az + lalafo'),
                const SizedBox(height: AppSpace.lg),
                _searchField(),
                if (_busy) ...[
                  const SizedBox(height: AppSpace.lg),
                  Text('"$_query" axtarılır...', style: context.type.footnote),
                  const LoadingRows(),
                ] else if (!hasResults)
                  ..._startView()
                else ...[
                  for (final e in _errors)
                    Padding(padding: const EdgeInsets.only(top: AppSpace.md), child: ErrorState(message: e)),
                  const SizedBox(height: AppSpace.md),
                  _filters(),
                  if (_stats != null) ...[
                    const SectionHeader('Ortaq qiymət'),
                    _StatsCard(stats: _stats!, query: _query!),
                  ],
                  SectionHeader('${_items.length} elan', trailing: SortControl(
                    label: _sortNames[_sort]!, onTap: _sortSheet)),
                  if (_items.isEmpty && (_errors.isEmpty || _raw.isNotEmpty)) EmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'Elan tapılmadı',
                    message: _raw.isEmpty ? 'Başqa söz yoxla'
                        : '${_raw.length} elan süzgəcdən keçmədi — "Dəqiq" və ya "Aksessuarsız"-ı söndür',
                  ),
                ],
              ])),
            ),
            if (hasResults)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                sliver: SliverList.builder(itemCount: _items.length, itemBuilder: (context, index) =>
                  Padding(padding: const EdgeInsets.only(bottom: AppSpace.sm),
                    child: ListingCard(l: _items[index], heroPrefix: 'p', generic: true))),
              ),
            SliverToBoxAdapter(child: SizedBox(height: pad.bottom + AppSpace.xl)),
          ],
        ),
      ),
    );
  }

  Widget _searchField() => TextField(
        controller: _ctl,
        enabled: !_busy,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => _search(),
        decoration: InputDecoration(
          hintText: 'Məs. AirPods Pro 3, PS5, Dyson...',
          prefixIcon: const Icon(Icons.search_rounded, size: AppSize.icon),
          suffixIcon: ValueListenableBuilder<TextEditingValue>(
            valueListenable: _ctl,
            builder: (context, v, _) => v.text.isEmpty
                ? const SizedBox.shrink()
                : IconButton(
                    icon: Icon(Icons.arrow_forward_rounded, size: AppSize.icon, color: context.palette.green),
                    onPressed: _search,
                  ),
          ),
        ),
      );

  List<Widget> _startView() => [
        if (_recent.isNotEmpty) ...[
          const SectionHeader('Son axtarışlar'),
          Glass(
            padding: EdgeInsets.zero,
            child: Column(children: [
              for (var i = 0; i < _recent.length; i++) ...[
                if (i > 0) const Divider(indent: AppSize.badge),
                InkWell(
                  onTap: () => _search(_recent[i]),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.md, AppSpace.sm, AppSpace.md),
                    child: Row(children: [
                      Icon(Icons.history_rounded, size: AppSize.compactIcon, color: context.palette.muted),
                      const SizedBox(width: AppSpace.md),
                      Expanded(child: Text(_recent[i], style: context.type.callout)),
                      GestureDetector(
                        onTap: () async {
                          final r = await ProductSearch.removeRecent(_recent[i]);
                          if (mounted) setState(() => _recent = r);
                        },
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: AppSpace.sm),
                          child: Icon(Icons.close_rounded, size: AppSize.inlineIcon, color: context.palette.faint),
                        ),
                      ),
                    ]),
                  ),
                ),
              ],
            ]),
          ),
        ],
        const SectionHeader('Nümunə'),
        Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
          for (final e in _examples) GlowChip(label: e, selected: false, onTap: () => _search(e)),
        ]),
        const SizedBox(height: AppSpace.xl),
        Text(
          'Yazdığın məhsulu hər iki saytda axtarır, bütün elanları göstərir və '
          'ortaq qiyməti hesablayır. Kənar qiymətlər, aksessuarlar və kopyalar hesaba alınmır.',
          style: context.type.footnote,
        ),
      ];

  Widget _filters() {
    final priceLabel = _min == null && _max == null
        ? 'Qiymət'
        : '${_min ?? 0}–${_max != null ? '$_max' : '∞'} ₼';
    return ChipStrip(children: [
            GlowChip(label: 'tap.az', selected: _tap, onTap: () => _toggle(() => _tap = !_tap)),
            GlowChip(label: 'lalafo', selected: _lal, onTap: () => _toggle(() => _lal = !_lal)),
            GlowChip(label: 'Dəqiq', selected: _exact, onTap: () => _toggle(() => _exact = !_exact)),
            GlowChip(label: 'Aksessuarsız', selected: _noAcc, onTap: () => _toggle(() => _noAcc = !_noAcc)),
            GlowChip(
                label: 'Yalnız şəxsi', selected: _onlyPrivate, onTap: () => _toggle(() => _onlyPrivate = !_onlyPrivate)),
            GlowChip(label: priceLabel, selected: _min != null || _max != null, onTap: _priceSheet),
    ]);
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({required this.stats, required this.query});
  final PriceStats stats;
  final String query;

  String _p(num v) => '${v.round()} ₼';

  @override
  Widget build(BuildContext context) {
    final s = stats;
    return Glass(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(query, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.type.footnote),
        const SizedBox(height: AppSpace.xxs),
        Text('~${_p(s.median)}', style: context.type.priceL),
        Text('orta hesab ${_p(s.mean)} · ${s.count} elan əsasında',
            style: context.type.footnote.copyWith(fontFeatures: AppText.tab)),
        const SizedBox(height: AppSpace.lg),
        _Histogram(stats: s),
        const SizedBox(height: AppSpace.md),
        const Divider(height: 1),
        const SizedBox(height: AppSpace.xs),
        KeyValueRow('Ucuz tərəf (25%)', _p(s.p25)),
        KeyValueRow('Baha tərəf (75%)', _p(s.p75)),
        KeyValueRow('Ən ucuz – ən baha', '${s.min} – ${s.max} ₼'),
        if (s.privateMedian != null) KeyValueRow('Şəxsi satıcılar (${s.privateN})', '~${_p(s.privateMedian!)}'),
        if (s.shopMedian != null) KeyValueRow('Mağazalar (${s.shopN})', '~${_p(s.shopMedian!)}'),
        if (s.excluded > 0) ...[
          const SizedBox(height: AppSpace.xs),
          Text('${s.excluded} elan kənar qiymət və ya kopya olduğu üçün hesaba alınmadı',
              style: context.type.caption),
        ],
      ]),
    );
  }
}

class _Histogram extends StatelessWidget {
  const _Histogram({required this.stats});
  final PriceStats stats;

  @override
  Widget build(BuildContext context) {
    final h = stats.hist;
    final peak = h.fold<int>(1, (a, b) => b > a ? b : a);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: AppSize.chart,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var i = 0; i < h.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
                child: Container(
                  height: h[i] == 0 ? 2 : 6 + 58 * h[i] / peak,
                  decoration: BoxDecoration(
                    color: i == stats.medianBucket ? context.palette.green : context.palette.cardHi,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.indicator)),
                  ),
                ),
              ),
            ),
        ]),
      ),
      const SizedBox(height: AppSpace.compact),
      Wrap(alignment: WrapAlignment.spaceBetween, spacing: AppSpace.sm, runSpacing: AppSpace.xs, children: [
        Text('${stats.histFrom.round()} ₼', style: context.type.caption.copyWith(fontFeatures: AppText.tab)),
        Text('qiymət paylanması', style: context.type.caption.copyWith(color: context.palette.faint)),
        Text('${stats.histTo.round()} ₼', style: context.type.caption.copyWith(fontFeatures: AppText.tab)),
      ]),
    ]);
  }
}
