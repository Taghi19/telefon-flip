import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../avto/car_ai.dart';
import '../avto/car_analysis.dart';
import '../avto/car_models.dart';
import '../avto/car_store.dart';
import '../avto/turbo.dart';
import '../settings.dart';
import '../share.dart';
import '../ui.dart';
import 'compare_screen.dart';
import 'results_screen.dart' show GlassBackButton;

class AvtoDetailScreen extends StatefulWidget {
  const AvtoDetailScreen({super.key, required this.listing});
  final CarListing listing;

  @override
  State<AvtoDetailScreen> createState() => _AvtoDetailScreenState();
}

class _AvtoDetailScreenState extends State<AvtoDetailScreen> {
  CarListing get l => widget.listing;
  bool _loading = false;
  String? _loadError;
  int _page = 0;
  bool _showCheck = false;

  VinInfo? _vin;
  bool _vinBusy = false;
  List<String> _vinMismatch = [];

  bool _aiBusy = false;
  String? _aiError;
  CarVerdict? _verdict;
  final _aiPager = PageController();
  int _aiPage = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadDetails());
    CarStore.instance.addRecent(l);
  }

  @override
  void dispose() {
    _aiPager.dispose();
    super.dispose();
  }

  Future<void> _loadDetails() async {
    if (l.detailsLoaded) {
      if (l.vin != null) _decodeVin();
      return;
    }
    setState(() => _loading = true);
    try {
      await TurboAz.loadDetails(l);
      analyzeCar(l);
      if (l.vin != null) _decodeVin();
    } catch (e) {
      _loadError = '$e'.replaceFirst('Exception: ', '');
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _decodeVin() async {
    final vin = l.vin;
    if (vin == null || vin.length != 17) return;
    setState(() => _vinBusy = true);
    try {
      final v = await VinCheck.decode(vin);
      _vin = v;
      _vinMismatch = VinCheck.mismatches(l, v);
    } catch (_) {
      _vin = VinInfo(error: 'VIN servisinə qoşulmaq olmadı');
    }
    if (mounted) setState(() => _vinBusy = false);
  }

  Future<void> _askAi() async {
    final key = await AppSettings.apiKey();
    if (key == null || key.isEmpty) {
      setState(() => _aiError = 'Ayarlarda Claude API açarını yaz.');
      return;
    }
    setState(() {
      _aiBusy = true;
      _aiError = null;
    });
    try {
      final v = await CarAdvisor(apiKey: key, model: await AppSettings.model()).evaluate(l, vin: _vin);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() {
        _verdict = v;
        _aiPage = 0;
      });
      final first = v.findings.where((f) => f.rect != null).firstOrNull;
      if (first != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _goTo(first.image));
      }
    } catch (e) {
      if (mounted) setState(() => _aiError = '$e'.replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _aiBusy = false);
    }
  }

  void _goTo(int i) {
    if (!_aiPager.hasClients) return;
    _aiPager.animateToPage(i, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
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

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final photos = l.photos.isEmpty ? [if (l.thumb != null) l.thumb!] : l.photos;
    const h = TextStyle(fontWeight: FontWeight.w700, fontSize: 15);
    final d = l.discount;

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          // ── Şəkillər ──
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
                  Glass(
                    blur: true,
                    radius: 16,
                    padding: const EdgeInsets.all(8),
                    child: CarFavButton(l: l, size: 22),
                  ),
                  const SizedBox(width: 8),
                  CompareToggle<CarListing>(list: carCompare, item: l, screen: () => const CarCompareScreen()),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => showCarShare(context, l),
                    child: const Glass(
                      blur: true,
                      radius: 16,
                      padding: EdgeInsets.all(10),
                      child: Icon(Icons.ios_share_rounded, size: 20, color: AppColors.text),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => _open(l.url),
                    child: const Glass(
                      blur: true,
                      radius: 16,
                      padding: EdgeInsets.all(10),
                      child: Icon(Icons.open_in_new_rounded, size: 20, color: AppColors.text),
                    ),
                  ),
                ]),
              ),
              if (photos.length > 1)
                Positioned(
                  bottom: 14,
                  right: 18,
                  child: Pill('${_page + 1}/${photos.length}', color: AppColors.text),
                ),
              if (_loading) const Center(child: CircularProgressIndicator()),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 40),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // ── Qiymət ──
              Glass(
                glow: (d ?? 0) > .1 ? AppColors.green : null,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  Text(l.subtitle, style: const TextStyle(color: AppColors.muted)),
                  const SizedBox(height: 10),
                  Row(children: [
                    GradientText('${l.approxPrice ? '≈ ' : ''}${fmtNum(l.price)} ₼',
                        style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900)),
                    const Spacer(),
                    if (d != null) DiscountBadge(d, big: true),
                  ]),
                  const SizedBox(height: 6),
                  Text(
                    l.median == null
                        ? 'Bazar ortası: kifayət qədər oxşar elan yoxdur (${l.sampleSize})'
                        : 'Bazar ortası: ~${fmtNum(l.median!.round())} ₼ (${l.sampleSize} oxşar elan, ±1 il)',
                    style: const TextStyle(color: AppColors.muted),
                  ),
                  if (l.priceDrop != null) ...[
                    const SizedBox(height: 6),
                    Text('Qiymət ${fmtNum(l.previousPrice!)} ₼-dan endirilib (−${fmtNum(l.priceDrop!)} ₼)',
                        style: const TextStyle(color: AppColors.green, fontWeight: FontWeight.w700)),
                  ],
                  _PriceHistory(id: l.id),
                  const SizedBox(height: 10),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    if (l.city.isNotEmpty) Pill(l.city, color: AppColors.blue, icon: Icons.place_rounded),
                    if (l.dateText.isNotEmpty) Pill(l.dateText, color: AppColors.violet, icon: Icons.schedule_rounded),
                    Pill(l.isSalon ? 'salon' : 'şəxsi', color: AppColors.pink, icon: Icons.person_rounded),
                    if (l.views != null) Pill('${l.views} baxış', color: AppColors.cyan, icon: Icons.visibility_rounded),
                    for (final x in l.labels) Pill(x, color: AppColors.orange),
                  ]),
                ]),
              ),

              if (_loadError != null) ...[
                const SizedBox(height: 14),
                Glass(
                  borderColor: fade(AppColors.orange, .5),
                  child: Text('Detallar yüklənmədi: $_loadError', style: const TextStyle(color: AppColors.orange)),
                ),
              ],

              // ── Xüsusiyyətlər ──
              if (l.props.isNotEmpty) ...[
                const SizedBox(height: 14),
                Glass(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Xüsusiyyətlər', style: h),
                    const SizedBox(height: 8),
                    for (final e in l.props.entries)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          SizedBox(
                            width: 130,
                            child: Text(e.key, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                          ),
                          Expanded(child: Text(e.value, style: const TextStyle(fontSize: 13))),
                        ]),
                      ),
                  ]),
                ),
              ],

              // ── Təsvir ──
              if ((l.description ?? '').trim().isNotEmpty) ...[
                const SizedBox(height: 14),
                Glass(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Təsvir', style: h),
                    const SizedBox(height: 8),
                    SelectableText(l.description!.trim(), style: const TextStyle(height: 1.45)),
                  ]),
                ),
              ],

              // ── Ətraflı yoxlama (gizli) ──
              const SizedBox(height: 14),
              GestureDetector(
                onTap: () => setState(() => _showCheck = !_showCheck),
                child: Glass(
                  borderColor: l.redFlags.isNotEmpty || _vinMismatch.isNotEmpty ? fade(AppColors.red, .5) : null,
                  child: Row(children: [
                    const Icon(Icons.fact_check_rounded, color: AppColors.cyan, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Ətraflı yoxlama', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                        Text(
                          [
                            if (l.redFlags.length + _vinMismatch.length > 0)
                              '${l.redFlags.length + _vinMismatch.length} risk',
                            if (l.warnings.isNotEmpty) '${l.warnings.length} xəbərdarlıq',
                            'VIN',
                            'AI',
                          ].join(' · '),
                          style: TextStyle(
                            fontSize: 12,
                            color: l.redFlags.isNotEmpty || _vinMismatch.isNotEmpty ? AppColors.red : AppColors.muted,
                          ),
                        ),
                      ]),
                    ),
                    AnimatedRotation(
                      turns: _showCheck ? .5 : 0,
                      duration: const Duration(milliseconds: 250),
                      child: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.muted),
                    ),
                  ]),
                ),
              ),
              if (_showCheck) ...[
              // ── Risklər ──
              if (l.redFlags.isNotEmpty || l.warnings.isNotEmpty || _vinMismatch.isNotEmpty) ...[
                const SizedBox(height: 14),
                Glass(
                  borderColor: fade(l.redFlags.isNotEmpty || _vinMismatch.isNotEmpty ? AppColors.red : AppColors.orange, .5),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    for (final r in [...l.redFlags, ..._vinMismatch]) _flag(Icons.dangerous_rounded, r, AppColors.red),
                    for (final w in l.warnings) _flag(Icons.warning_amber_rounded, w, AppColors.orange),
                  ]),
                ),
              ],

              // ── VIN ──
              const SizedBox(height: 14),
              _vinCard(h),

              // ── AI ──
              const SizedBox(height: 20),
              GradientButton(
                label: _aiBusy ? 'AI şəkillərə baxır...' : (_verdict == null ? 'AI: al, yoxsa yox?' : 'AI: yenidən yoxla'),
                icon: Icons.auto_awesome_rounded,
                loading: _aiBusy,
                onTap: _aiBusy || _loading ? null : _askAi,
              ),
              if (_aiError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Glass(
                    borderColor: fade(AppColors.red, .5),
                    child: Text(_aiError!, style: const TextStyle(color: AppColors.red)),
                  ),
                ),
              if (_verdict != null) ..._verdictView(_verdict!, h),
              ],
            ]),
          ),
        ],
      ),
    );
  }

  Widget _flag(IconData icon, String text, Color c) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: c, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: TextStyle(color: c, fontWeight: FontWeight.w600))),
        ]),
      );

  Widget _vinCard(TextStyle h) {
    final vin = l.vin;
    return Glass(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Text('VIN', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(width: 10),
          if (vin != null)
            Expanded(
              child: GestureDetector(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: vin));
                  HapticFeedback.lightImpact();
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('VIN kopyalandı')));
                },
                child: Text(vin,
                    style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w700, color: AppColors.cyan)),
              ),
            ),
          if (_vinBusy)
            const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
        ]),
        const SizedBox(height: 8),
        if (vin == null)
          Text(
            _loading ? 'Yüklənir...' : 'Elanda VIN yoxdur. Satıcıdan VIN istə — verməsə, bu özü bir siqnaldır.',
            style: const TextStyle(color: AppColors.muted),
          )
        else ...[
          if (_vin != null && _vin!.ok)
            Text(
              'Deşifrə: ${_vin!.make} ${_vin!.model ?? ''} ${_vin!.year ?? ''}'
              '${_vin!.country != null ? ' · ${_vin!.country}' : ''}'
              '${(_vin!.engine ?? '').isNotEmpty ? ' · ${_vin!.engine}' : ''}',
              style: const TextStyle(height: 1.4),
            )
          else if (_vin != null)
            Text(_vin!.error ?? 'VIN deşifrə olunmadı (ABŞ standartında olmaya bilər)',
                style: const TextStyle(color: AppColors.muted)),
          if (_vinMismatch.isEmpty && _vin != null && _vin!.ok)
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text('Marka və il elanla uyğundur', style: TextStyle(color: AppColors.green)),
            ),
          const SizedBox(height: 10),
          const Text('Auksion və qəza tarixçəsi:', style: TextStyle(color: AppColors.muted, fontSize: 12)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in VinCheck.historyLinks(vin).entries)
              GestureDetector(
                onTap: () => _open(e.value),
                child: Pill(e.key, color: AppColors.cyan, icon: Icons.open_in_new_rounded),
              ),
          ]),
        ],
      ]),
    );
  }

  List<Widget> _verdictView(CarVerdict v, TextStyle h) {
    final (color, icon) = switch (v.verdict) {
      'AL' => (AppColors.green, Icons.check_circle_rounded),
      'ALMA' => (AppColors.red, Icons.cancel_rounded),
      _ => (AppColors.orange, Icons.help_rounded),
    };
    return [
      const SizedBox(height: 16),
      Glass(
        glow: color,
        borderColor: fade(color, .55),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [color, fade(color, .7)]),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, color: Colors.white, size: 20),
                const SizedBox(width: 6),
                Text(v.verdict,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
              ]),
            ),
            const SizedBox(width: 12),
            if (v.maxPrice != null)
              Expanded(
                child: Text('Maks alış: ${fmtNum(v.maxPrice!)} ₼', style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
          ]),
          const SizedBox(height: 12),
          Text(v.summary, style: const TextStyle(height: 1.4)),
          for (final r in v.reasons)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(padding: const EdgeInsets.only(top: 6), child: Icon(Icons.circle, size: 7, color: color)),
                const SizedBox(width: 8),
                Expanded(child: Text(r)),
              ]),
            ),
        ]),
      ),

      // Şəkil yoxlaması
      if (v.photos.isNotEmpty) ...[
        const SizedBox(height: 14),
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const Icon(Icons.document_scanner_rounded, color: AppColors.cyan, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('AI ŞƏKİL YOXLAMASI',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, letterSpacing: 1.1)),
              ),
              Text('${v.findings.length} əlamət', style: const TextStyle(color: AppColors.muted)),
            ]),
            if (v.photoQuality != 'good')
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  v.photoQuality == 'insufficient'
                      ? 'Şəkillər qərar vermək üçün azdır — satıcıdan əlavə şəkil istə.'
                      : 'Bəzi hissələr şəkillərdə görünmür.',
                  style: const TextStyle(color: AppColors.orange, fontSize: 13),
                ),
              ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                height: 280,
                color: Colors.black,
                child: Stack(children: [
                  PageView.builder(
                    controller: _aiPager,
                    itemCount: v.photos.length,
                    onPageChanged: (i) => setState(() => _aiPage = i),
                    itemBuilder: (_, i) => _MarkedCarPhoto(url: v.photos[i], findings: v.forImage(i)),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Pill('${_aiPage + 1}/${v.photos.length}', color: AppColors.text),
                  ),
                ]),
              ),
            ),
            for (final f in v.findings)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _goTo(f.image),
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Icon(Icons.circle, size: 9, color: _weightColor(f.weight)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(f.sign),
                        Text('şəkil ${f.image + 1}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                      ]),
                    ),
                  ]),
                ),
              ),
          ]),
        ),
      ],

      if (v.questions.isNotEmpty) ...[
        const SizedBox(height: 14),
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Satıcıdan soruş', style: h),
            const SizedBox(height: 6),
            for (final q in v.questions)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.help_outline_rounded, size: 16, color: AppColors.cyan),
                  const SizedBox(width: 8),
                  Expanded(child: Text(q)),
                ]),
              ),
          ]),
        ),
      ],

      if ((v.sellerMessage ?? '').trim().isNotEmpty) ...[
        const SizedBox(height: 14),
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Satıcıya mesaj', style: h),
            const SizedBox(height: 6),
            SelectableText(v.sellerMessage!),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: GestureDetector(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: v.sellerMessage!));
                  HapticFeedback.lightImpact();
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kopyalandı')));
                },
                child: const Pill('Kopyala', color: AppColors.cyan, icon: Icons.copy_rounded),
              ),
            ),
          ]),
        ),
      ],
      const SizedBox(height: 10),
      const Text(
        'AI şəkillərə əsasən ehtimal verir. Almadan əvvəl maşını ustaya diaqnostikaya və qalınlıqölçənlə boya yoxlamasına apar.',
        style: TextStyle(color: AppColors.muted, fontSize: 11),
      ),
    ];
  }
}

Color _weightColor(String w) => switch (w) {
      'high' => AppColors.red,
      'medium' => AppColors.orange,
      _ => const Color(0xFFFACC15),
    };

// ───────────── Qiymət tarixçəsi ─────────────

class _PriceHistory extends StatelessWidget {
  const _PriceHistory({required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    final h = CarPriceHistory.instance.of(id);
    if (h.length < 2) return const SizedBox.shrink();
    String day(int d) {
      final t = DateTime.fromMillisecondsSinceEpoch(d * 86400000);
      return '${t.day.toString().padLeft(2, '0')}.${t.month.toString().padLeft(2, '0')}';
    }

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(spacing: 6, runSpacing: 6, children: [
        for (final e in h) Pill('${day(e[0])}: ${fmtNum(e[1])} ₼', color: AppColors.muted),
      ]),
    );
  }
}

// ───────────── Şəkil + dairələr ─────────────

class _MarkedCarPhoto extends StatefulWidget {
  const _MarkedCarPhoto({required this.url, required this.findings});
  final String url;
  final List<CarFinding> findings;

  @override
  State<_MarkedCarPhoto> createState() => _MarkedCarPhotoState();
}

class _MarkedCarPhotoState extends State<_MarkedCarPhoto> {
  static final _sizes = <String, Size>{};
  Size? _size;
  ImageStream? _stream;
  ImageStreamListener? _listener;

  @override
  void initState() {
    super.initState();
    _size = _sizes[widget.url];
    if (_size == null) {
      _stream = NetworkImage(widget.url).resolve(ImageConfiguration.empty);
      _listener = ImageStreamListener((info, _) {
        final s = Size(info.image.width.toDouble(), info.image.height.toDouble());
        _sizes[widget.url] = s;
        if (mounted) setState(() => _size = s);
      }, onError: (_, __) {});
      _stream!.addListener(_listener!);
    }
  }

  @override
  void dispose() {
    if (_listener != null) _stream?.removeListener(_listener!);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = _size;
    return Stack(fit: StackFit.expand, children: [
      netImage(widget.url, fit: BoxFit.contain),
      if (size != null && widget.findings.isNotEmpty)
        CustomPaint(painter: _CarMarkPainter(imageSize: size, findings: widget.findings)),
    ]);
  }
}

class _CarMarkPainter extends CustomPainter {
  _CarMarkPainter({required this.imageSize, required this.findings});
  final Size imageSize;
  final List<CarFinding> findings;

  @override
  void paint(Canvas canvas, Size size) {
    final fitted = applyBoxFit(BoxFit.contain, imageSize, size).destination;
    final dst = Alignment.center.inscribe(fitted, Offset.zero & size);
    for (final f in findings) {
      final r = f.rect;
      if (r == null) continue;
      var rect = Rect.fromLTWH(
        dst.left + r.left * dst.width,
        dst.top + r.top * dst.height,
        r.width * dst.width,
        r.height * dst.height,
      ).inflate(8);
      if (rect.width < 28 || rect.height < 28) {
        rect = Rect.fromCenter(
          center: rect.center,
          width: rect.width < 28 ? 28 : rect.width,
          height: rect.height < 28 ? 28 : rect.height,
        );
      }
      canvas.drawOval(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..color = Colors.black54,
      );
      canvas.drawOval(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = _weightColor(f.weight),
      );
    }
  }

  @override
  bool shouldRepaint(_CarMarkPainter old) => old.findings != findings || old.imageSize != imageSize;
}


// ───────────── Sevimli düyməsi ─────────────

class CarFavButton extends StatelessWidget {
  const CarFavButton({super.key, required this.l, this.size = 22});
  final CarListing l;
  final double size;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: CarStore.instance,
        builder: (context, _) {
          final on = CarStore.instance.isFavorite(l.id);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () async {
              HapticFeedback.lightImpact();
              final saved = await CarStore.instance.toggleFavorite(l);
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
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                child: Icon(
                  on ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  key: ValueKey(on),
                  size: size,
                  color: on ? AppColors.pink : AppColors.muted,
                ),
              ),
            ),
          );
        },
      );
}

// ───────────── Paylaş ─────────────

Future<void> showCarShare(BuildContext context, CarListing l) => showShareSheet(
      context,
      title: l.title,
      subtitle: '${fmtNum(l.price)} ₼ · ${l.subtitle}',
      text: carShareText(l),
      url: l.url,
    );
