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
import 'results_screen.dart' show ago;
import 'detail_parts.dart';
import 'listing_parts.dart';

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
      if (!widget.generic || l.median != null) scamCheck(l);
    } on AdGoneException {
      l.warnings.remove(warnDetailFailed);
      if (!l.warnings.contains(warnAdGone)) l.warnings.add(warnAdGone);
    } catch (_) {
      if (!l.warnings.contains(warnDetailFailed)) l.warnings.add(warnDetailFailed);
    }
    await Favorites.instance.refreshFrom([l]);
    await RecentPhones.instance.refresh(l);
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
    if (_loading || l.warnings.contains(warnDetailFailed)) {
      return (context.palette.orange, Icons.help_outline_rounded, 'Yoxla', 'Elanın təsviri tam yoxlanılmayıb');
    }
    if (d == null || l.median == null) {
      return (
        context.palette.muted,
        Icons.help_outline_rounded,
        'Bazar məlumatı yoxdur',
        widget.generic ? 'Müqayisə üçün kifayət qədər oxşar elan yoxdur' : 'Bu model üçün orta qiymət tapılmadı — AI ilə yoxla'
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
    final price = l.median;
    final difference = price == null ? null : (price - l.price).round();
    final generic = widget.generic;
    final title = l.modelKey ?? l.title;
    final meta = [if (l.city.isNotEmpty) l.city, l.source.label, ago(l.updatedAt)]
        .where((e) => e.isNotEmpty).join(' · ');
    return Scaffold(
      bottomNavigationBar: DetailBottomBar(
        listenable: Favorites.instance,
        isSaved: () => Favorites.instance.isSaved(l),
        onToggleSave: () => Favorites.instance.toggle(l),
        openLabel: '${l.source.label}-da aç', onOpen: _openUrl,
      ),
      body: SafeArea(bottom: false, child: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.xs, AppSpace.lg, AppSpace.xl),
        children: [
          ListingOverview(
            title: title, meta: meta, thumb: l.thumb, photos: l.photos, loading: _loading,
            heroTag: widget.heroTag, verdict: _quick(), discount: l.discount,
            onOpen: (i) => openPhotoViewer(context, l.photos, i),
            actions: [
              CompareToggle<Listing>(list: phoneCompare, item: l, screen: () => const PhoneCompareScreen()),
              SquareIconButton(icon: Icons.ios_share_rounded, label: 'Paylaş',
                onTap: () => showShareSheet(
                  context, title: title,
                  subtitle: '${l.price} ₼ · ${l.source.label}${l.city.isNotEmpty ? ' · ${l.city}' : ''}',
                  text: '${l.title}\n${l.price} ₼${l.city.isNotEmpty ? ' · ${l.city}' : ''}\n${l.url}',
                  url: l.url,
                )),
            ],
            rows: [
              ('Elan qiyməti', '${l.price} ₼'),
              (generic ? 'Ortaq qiymət' : 'Bazar qiyməti', price == null ? '—' : '~${price.round()} ₼'),
              ('Fərq', difference == null ? '—' : '${difference < 0 ? '−' : ''}${difference.abs()} ₼'),
            ],
          ),
          ..._risks(),
          if (!generic) ...[
            DetailSection('AI məsləhəti', Icons.auto_awesome_outlined, _aiSection()),
            DetailSection('Bazar', Icons.insights_rounded,
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                ListenableBuilder(
                  listenable: MarketIntel.instance,
                  builder: (context, _) {
                    final m = MarketIntel.instance.model(l.modelKey);
                    if (m?.sold != null) {
                      return KeyValueRow('Son elan qiyməti (${m!.soldN} elan, 45 gün)', '~${m.sold} ₼');
                    }
                    return KeyValueRow('Aktiv elan', m == null || m.active == 0 ? '—' : '${m.active}');
                  },
                ),
                MarketIntelCard(listing: l),
              ])),
          ],
          DetailSection('Təsvir', Icons.subject_rounded, Column(
            crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (title != l.title) Text(l.title, style: context.type.body),
              KeyValueRow('Satıcı', l.isShop ? 'Mağaza' : 'Şəxsi'),
              if ((l.sim ?? '').isNotEmpty) KeyValueRow('SIM', l.sim!),
              _description(),
            ])),
          if (!generic)
            DetailSection('Yoxlama', Icons.fact_check_outlined, Column(children: [
              InspectorCard(listing: l),
              const SizedBox(height: AppSpace.md),
              const _Checklist(),
            ])),
        ],
      )),
    );
  }

  List<Widget> _risks() {
    final failed = l.source == Source.tapaz && l.warnings.contains(warnDetailFailed);
    final warns = l.warnings.where((w) => w != warnDetailFailed).toList();
    final has = l.redFlags.isNotEmpty || warns.isNotEmpty || failed;
    final loaded = (l.description ?? '').trim().isNotEmpty;
    if (!has && !loaded) return const [];
    return [
      DetailSection('Risklər', Icons.shield_outlined,
        expanded: has,
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (!has)
            FlagRow(Icons.check_circle_outline_rounded, 'Təsvirdə risk tapılmadı', context.palette.green),
          for (final r in l.redFlags) FlagRow(Icons.dangerous_outlined, r, context.palette.red),
          for (final w in warns) FlagRow(Icons.warning_amber_rounded, w, context.palette.orange),
          if (failed)
            Row(children: [
              Expanded(child: FlagRow(Icons.cloud_off_rounded, warnDetailFailed, context.palette.muted)),
              if (!_loading) TextButton(onPressed: _loadDetails, child: const Text('Yenidən yüklə')),
            ]),
        ]),
      )),
    ];
  }

  Widget _aiSection() {
    final Widget child;
    if (_verdict != null) {
      child = _VerdictCard(v: _verdict!, onRetry: _aiBusy ? null : _askAi);
    } else if (_aiBusy) {
      child = const AiLoadingCard();
    } else {
      child = AiPromptCard(
        description: 'Şəkilləri, təsviri və bazar qiymətini yoxla. Maksimum alış qiyməti və satıcıya hazır mesaj al.',
        error: _aiError, onTap: _askAi);
    }
    return AnimatedSwitcher(
      duration: AppMotion.of(context, AppMotion.appear),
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

class _VerdictCard extends StatelessWidget {
  const _VerdictCard({required this.v, this.onRetry});
  final AiVerdict v;
  final VoidCallback? onRetry;

  Widget _bullet(BuildContext context, Widget lead, String text) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.compact),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: AppSpace.xs), child: lead),
          const SizedBox(width: AppSpace.sm + 2),
          Expanded(child: Text(text, style: context.type.callout.copyWith(height: AppFont.leading))),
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
          AiHeader(
            trailing: onRetry == null
                ? null
                : GestureDetector(
                    onTap: onRetry,
                    child: Icon(Icons.refresh_rounded, size: AppSize.icon, color: context.palette.muted),
                  ),
          ),
          const SizedBox(height: AppSpace.md),
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.inset, vertical: AppSpace.sm),
              decoration: BoxDecoration(
                color: fade(color, .16),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, color: color, size: AppSize.icon),
                const SizedBox(width: AppSpace.compact),
                Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: AppFont.headline)),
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
            for (final r in v.reasons) _bullet(context, Icon(Icons.circle, size: AppSize.dot, color: color), r),
          ],
          if (v.questions.isNotEmpty) ...[
            const Divider(height: AppSpace.section),
            Text('SATICIDAN SORUŞ', style: context.type.overline),
            const SizedBox(height: AppSpace.sm),
            for (final q in v.questions)
              _bullet(context, Icon(Icons.help_outline_rounded, size: AppSize.inlineIcon, color: context.palette.muted), q),
          ],
          if (v.sellerMessage != null && v.sellerMessage!.trim().isNotEmpty) ...[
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
              decoration: BoxDecoration(
                color: context.palette.card,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: SelectableText(v.sellerMessage!, style: context.type.callout.copyWith(height: AppFont.leading)),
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
          const SizedBox(height: AppSpace.control),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.tiny),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: progress),
              duration: AppMotion.appear,
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => Stack(children: [
                Container(height: AppSpace.xs, color: context.palette.cardHi),
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: v,
                  child: Container(height: AppSpace.xs, color: context.palette.green),
                ),
              ]),
            ),
          ),
          const SizedBox(height: AppSpace.compact),
          for (var i = 0; i < _items.length; i++)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _done.contains(i) ? _done.remove(i) : _done.add(i));
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
                child: Row(children: [
                  AnimatedContainer(
                    duration: AppMotion.toggle,
                    width: AppSize.navIcon,
                    height: AppSize.navIcon,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _done.contains(i) ? context.palette.green : null,
                      border: Border.all(color: _done.contains(i) ? context.palette.green : context.palette.faint, width: AppSize.stroke),
                    ),
                    child: _done.contains(i)
                        ? Icon(Icons.check_rounded, size: AppSize.inlineIcon, color: context.palette.onGreen)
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
