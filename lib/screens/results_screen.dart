import 'package:flutter/material.dart';

import '../favorites.dart';
import '../models.dart';
import '../search_service.dart';
import '../ui.dart';
import 'detail_screen.dart';
import 'market_card.dart';

String ago(DateTime? t) {
  if (t == null) return '';
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 60) return '${d.inMinutes} dəq əvvəl';
  if (d.inHours < 24) return '${d.inHours} saat əvvəl';
  return '${d.inDays} gün əvvəl';
}

class GlassBackButton extends StatelessWidget {
  const GlassBackButton({super.key});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => Navigator.of(context).maybePop(),
        child: const Glass(
          blur: true,
          radius: 16,
          padding: EdgeInsets.all(10),
          child: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: AppColors.text),
        ),
      );
}

class ResultsScreen extends StatelessWidget {
  const ResultsScreen({super.key, required this.result});
  final SearchResult result;

  @override
  Widget build(BuildContext context) {
    final items = result.items;
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      body: ListView.builder(
        padding: EdgeInsets.fromLTRB(16, top + 8, 16, 40),
        itemCount: items.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: FadeSlideIn(
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const GlassBackButton(),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: items.length.toDouble()),
                        duration: const Duration(milliseconds: 900),
                        curve: Curves.easeOutCubic,
                        builder: (context, v, _) => GradientText('${v.round()} uyğun elan',
                            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                      ),
                      Text(
                        '${result.scanned} elana baxıldı',
                        style: const TextStyle(color: AppColors.muted),
                      ),
                      for (final e in result.errors)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Pill(e, color: AppColors.orange, icon: Icons.warning_amber_rounded),
                        ),
                      if (items.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(top: 40),
                          child: Text('Uyğun elan tapılmadı.\nFiltrləri genişləndir.',
                              style: TextStyle(color: AppColors.muted)),
                        ),
                    ]),
                  ),
                ]),
              ),
            );
          }
          final l = items[i - 1];
          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: FadeSlideIn(
              delay: Duration(milliseconds: 70 * (i < 10 ? i : 2)),
              child: ListingCard(l: l),
            ),
          );
        },
      ),
    );
  }
}

/// Elan kartı — 3D əyilir, şəkil Hero ilə detala uçur, ürəklə saxlanılır.
class ListingCard extends StatelessWidget {
  const ListingCard({super.key, required this.l, this.heroPrefix = 'r', this.extra});
  final Listing l;
  final String heroPrefix;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final d = l.discount;
    final good = d != null && d > .1;
    return Tilt3D(
      onTap: () => Navigator.of(context).push(fadeScaleRoute(DetailScreen(listing: l, heroTag: '$heroPrefix${l.uid}'))),
      child: Glass(
        padding: const EdgeInsets.all(12),
        glow: good ? AppColors.violet : null,
        borderColor: good ? fade(AppColors.violet, .45) : null,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Hero(
              tag: '$heroPrefix${l.uid}',
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(width: 96, height: 96, child: netImage(l.thumb)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Text(l.modelKey ?? l.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    ),
                    ListenableBuilder(
                      listenable: Favorites.instance,
                      builder: (context, _) => HeartButton(
                        size: 22,
                        saved: Favorites.instance.isSaved(l),
                        onTap: () async {
                          final s = await Favorites.instance.toggle(l);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(SnackBar(
                                  duration: const Duration(milliseconds: 1200),
                                  content: Text(s ? '💜 Saxlanıldı' : 'Silindi')));
                          }
                        },
                      ),
                    ),
                  ]),
                  const SizedBox(height: 2),
                  Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                    GradientText('${l.price} ₼',
                        style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
                    const SizedBox(width: 8),
                    if (l.median != null)
                      Flexible(
                        child: Text('~${l.median!.round()} ₼',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: AppColors.muted, decoration: TextDecoration.lineThrough, fontSize: 13)),
                      ),
                    const Spacer(),
                    if (d != null) DiscountBadge(d),
                  ]),
                  const SizedBox(height: 4),
                  Row(children: [
                    Icon(l.source == Source.tapaz ? Icons.storefront_rounded : Icons.local_offer_rounded,
                        size: 13, color: AppColors.muted),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        [l.source.label, if (l.city.isNotEmpty) l.city, ago(l.updatedAt)].join(' · '),
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: AppColors.muted),
                      ),
                    ),
                  ]),
                  if (l.redFlags.isNotEmpty || l.warnings.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Wrap(spacing: 4, runSpacing: 4, children: [
                        for (final r in l.redFlags) Pill(r, color: AppColors.red),
                        for (final w in l.warnings) Pill(w, color: AppColors.orange),
                      ]),
                    ),
                  MarketPills(listing: l),
                  if (extra != null) extra!,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
