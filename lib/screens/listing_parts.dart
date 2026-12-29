import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ui.dart';
import 'detail_parts.dart';
import 'results_screen.dart' show GlassBackButton;

/// Plain, equal-weight values, so a large asking price never hides a warning.
class PriceTable extends StatelessWidget {
  const PriceTable(this.rows, {super.key});
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final valueStyle = context.type.body.copyWith(
      fontWeight: FontWeight.w600, fontFeatures: AppText.tab,
    );
    return Column(children: [
      for (final (label, value) in rows) ...[
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
          child: MergeSemantics(child: context.largeType
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(label, style: context.type.callout.copyWith(color: context.palette.muted)),
                  Text(value, style: valueStyle),
                ])
              : Row(children: [
                  Expanded(child: Text(label, style: context.type.body)),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(child: Text(value, textAlign: TextAlign.end, style: valueStyle)),
                ])),
        ),
        const Divider(),
      ],
    ]);
  }
}

class ListingOverview extends StatelessWidget {
  const ListingOverview({
    super.key, required this.title, required this.meta, required this.photos,
    required this.loading, required this.actions, required this.rows,
    this.thumb, this.heroTag, this.verdict, this.discount, this.onOpen,
  });
  final String title, meta;
  final String? thumb, heroTag;
  final List<String> photos;
  final bool loading;
  final List<Widget> actions;
  final (Color, IconData, String, String)? verdict;
  final double? discount;
  final List<(String, String)> rows;
  final ValueChanged<int>? onOpen;

  @override
  Widget build(BuildContext context) {
    final image = thumb ?? photos.firstOrNull;
    final summary = verdict;
    final facts = rows.skip(1).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [const GlassBackButton(), const Spacer(), ...actions]),
      const SizedBox(height: AppSpace.md),
      ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: AspectRatio(aspectRatio: AppSize.listingAspect,
          child: DetailGallery(photos: photos, loading: loading,
            heroTag: heroTag, onOpen: onOpen, thumbnail: image)),
      ),
      const SizedBox(height: AppSpace.xl),
      Semantics(header: true, child: Text(title, style: context.type.title)),
      if (meta.isNotEmpty) ...[
        const SizedBox(height: AppSpace.xs),
        Text(meta, style: context.type.footnote),
      ],
      const SizedBox(height: AppSpace.lg),
      Wrap(spacing: AppSpace.xl, runSpacing: AppSpace.sm,
        crossAxisAlignment: WrapCrossAlignment.center, children: [
          if (rows.isNotEmpty) Semantics(label: rows.first.$1,
            child: Text(rows.first.$2, style: context.type.priceL)),
          if (summary != null) Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(summary.$2, color: summary.$1, size: AppSize.icon),
            const SizedBox(width: AppSpace.compact),
            Flexible(child: Text(summary.$3,
              style: context.type.callout.copyWith(color: summary.$1))),
          ]),
        ]),
      const SizedBox(height: AppSpace.xl),
      Glass(color: summary != null && summary.$1 == context.palette.green
          ? context.palette.accentSurface : context.palette.card,
        borderColor: summary == null ? context.palette.border : summary.$1 == context.palette.green
          ? context.palette.accentSurface : fade(summary.$1, .4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(summary == null ? 'Əsas məlumatlar' : summary.$1 != context.palette.green
              ? 'Qərar verməzdən əvvəl' : 'Niyə baxmağa dəyər?', style: context.type.headline),
          if (summary != null) ...[
            const SizedBox(height: AppSpace.sm),
            Text(summary.$4, style: context.type.body.copyWith(color: context.palette.muted)),
          ],
          if (facts.isNotEmpty) ...[
            const SizedBox(height: AppSpace.lg),
            const Divider(),
            const SizedBox(height: AppSpace.md),
            LayoutBuilder(builder: (context, bounds) {
              final width = context.largeType ? bounds.maxWidth : (bounds.maxWidth - AppSpace.lg) / 2;
              return Wrap(spacing: AppSpace.lg, runSpacing: AppSpace.md, children: [
                for (final (label, value) in facts) SizedBox(width: width,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(label, style: context.type.caption),
                    const SizedBox(height: AppSpace.xs),
                    Text(value, style: context.type.priceM),
                  ])),
              ]);
            }),
            const SizedBox(height: AppSpace.md),
            Text(discount == null ? 'Elan məlumatları əsasında'
              : 'Bazardan ${(discount!.abs() * 100).round()}% ${discount! >= 0 ? 'ucuz' : 'baha'} · elan məlumatları əsasında',
              style: context.type.caption),
          ],
        ])),
      const SizedBox(height: AppSpace.md),
    ]);
  }
}
class DetailSection extends StatelessWidget {
  const DetailSection(this.label, this.icon, this.child, {super.key, this.expanded = false});
  final String label;
  final IconData icon;
  final Widget child;
  final bool expanded;

  @override
  Widget build(BuildContext context) => Column(children: [
    ExpansionTile(
      key: PageStorageKey(label),
      initiallyExpanded: expanded,
      maintainState: true,
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: AppSpace.md),
      shape: const Border(), collapsedShape: const Border(),
      leading: Icon(icon, color: context.palette.text, size: AppSize.icon),
      title: Text(label, style: context.type.body),
      children: [child],
    ),
    const Divider(),
  ]);
}

/// The data source owns selection, persistence and navigation.
class ListingTile extends StatelessWidget {
  const ListingTile({
    super.key, required this.title, required this.price, required this.onTap,
    required this.save, this.image, this.heroTag, this.onLongPress,
    this.meta = '', this.subtitle = '', this.market, this.discount,
    this.flags = const [], this.extra, this.hasRisk = false, this.featured = false,
  });
  final String title, price, meta, subtitle;
  final String? image, heroTag, market;
  final double? discount;
  final Widget save;
  final List<Widget> flags;
  final Widget? extra;
  final bool hasRisk;
  final bool featured;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  @override
  Widget build(BuildContext context) {
    if (featured) return _featured(context);
    final photo = ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: SizedBox.square(dimension: context.largeType ? AppSize.avatar : AppSize.thumb,
        child: netImage(image)),
    );
    return Material(
      color: context.palette.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: hasRisk ? context.palette.red : context.palette.border, width: AppSize.line)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () { HapticFeedback.selectionClick(); onTap(); },
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              heroTag == null ? photo : Hero(tag: heroTag!, child: photo),
              const SizedBox(width: AppSpace.md),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: context.type.headline, maxLines: context.largeType ? null : 2,
                    overflow: TextOverflow.ellipsis),
                if (subtitle.isNotEmpty) Text(subtitle, style: context.type.footnote),
                const SizedBox(height: AppSpace.xs),
                Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs,
                  crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Text(price, style: context.type.body.copyWith(fontWeight: FontWeight.w600,
                        fontFeatures: AppText.tab)),
                    if (discount != null) DiscountBadge(discount!),
                  ]),
                if (market != null) Text(market!, style: context.type.footnote),
              ])),
              save,
            ]),
            if (meta.isNotEmpty) ...[
              const SizedBox(height: AppSpace.sm),
              Text(meta, style: context.type.footnote),
            ],
            if (flags.isNotEmpty) ...[
              const SizedBox(height: AppSpace.sm),
              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                ...flags.take(3),
                if (flags.length > 3) Pill('+${flags.length - 3}', color: context.palette.muted),
              ]),
            ],
            if (extra != null) extra!,
          ]),
        ),
      ),
    );
  }

  Widget _featured(BuildContext context) {
    final photo = AspectRatio(aspectRatio: AppSize.listingAspect, child: netImage(image));
    final cheap = !hasRisk && flags.isEmpty && (discount ?? 0) > 0;
    return Material(color: context.palette.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: context.palette.border, width: AppSize.line)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: () { HapticFeedback.selectionClick(); onTap(); },
        onLongPress: onLongPress,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Stack(children: [
            heroTag == null ? photo : Hero(tag: heroTag!, child: photo),
            Positioned(top: AppSpace.sm, right: AppSpace.sm,
              child: Material(color: context.palette.card, borderRadius: BorderRadius.circular(AppRadius.sm),
                child: Padding(padding: const EdgeInsets.only(top: AppSpace.compact, right: AppSpace.compact), child: save))),
          ]),
          Padding(padding: const EdgeInsets.all(AppSpace.inset),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (context.largeType) ...[
                Text(title, style: context.type.headline),
                Text(price, style: context.type.priceM),
              ] else Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Text(title, style: context.type.headline, maxLines: 2, overflow: TextOverflow.ellipsis)),
                const SizedBox(width: AppSpace.md),
                Text(price, style: context.type.priceM),
              ]),
              if (meta.isNotEmpty) ...[
                const SizedBox(height: AppSpace.xs), Text(meta, style: context.type.footnote),
              ],
              const SizedBox(height: AppSpace.sm),
              if (flags.isNotEmpty)
                Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: flags.take(2).toList())
              else Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(cheap ? Icons.check_rounded : Icons.info_outline_rounded,
                  size: AppSize.inlineIcon, color: cheap ? context.palette.green : context.palette.muted),
                const SizedBox(width: AppSpace.compact),
                Expanded(child: Text(cheap ? 'Oxşar elanlardan daha ucuz' : market ?? 'Bazar qiyməti hələ məlum deyil',
                  style: context.type.footnote.copyWith(color: cheap ? context.palette.green : context.palette.muted))),
              ]),
            ])),
        ]),
      ),
    );
  }
}
