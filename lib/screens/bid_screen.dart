import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../bid.dart';
import '../ui.dart';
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
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(12, 0, 12, MediaQuery.viewInsetsOf(ctx).bottom + 12),
          child: Glass(
            blur: true,
            padding: const EdgeInsets.all(18),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('Model əlavə et', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const Text('Ad tap.az-da axtarış sözü kimi işlədilir. Başlıqda bütün sözlər olmalıdır.',
                  style: TextStyle(fontSize: 12, color: AppColors.muted)),
              const SizedBox(height: 12),
              TextField(controller: nameC, decoration: const InputDecoration(labelText: 'Model (məs: Dyson V15)')),
              const SizedBox(height: 10),
              TextField(
                controller: kgC,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Kargo çəkisi', suffixText: 'kq'),
              ),
              Row(children: [
                const Expanded(child: Text('Telefondur (IMEI + aksiz)')),
                Switch(value: phone, onChanged: (v) => setS(() => phone = v)),
              ]),
              const SizedBox(height: 8),
              GradientButton(
                label: 'Əlavə et və qiyməti çək',
                icon: Icons.add_rounded,
                height: 50,
                onTap: () async {
                  if (nameC.text.trim().length < 2) return;
                  final it = CatalogItem.custom(
                    name: nameC.text.trim(),
                    kg: double.tryParse(kgC.text.replaceAll(',', '.')) ?? 1,
                    phone: phone,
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
                    onChanged: _onQuery,
                    textInputAction: TextInputAction.search,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                    decoration: InputDecoration(
                      hintText: '14 pro 256, mba m2... və ya eBay linki',
                      prefixIcon: const Icon(Icons.bolt_rounded, color: AppColors.violet),
                      suffixIcon: _q.text.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () => setState(() => _q.clear()),
                            ),
                    ),
                  ),
                  if (_linkBusy)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Pill('eBay elanı oxunur...', color: AppColors.cyan, icon: Icons.link_rounded),
                    )
                  else if (_linkTitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text('eBay: $_linkTitle',
                          maxLines: 2, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                    ),
                  const SizedBox(height: 14),
                  if (results.isNotEmpty) _hero(results.first),
                  for (final it in results.skip(1).take(8)) _row(it),
                  if (results.isEmpty) _manual(),
                  if (results.isNotEmpty && _q.text.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _manual(),
                  ],
                  const SizedBox(height: 12),
                  Center(
                    child: GestureDetector(
                      onTap: _addCustom,
                      child: const Pill('Siyahıda yoxdur? Model əlavə et', color: AppColors.violet, icon: Icons.add_rounded),
                    ),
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
            final f = _factor;
            final r = maxBid(resaleAzn: mp.median * f, kg: it.kg, phone: it.phone, s: s);
            final fast = maxBid(resaleAzn: mp.low * f, kg: it.kg, phone: it.phone, s: s);
            final speed = store.sellSpeed(it);
            final hist = store.history[it.id] ?? const [];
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
              // Vəziyyət
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final c in _conds.keys)
                  GlowChip(
                    label: '$c ${((1 - _conds[c]!) * 100).round()}%',
                    selected: _cond.contains(c),
                    onTap: () => setState(() => _cond.contains(c) ? _cond.remove(c) : _cond.add(c)),
                  ),
              ]),
              const SizedBox(height: 12),
              if (hist.length >= 2) ...[
                _Spark(points: [for (final h in hist) h.$2]),
                const SizedBox(height: 4),
                Text(
                  _trend(hist),
                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                ),
                const SizedBox(height: 10),
              ],
              Wrap(spacing: 6, runSpacing: 6, children: [
                Pill('Bakı ~${mp.median.round()} ₼', color: AppColors.violet, icon: Icons.storefront_rounded),
                GestureDetector(
                  onTap: mp.ads.isEmpty
                      ? () => _snack('Elan siyahısı üçün ↻ ilə yenilə')
                      : () => Navigator.of(context).push(fadeScaleRoute(_BidListings(item: it, mp: mp))),
                  child: Pill('${mp.count} elan ›', color: AppColors.blue, icon: Icons.list_rounded),
                ),
                Pill('kargo \$${r.cargo.toStringAsFixed(1)}', color: AppColors.muted, icon: Icons.flight_rounded),
                if (r.duty > 0) Pill('gömrük \$${r.duty.round()}', color: AppColors.orange),
                if (r.fixedAzn > 0) Pill('IMEI+aksiz ${r.fixedAzn.round()} ₼', color: AppColors.orange),
                if (speed != null)
                  Pill('~${speed.$1.toStringAsFixed(speed.$1 < 3 ? 1 : 0)} gündə satılır (${speed.$2})',
                      color: speed.$1 <= 3 ? AppColors.green : (speed.$1 <= 10 ? AppColors.orange : AppColors.red),
                      icon: Icons.speed_rounded)
                else
                  const Pill('satış sürəti: məlumat yığılır', color: AppColors.muted, icon: Icons.speed_rounded),
                Pill('yeniləndi ${_age(mp.updated)}', color: AppColors.muted),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => openDealSheet(context,
                        name: it.name.replaceAll(' ★', ''),
                        buyUsd: r.maxBid,
                        costsAzn: (r.cargo + r.duty) * s.usdAzn + r.fixedAzn),
                    child: const Pill('Aldım → Jurnala yaz', color: AppColors.green, icon: Icons.receipt_long_rounded),
                  ),
                ),
                if (it.name.endsWith('★'))
                  GestureDetector(
                    onTap: () async {
                      await store.removeCustom(it);
                      if (mounted) setState(() => _q.clear());
                    },
                    child: const Pill('Sil', color: AppColors.red, icon: Icons.delete_rounded),
                  ),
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
        padding: EdgeInsets.fromLTRB(16, top + 8, 16, 40),
        itemCount: ads.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const GlassBackButton(),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    GradientText(item.name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
                    Text('${ads.length} elan · median ~${mp.median.round()} ₼ · ucuzdan bahaya',
                        style: const TextStyle(color: AppColors.muted)),
                  ]),
                ),
              ]),
            );
          }
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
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
        height: 46,
        width: double.infinity,
        child: CustomPaint(painter: _SparkPainter(points)),
      );
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.p);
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
    final c = up ? AppColors.green : AppColors.red;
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
  bool shouldRepaint(covariant _SparkPainter old) => old.p != p;
}
