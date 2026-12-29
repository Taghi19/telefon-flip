import '../recent.dart';
import 'package:flutter/material.dart';

import '../favorites.dart';
import '../models.dart';
import '../search_service.dart';
import '../ui.dart';
import 'detail_screen.dart';
import 'market_card.dart';
import 'detail_parts.dart';
import 'listing_parts.dart';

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
            child: Icon(Icons.chevron_left_rounded, size: AppSize.largeIcon, color: context.palette.text),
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
        padding: EdgeInsets.fromLTRB(AppSpace.lg, top + AppSpace.sm, AppSpace.lg, AppSpace.footer),
        itemCount: items.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.md),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const GlassBackButton(),
                const SizedBox(height: AppSpace.md),
                Text('${items.length} elan', style: context.type.largeTitle.copyWith(fontFeatures: AppText.tab)),
                const SizedBox(height: AppSpace.xxs),
                Text(
                  [
                    '${result.scanned} elan yoxlanıldı',
                    if (cheap > 0) '$cheap elan bazardan ≥15% ucuzdur',
                  ].join(' · '),
                  style: context.type.footnote,
                ),
                for (final e in result.errors)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpace.sm),
                    child: ErrorState(message: e),
                  ),
                if (items.isEmpty && (result.errors.isEmpty || result.scanned > 0))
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
  const ListingCard({super.key, required this.l, this.heroPrefix = 'r', this.extra, this.generic = false, this.featured = false});
  final bool featured;
  final Listing l;
  final String heroPrefix;
  final Widget? extra;

  /// iPhone olmayan məhsul (Axtar tabı) — detalda iPhone bölmələri gizlənir
  final bool generic;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([Favorites.instance, RecentPhones.instance]),
    builder: (context, _) => _buildCard(context),
  );

  Widget _buildCard(BuildContext context) {
    final d = l.discount;
    final flags = [
      for (final r in l.redFlags) Pill(r, color: context.palette.red),
      for (final w in l.warnings) Pill(w, color: context.palette.orange),
    ];
    return ListingTile(
      featured: featured,
      title: l.modelKey ?? l.title,
      price: '${l.price} ₼',
      image: l.thumb,
      heroTag: '$heroPrefix${l.uid}',
      meta: [l.source.label, l.city, ago(l.updatedAt)].where((e) => e.isNotEmpty).join(' · '),
      market: l.median == null ? null : 'Bazar ~${l.median!.round()} ₼',
      discount: d,
      flags: flags,
      hasRisk: l.redFlags.isNotEmpty,
      onTap: () => Navigator.of(context).push(fadeScaleRoute(
        DetailScreen(listing: l, heroTag: '$heroPrefix${l.uid}', generic: generic))),
      save: CardSaveButton(
        listenable: Favorites.instance, isSaved: () => Favorites.instance.isSaved(l),
        onToggle: () => Favorites.instance.toggle(l)),
      extra: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        MarketPills(listing: l),
        if (extra != null) extra!,
      ]),
    );
  }
}
