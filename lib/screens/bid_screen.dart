import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../bid.dart';
import '../ui.dart';
import 'detail_parts.dart';
import 'journal_screen.dart' show openDealSheet;
import 'results_screen.dart' show ListingCard, GlassBackButton;

class BidScreen extends StatefulWidget {
  const BidScreen({super.key});

  @override
  State<BidScreen> createState() => _BidScreenState();
}

class _BidScreenState extends State<BidScreen> {
  final _q = TextEditingController();
  final _manualPrice = TextEditingController();
  final _manualKg = TextEditingController(text: '1');
  bool _manualPhone = false;
  bool _manualLaptop = false;
  bool _loading = true;
  bool _refreshing = false;
  String _progress = '';
  final Set<String> _busyOne = {};
  final Set<String> _cond = {};
  bool _linkBusy = false;
  String? _linkTitle;

  /// Vəziyyətə görə Bakı satış qiymətinin əmsalı
  static const _conds = {
    'Qutusuz': .95,
    'Pil <85%': .92,
    'Cızıqlı': .90,
    'Hissə dəyişib': .75,
    'Kilidli': .60,
  };

  double get _factor => _cond.fold(1.0, (a, c) => a * (_conds[c] ?? 1));

  BidStore get store => BidStore.instance;

  @override
  void initState() {
    super.initState();
    store.load().then((_) {
      if (!mounted) return;
      setState(() => _loading = false);
      // Baza 12 saatdan köhnədirsə, özü arxa planda yenilənsin
      if (store.isStale) _refreshAll(silent: true);
    });
  }

  @override
  void dispose() {
    _q.dispose();
    _manualPrice.dispose();
    _manualKg.dispose();
    super.dispose();
  }

  Future<void> _refreshAll({bool silent = false}) async {
    if (_refreshing) return;
    setState(() {
      _refreshing = true;
      _progress = '0/${catalog.length}';
    });
    try {
      final ok = await store.refreshAll(onProgress: (d, t) {
        if (mounted) setState(() => _progress = '$d/$t');
      });
      if (!silent) _snack('Yeniləndi: $ok model');
    } catch (e) {
      if (!silent) _snack('Xəta: $e');
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _onQuery(String v) async {
    setState(() {});
    final t = v.trim();
    if (!t.startsWith('http') || !t.contains('.')) return;
    setState(() {
      _linkBusy = true;
      _linkTitle = null;
    });
    final title = await fetchPageTitle(t);
    if (!mounted) return;
    final it = title == null ? null : matchTitle(title);
    setState(() {
      _linkBusy = false;
      _linkTitle = title;
      if (it != null) _q.text = it.name;
    });
    if (title == null) {
      _snack('Linki aça bilmədim — model adını yaz');
    } else if (it == null) {
      _snack('Tanınmadı: $title');
    }
  }

  Future<void> _addCustom() async {
    final nameC = TextEditingController();
    final kgC = TextEditingController(text: '1');
    var phone = false;
    var laptop = false;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, MediaQuery.viewInsetsOf(ctx).bottom + AppSpace.md),
          child: Glass(
            blur: true,
            padding: const EdgeInsets.all(AppSpace.lg),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('Model əlavə et', style: TextStyle(fontSize: AppFont.headline, fontWeight: FontWeight.w800)),
              const SizedBox(height: AppSpace.xs),
              Text('Ad tap.az-da axtarış sözü kimi işlədilir. Başlıqda bütün sözlər olmalıdır.',
                  style: TextStyle(fontSize: AppFont.caption, color: context.palette.muted)),
              const SizedBox(height: AppSpace.md),
              TextField(controller: nameC, decoration: const InputDecoration(labelText: 'Model (məs: Dyson V15)')),
              const SizedBox(height: AppSpace.control),
              TextField(
                controller: kgC,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Kargo çəkisi', suffixText: 'kq'),
              ),
              Row(children: [
                const Expanded(child: Text('Noutbuk/kompüter (5% rüsum)')),
                Switch(value: laptop, onChanged: (v) => setS(() => laptop = v)),
              ]),
              const SizedBox(height: AppSpace.sm),
              GradientButton(
                label: 'Əlavə et və qiyməti çək',
                icon: Icons.add_rounded,
                height: AppSize.action,
                onTap: () async {
                  if (nameC.text.trim().length < 2) return;
                  final it = CatalogItem.custom(
                    name: nameC.text.trim(),
                    kg: double.tryParse(kgC.text.replaceAll(',', '.')) ?? 1,
                    phone: phone,
                    laptop: laptop,
                  );
                  await store.addCustom(it);
                  if (ctx.mounted) Navigator.of(ctx).pop();
                  if (!mounted) return;
                  setState(() => _q.text = it.name);
                  _refreshOne(it);
                },
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Future<void> _refreshOne(CatalogItem it) async {
    setState(() => _busyOne.add(it.id));
    try {
      final mp = await store.refreshOne(it);
      if (mp == null) _snack('${it.name}: tap.az-da kifayət qədər elan yoxdur');
    } catch (e) {
      _snack('Xəta: $e');
    } finally {
      if (mounted) setState(() => _busyOne.remove(it.id));
    }
  }

  void _snack(String s) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(s)));
  }

  String _age(DateTime? t) {
    if (t == null) return 'heç vaxt';
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 60) return '${d.inMinutes} dəq əvvəl';
    if (d.inHours < 24) return '${d.inHours} saat əvvəl';
    return '${d.inDays} gün əvvəl';
  }

  Future<void> _openSettings() async {
    final s = store.settings;
    final fields = <(String, String, double, void Function(double))>[
      ('Mənfəət', '%', s.profitPct, (v) => s.profitPct = v),
      ('Dollar məzənnəsi', '₼', s.usdAzn, (v) => s.usdAzn = v),
      ('ABŞ daxili çatdırılma', '\$', s.usShip, (v) => s.usShip = v),
      ('Sales tax', '%', s.salesTaxPct, (v) => s.salesTaxPct = v),
      ('Aylıq gömrüksüz limit', '\$', s.dutyFreeUsd, (v) => s.dutyFreeUsd = v),
      ('Bu ay artıq bəyan olunub', '\$', s.usedThisMonth, (v) => s.setUsed(v)),
      ('Gömrük — digər mallar (15% + ƏDV)', '%', s.dutyPct, (v) => s.dutyPct = v),
      ('Gömrük — noutbuk (5% + ƏDV)', '%', s.laptopDutyPct, (v) => s.laptopDutyPct = v),
      ('Gömrük yığımı + e-xidmət', '₼', s.customsFeeAzn, (v) => s.customsFeeAzn = v),
    ];
    final ctls = [for (final f in fields) TextEditingController(text: _fmt(f.$3))];
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, MediaQuery.viewInsetsOf(ctx).bottom + AppSpace.md),
        child: Glass(
          blur: true,
          padding: const EdgeInsets.all(AppSpace.lg),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('Bid ayarları', style: TextStyle(fontSize: AppFont.headline, fontWeight: FontWeight.w800)),
              const SizedBox(height: AppSpace.xs),
              Text(
                  'Kargo: ABŞ standart tarif (≤1 kq pilləli, sonra 9.77\$/kq).\n'
                  'Limit təqvim ayı üzrədir — bütün bağlamaların cəmi. Gömrük yalnız limiti aşan hissədən '
                  'tutulur (kargo da dəyərə daxildir). Ay dəyişəndə "bəyan olunub" özü sıfırlanır.',
                  style: TextStyle(fontSize: AppFont.caption, color: context.palette.muted)),
              const SizedBox(height: AppSpace.md),
              for (var i = 0; i < fields.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.control),
                  child: TextField(
                    controller: ctls[i],
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: fields[i].$1, suffixText: fields[i].$2),
                  ),
                ),
              const SizedBox(height: AppSpace.compact),
              GradientButton(
                label: 'Yadda saxla',
                icon: Icons.check_rounded,
                height: AppSize.action,
                onTap: () {
                  final values = ctls.map((c) => double.tryParse(c.text.replaceAll(',', '.'))).toList();
                  for (var i = 0; i < values.length; i++) {
                    final value = values[i];
                    if (value == null || !value.isFinite || value < 0 ||
                        (i == 1 && value <= 0) ||
                        (fields[i].$2 == '%' && value > 100)) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Düzgün müsbət məbləğ və 0–100 arası faiz yaz.')),
                      );
                      return;
                    }
                  }
                  for (var i = 0; i < fields.length; i++) {
                    final v = double.tryParse(ctls[i].text.replaceAll(',', '.'));
                    if (v != null) fields[i].$4(v);
                  }
                  store.saveSettings();
                  Navigator.of(ctx).pop();
                },
              ),
            ]),
          ),
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  /// Bu ayın gömrük limiti — toxunanda redaktə
  Widget _limitBar(BidSettings s) {
    final used = s.usedThisMonth;
    final left = s.freeLeftUsd;
    final frac = s.dutyFreeUsd <= 0 ? 1.0 : (used / s.dutyFreeUsd).clamp(0.0, 1.0).toDouble();
    final c = left <= 0 ? context.palette.red : (left < 100 ? context.palette.orange : context.palette.green);
    return GestureDetector(
      onTap: _editUsed,
      child: Glass(
        padding: const EdgeInsets.fromLTRB(AppSpace.inset, AppSpace.control, AppSpace.inset, AppSpace.control),
        radius: AppRadius.md,
        borderColor: fade(c, .45),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.account_balance_rounded, size: AppSize.inlineIcon, color: c),
            const SizedBox(width: AppSpace.compact),
            Expanded(
              child: Text(
                left <= 0
                    ? 'Bu ay limit dolub — gömrük ilk dollardan'
                    : 'Bu ay gömrüksüz qalıb: \$${left.round()}',
                style: TextStyle(fontWeight: FontWeight.w700, color: c),
              ),
            ),
            Text('\$${used.round()} / \$${s.dutyFreeUsd.round()}',
                style: TextStyle(color: context.palette.muted, fontSize: AppFont.caption)),
            const SizedBox(width: AppSpace.xs),
            Icon(Icons.edit_rounded, size: AppSize.smallIcon, color: context.palette.muted),
          ]),
          const SizedBox(height: AppSpace.compact),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.tiny),
            child: LinearProgressIndicator(
              value: frac,
              minHeight: 5,
              backgroundColor: fade(context.palette.text, .08),
              valueColor: AlwaysStoppedAnimation(c),
            ),
          ),
        ]),
      ),
    );
  }

  Future<void> _editUsed() async {
    final s = store.settings;
    final c = TextEditingController(text: _fmt(s.usedThisMonth));
    final v = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.palette.bg2,
        title: const Text('Bu ay bəyan olunub'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Smart Customs-da bu ayın bağlamalarının cəmi (məhsul + kargo), \$',
              style: TextStyle(fontSize: AppFont.caption, color: context.palette.muted)),
          const SizedBox(height: AppSpace.sm),
          TextField(
            controller: c,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(suffixText: '\$'),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, 0.0), child: const Text('Sıfırla')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, double.tryParse(c.text.replaceAll(',', '.'))),
            child: const Text('Yadda saxla'),
          ),
        ],
      ),
    );
    if (v == null) return;
    s.setUsed(v);
    await store.saveSettings();
    if (mounted) setState(() {});
  }

  /// "Aldım": faktiki qazanılan bid → limitə yaz → jurnala keç
  Future<void> _bought(CatalogItem it, BidResult max) async {
    final s = store.settings;
    final c = TextEditingController(text: ((max.maxBid * 100).floor() / 100).toStringAsFixed(2));
    final bid = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.palette.bg2,
        title: Text(it.name.replaceAll(' ★', '')),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Neçəyə qazandın? (bid, \$)', style: TextStyle(fontSize: AppFont.caption, color: context.palette.muted)),
          const SizedBox(height: AppSpace.sm),
          TextField(
            controller: c,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(prefixText: '\$ '),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Ləğv et')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, double.tryParse(c.text.replaceAll(',', '.'))),
            child: const Text('Davam'),
          ),
        ],
      ),
    );
    if (bid == null || !bid.isFinite || bid <= 0 || !mounted) return;
    double valueFor(double amount) => amount * (1 + s.salesTaxPct / 100) + s.usShip + max.cargo;
    double costsFor(double buyAzn) {
      final amount = buyAzn / s.usdAzn;
      final customs = customsFor(valueUsd: valueFor(amount), laptop: it.isLaptop, s: s);
      return (max.cargo + s.usShip + customs.duty) * s.usdAzn + customs.feeAzn + max.fixedAzn + amount * s.salesTaxPct / 100 * s.usdAzn;
    }
    var value = valueFor(bid);
    var cu = customsFor(valueUsd: value, laptop: it.isLaptop, s: s);
    final saved = await openDealSheet(
      context,
      name: it.name.replaceAll(' ★', ''),
      buyUsd: bid,
      calculateCosts: costsFor,
      onSaved: (deal) {
        value = valueFor(deal.buyAzn / s.usdAzn);
        cu = customsFor(valueUsd: value, laptop: it.isLaptop, s: s);
      },
      costsAzn: (max.cargo + s.usShip + cu.duty) * s.usdAzn + cu.feeAzn + max.fixedAzn + bid * s.salesTaxPct / 100 * s.usdAzn,
    );
    if (!saved) return;
    s.addUsed(value);
    await store.saveSettings();
    if (!mounted) return;
    setState(() {});
    _snack(cu.duty > 0
        ? 'Gömrük ≈ \$${cu.duty.round()} + ${cu.feeAzn.round()} ₼. Limitdən qalıb: \$${s.freeLeftUsd.round()}'
        : 'Limitə sığdı. Bu ay qalıb: \$${s.freeLeftUsd.round()}');
  }

  static String _fmt(double v) => v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final results = searchCatalog(_q.text);
    final s = store.settings;

    return Scaffold(
      body: _loading
          ? const SafeArea(child: Padding(padding: EdgeInsets.all(AppSpace.lg), child: LoadingRows()))
          : GestureDetector(
              excludeFromSemantics: true,
              onTap: () => FocusScope.of(context).unfocus(),
              child: ListView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(AppSpace.lg, top + AppSpace.sm, AppSpace.lg, bottom + AppSpace.actions),
                children: [
                  const TabHeader(icon: Icons.gavel_rounded, title: 'Canlı Bid',
                    subtitle: 'Bakı bazarı · maksimum təklif'),
                  const SizedBox(height: AppSpace.md),
                  Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    TextButton.icon(onPressed: _openSettings, icon: const Icon(Icons.tune_rounded),
                        label: Text('Qazanc ${_fmt(s.profitPct)}%')),
                    TextButton.icon(onPressed: _refreshing ? null : _refreshAll,
                        icon: const Icon(Icons.refresh_rounded),
                        label: Text(_refreshing ? 'Yenilənir $_progress' : 'Bazanı yenilə')),
                  ]),
                  Text('Bakı qiymətləri · ${_age(store.lastRefresh)} · ${store.prices.length}/${catalog.length} model',
                      style: context.type.footnote),
                  const SizedBox(height: AppSpace.md),
                  _limitBar(s),
                  if (store.prices.isEmpty && !_refreshing)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpace.md),
                      child: Glass(
                        borderColor: fade(context.palette.orange, .5),
                        child: Text(
                          'Baza boşdur. Hərracdan ƏVVƏL bir dəfə "Bazanı yenilə" bas (1-2 dəq). '
                          'Sonra axtarış dərhal və internetsiz işləyəcək.',
                          style: TextStyle(color: context.palette.orange),
                        ),
                      ),
                    ),
                  const SizedBox(height: AppSpace.inset),
                  TextField(
                    controller: _q,
                    onChanged: _onQuery,
                    textInputAction: TextInputAction.search,
                    style: context.type.body,
                    decoration: InputDecoration(
                      hintText: '14 pro 256, mba m2... və ya eBay linki',
                      prefixIcon: Icon(Icons.bolt_rounded, color: context.palette.violet),
                      suffixIcon: _q.text.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () => setState(() => _q.clear()),
                            ),
                    ),
                  ),
                  if (_linkBusy)
                    Padding(
                      padding: EdgeInsets.only(top: AppSpace.sm),
                      child: Pill('eBay elanı oxunur...', color: context.palette.cyan, icon: Icons.link_rounded),
                    )
                  else if (_linkTitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpace.sm),
                      child: Text('eBay: $_linkTitle',
                          maxLines: 2, overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: context.palette.muted, fontSize: AppFont.caption)),
                    ),
                  const SizedBox(height: AppSpace.inset),
                  if (results.isNotEmpty) _hero(results.first),
                  for (final it in results.skip(1).take(8)) _row(it),
                  if (results.isEmpty) _manual(),
                  if (results.isNotEmpty && _q.text.isNotEmpty) ...[
                    const SizedBox(height: AppSpace.sm),
                    _manual(),
                  ],
                  const SizedBox(height: AppSpace.md),
                  Center(
                    child: TextButton.icon(onPressed: _addCustom, icon: const Icon(Icons.add_rounded),
                      label: const Text('Siyahıda yoxdur? Model əlavə et')),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _hero(CatalogItem it) {
    final mp = store.prices[it.id];
    final s = store.settings;
    final busy = _busyOne.contains(it.id);
    return Glass(
      glow: mp != null ? context.palette.green : null,
      borderColor: mp != null ? fade(context.palette.green, .5) : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(it.name, style: context.type.headline)),
          IconButton(
            tooltip: 'Qiyməti yenilə',
            onPressed: busy ? null : () => _refreshOne(it),
            icon: busy
                ? const LoadingMark()
                : Icon(Icons.refresh_rounded, color: context.palette.muted),
          ),
        ]),
        const SizedBox(height: AppSpace.control),
        if (mp == null)
          Text('Bu model üçün qiymət yoxdur. Sağdakı ↻ ilə tap.az-dan çək (2-3 san).',
              style: TextStyle(color: context.palette.orange))
        else ...[
          Builder(builder: (context) {
            final f = _factor;
            final r = maxBid(resaleAzn: mp.median * f, kg: it.kg, phone: it.phone, laptop: it.isLaptop, s: s);
            final fast = maxBid(resaleAzn: mp.low * f, kg: it.kg, phone: it.phone, laptop: it.isLaptop, s: s);
            final speed = store.sellSpeed(it);
            final hist = store.history[it.id] ?? const [];
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              KeyValueRow('Maksimum təklif', '\$${r.maxBid.floor()}', bold: true, color: context.palette.green),
              const Divider(),
              KeyValueRow('Tez satış üçün', '\$${fast.maxBid.floor()}'),
              const SizedBox(height: AppSpace.md),
              // Vəziyyət
              Wrap(spacing: AppSpace.compact, runSpacing: AppSpace.compact, children: [
                for (final c in _conds.keys)
                  GlowChip(
                    label: '$c ${((1 - _conds[c]!) * 100).round()}%',
                    selected: _cond.contains(c),
                    onTap: () => setState(() => _cond.contains(c) ? _cond.remove(c) : _cond.add(c)),
                  ),
              ]),
              const SizedBox(height: AppSpace.md),
              if (hist.length >= 2) ...[
                _Spark(points: [for (final h in hist) h.$2]),
                const SizedBox(height: AppSpace.xs),
                Text(
                  _trend(hist),
                  style: TextStyle(fontSize: AppFont.caption, color: context.palette.muted),
                ),
                const SizedBox(height: AppSpace.control),
              ],
              KeyValueRow('Bakı qiyməti', '~${mp.median.round()} ₼'),
              const Divider(),
              KeyValueRow('Kargo', '\$${r.cargo.toStringAsFixed(1)}'),
              const Divider(),
              if (r.overLimit)
                KeyValueRow('Gömrük (${r.dutyPct.toStringAsFixed(0)}%)',
                  '\$${r.duty.round()} + ${r.feeAzn.round()} ₼', color: context.palette.orange)
              else
                KeyValueRow('Limitə sığır', '\$${r.valueUsd.round()} / \$${r.freeLeftUsd.round()}', color: context.palette.green),
              if (r.fixedAzn > 0) KeyValueRow('IMEI və aksiz', '${r.fixedAzn.round()} ₼'),
              TextButton.icon(
                onPressed: mp.ads.isEmpty
                  ? () => _snack('Elan siyahısı üçün ↻ ilə yenilə')
                  : () => Navigator.of(context).push(fadeScaleRoute(_BidListings(item: it, mp: mp))),
                icon: const Icon(Icons.list_rounded),
                label: Text('${mp.count} elana bax'),
              ),
              Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
                if (speed != null)
                  Pill('~${speed.$1.toStringAsFixed(speed.$1 < 3 ? 1 : 0)} gündə satılır (${speed.$2})',
                      color: speed.$1 <= 3 ? context.palette.green : (speed.$1 <= 10 ? context.palette.orange : context.palette.red),
                      icon: Icons.speed_rounded)
                else
                  Pill('satış sürəti: məlumat yığılır', color: context.palette.muted, icon: Icons.speed_rounded),
                Pill('yeniləndi ${_age(mp.updated)}', color: context.palette.muted),
              ]),
              const SizedBox(height: AppSpace.md),
              Row(children: [
                Expanded(
                  child: GradientButton(label: 'Aldım → Jurnala yaz',
                    icon: Icons.receipt_long_rounded, onTap: () => _bought(it, r)),
                ),
                if (it.name.endsWith('★'))
                  IconButton(tooltip: 'Sil', icon: Icon(Icons.delete_outline, color: context.palette.red),
                    onPressed: () async {
                      await store.removeCustom(it);
                      if (mounted) setState(() => _q.clear());
                    }),
              ]),
            ]);
          }),
        ],
      ]),
    );
  }

  String _trend(List<(int, double)> h) {
    final first = h.first.$2, last = h.last.$2;
    final d = (last - first) / first * 100;
    final days = h.last.$1 - h.first.$1;
    final arrow = d > 1 ? '↑' : (d < -1 ? '↓' : '→');
    return '$arrow ${d.abs().toStringAsFixed(1)}% son $days gündə (${first.round()} → ${last.round()} ₼)';
  }

  Widget _row(CatalogItem it) {
    final mp = store.prices[it.id];
    final r = mp == null
        ? null
        : maxBid(resaleAzn: mp.median, kg: it.kg, phone: it.phone, laptop: it.isLaptop, s: store.settings);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.sm),
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _q.text = it.name);
        },
        child: Glass(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.inset, vertical: AppSpace.md),
          radius: AppRadius.md,
          child: Row(children: [
            Expanded(child: Text(it.name, style: const TextStyle(fontWeight: FontWeight.w600))),
            if (mp != null) Text('${mp.median.round()} ₼  ', style: TextStyle(color: context.palette.muted, fontSize: AppFont.footnote)),
            Text(r == null ? '—' : '\$${r.maxBid.floor()}',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: AppFont.headline, color: context.palette.green)),
          ]),
        ),
      ),
    );
  }

  Widget _manual() {
    final price = double.tryParse(_manualPrice.text.replaceAll(',', '.'));
    final kg = double.tryParse(_manualKg.text.replaceAll(',', '.')) ?? 1;
    final r = price == null
        ? null
        : maxBid(resaleAzn: price, kg: kg, phone: _manualPhone, laptop: _manualLaptop, s: store.settings);
    return Glass(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Əl ilə hesabla', style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.label)),
        const SizedBox(height: AppSpace.xs),
        Text('Siyahıda yoxdursa: Bakıda neçəyə satılacağını yaz', style: TextStyle(fontSize: AppFont.caption, color: context.palette.muted)),
        const SizedBox(height: AppSpace.control),
        Row(children: [
          Expanded(
            flex: 3,
            child: TextField(
              controller: _manualPrice,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Bakı qiyməti', suffixText: '₼'),
            ),
          ),
          const SizedBox(width: AppSpace.control),
          Expanded(
            flex: 2,
            child: TextField(
              controller: _manualKg,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Çəki', suffixText: 'kq'),
            ),
          ),
        ]),
        Row(children: [
          const Expanded(child: Text('Noutbuk/kompüter (5% rüsum)')),
          Switch(value: _manualLaptop, onChanged: (v) => setState(() => _manualLaptop = v)),
        ]),
        if (r != null)
          KeyValueRow('Maksimum təklif', '\$${r.maxBid.floor()}', bold: true, color: context.palette.green),
        if (r != null && r.overLimit)
          Text('gömrük \$${r.duty.round()} (${r.dutyPct.toStringAsFixed(0)}%) + ${r.feeAzn.round()} ₼ yığım',
              style: TextStyle(color: context.palette.orange, fontSize: AppFont.caption)),
      ]),
    );
  }
}

class _BidListings extends StatelessWidget {
  const _BidListings({required this.item, required this.mp});
  final CatalogItem item;
  final MarketPrice mp;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final ads = mp.ads;
    return Scaffold(
      body: ListView.builder(
        padding: EdgeInsets.fromLTRB(AppSpace.lg, top + AppSpace.sm, AppSpace.lg, AppSpace.footer),
        itemCount: ads.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.inset),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const GlassBackButton(),
                const SizedBox(width: AppSpace.inset),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    GradientText(item.name, style: const TextStyle(fontSize: AppFont.title, fontWeight: FontWeight.w900)),
                    Text('${ads.length} elan · median ~${mp.median.round()} ₼ · ucuzdan bahaya',
                        style: TextStyle(color: context.palette.muted)),
                  ]),
                ),
              ]),
            );
          }
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.md),
            child: FadeSlideIn(
              delay: Duration(milliseconds: 50 * (i < 10 ? i : 2)),
              child: ListingCard(l: ads[i - 1], heroPrefix: 'b'),
            ),
          );
        },
      ),
    );
  }
}

/// Kiçik qiymət qrafiki
class _Spark extends StatelessWidget {
  const _Spark({required this.points});
  final List<double> points;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: AppSize.tap,
        width: double.infinity,
        child: CustomPaint(painter: _SparkPainter(points, context.palette)),
      );
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.p, this.colors);
  final AppColors colors;
  final List<double> p;

  @override
  void paint(Canvas canvas, Size size) {
    if (p.length < 2) return;
    final mn = p.reduce((a, b) => a < b ? a : b), mx = p.reduce((a, b) => a > b ? a : b);
    final span = (mx - mn).abs() < 1 ? 1.0 : mx - mn;
    Offset pt(int i) => Offset(size.width * i / (p.length - 1), size.height - 4 - (p[i] - mn) / span * (size.height - 8));
    final path = Path()..moveTo(pt(0).dx, pt(0).dy);
    for (var i = 1; i < p.length; i++) {
      path.lineTo(pt(i).dx, pt(i).dy);
    }
    final up = p.last >= p.first;
    final c = up ? colors.green : colors.red;
    final fill = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
        fill,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [fade(c, .35), fade(c, 0)],
          ).createShader(Offset.zero & size));
    canvas.drawPath(
        path,
        Paint()
          ..color = c
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round);
    canvas.drawCircle(pt(p.length - 1), 4, Paint()..color = c);
  }

  @override
  bool shouldRepaint(covariant _SparkPainter old) => old.p != p || old.colors != colors;
}
