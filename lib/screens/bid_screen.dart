import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../bid.dart';
import '../ui.dart';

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
  bool _loading = true;
  bool _refreshing = false;
  String _progress = '';
  final Set<String> _busyOne = {};

  BidStore get store => BidStore.instance;

  @override
  void initState() {
    super.initState();
    store.load().then((_) {
      if (mounted) setState(() => _loading = false);
    });
  }

  @override
  void dispose() {
    _q.dispose();
    _manualPrice.dispose();
    _manualKg.dispose();
    super.dispose();
  }

  Future<void> _refreshAll() async {
    setState(() {
      _refreshing = true;
      _progress = '0/${catalog.length}';
    });
    try {
      final ok = await store.refreshAll(onProgress: (d, t) {
        if (mounted) setState(() => _progress = '$d/$t');
      });
      _snack('Yeniləndi: $ok model');
    } catch (e) {
      _snack('Xəta: $e');
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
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
      ('IMEI qeydiyyatı (telefon)', '₼', s.imeiFee, (v) => s.imeiFee = v),
      ('Aksiz (telefon)', '₼', s.excise, (v) => s.excise = v),
      ('ABŞ daxili çatdırılma', '\$', s.usShip, (v) => s.usShip = v),
      ('Sales tax', '%', s.salesTaxPct, (v) => s.salesTaxPct = v),
      ('Gömrüksüz limit', '\$', s.dutyFreeUsd, (v) => s.dutyFreeUsd = v),
      ('Gömrük rüsumu', '%', s.dutyPct, (v) => s.dutyPct = v),
    ];
    final ctls = [for (final f in fields) TextEditingController(text: _fmt(f.$3))];
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(12, 0, 12, MediaQuery.viewInsetsOf(ctx).bottom + 12),
        child: Glass(
          blur: true,
          padding: const EdgeInsets.all(18),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('Bid ayarları', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const Text('Kargo: ABŞ standart tarif (≤1 kq pilləli, sonra 9.77\$/kq)',
                  style: TextStyle(fontSize: 12, color: AppColors.muted)),
              const SizedBox(height: 12),
              for (var i = 0; i < fields.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextField(
                    controller: ctls[i],
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: fields[i].$1, suffixText: fields[i].$2),
                  ),
                ),
              const SizedBox(height: 6),
              GradientButton(
                label: 'Yadda saxla',
                icon: Icons.check_rounded,
                height: 50,
                onTap: () {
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

  static String _fmt(double v) => v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final results = searchCatalog(_q.text);
    final s = store.settings;

    return Scaffold(
      body: _loading
          ? const Center(child: Phone3D())
          : GestureDetector(
              onTap: () => FocusScope.of(context).unfocus(),
              child: ListView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(16, top + 8, 16, bottom + 110),
                children: [
                  Row(children: [
                    const Expanded(
                      child: GradientText('Canlı Bid',
                          style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: -.5)),
                    ),
                    GestureDetector(
                      onTap: _openSettings,
                      child: Glass(
                        blur: true,
                        radius: 16,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        child: Row(children: [
                          const Icon(Icons.tune_rounded, size: 18),
                          const SizedBox(width: 6),
                          Text('${_fmt(s.profitPct)}%', style: const TextStyle(fontWeight: FontWeight.w800)),
                        ]),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 4),
                  Row(children: [
                    Expanded(
                      child: Text(
                        'Bakı qiymətləri: ${_age(store.lastRefresh)} · ${store.prices.length}/${catalog.length} model',
                        style: const TextStyle(color: AppColors.muted, fontSize: 12),
                      ),
                    ),
                    GestureDetector(
                      onTap: _refreshing ? null : _refreshAll,
                      child: Pill(
                        _refreshing ? 'Yenilənir $_progress' : 'Bazanı yenilə',
                        color: AppColors.cyan,
                        icon: Icons.refresh_rounded,
                      ),
                    ),
                  ]),
                  if (store.prices.isEmpty && !_refreshing)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Glass(
                        borderColor: fade(AppColors.orange, .5),
                        child: const Text(
                          'Baza boşdur. Hərracdan ƏVVƏL bir dəfə "Bazanı yenilə" bas (1-2 dəq). '
                          'Sonra axtarış dərhal və internetsiz işləyəcək.',
                          style: TextStyle(color: AppColors.orange),
                        ),
                      ),
                    ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _q,
                    onChanged: (_) => setState(() {}),
                    textInputAction: TextInputAction.search,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                    decoration: InputDecoration(
                      hintText: '14 pro 256, mba m2, ps5...',
                      prefixIcon: const Icon(Icons.bolt_rounded, color: AppColors.violet),
                      suffixIcon: _q.text.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () => setState(() => _q.clear()),
                            ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (results.isNotEmpty) _hero(results.first),
                  for (final it in results.skip(1).take(8)) _row(it),
                  if (results.isEmpty) _manual(),
                  if (results.isNotEmpty && _q.text.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _manual(),
                  ],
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
      glow: mp != null ? AppColors.green : null,
      borderColor: mp != null ? fade(AppColors.green, .5) : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(it.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
          GestureDetector(
            onTap: busy ? null : () => _refreshOne(it),
            child: busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))
                : const Icon(Icons.refresh_rounded, color: AppColors.muted),
          ),
        ]),
        const SizedBox(height: 10),
        if (mp == null)
          const Text('Bu model üçün qiymət yoxdur. Sağdakı ↻ ilə tap.az-dan çək (2-3 san).',
              style: TextStyle(color: AppColors.orange))
        else ...[
          Builder(builder: (context) {
            final r = maxBid(resaleAzn: mp.median, kg: it.kg, phone: it.phone, s: s);
            final fast = maxBid(resaleAzn: mp.low, kg: it.kg, phone: it.phone, s: s);
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('MAX BID', style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w700, letterSpacing: 1.5)),
              TweenAnimationBuilder<double>(
                key: ValueKey(it.id),
                tween: Tween(begin: 0, end: r.maxBid),
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => GradientText(
                  '\$${v.round()}',
                  gradient: const LinearGradient(colors: [AppColors.green, AppColors.cyan]),
                  style: const TextStyle(fontSize: 64, fontWeight: FontWeight.w900, height: 1.05),
                ),
              ),
              Text('Ehtiyatlı (tez satış): \$${fast.maxBid.round()}',
                  style: const TextStyle(color: AppColors.cyan, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              Wrap(spacing: 6, runSpacing: 6, children: [
                Pill('Bakı ~${mp.median.round()} ₼', color: AppColors.violet, icon: Icons.storefront_rounded),
                Pill('${mp.count} elan', color: AppColors.blue),
                Pill('kargo \$${r.cargo.toStringAsFixed(1)}', color: AppColors.muted, icon: Icons.flight_rounded),
                if (r.duty > 0) Pill('gömrük \$${r.duty.round()}', color: AppColors.orange),
                if (r.fixedAzn > 0) Pill('IMEI+aksiz ${r.fixedAzn.round()} ₼', color: AppColors.orange),
                Pill('yeniləndi ${_age(mp.updated)}', color: AppColors.muted),
              ]),
            ]);
          }),
        ],
      ]),
    );
  }

  Widget _row(CatalogItem it) {
    final mp = store.prices[it.id];
    final r = mp == null ? null : maxBid(resaleAzn: mp.median, kg: it.kg, phone: it.phone, s: store.settings);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _q.text = it.name);
        },
        child: Glass(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          radius: 16,
          child: Row(children: [
            Expanded(child: Text(it.name, style: const TextStyle(fontWeight: FontWeight.w600))),
            if (mp != null) Text('${mp.median.round()} ₼  ', style: const TextStyle(color: AppColors.muted, fontSize: 13)),
            Text(r == null ? '—' : '\$${r.maxBid.round()}',
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: AppColors.green)),
          ]),
        ),
      ),
    );
  }

  Widget _manual() {
    final price = double.tryParse(_manualPrice.text.replaceAll(',', '.'));
    final kg = double.tryParse(_manualKg.text.replaceAll(',', '.')) ?? 1;
    final r = price == null ? null : maxBid(resaleAzn: price, kg: kg, phone: _manualPhone, s: store.settings);
    return Glass(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Əl ilə hesabla', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
        const SizedBox(height: 4),
        const Text('Siyahıda yoxdursa: Bakıda neçəyə satılacağını yaz', style: TextStyle(fontSize: 12, color: AppColors.muted)),
        const SizedBox(height: 10),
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
          const SizedBox(width: 10),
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
          const Expanded(child: Text('Telefondur (IMEI + aksiz)')),
          Switch(value: _manualPhone, onChanged: (v) => setState(() => _manualPhone = v)),
        ]),
        if (r != null)
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            const Text('MAX BID  ', style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w700)),
            GradientText('\$${r.maxBid.round()}',
                gradient: const LinearGradient(colors: [AppColors.green, AppColors.cyan]),
                style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w900)),
          ]),
      ]),
    );
  }
}
