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
import 'detail_parts.dart';
import 'listing_parts.dart';

/// Maşın elanı: əvvəl qərar (qiymət, ümumi baxış, rəqəmlər, risklər),
/// sonra VIN və AI, sonra xüsusiyyətlər və təsvir.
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
      if (mounted && l.vin != null) _decodeVin();
      return;
    }
    setState(() => _loading = true);
    try {
      await TurboAz.loadDetails(l);
      analyzeCar(l);
      await CarStore.instance.refreshFrom([l]);
      if (mounted && l.vin != null) _decodeVin();
    } catch (e) {
      _loadError = '$e'.replaceFirst('Exception: ', '');
    }
    if (mounted) setState(() => _loading = false);
  }

  void _retryDetails() {
    setState(() => _loadError = null);
    _loadDetails();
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
    _aiPager.animateToPage(i, duration: AppMotion.page, curve: Curves.easeOutCubic);
  }

  void _open(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  // ───────────── Ümumi baxış (mövcud məlumatlardan, AI-sız) ─────────────

  (Color, IconData, String, String) _quick() {
    final risks = [...l.redFlags, ..._vinMismatch];
    if (risks.isNotEmpty) return (context.palette.red, Icons.gpp_bad_rounded, 'Riskli', risks.first);
    final d = l.discount;
    final m = l.median;
    if (d == null || m == null) {
      return (
        context.palette.muted,
        Icons.help_outline_rounded,
        'Bazar məlumatı azdır',
        'Oxşar elan azdır (${l.sampleSize}) — qiyməti özün müqayisə et'
      );
    }
    final diff = (m - l.price).round();
    if (d >= .15 && l.warnings.isEmpty) {
      return (context.palette.green, Icons.verified_rounded, 'Sərfəli', 'Bazardan ~${fmtNum(diff)} ₼ ucuz, elanda risk tapılmadı');
    }
    if (d >= .05) {
      return (
        context.palette.orange,
        Icons.rule_rounded,
        'Yoxla',
        l.warnings.isNotEmpty
            ? 'Bazardan ~${fmtNum(diff)} ₼ ucuz, amma: ${l.warnings.first.toLowerCase()}'
            : 'Bazardan ~${fmtNum(diff)} ₼ ucuz — fərq çox böyük deyil'
      );
    }
    if (d > -.05) {
      return (
        context.palette.muted,
        Icons.drag_handle_rounded,
        'Bazar qiymətində',
        'Qiymət bazar ortasına yaxındır — bazarlıq et'
      );
    }
    return (context.palette.red, Icons.trending_up_rounded, 'Baha', 'Bazardan ~${fmtNum(-diff)} ₼ bahadır');
  }

  @override
  Widget build(BuildContext context) {
    final photos = l.photos.isEmpty ? [if (l.thumb != null) l.thumb!] : l.photos;
    final difference = l.median == null ? null : (l.median! - l.price).round();
    final desc = (l.description ?? '').trim();
    return Scaffold(
      backgroundColor: context.palette.bg1,
      bottomNavigationBar: DetailBottomBar(
        listenable: CarStore.instance,
        isSaved: () => CarStore.instance.isFavorite(l.id),
        onToggleSave: () => CarStore.instance.toggleFavorite(l),
        openLabel: 'turbo.az-da aç',
        onOpen: () => _open(l.url),
      ),
      body: SafeArea(bottom: false, child: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.xs, AppSpace.lg, AppSpace.xl),
        children: [
          ListingOverview(
            title: l.title, meta: [l.subtitle, l.city, 'turbo.az'].where((s) => s.isNotEmpty).join(' · '),
            verdict: _quick(), discount: l.discount,
            photos: photos, thumb: l.thumb, loading: _loading,
            onOpen: l.photos.isEmpty ? null : (i) => openPhotoViewer(context, l.photos, i),
            actions: [
              CompareToggle<CarListing>(list: carCompare, item: l, screen: () => const CarCompareScreen()),
              SquareIconButton(icon: Icons.ios_share_rounded, label: 'Paylaş', onTap: () => showCarShare(context, l)),
            ],
            rows: [
              ('Elan qiyməti', '${l.approxPrice ? '≈ ' : ''}${fmtNum(l.price)} ₼'),
              ('Bazar qiyməti', l.median == null ? '—' : '~${fmtNum(l.median!.round())} ₼'),
              ('Fərq', difference == null ? '—' : '${difference < 0 ? '−' : ''}${fmtNum(difference.abs())} ₼'),
            ],
          ),
          _marketNotes(),
              if (_loadError != null) ...[
                const SizedBox(height: AppSpace.md),
                ErrorState(message: 'Detallar yüklənmədi: $_loadError', onRetry: _retryDetails),
              ],
              ..._risks(),
          DetailSection('VIN yoxlaması', Icons.fact_check_outlined, _vinCard(),
              expanded: _vinMismatch.isNotEmpty),
          DetailSection('AI məsləhəti', Icons.auto_awesome_outlined, _aiSection()),
          if (l.props.isNotEmpty)
            DetailSection('Xüsusiyyətlər', Icons.tune_rounded,
                InfoCard(rows: [for (final e in l.props.entries) InfoRow(e.key, e.value)])),
          DetailSection('Təsvir', Icons.subject_rounded, TextCard(
            desc.isNotEmpty ? desc : (_loading ? 'Yüklənir...' : '(təsvir yoxdur)'),
            muted: desc.isEmpty,
          )),
        ],
      )),
    );
  }

  Widget _marketNotes() {
    return Padding(padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('${l.sampleSize} oxşar elan · ±1 il', style: context.type.footnote),
      if (l.priceDrop != null)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs),
          child: Text('Qiymət ${fmtNum(l.previousPrice!)} ₼-dan endirilib (−${fmtNum(l.priceDrop!)} ₼)',
              style: context.type.footnote.copyWith(color: context.palette.green, fontWeight: FontWeight.w600)),
        ),
      if (l.previousPrice != null && l.previousPrice! < l.price)
        Text('Son qiymət artımı +${fmtNum(l.price - l.previousPrice!)} ₼', style: context.type.footnote),
      if (l.peakPrice != null && l.peakPrice! > l.price)
        Text('Tarixi maksimum ${fmtNum(l.peakPrice!)} ₼', style: context.type.footnote),
      _PriceHistory(id: l.id),
      const SizedBox(height: AppSpace.md),
      Wrap(spacing: AppSpace.compact, runSpacing: AppSpace.compact, children: [
        if (l.city.isNotEmpty) Pill(l.city, color: context.palette.muted, icon: Icons.place_outlined),
        if (l.dateText.isNotEmpty) Pill(l.dateText, color: context.palette.muted, icon: Icons.schedule_rounded),
        Pill(l.isSalon ? 'salon' : 'şəxsi', color: context.palette.muted, icon: Icons.person_outline_rounded),
        if (l.views != null) Pill('${l.views} baxış', color: context.palette.muted, icon: Icons.visibility_outlined),
        for (final x in l.labels) Pill(x, color: context.palette.orange),
      ]),
    ]));
  }

  List<Widget> _risks() {
    final reds = [...l.redFlags, ..._vinMismatch];
    final has = reds.isNotEmpty || l.warnings.isNotEmpty;
    if (!has && !l.detailsLoaded) return const [];
    return [
      SectionHeader(
        'Risklər',
        trailing: has
            ? Text('${reds.length + l.warnings.length}', style: context.type.caption.copyWith(fontFeatures: AppText.tab))
            : null,
      ),
      Glass(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.sm),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (!has) FlagRow(Icons.check_circle_outline_rounded, 'Elanda risk tapılmadı', context.palette.green),
          for (final r in reds) FlagRow(Icons.dangerous_outlined, r, context.palette.red),
          for (final w in l.warnings) FlagRow(Icons.warning_amber_rounded, w, context.palette.orange),
        ]),
      ),
    ];
  }

  // ───────────── VIN ─────────────

  void _copyVin(String vin) {
    Clipboard.setData(ClipboardData(text: vin));
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('VIN kopyalandı')));
  }

  Widget _vinCard() {
    final vin = l.vin;
    final info = _vin;
    return Glass(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.qr_code_2_rounded, size: AppSize.compactIcon, color: context.palette.muted),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: vin == null
                ? Text(_loading ? 'Yüklənir...' : 'Elanda VIN yoxdur',
                    style: context.type.callout.copyWith(color: context.palette.muted))
                : GestureDetector(
                    onTap: () => _copyVin(vin),
                    child: Text(vin,
                        style: context.type.callout.copyWith(
                            fontFamily: 'monospace', fontWeight: FontWeight.w700, letterSpacing: .5)),
                  ),
          ),
          if (_vinBusy)
            const LoadingMark()
          else if (vin != null)
            Semantics(
              button: true,
              label: 'VIN-i kopyala',
              child: GestureDetector(
                onTap: () => _copyVin(vin),
                child: Icon(Icons.copy_rounded, size: AppSize.inlineIcon, color: context.palette.muted),
              ),
            ),
        ]),
        if (vin == null && !_loading)
          Padding(
            padding: EdgeInsets.only(top: AppSpace.sm),
            child: Text('Satıcıdan VIN istə — verməsə, bu özü bir siqnaldır.', style: context.type.footnote),
          ),
        if (vin != null) ...[
          if (info != null && info.ok) ...[
            const SizedBox(height: AppSpace.sm),
            Text(
              'Deşifrə: ${info.make} ${info.model ?? ''} ${info.year ?? ''}'
              '${info.country != null ? ' · ${info.country}' : ''}'
              '${(info.engine ?? '').isNotEmpty ? ' · ${info.engine}' : ''}',
              style: context.type.callout.copyWith(height: AppFont.leading),
            ),
          ] else if (info != null) ...[
            const SizedBox(height: AppSpace.sm),
            Text(info.error ?? 'VIN deşifrə olunmadı (ABŞ standartında olmaya bilər)', style: context.type.footnote),
          ],
          if (_vinMismatch.isEmpty && info != null && info.ok && info.model != null && l.model.isNotEmpty &&
              info.year != null && info.year == l.year && l.make.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(top: AppSpace.xs),
              child: Row(children: [
                Icon(Icons.check_circle_rounded, size: AppSize.smallIcon, color: context.palette.green),
                SizedBox(width: AppSpace.compact),
                Expanded(child: Text('Marka, model və il elanla uyğundur', style: TextStyle(fontSize: AppFont.footnote, color: context.palette.green))),
              ]),
            ),
          const SizedBox(height: AppSpace.md),
          Text('Auksion və qəza tarixçəsi', style: context.type.caption),
          const SizedBox(height: AppSpace.compact),
          Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
            for (final e in VinCheck.historyLinks(vin).entries)
              GestureDetector(
                onTap: () => _open(e.value),
                child: Pill(e.key, color: context.palette.green, icon: Icons.open_in_new_rounded),
              ),
          ]),
        ],
      ]),
    );
  }

  // ───────────── AI ─────────────

  Widget _aiSection() {
    final Widget child;
    if (_aiBusy) {
      child = const AiLoadingCard(text: 'Şəkillərə baxır: vuruq, rəng fərqi, qəza izləri...');
    } else if (_verdict != null) {
      child = _verdictView(_verdict!);
    } else {
      child = AiPromptCard(
        description: 'Şəkillərə və təsvirə baxıb deyir: alım, yoxsa yox. Vuruq və rəng izlərini şəkildə '
            'dairə ilə göstərir, maksimum alış qiyməti və satıcıya hazır mesaj verir.',
        error: _aiError,
        onTap: _loading ? null : _askAi,
      );
    }
    return AnimatedSwitcher(
      duration: AppMotion.appear,
      child: KeyedSubtree(key: ValueKey('$_aiBusy-${_verdict != null}-$_aiError'), child: child),
    );
  }

  Widget _bullet(Widget lead, String text) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.compact),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: AppSpace.xs), child: lead),
          const SizedBox(width: AppSpace.sm + 2),
          Expanded(child: Text(text, style: context.type.callout.copyWith(height: AppFont.leading))),
        ]),
      );

  Widget _verdictView(CarVerdict v) {
    final (color, icon) = switch (v.verdict) {
      'AL' => (context.palette.green, Icons.check_circle_rounded),
      'ALMA' => (context.palette.red, Icons.cancel_rounded),
      _ => (context.palette.orange, Icons.help_rounded),
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Glass(
        color: context.palette.bg2,
        borderColor: fade(color, .5),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AiHeader(
            trailing: Semantics(
              button: true,
              label: 'AI-ı yenidən işə sal',
              child: GestureDetector(
                onTap: _loading ? null : _askAi,
                child: Icon(Icons.refresh_rounded, size: AppSize.icon, color: context.palette.muted),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.md),
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.inset, vertical: AppSpace.sm),
              decoration: BoxDecoration(color: fade(color, .16), borderRadius: BorderRadius.circular(AppRadius.sm)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, color: color, size: AppSize.icon),
                const SizedBox(width: AppSpace.compact),
                Text(v.verdict, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: AppFont.headline)),
              ]),
            ),
            const SizedBox(width: AppSpace.md),
            if (v.maxPrice != null)
              Expanded(
                child: Text('Maks alış: ${fmtNum(v.maxPrice!)} ₼',
                    style: context.type.callout.copyWith(fontWeight: FontWeight.w700, fontFeatures: AppText.tab)),
              ),
          ]),
          const SizedBox(height: AppSpace.md),
          Text(v.summary, style: context.type.body),
          if (v.reasons.isNotEmpty) ...[
            const SizedBox(height: AppSpace.md),
            for (final r in v.reasons) _bullet(Icon(Icons.circle, size: AppSize.dot, color: color), r),
          ],
          if (v.questions.isNotEmpty) ...[
            const Divider(height: AppSpace.section),
            Text('SATICIDAN SORUŞ', style: context.type.overline),
            const SizedBox(height: AppSpace.sm),
            for (final q in v.questions)
              _bullet(Icon(Icons.help_outline_rounded, size: AppSize.inlineIcon, color: context.palette.muted), q),
          ],
          if ((v.sellerMessage ?? '').trim().isNotEmpty) ...[
            const Divider(height: AppSpace.section),
            Row(children: [
              Expanded(child: Text('SATICIYA MESAJ', style: context.type.overline)),
              GestureDetector(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: v.sellerMessage!));
                  HapticFeedback.lightImpact();
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kopyalandı')));
                },
                child: Pill('Kopyala', color: context.palette.green, icon: Icons.copy_rounded),
              ),
            ]),
            const SizedBox(height: AppSpace.sm),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpace.md),
              decoration: BoxDecoration(color: context.palette.card, borderRadius: BorderRadius.circular(AppRadius.sm)),
              child: SelectableText(v.sellerMessage!, style: context.type.callout.copyWith(height: AppFont.leading)),
            ),
          ],
        ]),
      ),

      // ── Şəkil yoxlaması ──
      if (v.photos.isNotEmpty) ...[
        const SizedBox(height: AppSpace.md),
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(Icons.document_scanner_outlined, color: context.palette.muted, size: AppSize.compactIcon),
              const SizedBox(width: AppSpace.sm),
              Expanded(child: Text('Şəkil yoxlaması', style: context.type.headline)),
              Text('${v.findings.length} əlamət', style: context.type.caption.copyWith(fontFeatures: AppText.tab)),
            ]),
            if (v.photoQuality != 'good')
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.sm),
                child: Text(
                  v.photoQuality == 'insufficient'
                      ? 'Şəkillər qərar vermək üçün azdır — satıcıdan əlavə şəkil istə.'
                      : 'Bəzi hissələr şəkillərdə görünmür.',
                  style: context.type.footnote.copyWith(color: context.palette.orange),
                ),
              ),
            const SizedBox(height: AppSpace.md),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: Container(
                height: AppSize.advice,
                color: AppColors.photo,
                child: Stack(children: [
                  PageView.builder(
                    controller: _aiPager,
                    itemCount: v.photos.length,
                    onPageChanged: (i) => setState(() => _aiPage = i),
                    itemBuilder: (_, i) => _MarkedCarPhoto(url: v.photos[i], findings: v.forImage(i)),
                  ),
                  Positioned(
                    top: AppSpace.sm,
                    right: AppSpace.sm,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
                      decoration: BoxDecoration(
                        color: fade(context.palette.bg1, .75),
                        borderRadius: BorderRadius.circular(AppRadius.xs),
                      ),
                      child: Text('${_aiPage + 1}/${v.photos.length}',
                          style: TextStyle(
                              fontSize: AppFont.caption, fontWeight: FontWeight.w600, color: context.palette.text, fontFeatures: AppText.tab)),
                    ),
                  ),
                ]),
              ),
            ),
            for (final f in v.findings)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _goTo(f.image),
                child: Padding(
                  padding: const EdgeInsets.only(top: AppSpace.sm),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpace.xs),
                      child: Icon(Icons.circle, size: AppSize.dot, color: _weightColor(f.weight)),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(f.sign, style: context.type.callout),
                        Text('şəkil ${f.image + 1}', style: context.type.caption),
                      ]),
                    ),
                  ]),
                ),
              ),
          ]),
        ),
      ],
      const SizedBox(height: AppSpace.sm),
      Text(
        'AI şəkillərə əsasən ehtimal verir. Almadan əvvəl maşını ustaya diaqnostikaya və qalınlıqölçənlə boya yoxlamasına apar.',
        style: context.type.caption,
      ),
    ]);
  }
}

Color _weightColor(String w) => switch (w) {
      'high' => AppColors.night.red,
      'medium' => AppColors.night.orange,
      _ => AppColors.marker,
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
      padding: const EdgeInsets.only(top: AppSpace.sm),
      child: Wrap(spacing: AppSpace.compact, runSpacing: AppSpace.compact, children: [
        for (final e in h) Pill('${day(e[0])}: ${fmtNum(e[1])} ₼', color: context.palette.muted),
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
          ..color = AppColors.scrim,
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

// ───────────── Paylaş ─────────────

Future<void> showCarShare(BuildContext context, CarListing l) => showShareSheet(
      context,
      title: l.title,
      subtitle: '${fmtNum(l.price)} ₼ · ${l.subtitle}',
      text: carShareText(l),
      url: l.url,
    );
