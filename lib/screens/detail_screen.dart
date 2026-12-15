import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../ai.dart';
import '../analysis.dart';
import '../favorites.dart';
import '../market_intel.dart';
import '../models.dart';
import '../recent.dart';
import '../settings.dart';
import '../share.dart';
import '../sources.dart';
import '../ui.dart';
import 'compare_screen.dart';
import 'inspector_card.dart';
import 'market_card.dart';
import 'results_screen.dart' show ago, GlassBackButton;

/// Elan analizi: əvvəl qərar (qiymət, ümumi baxış, rəqəmlər, risklər),
/// sonra AI məsləhəti, sonra təfərrüat.
class DetailScreen extends StatefulWidget {
  const DetailScreen({super.key, required this.listing, required this.heroTag, this.generic = false});
  final Listing listing;
  final String heroTag;

  /// iPhone olmayan məhsul: AI, bazar kəşfiyyatı və iPhone yoxlamaları gizlənir
  final bool generic;

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  Listing get l => widget.listing;
  bool _loading = false;
  bool _aiBusy = false;
  AiVerdict? _verdict;
  String? _aiError;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    if (!widget.generic) {
      RecentPhones.instance.add(l);
      MarketIntel.instance.load();
    }
    if (l.source == Source.tapaz &&
        (l.description == null || l.photos.isEmpty || l.warnings.contains(warnDetailFailed))) {
      _loadDetails();
    }
  }

  Future<void> _loadDetails() async {
    setState(() => _loading = true);
    try {
      await TapAz.loadDetails(l);
      l.warnings.removeWhere((w) => w == warnDetailFailed || w == warnAdGone);
      final keep = List<String>.from(l.warnings);
      analyzeText(l);
      l.warnings.addAll(keep.where((w) => !l.warnings.contains(w)));
      scamCheck(l);
    } on AdGoneException {
      l.warnings.remove(warnDetailFailed);
      if (!l.warnings.contains(warnAdGone)) l.warnings.add(warnAdGone);
    } catch (_) {
      if (!l.warnings.contains(warnDetailFailed)) l.warnings.add(warnDetailFailed);
    }
    if (mounted) setState(() => _loading = false);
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
      final v = await AiAdvisor(apiKey: key, model: await AppSettings.model()).evaluate(l);
      if (mounted) setState(() => _verdict = v);
    } catch (e) {
      if (mounted) setState(() => _aiError = '$e'.replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _aiBusy = false);
    }
  }

  void _openUrl() {
    HapticFeedback.selectionClick();
    launchUrl(Uri.parse(l.url), mode: LaunchMode.externalApplication);
  }

  void _openPhoto(int i) {
    Navigator.of(context).push(PageRouteBuilder(
      opaque: false,
      barrierColor: AppColors.photo,
      pageBuilder: (_, __, ___) => Scaffold(
        backgroundColor: AppColors.photo,
        body: Stack(children: [
          PageView(
            controller: PageController(initialPage: i),
            children: [
              for (final u in l.photos)
                InteractiveViewer(maxScale: 5, child: Center(child: Image.network(u))),
            ],
          ),
          Positioned(
            top: MediaQuery.paddingOf(context).top + 8,
            left: 16,
            child: const GlassBackButton(),
          ),
        ]),
      ),
      transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
    ));
  }

  Widget _squareBtn(IconData icon, VoidCallback onTap, String label) => Semantics(
        button: true,
        label: label,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: fade(context.palette.bg1, .72),
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: context.palette.border, width: .8),
            ),
            child: Icon(icon, size: 19, color: context.palette.text),
          ),
        ),
      );

  // ───────────── Ümumi baxış (mövcud məlumatlardan, AI-sız) ─────────────

  (Color, IconData, String, String) _quick() {
    final d = l.discount;
    final warn = l.warnings.where((w) => w != warnDetailFailed).toList();
    if (l.warnings.contains(warnAdGone)) {
      return (context.palette.red, Icons.block_rounded, 'Elan silinib', 'Elan artıq saytda yoxdur — çox güman satılıb');
    }
    if (l.redFlags.isNotEmpty) {
      return (context.palette.red, Icons.gpp_bad_rounded, 'Riskli', l.redFlags.first);
    }
    if (d == null || l.median == null) {
      return (
        context.palette.muted,
        Icons.help_outline_rounded,
        'Bazar məlumatı yoxdur',
        widget.generic ? 'Ortaq qiymət hesablanmadı — elan azdır' : 'Bu model üçün orta qiymət tapılmadı — AI ilə yoxla'
      );
    }
    final diff = (l.median! - l.price).round();
    if (d >= .15 && warn.isEmpty) {
      return (context.palette.green, Icons.verified_rounded, 'Sərfəli', 'Bazardan ~$diff ₼ ucuz, təsvirdə risk tapılmadı');
    }
    if (d >= .05) {
      return (
        context.palette.orange,
        Icons.rule_rounded,
        'Yoxla',
        warn.isNotEmpty
            ? 'Bazardan ~$diff ₼ ucuz, amma: ${warn.first.toLowerCase()}'
            : 'Bazardan ~$diff ₼ ucuz — fərq çox böyük deyil'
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
    return (context.palette.red, Icons.trending_up_rounded, 'Baha', 'Bazardan ~${-diff} ₼ bahadır');
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: context.palette.bg1,
      bottomNavigationBar: _BottomBar(listing: l, onOpen: _openUrl),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          _gallery(top),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.lg, AppSpace.lg, AppSpace.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FadeSlideIn(child: _header()),
                const SizedBox(height: AppSpace.md),
                FadeSlideIn(delay: const Duration(milliseconds: 40), child: _quickCard()),
                const SizedBox(height: AppSpace.md),
                FadeSlideIn(delay: const Duration(milliseconds: 80), child: _stats()),
                ..._risks(),
                if (!widget.generic) ...[
                  const SectionHeader('AI məsləhəti'),
                  FadeSlideIn(delay: const Duration(milliseconds: 120), child: _aiSection()),
                  const SectionHeader('Bazar'),
                  FadeSlideIn(delay: const Duration(milliseconds: 160), child: MarketIntelCard(listing: l)),
                ],
                const SectionHeader('Təsvir'),
                _description(),
                if (!widget.generic) ...[
                  const SectionHeader('Yoxlama'),
                  InspectorCard(listing: l),
                  const SizedBox(height: AppSpace.md),
                  const _Checklist(),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ───────────── Qalereya ─────────────

  Widget _gallery(double top) {
    final photos = l.photos;
    return SizedBox(
      height: 340 + top,
      child: Stack(children: [
        Positioned.fill(
          child: Hero(
            tag: widget.heroTag,
            child: ColoredBox(
              color: context.palette.bg2,
              child: photos.isEmpty
                  ? Stack(fit: StackFit.expand, children: [
                      netImage(l.thumb),
                      if (_loading) const LoadingRows(count: 2),
                    ])
                  : PageView.builder(
                      itemCount: photos.length,
                      onPageChanged: (i) => setState(() => _page = i),
                      itemBuilder: (_, i) => GestureDetector(
                        onTap: () => _openPhoto(i),
                        child: Stack(fit: StackFit.expand, children: [
                          if (i == 0) netImage(l.thumb),
                          netImage(photos[i]),
                        ]),
                      ),
                    ),
            ),
          ),
        ),
        Positioned(
          top: top + 8,
          left: AppSpace.lg,
          right: AppSpace.lg,
          child: Row(children: [
            const GlassBackButton(),
            const Spacer(),
            CompareToggle<Listing>(list: phoneCompare, item: l, screen: () => const PhoneCompareScreen()),
            const SizedBox(width: AppSpace.sm),
            _squareBtn(
              Icons.ios_share_rounded,
              () => showShareSheet(
                context,
                title: l.modelKey ?? l.title,
                subtitle: '${l.price} ₼ · ${l.source.label}${l.city.isNotEmpty ? ' · ${l.city}' : ''}',
                text: '${l.title}\n${l.price} ₼${l.city.isNotEmpty ? ' · ${l.city}' : ''}\n${l.url}',
                url: l.url,
              ),
              'Paylaş',
            ),
          ]),
        ),
        if (photos.length > 1)
          Positioned(
            right: AppSpace.md,
            bottom: AppSpace.md,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: fade(context.palette.bg1, .75),
                borderRadius: BorderRadius.circular(AppRadius.xs),
              ),
              child: Text('${_page + 1}/${photos.length}',
                  style: TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w600, color: context.palette.text, fontFeatures: AppText.tab)),
            ),
          ),
      ]),
    );
  }

  // ───────────── Başlıq və qiymət ─────────────

  Widget _header() {
    final d = l.discount;
    final name = l.modelKey ?? l.title;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(name, style: context.type.title),
      if (l.modelKey != null && l.title.trim() != l.modelKey) ...[
        const SizedBox(height: 2),
        Text(l.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.type.footnote),
      ],
      const SizedBox(height: AppSpace.md),
      Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Text('${l.price} ₼', style: context.type.priceL),
        const SizedBox(width: AppSpace.md),
        if (d != null) DiscountBadge(d, big: true),
      ]),
      if (l.median != null) ...[
        const SizedBox(height: 2),
        Text('bazar ortası ~${l.median!.round()} ₼', style: context.type.footnote.copyWith(fontFeatures: AppText.tab)),
      ],
      const SizedBox(height: AppSpace.md),
      Wrap(spacing: 6, runSpacing: 6, children: [
        Pill(l.source.label, color: context.palette.muted, icon: Icons.public_rounded),
        if (l.city.isNotEmpty) Pill(l.city, color: context.palette.muted, icon: Icons.place_outlined),
        if (l.updatedAt != null) Pill(ago(l.updatedAt), color: context.palette.muted, icon: Icons.schedule_rounded),
        Pill(l.isShop ? 'mağaza' : 'şəxsi', color: context.palette.muted, icon: Icons.person_outline_rounded),
        if (l.sim != null && l.sim!.isNotEmpty)
          Pill('SIM: ${l.sim}', color: context.palette.muted, icon: Icons.sim_card_outlined),
      ]),
    ]);
  }

  Widget _quickCard() {
    final (c, icon, label, reason) = _quick();
    return Glass(
      borderColor: fade(c, .45),
      child: Row(children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: fade(c, .14), borderRadius: BorderRadius.circular(AppRadius.sm)),
          child: Icon(icon, color: c, size: 24),
        ),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: context.type.headline.copyWith(color: c == context.palette.muted ? context.palette.text : c)),
            const SizedBox(height: 2),
            Text(reason, style: context.type.footnote),
          ]),
        ),
      ]),
    );
  }

  Widget _stats() {
    final diff = l.median == null ? null : (l.median! - l.price).round();
    return ListenableBuilder(
      listenable: MarketIntel.instance,
      builder: (context, _) {
        final m = MarketIntel.instance.model(l.modelKey);
        final StatTile third;
        if (m?.sold != null) {
          third = StatTile(label: 'Real satış', value: '~${m!.sold} ₼', hint: '${m.soldN} satış, 45 gün');
        } else if (m != null && m.active > 0) {
          third = StatTile(label: 'Aktiv elan', value: '${m.active}', hint: 'bu modeldə');
        } else {
          third = const StatTile(label: 'Real satış', value: '—', hint: 'məlumat yoxdur');
        }
        return IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: StatTile(
                label: 'Fərq',
                value: diff == null ? '—' : '${diff >= 0 ? '+' : '−'}${diff.abs()} ₼',
                color: diff == null ? null : (diff >= 0 ? context.palette.green : context.palette.red),
                hint: diff == null ? 'bazar yoxdur' : (diff >= 0 ? 'bazardan ucuz' : 'bazardan baha'),
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: StatTile(
                label: widget.generic ? 'Ortaq qiymət' : 'Bazar ortası',
                value: l.median == null ? '—' : '~${l.median!.round()} ₼',
                hint: 'elanlar üzrə',
              ),
            ),
            if (!widget.generic) ...[
              const SizedBox(width: AppSpace.sm),
              Expanded(child: third),
            ],
          ]),
        );
      },
    );
  }

  // ───────────── Risklər ─────────────

  List<Widget> _risks() {
    final failed = l.source == Source.tapaz && l.warnings.contains(warnDetailFailed);
    final warns = l.warnings.where((w) => w != warnDetailFailed).toList();
    final has = l.redFlags.isNotEmpty || warns.isNotEmpty || failed;
    final loaded = (l.description ?? '').trim().isNotEmpty;
    if (!has && !loaded) return const [];
    return [
      SectionHeader(
        'Risklər',
        trailing: has
            ? Text('${l.redFlags.length + warns.length}',
                style: context.type.caption.copyWith(fontFeatures: AppText.tab))
            : null,
      ),
      Glass(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.sm),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (!has)
            _flagRow(Icons.check_circle_outline_rounded, 'Təsvirdə risk tapılmadı', context.palette.green),
          for (final r in l.redFlags) _flagRow(Icons.dangerous_outlined, r, context.palette.red),
          for (final w in warns) _flagRow(Icons.warning_amber_rounded, w, context.palette.orange),
          if (failed)
            Row(children: [
              Expanded(child: _flagRow(Icons.cloud_off_rounded, warnDetailFailed, context.palette.muted)),
              if (!_loading) TextButton(onPressed: _loadDetails, child: const Text('Yenidən yüklə')),
            ]),
        ]),
      ),
    ];
  }

  Widget _flagRow(IconData icon, String text, Color c) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: c, size: 18),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Text(text,
                style: context.type.callout.copyWith(
                  color: c == context.palette.muted ? context.palette.muted : context.palette.text,
                  fontWeight: c == context.palette.red ? FontWeight.w600 : FontWeight.w400,
                )),
          ),
        ]),
      );

  // ───────────── AI ─────────────

  Widget _aiSection() {
    final Widget child;
    if (_verdict != null) {
      child = _VerdictCard(v: _verdict!, onRetry: _aiBusy ? null : _askAi);
    } else if (_aiBusy) {
      child = const _AiLoading();
    } else {
      child = _AiPrompt(error: _aiError, onTap: _askAi);
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: KeyedSubtree(key: ValueKey('${_verdict != null}-$_aiBusy-$_aiError'), child: child),
    );
  }

  // ───────────── Təsvir ─────────────

  Widget _description() {
    final t = (l.description ?? '').trim();
    return Glass(
      child: SelectableText(
        t.isNotEmpty
            ? t
            : _loading
                ? 'Yüklənir...'
                : '(təsvir yoxdur)',
        style: context.type.body.copyWith(color: t.isNotEmpty ? context.palette.text : context.palette.muted),
      ),
    );
  }
}

// ───────────────────────── Alt panel ─────────────────────────

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.listing, required this.onOpen});
  final Listing listing;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: context.palette.bg2,
          border: Border(top: BorderSide(color: context.palette.border, width: .5)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.lg, 10, AppSpace.lg, 10),
            child: Row(children: [
              ListenableBuilder(
                listenable: Favorites.instance,
                builder: (context, _) {
                  final saved = Favorites.instance.isSaved(listing);
                  return Semantics(
                    button: true,
                    label: saved ? 'Saxlanılıb' : 'Saxla',
                    child: GestureDetector(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        Favorites.instance.toggle(listing);
                      },
                      child: Container(
                        height: 52,
                        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                        decoration: BoxDecoration(
                          color: context.palette.card,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(color: saved ? fade(context.palette.green, .5) : context.palette.border),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                              size: 20, color: saved ? context.palette.green : context.palette.text),
                          const SizedBox(width: 6),
                          Text(saved ? 'Saxlanılıb' : 'Saxla',
                              style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                  color: saved ? context.palette.green : context.palette.text)),
                        ]),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: GradientButton(
                  label: '${listing.source.label}-da aç',
                  icon: Icons.open_in_new_rounded,
                  onTap: onOpen,
                ),
              ),
            ]),
          ),
        ),
      );
}

// ───────────────────────── AI blokları ─────────────────────────

class _AiHeader extends StatelessWidget {
  const _AiHeader({this.trailing});
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(color: fade(context.palette.green, .14), borderRadius: BorderRadius.circular(8)),
          child: Icon(Icons.auto_awesome_rounded, size: 16, color: context.palette.green),
        ),
        const SizedBox(width: AppSpace.sm + 2),
        Expanded(child: Text('AI məsləhəti', style: context.type.headline)),
        if (trailing != null) trailing!,
      ]);
}

/// AI hələ işə salınmayıb.
class _AiPrompt extends StatelessWidget {
  const _AiPrompt({required this.onTap, this.error});
  final VoidCallback onTap;
  final String? error;

  @override
  Widget build(BuildContext context) => Glass(
        color: context.palette.bg2,
        borderColor: fade(context.palette.green, .3),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _AiHeader(),
          const SizedBox(height: AppSpace.sm),
          Text(
            'Şəkillərə, təsvirə və bazar qiymətinə baxıb deyir: alım, yoxsa yox. '
            'Maksimum alış qiyməti və satıcıya hazır mesaj da verir.',
            style: context.type.footnote,
          ),
          if (error != null) ...[
            const SizedBox(height: AppSpace.md),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.error_outline_rounded, size: 16, color: context.palette.red),
              const SizedBox(width: AppSpace.sm),
              Expanded(child: Text(error!, style: context.type.footnote.copyWith(color: context.palette.red))),
            ]),
          ],
          const SizedBox(height: AppSpace.md),
          GradientButton(
            label: error == null ? 'Analiz et' : 'Yenidən cəhd et',
            icon: Icons.auto_awesome_rounded,
            height: 46,
            onTap: onTap,
          ),
        ]),
      );
}

/// AI cavab verənə qədər skeleton.
class _AiLoading extends StatefulWidget {
  const _AiLoading();

  @override
  State<_AiLoading> createState() => _AiLoadingState();
}

class _AiLoadingState extends State<_AiLoading> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _bar(double w, [double h = 12]) => FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: w,
        child: Container(
          height: h,
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(color: context.palette.cardHi, borderRadius: BorderRadius.circular(AppRadius.xs)),
        ),
      );

  @override
  Widget build(BuildContext context) => Glass(
        color: context.palette.bg2,
        borderColor: fade(context.palette.green, .3),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _AiHeader(
            trailing: const LoadingMark(),
          ),
          const SizedBox(height: AppSpace.md),
          FadeTransition(
            opacity: Tween(begin: .45, end: 1.0).animate(_c),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _bar(.35, 30),
              _bar(.95),
              _bar(.85),
              _bar(.6),
            ]),
          ),
          Text('Şəkillərə və təsvirə baxır...', style: context.type.caption),
        ]),
      );
}

class _VerdictCard extends StatelessWidget {
  const _VerdictCard({required this.v, this.onRetry});
  final AiVerdict v;
  final VoidCallback? onRetry;

  Widget _bullet(BuildContext context, Widget lead, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 3), child: lead),
          const SizedBox(width: AppSpace.sm + 2),
          Expanded(child: Text(text, style: context.type.callout.copyWith(height: 1.4))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final (color, icon, label) = switch (v.verdict) {
      'AL' => (context.palette.green, Icons.check_circle_rounded, 'AL'),
      'ALMA' => (context.palette.red, Icons.cancel_rounded, 'ALMA'),
      _ => (context.palette.orange, Icons.help_rounded, 'YOXLA'),
    };
    return Glass(
      color: context.palette.bg2,
      borderColor: fade(color, .5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _AiHeader(
            trailing: onRetry == null
                ? null
                : GestureDetector(
                    onTap: onRetry,
                    child: Icon(Icons.refresh_rounded, size: 20, color: context.palette.muted),
                  ),
          ),
          const SizedBox(height: AppSpace.md),
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: fade(color, .16),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(width: 6),
                Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 17)),
              ]),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (v.maxPrice != null)
                  Text('Maks alış: ${v.maxPrice} ₼',
                      style: context.type.callout.copyWith(fontWeight: FontWeight.w700, fontFeatures: AppText.tab)),
                if (v.resalePrice != null)
                  Text('Satış: ~${v.resalePrice} ₼', style: context.type.footnote.copyWith(fontFeatures: AppText.tab)),
              ]),
            ),
          ]),
          const SizedBox(height: AppSpace.md),
          Text(v.summary, style: context.type.body),
          if (v.reasons.isNotEmpty) ...[
            const SizedBox(height: AppSpace.md),
            for (final r in v.reasons) _bullet(context, Icon(Icons.circle, size: 6, color: color), r),
          ],
          if (v.questions.isNotEmpty) ...[
            const Divider(height: 28),
            Text('SATICIDAN SORUŞ', style: context.type.overline),
            const SizedBox(height: AppSpace.sm),
            for (final q in v.questions)
              _bullet(context, Icon(Icons.help_outline_rounded, size: 15, color: context.palette.muted), q),
          ],
          if (v.sellerMessage != null && v.sellerMessage!.trim().isNotEmpty) ...[
            const Divider(height: 28),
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
              decoration: BoxDecoration(
                color: context.palette.card,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: SelectableText(v.sellerMessage!, style: context.type.callout.copyWith(height: 1.4)),
            ),
          ],
        ],
      ),
    );
  }
}

// ───────────────────────── Yoxlama siyahısı ─────────────────────────

class _Checklist extends StatefulWidget {
  const _Checklist();

  @override
  State<_Checklist> createState() => _ChecklistState();
}

class _ChecklistState extends State<_Checklist> {
  static const _items = [
    'IMEI istə → imei.az-da yoxla (qeydiyyat, deaktiv)',
    '"Operator kilidi": "SIM məhdudiyyəti yoxdur"',
    'Parts & Service History: hamısı orijinal',
    'Pil sağlamlığı ekranı',
    'Üz-üzə görüş, beh göndərmə',
  ];
  final _done = <int>{};

  @override
  Widget build(BuildContext context) {
    final progress = _done.length / _items.length;
    return Glass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text('Almadan əvvəl yoxla', style: context.type.headline)),
            Text('${_done.length}/${_items.length}', style: context.type.footnote.copyWith(fontFeatures: AppText.tab)),
          ]),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: progress),
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => Stack(children: [
                Container(height: 4, color: context.palette.cardHi),
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: v,
                  child: Container(height: 4, color: context.palette.green),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 6),
          for (var i = 0; i < _items.length; i++)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _done.contains(i) ? _done.remove(i) : _done.add(i));
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _done.contains(i) ? context.palette.green : null,
                      border: Border.all(color: _done.contains(i) ? context.palette.green : context.palette.faint, width: 1.5),
                    ),
                    child: _done.contains(i)
                        ? Icon(Icons.check_rounded, size: 15, color: context.palette.onGreen)
                        : null,
                  ),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: Text(
                      _items[i],
                      style: context.type.callout.copyWith(
                        color: _done.contains(i) ? context.palette.muted : context.palette.text,
                        decoration: _done.contains(i) ? TextDecoration.lineThrough : null,
                      ),
                    ),
                  ),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}
