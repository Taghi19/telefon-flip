import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../inspector.dart';
import '../models.dart';
import '../settings.dart';
import '../ui.dart';

/// "AI DISPLAY INSPECTION" kartı: şəkillərdə şübhəli yerləri dairəyə alır,
/// hissə-hissə status göstərir, əldə yoxlamanın nəticəsini jurnala yazır.
class InspectorCard extends StatefulWidget {
  const InspectorCard({super.key, required this.listing});
  final Listing listing;

  @override
  State<InspectorCard> createState() => _InspectorCardState();
}

class _InspectorCardState extends State<InspectorCard> {
  Listing get l => widget.listing;
  final _pager = PageController();
  final _log = InspectionLog.instance;

  InspectionRecord? _rec;
  bool _busy = false;
  String? _error;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _log.load().then((_) {
      if (mounted) setState(() => _rec = _log.latestFor(l.uid));
    });
  }

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final key = await AppSettings.apiKey();
    if (key == null || key.isEmpty) {
      setState(() => _error = 'Ayarlarda Claude API açarını yaz.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final insp = await PartsInspector(apiKey: key, model: await AppSettings.model()).inspect(l);
      final rec = await _log.add(l, insp);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() {
        _rec = rec;
        _page = 0;
      });
      // Ən güclü əlamətin şəklinə keç
      final first = insp.signs.where((s) => s.evidence.rect != null).firstOrNull;
      if (first != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _goTo(first.evidence.image));
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e'.replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _goTo(int i) {
    if (!_pager.hasClients) return;
    _pager.animateToPage(i, duration: AppMotion.page, curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final rec = _rec;
    return Glass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Icon(Icons.document_scanner_rounded, color: context.palette.cyan, size: AppSize.icon),
            const SizedBox(width: AppSpace.sm),
            const Expanded(
              child: Text('Ekran və hissələr',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.footnote, letterSpacing: 1.1)),
            ),
            if (rec != null && !_busy)
              GestureDetector(
                onTap: _run,
                child: Pill('Yenidən', color: context.palette.cyan, icon: Icons.refresh_rounded),
              ),
          ]),
          const SizedBox(height: AppSpace.md),
          if (rec == null || _busy)
            GradientButton(
              label: _busy ? 'Hissələr yoxlanılır...' : 'Ekran və hissələri yoxla',
              icon: Icons.center_focus_strong_rounded,
              loading: _busy,
              height: AppSize.action,
              onTap: l.photos.isEmpty ? null : _run,
            ),
          if (l.photos.isEmpty && rec == null)
            Padding(
              padding: EdgeInsets.only(top: AppSpace.sm),
              child: Text('Şəkillər yüklənəndən sonra yoxlamaq olar.',
                  style: TextStyle(color: context.palette.muted, fontSize: AppFont.caption)),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.control),
              child: Text(_error!, style: TextStyle(color: context.palette.red)),
            ),
          if (rec != null && !_busy) ..._result(rec),
        ],
      ),
    );
  }

  // ───────────── Nəticə ─────────────

  Color _riskColor(RiskLevel r) => switch (r) {
        RiskLevel.unknown => context.palette.muted,
        RiskLevel.low => context.palette.green,
        RiskLevel.medium => context.palette.orange,
        RiskLevel.high => context.palette.red,
      };

  Color _statusColor(PartStatus s) => switch (s) {
        PartStatus.ok => context.palette.green,
        PartStatus.suspicious => context.palette.orange,
        PartStatus.likelyReplaced => context.palette.red,
        PartStatus.notVisible => context.palette.muted,
      };

  List<Widget> _result(InspectionRecord rec) {
    final insp = rec.inspection;
    final risk = insp.overallRisk;
    final rc = _riskColor(risk);
    final signs = insp.signs;
    const h = TextStyle(fontWeight: FontWeight.w700, fontSize: AppFont.label);

    return [
      // Ümumi risk
      Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.inset, vertical: AppSpace.control),
        decoration: BoxDecoration(
          color: fade(rc, .14),
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(color: fade(rc, .5)),
        ),
        child: Row(children: [
          Icon(
            risk == RiskLevel.high
                ? Icons.gpp_bad_rounded
                : risk == RiskLevel.medium
                    ? Icons.gpp_maybe_rounded
                    : risk == RiskLevel.low
                        ? Icons.gpp_good_rounded
                        : Icons.help_outline_rounded,
            color: rc,
          ),
          const SizedBox(width: AppSpace.control),
          Expanded(
            child: Text(risk.label, style: TextStyle(color: rc, fontWeight: FontWeight.w800, fontSize: AppFont.headline)),
          ),
          if (signs.isNotEmpty) Text('${signs.length} əlamət', style: TextStyle(color: context.palette.muted)),
        ]),
      ),
      if (insp.hasUnknownPart) ...[
        const SizedBox(height: AppSpace.sm),
        Text('Parts and Service History-də "Unknown Part" var — qəti sübut.',
            style: TextStyle(color: context.palette.red, fontWeight: FontWeight.w700)),
      ],
      if (insp.photoQuality != 'good') ...[
        const SizedBox(height: AppSpace.sm),
        Text(
          insp.photoQuality == 'insufficient'
              ? 'Şəkillər qərar vermək üçün yetərli deyil.'
              : 'Bəzi hissələr şəkillərdə görünmür.',
          style: TextStyle(color: context.palette.orange, fontSize: AppFont.footnote),
        ),
      ],

      // Şəkillər + dairələr
      if (rec.photos.isNotEmpty) ...[
        const SizedBox(height: AppSpace.md),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Container(
            height: AppSize.inspection,
            color: AppColors.photo,
            child: Stack(children: [
              PageView.builder(
                controller: _pager,
                itemCount: rec.photos.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (_, i) => MarkedPhoto(url: rec.photos[i], signs: insp.signsForImage(i)),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: Pill('${_page + 1}/${rec.photos.length}', color: context.palette.text),
              ),
            ]),
          ),
        ),
      ],

      // Aşkarlanan əlamətlər
      if (signs.isNotEmpty) ...[
        const SizedBox(height: AppSpace.inset),
        const Text('Aşkarlanan əlamətlər', style: h),
        const SizedBox(height: AppSpace.compact),
        for (final s in signs)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _goTo(s.evidence.image),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.xs),
                  child: Icon(Icons.circle, size: AppSize.dot, color: weightColor(s.evidence.weight)),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.evidence.sign),
                    Text('${s.part.title} · şəkil ${s.evidence.image + 1}',
                        style: TextStyle(color: context.palette.muted, fontSize: AppFont.caption)),
                  ]),
                ),
              ]),
            ),
          ),
      ],

      // Hissələr
      const SizedBox(height: AppSpace.inset),
      const Text('Hissələr', style: h),
      const SizedBox(height: AppSpace.compact),
      for (final c in insp.components)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
          child: Row(children: [
            Icon(Icons.circle, size: AppSize.dot, color: _statusColor(c.status)),
            const SizedBox(width: AppSpace.sm),
            Expanded(child: Text(c.part.title)),
            Text(c.status.title, style: TextStyle(color: _statusColor(c.status), fontSize: AppFont.caption)),
          ]),
        ),

      if (insp.textFlags.isNotEmpty) ...[
        const SizedBox(height: AppSpace.inset),
        const Text('Elan mətnində', style: h),
        const SizedBox(height: AppSpace.compact),
        for (final f in insp.textFlags)
          Text('• $f', style: TextStyle(color: context.palette.orange)),
      ],

      if (insp.recommendation.isNotEmpty) ...[
        const SizedBox(height: AppSpace.inset),
        const Text('Tövsiyə', style: h),
        const SizedBox(height: AppSpace.compact),
        Text(insp.recommendation, style: const TextStyle(height: AppFont.leading)),
      ],

      const SizedBox(height: AppSpace.lg),
      _VerifySection(rec: rec),

      const SizedBox(height: AppSpace.md),
      Text(
        'Bu, şəkillərə əsaslanan ehtimaldır. Orijinallığı yalnız Parts and Service History və ya '
        'telefonu əldə yoxlamaq təsdiqləyir.',
        style: TextStyle(color: context.palette.muted, fontSize: AppFont.caption),
      ),
    ];
  }
}

Color weightColor(EvidenceWeight w) => switch (w) {
      EvidenceWeight.high => AppColors.night.red,
      EvidenceWeight.medium => AppColors.night.orange,
      EvidenceWeight.low => AppColors.marker,
    };

// ───────────── Şəkil + dairələr ─────────────

class MarkedPhoto extends StatefulWidget {
  const MarkedPhoto({super.key, required this.url, required this.signs});
  final String url;
  final List<Sign> signs;

  @override
  State<MarkedPhoto> createState() => _MarkedPhotoState();
}

class _MarkedPhotoState extends State<MarkedPhoto> {
  static final _sizes = <String, Size>{};
  Size? _size;
  ImageStream? _stream;
  ImageStreamListener? _listener;

  @override
  void initState() {
    super.initState();
    _size = _sizes[widget.url];
    if (_size == null) _resolve();
  }

  // Şəklin real ölçüsü lazımdır ki, BoxFit.contain-də bbox düz yerə düşsün
  void _resolve() {
    _stream = NetworkImage(widget.url).resolve(ImageConfiguration.empty);
    _listener = ImageStreamListener((info, _) {
      final s = Size(info.image.width.toDouble(), info.image.height.toDouble());
      _sizes[widget.url] = s;
      if (mounted) setState(() => _size = s);
    }, onError: (_, __) {});
    _stream!.addListener(_listener!);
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
      if (size != null && widget.signs.isNotEmpty)
        CustomPaint(painter: _MarkPainter(imageSize: size, signs: widget.signs)),
    ]);
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter({required this.imageSize, required this.signs});
  final Size imageSize;
  final List<Sign> signs;

  @override
  void paint(Canvas canvas, Size size) {
    // BoxFit.contain ilə şəklin ekranda tutduğu düzbucaqlı
    final fitted = applyBoxFit(BoxFit.contain, imageSize, size).destination;
    final dst = Alignment.center.inscribe(fitted, Offset.zero & size);

    for (final s in signs) {
      final r = s.evidence.rect;
      if (r == null) continue;
      var rect = Rect.fromLTWH(
        dst.left + r.left * dst.width,
        dst.top + r.top * dst.height,
        r.width * dst.width,
        r.height * dst.height,
      );
      // bbox dəqiq olmaya bilər — dairəni bir az böyüdürük, minimum 28 px
      rect = rect.inflate(rect.shortestSide * .15);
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
          ..color = weightColor(s.evidence.weight),
      );
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.signs != signs || old.imageSize != imageSize;
}

// ───────────── Əldə yoxlamanın nəticəsi + AI dəqiqliyi ─────────────

class _VerifySection extends StatelessWidget {
  const _VerifySection({required this.rec});
  final InspectionRecord rec;

  @override
  Widget build(BuildContext context) {
    final log = InspectionLog.instance;
    return ListenableBuilder(
      listenable: log,
      builder: (context, _) {
        final acc = log.accuracy()[PartKind.display]!;
        return Container(
          padding: const EdgeInsets.all(AppSpace.md),
          decoration: BoxDecoration(
            color: fade(context.palette.text, .05),
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Telefonu yoxladın? Nəticəni qeyd et',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppFont.callout)),
            const SizedBox(height: AppSpace.xs),
            Text('AI-nin dəqiqliyini ölçmək və prompt-u düzəltmək üçün.',
                style: TextStyle(color: context.palette.muted, fontSize: AppFont.caption)),
            const SizedBox(height: AppSpace.sm),
            for (final p in PartKind.values)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
                child: Row(children: [
                  Expanded(child: Text(p.title, style: const TextStyle(fontSize: AppFont.footnote))),
                  _chip(context, p, Outcome.original, 'Orijinal', context.palette.green),
                  const SizedBox(width: AppSpace.compact),
                  _chip(context, p, Outcome.replaced, 'Dəyişib', context.palette.red),
                ]),
              ),
            if (acc.total > 0) ...[
              const SizedBox(height: AppSpace.control),
              Text(
                'Ekran üzrə AI: düz tapdı ${acc.found} · boş həyəcan ${acc.falseAlarm} · '
                'qaçırdı ${acc.missed} · düz "ok" ${acc.correctOk}',
                style: TextStyle(color: acc.missed > 0 ? context.palette.orange : context.palette.muted, fontSize: AppFont.caption),
              ),
            ],
          ]),
        );
      },
    );
  }

  Widget _chip(BuildContext context, PartKind p, Outcome o, String label, Color c) {
    final selected = rec.verified[p.key] == o;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        unawaited(InspectionLog.instance.setOutcome(rec, p, selected ? null : o));
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.control, vertical: AppSpace.xs),
        decoration: BoxDecoration(
          color: selected ? fade(c, .3) : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(color: selected ? c : fade(context.palette.text, .15)),
        ),
        child: Text(label,
            style: TextStyle(
              fontSize: AppFont.caption,
              color: selected ? c : context.palette.muted,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            )),
      ),
    );
  }
}
