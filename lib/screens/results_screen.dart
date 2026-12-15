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
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Geri',
        child: GestureDetector(
          onTap: () => Navigator.of(context).maybePop(),
          child: Container(
            width: AppSize.tap,
            height: AppSize.tap,
            decoration: BoxDecoration(
              color: fade(context.palette.bg1, .72),
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: context.palette.border, width: .8),
            ),
            child: Icon(Icons.chevron_left_rounded, size: 24, color: context.palette.text),
          ),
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
    final cheap = items.where((l) => (l.discount ?? 0) >= .15).length;
    return Scaffold(
      body: ListView.builder(
        padding: EdgeInsets.fromLTRB(AppSpace.lg, top + AppSpace.sm, AppSpace.lg, 40),
        itemCount: items.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.md),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const GlassBackButton(),
                const SizedBox(height: AppSpace.md),
                Text('${items.length} elan', style: context.type.largeTitle.copyWith(fontFeatures: AppText.tab)),
                const SizedBox(height: 2),
                Text(
                  [
                    '${result.scanned} elan yoxlanıldı',
                    if (cheap > 0) '$cheap-i bazardan ≥15% ucuz',
                  ].join(' · '),
                  style: context.type.footnote,
                ),
                for (final e in result.errors)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpace.sm),
                    child: ErrorState(message: e),
                  ),
                if (items.isEmpty)
                  const EmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'Uyğun elan tapılmadı',
                    message: 'Filtrləri genişləndir: daha çox model, böyük qiymət aralığı və ya kiçik ucuzluq faizi.',
                  ),
              ]),
            );
          }
          final l = items[i - 1];
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.sm),
            child: FadeSlideIn(
              delay: Duration(milliseconds: 25 * (i < 8 ? i : 0)),
              child: ListingCard(l: l),
            ),
          );
        },
      ),
    );
  }
}

/// Elan kartı: şəkil, model, qiymət + bazar fərqi, mənbə və vaxt, ən vacib siqnallar.
class ListingCard extends StatelessWidget {
  const ListingCard({super.key, required this.l, this.heroPrefix = 'r', this.extra, this.generic = false});
  final Listing l;
  final String heroPrefix;
  final Widget? extra;

  /// iPhone olmayan məhsul (Axtar tabı) — detalda iPhone bölmələri gizlənir
  final bool generic;

  @override
  Widget build(BuildContext context) {
    final d = l.discount;
    final flags = [
      for (final r in l.redFlags) Pill(r, color: context.palette.red),
      for (final w in l.warnings) Pill(w, color: context.palette.orange),
    ];
    return Tilt3D(
      onTap: () => Navigator.of(context).push(fadeScaleRoute(DetailScreen(listing: l, heroTag: '$heroPrefix${l.uid}', generic: generic))),
      child: Glass(
        padding: const EdgeInsets.all(AppSpace.md),
        borderColor: l.redFlags.isNotEmpty ? fade(context.palette.red, .35) : null,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Hero(
              tag: '$heroPrefix${l.uid}',
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: SizedBox(width: 84, height: 84, child: netImage(l.thumb)),
              ),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Text(l.modelKey ?? l.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15, height: 1.25)),
                    ),
                    ListenableBuilder(
                      listenable: Favorites.instance,
                      builder: (context, _) => Transform.translate(
                        offset: const Offset(6, -6),
                        child: HeartButton(
                          size: 20,
                          saved: Favorites.instance.isSaved(l),
                          onTap: () async {
                            final s = await Favorites.instance.toggle(l);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context)
                                ..hideCurrentSnackBar()
                                ..showSnackBar(SnackBar(
                                    duration: const Duration(milliseconds: 1200),
                                    content: Text(s ? 'Saxlanıldı' : 'Saxlanılanlardan silindi')));
                            }
                          },
                        ),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 4),
                  Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                    Text('${l.price} ₼', style: context.type.priceM),
                    const SizedBox(width: AppSpace.sm),
                    if (l.median != null)
                      Flexible(
                        child: Text('bazar ~${l.median!.round()} ₼',
                            overflow: TextOverflow.ellipsis,
                            style: context.type.caption.copyWith(fontFeatures: AppText.tab)),
                      ),
                    const Spacer(),
                    if (d != null) DiscountBadge(d),
                  ]),
                  const SizedBox(height: 4),
                  Text(
                    [l.source.label, if (l.city.isNotEmpty) l.city, ago(l.updatedAt)].where((e) => e.isNotEmpty).join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.caption,
                  ),
                  if (flags.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Wrap(spacing: 4, runSpacing: 4, children: [
                        ...flags.take(2),
                        if (flags.length > 2) Pill('+${flags.length - 2}', color: context.palette.muted),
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
