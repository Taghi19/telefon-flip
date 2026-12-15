import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models.dart';
import '../product_search.dart';
import '../ui.dart';
import 'results_screen.dart' show ListingCard;

/// "Axtar" tabı: istənilən məhsulu tap.az və lalafo-da axtarır,
/// bütün elanları göstərir və ortaq qiyməti hesablayır.
class ProductScreen extends StatefulWidget {
  const ProductScreen({super.key});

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
    final stats = PriceStats.of(list);
    for (final l in list) {
      l.median = stats?.median;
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
    f();
    _apply();
  }

  Future<void> _sheet(String title, Widget Function(BuildContext ctx, StateSetter setSheet) body) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setSheet) => Padding(
            padding: EdgeInsets.fromLTRB(
                AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.lg + MediaQuery.viewInsetsOf(ctx).bottom),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: AppSpace.md),
                  decoration: BoxDecoration(color: context.palette.border, borderRadius: BorderRadius.circular(2)),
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
    _sheet(
      'Qiymət aralığı',
      (ctx, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: TextField(
              controller: minC,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(hintText: 'Min ₼'),
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: TextField(
              controller: maxC,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(hintText: 'Max ₼'),
            ),
          ),
        ]),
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
                Navigator.pop(ctx);
                _toggle(() {
                  _min = int.tryParse(minC.text);
                  _max = int.tryParse(maxC.text);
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
                trailing: s == _sort ? Icon(Icons.check_rounded, color: context.palette.green, size: 20) : null,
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
        onTap: () => FocusScope.of(context).unfocus(),
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(AppSpace.lg, pad.top + AppSpace.md, AppSpace.lg, pad.bottom + 90),
          children: [
            const ScreenTitle('Axtar', subtitle: 'İstənilən məhsul · tap.az + lalafo'),
            const SizedBox(height: AppSpace.sm),
            _searchField(),
            if (_busy) ...[
              const SizedBox(height: 48),
              const LoadingRows(count: 2),
              const SizedBox(height: AppSpace.md),
              Center(child: Text('"$_query" axtarılır...', style: context.type.footnote)),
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
              SectionHeader(
                '${_items.length} elan',
                trailing: GestureDetector(
                  onTap: _sortSheet,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(_sortNames[_sort]!, style: context.type.caption.copyWith(color: context.palette.green)),
                    Icon(Icons.unfold_more_rounded, size: 16, color: context.palette.green),
                  ]),
                ),
              ),
              if (_items.isEmpty)
                EmptyState(
                  icon: Icons.search_off_rounded,
                  title: 'Elan tapılmadı',
                  message: _raw.isEmpty
                      ? 'Başqa söz yoxla'
                      : '${_raw.length} elan süzgəcdən keçmədi — "Dəqiq" və ya "Aksessuarsız"-ı söndür',
                )
              else
                for (final l in _items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.sm),
                    child: ListingCard(l: l, heroPrefix: 'p', generic: true),
                  ),
            ],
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
          prefixIcon: const Icon(Icons.search_rounded, size: 20),
          suffixIcon: ValueListenableBuilder<TextEditingValue>(
            valueListenable: _ctl,
            builder: (context, v, _) => v.text.isEmpty
                ? const SizedBox.shrink()
                : IconButton(
                    icon: Icon(Icons.arrow_forward_rounded, size: 20, color: context.palette.green),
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
                if (i > 0) const Divider(indent: 44),
                InkWell(
                  onTap: () => _search(_recent[i]),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpace.lg, 12, AppSpace.sm, 12),
                    child: Row(children: [
                      Icon(Icons.history_rounded, size: 18, color: context.palette.muted),
                      const SizedBox(width: AppSpace.md),
                      Expanded(child: Text(_recent[i], style: context.type.callout)),
                      GestureDetector(
                        onTap: () async {
                          final r = await ProductSearch.removeRecent(_recent[i]);
                          if (mounted) setState(() => _recent = r);
                        },
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 8),
                          child: Icon(Icons.close_rounded, size: 16, color: context.palette.faint),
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
        Wrap(spacing: 8, runSpacing: 8, children: [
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
    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final c in [
            GlowChip(label: 'tap.az', selected: _tap, onTap: () => _toggle(() => _tap = !_tap)),
            GlowChip(label: 'lalafo', selected: _lal, onTap: () => _toggle(() => _lal = !_lal)),
            GlowChip(label: 'Dəqiq', selected: _exact, onTap: () => _toggle(() => _exact = !_exact)),
            GlowChip(label: 'Aksessuarsız', selected: _noAcc, onTap: () => _toggle(() => _noAcc = !_noAcc)),
            GlowChip(
                label: 'Yalnız şəxsi', selected: _onlyPrivate, onTap: () => _toggle(() => _onlyPrivate = !_onlyPrivate)),
            GlowChip(label: priceLabel, selected: _min != null || _max != null, onTap: _priceSheet),
          ])
            Padding(padding: const EdgeInsets.only(right: AppSpace.sm), child: c),
        ],
      ),
    );
  }
}

// ───────────────────────── Statistika kartı ─────────────────────────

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
        const SizedBox(height: 2),
        Text('~${_p(s.median)}', style: context.type.priceXL),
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
        height: 64,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var i = 0; i < h.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Container(
                  height: h[i] == 0 ? 2 : 6 + 58 * h[i] / peak,
                  decoration: BoxDecoration(
                    color: i == stats.medianBucket ? context.palette.green : context.palette.cardHi,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                  ),
                ),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 6),
      Row(children: [
        Text('${stats.histFrom.round()} ₼', style: context.type.caption.copyWith(fontFeatures: AppText.tab)),
        const Spacer(),
        Text('qiymət paylanması', style: context.type.caption.copyWith(color: context.palette.faint)),
        const Spacer(),
        Text('${stats.histTo.round()} ₼', style: context.type.caption.copyWith(fontFeatures: AppText.tab)),
      ]),
    ]);
  }
}
