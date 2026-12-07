import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../ai.dart';
import '../analysis.dart';
import '../favorites.dart';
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

class DetailScreen extends StatefulWidget {
  const DetailScreen({super.key, required this.listing, required this.heroTag});
  final Listing listing;
  final String heroTag;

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
    RecentPhones.instance.add(l);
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

  Widget _circleBtn(Widget child, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Glass(blur: true, radius: 16, padding: const EdgeInsets.all(10), child: child),
      );

  @override
  Widget build(BuildContext context) {
    final d = l.discount;
    final top = MediaQuery.paddingOf(context).top;
    final photos = l.photos;
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          // ── Şəkil qalereyası ──
          SizedBox(
            height: 380 + top,
            child: Stack(children: [
              Positioned.fill(
                child: Hero(
                  tag: widget.heroTag,
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(34)),
                    child: photos.isEmpty
                        ? Stack(fit: StackFit.expand, children: [
                            netImage(l.thumb),
                            if (_loading) const Center(child: CircularProgressIndicator()),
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
              // alt qaralma
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 120,
                child: IgnorePointer(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(34)),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [fade(Colors.black, 0), fade(Colors.black, .6)],
                      ),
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
                  ListenableBuilder(
                    listenable: Favorites.instance,
                    builder: (context, _) => Glass(
                      blur: true,
                      radius: 16,
                      padding: const EdgeInsets.all(4),
                      child: HeartButton(
                        saved: Favorites.instance.isSaved(l),
                        onTap: () => Favorites.instance.toggle(l),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CompareToggle<Listing>(list: phoneCompare, item: l, screen: () => const PhoneCompareScreen()),
                  const SizedBox(width: 8),
                  _circleBtn(
                    const Icon(Icons.ios_share_rounded, size: 20, color: AppColors.text),
                    () => showShareSheet(
                      context,
                      title: l.modelKey ?? l.title,
                      subtitle: '${l.price} ₼ · ${l.source.label}${l.city.isNotEmpty ? ' · ${l.city}' : ''}',
                      text: '${l.title}\n${l.price} ₼${l.city.isNotEmpty ? ' · ${l.city}' : ''}\n${l.url}',
                      url: l.url,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _circleBtn(
                    const Icon(Icons.open_in_new_rounded, size: 20, color: AppColors.text),
                    () => launchUrl(Uri.parse(l.url), mode: LaunchMode.externalApplication),
                  ),
                ]),
              ),
              if (photos.length > 1)
                Positioned(
                  bottom: 16,
                  left: 0,
                  right: 0,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < photos.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOutBack,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == _page ? 22 : 7,
                          height: 7,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            gradient: i == _page ? AppColors.accent : null,
                            color: i == _page ? null : fade(Colors.white, .5),
                          ),
                        ),
                    ],
                  ),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Qiymət kartı ──
                FadeSlideIn(
                  child: Glass(
                    glow: (d ?? 0) > .1 ? AppColors.violet : null,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(l.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 10),
                      Row(children: [
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: (l.median ?? l.price.toDouble()), end: l.price.toDouble()),
                          duration: const Duration(milliseconds: 1100),
                          curve: Curves.easeOutCubic,
                          builder: (context, v, _) => GradientText('${v.round()} ₼',
                              style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900)),
                        ),
                        const SizedBox(width: 12),
                        if (l.median != null)
                          Text('~${l.median!.round()} ₼',
                              style: const TextStyle(
                                  color: AppColors.muted, decoration: TextDecoration.lineThrough, fontSize: 15)),
                        const Spacer(),
                        if (d != null) DiscountBadge(d, big: true),
                      ]),
                      if (l.median != null && (d ?? 0) > 0) ...[
                        const SizedBox(height: 6),
                        Text('Bazardan ~${(l.median! - l.price).round()} ₼ ucuz',
                            style: const TextStyle(color: AppColors.green, fontWeight: FontWeight.w600)),
                      ],
                      const SizedBox(height: 12),
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        Pill(l.source.label, color: AppColors.cyan, icon: Icons.public_rounded),
                        if (l.city.isNotEmpty) Pill(l.city, color: AppColors.blue, icon: Icons.place_rounded),
                        if (l.updatedAt != null)
                          Pill(ago(l.updatedAt), color: AppColors.violet, icon: Icons.schedule_rounded),
                        Pill(l.isShop ? 'mağaza' : 'şəxsi', color: AppColors.pink, icon: Icons.person_rounded),
                        if (l.sim != null && l.sim!.isNotEmpty)
                          Pill('SIM: ${l.sim}', color: AppColors.orange, icon: Icons.sim_card_rounded),
                      ]),
                    ]),
                  ),
                ),
                if (l.redFlags.isNotEmpty || l.warnings.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 80),
                    child: Glass(
                      borderColor: fade(l.redFlags.isNotEmpty ? AppColors.red : AppColors.orange, .5),
                      glow: l.redFlags.isNotEmpty ? AppColors.red : null,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        for (final r in l.redFlags) _flagRow(Icons.dangerous_rounded, r, AppColors.red),
                        for (final w in l.warnings) _flagRow(Icons.warning_amber_rounded, w, AppColors.orange),
                        if (l.source == Source.tapaz && l.warnings.contains(warnDetailFailed) && !_loading)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: _loadDetails,
                              icon: const Icon(Icons.refresh_rounded, size: 18),
                              label: const Text('Yenidən yüklə'),
                            ),
                          ),
                      ]),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 140),
                  child: Glass(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Təsvir', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      const SizedBox(height: 8),
                      SelectableText(
                        (l.description ?? '').trim().isNotEmpty
                            ? l.description!.trim()
                            : _loading
                                ? 'Yüklənir...'
                                : '(təsvir yoxdur)',
                        style: const TextStyle(height: 1.45, color: AppColors.text),
                      ),
                    ]),
                  ),
                ),
                const SizedBox(height: 20),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 200),
                  child: GradientButton(
                    label: _aiBusy ? 'AI şəkillərə baxır...' : 'AI: alım, yoxsa yox?',
                    icon: Icons.auto_awesome_rounded,
                    loading: _aiBusy,
                    onTap: _askAi,
                  ),
                ),
                if (_aiError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Glass(
                      borderColor: fade(AppColors.red, .5),
                      child: Text(_aiError!, style: const TextStyle(color: AppColors.red)),
                    ),
                  ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 500),
                  transitionBuilder: (c, a) => FadeTransition(
                    opacity: a,
                    child: ScaleTransition(scale: Tween(begin: .9, end: 1.0).animate(a), child: c),
                  ),
                  child: _verdict == null ? const SizedBox.shrink() : _VerdictCard(v: _verdict!),
                ),
                const SizedBox(height: 14),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 215),
                  child: MarketIntelCard(listing: l),
                ),
                const SizedBox(height: 14),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 230),
                  child: InspectorCard(listing: l),
                ),
                const SizedBox(height: 14),
                const FadeSlideIn(delay: Duration(milliseconds: 260), child: _Checklist()),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _flagRow(IconData icon, String text, Color c) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Icon(icon, color: c, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: TextStyle(color: c, fontWeight: FontWeight.w600))),
        ]),
      );
}

class _VerdictCard extends StatelessWidget {
  const _VerdictCard({required this.v});
  final AiVerdict v;

  @override
  Widget build(BuildContext context) {
    final (color, icon, label) = switch (v.verdict) {
      'AL' => (AppColors.green, Icons.check_circle_rounded, 'AL'),
      'ALMA' => (AppColors.red, Icons.cancel_rounded, 'ALMA'),
      _ => (AppColors.orange, Icons.help_rounded, 'YOXLA'),
    };
    const h = TextStyle(fontWeight: FontWeight.w700, fontSize: 15);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Glass(
        glow: color,
        borderColor: fade(color, .55),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 700),
                curve: Curves.elasticOut,
                builder: (context, s, child) => Transform.scale(scale: s, child: child),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [color, fade(color, .7)]),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [BoxShadow(color: fade(color, .6), blurRadius: 18)],
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(icon, color: Colors.white, size: 20),
                    const SizedBox(width: 6),
                    Text(label,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
                  ]),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (v.maxPrice != null)
                    Text('Maks alış: ${v.maxPrice} ₼', style: const TextStyle(fontWeight: FontWeight.w700)),
                  if (v.resalePrice != null)
                    Text('Satış: ~${v.resalePrice} ₼', style: const TextStyle(color: AppColors.muted)),
                ]),
              ),
            ]),
            const SizedBox(height: 12),
            Text(v.summary, style: const TextStyle(height: 1.4)),
            if (v.reasons.isNotEmpty) ...[
              const SizedBox(height: 10),
              for (final r in v.reasons)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.circle, size: 7, color: color),
                    const SizedBox(width: 8),
                    Expanded(child: Text(r)),
                  ]),
                ),
            ],
            if (v.questions.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text('Satıcıdan soruş / istə', style: h),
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
            ],
            if (v.sellerMessage != null && v.sellerMessage!.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text('Satıcıya mesaj', style: h),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: fade(Colors.white, .06),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: SelectableText(v.sellerMessage!),
              ),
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
            ],
          ],
        ),
      ),
    );
  }
}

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
            const Expanded(
              child: Text('Almadan əvvəl yoxla', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            ),
            Text('${_done.length}/${_items.length}', style: const TextStyle(color: AppColors.muted)),
          ]),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: progress),
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => Stack(children: [
                Container(height: 6, color: fade(Colors.white, .08)),
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: v,
                  child: Container(height: 6, decoration: const BoxDecoration(gradient: AppColors.accent)),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < _items.length; i++)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _done.contains(i) ? _done.remove(i) : _done.add(i));
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOutBack,
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: _done.contains(i) ? AppColors.accent : null,
                      border: Border.all(color: _done.contains(i) ? Colors.transparent : AppColors.muted),
                    ),
                    child: _done.contains(i)
                        ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 250),
                      style: TextStyle(
                        color: _done.contains(i) ? AppColors.muted : AppColors.text,
                        decoration: _done.contains(i) ? TextDecoration.lineThrough : null,
                      ),
                      child: Text(_items[i]),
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
