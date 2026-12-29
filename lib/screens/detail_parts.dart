/// Avto və Bina tabları üçün ortaq hissələr — Telefon tabı ilə eyni görünüş.
/// Burada yalnız görünüş var; axtarış və hesablamalar öz fayllarında qalır.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ui.dart';
import 'results_screen.dart' show GlassBackButton;

// ───────────────────────── Tab başlığı ─────────────────────────

class TabHeader extends StatelessWidget {
  const TabHeader({super.key, required this.icon, required this.title, required this.subtitle});
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: AppSize.brand,
            height: AppSize.brand,
            decoration: BoxDecoration(color: context.palette.green, borderRadius: BorderRadius.circular(AppRadius.xs)),
            child: Icon(icon, size: AppSize.icon, color: context.palette.onGreen),
          ),
          const SizedBox(width: AppSpace.control),
          Expanded(child: Text(title, style: context.type.title)),
        ]),
        const SizedBox(height: AppSpace.xs),
        Text(subtitle, style: context.type.footnote),
      ]);
}

// ───────────────────────── Filtr siyahısı ─────────────────────────

const filterDivider = Divider(indent: AppSize.tap);

/// "Marka ........ BMW >" sətri. Basanda seçim pəncərəsi açılır.
class FilterRow extends StatelessWidget {
  const FilterRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    this.accent = false,
    this.onClear,
    this.enabled = true,
  });
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;
  final bool accent;

  /// Verilibsə, ox əvəzinə "təmizlə" düyməsi görünür.
  final VoidCallback? onClear;
  final bool enabled;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.lg),
          child: Row(children: [
            Icon(icon, size: AppSize.compactIcon, color: context.palette.muted),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: LayoutBuilder(builder: (context, bounds) {
                final stacked = context.largeType || bounds.maxWidth < AppSize.filterPair;
                final name = Text(label, style: context.type.callout);
                final info = Text(value,
                    textAlign: stacked ? TextAlign.start : TextAlign.end,
                    style: context.type.callout.copyWith(
                      color: accent ? context.palette.green : context.palette.muted,
                      fontFeatures: AppText.tab,
                    ));
                if (stacked) {
                  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    name,
                    if (value.isNotEmpty) info,
                  ]);
                }
                return Row(children: [
                  Expanded(child: name),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(child: info),
                ]);
              }),
            ),
            const SizedBox(width: AppSpace.compact),
            if (onClear != null && enabled)
              Semantics(
                button: true,
                label: '$label: təmizlə',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onClear!();
                  },
                  child: SizedBox.square(dimension: AppSize.tap,
                    child: Icon(Icons.cancel_rounded, size: AppSize.compactIcon, color: context.palette.faint)),
                ),
              )
            else
              Icon(Icons.chevron_right_rounded, size: AppSize.compactIcon, color: context.palette.faint),
          ]),
        ),
      );
}

class FilterSwitchRow extends StatelessWidget {
  const FilterSwitchRow({
    super.key,
    required this.label,
    this.sub,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });
  final String label;
  final String? sub;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.compact, AppSpace.sm, AppSpace.compact),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: context.type.callout),
              if (sub != null) Text(sub!, style: context.type.caption),
            ]),
          ),
          Semantics(
            label: label,
            child: Switch.adaptive(value: value, activeTrackColor: context.palette.green, onChanged: enabled ? onChanged : null),
          ),
        ]),
      );
}

/// Seçim pəncərəsi (Telefon tabındakı kimi). Bağlananda [onClosed] çağırılır.
Future<void> showFilterSheet(
  BuildContext context,
  String title,
  Widget Function(StateSetter setSheet) body, {
  VoidCallback? onClosed,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
              AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.lg + MediaQuery.viewInsetsOf(ctx).bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const _SheetHandle(),
            Row(children: [
              Expanded(child: Text(title, style: context.type.headline)),
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hazır')),
            ]),
            const SizedBox(height: AppSpace.sm),
            body(setSheet),
          ]),
        ),
      ),
    ).whenComplete(() => onClosed?.call());

/// Siyahıdan bir seçim (sıralama və s.). Seçilən dəyəri qaytarır.
Future<T?> showChoiceSheet<T>(
  BuildContext context, {
  required String title,
  required List<(T, String)> options,
  required T selected,
}) =>
    showModalBottomSheet<T>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.lg),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _SheetHandle(),
          Text(title, style: context.type.headline),
          const SizedBox(height: AppSpace.md),
          Glass(
            padding: EdgeInsets.zero,
            child: Column(children: [
              for (var i = 0; i < options.length; i++) ...[
                if (i > 0) const Divider(indent: AppSpace.lg),
                Material(type: MaterialType.transparency, child: ListTile(
                  title: Text(options[i].$2, style: context.type.callout),
                  trailing: options[i].$1 == selected
                      ? Icon(Icons.check_rounded, color: context.palette.green, size: AppSize.icon)
                      : null,
                  onTap: () => Navigator.pop(ctx, options[i].$1),
                )),
              ],
            ]),
          ),
        ]),
      ),
    );

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          width: AppSize.handle,
          height: AppSpace.xs,
          margin: const EdgeInsets.only(bottom: AppSpace.md),
          decoration: BoxDecoration(color: context.palette.border, borderRadius: BorderRadius.circular(AppRadius.indicator)),
        ),
      );
}

/// min / maks rəqəm sahələri.
Widget rangeFields(TextEditingController a, TextEditingController b, {String la = 'min', String lb = 'maks', bool price = false}) =>
    Row(children: [
      Expanded(
        child: TextField(
          controller: a,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: price ? null : [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(labelText: la),
        ),
      ),
      const SizedBox(width: AppSpace.md),
      Expanded(
        child: TextField(
          controller: b,
          keyboardType: TextInputType.number,
          inputFormatters: price ? null : [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(labelText: lb),
        ),
      ),
    ]);

/// "İstənilən", "≥ 2015", "≤ 30 000 ₼", "2015 – 2020".
String rangeSummary(String a, String b, {String unit = ''}) {
  final x = a.trim(), y = b.trim();
  final u = unit.isEmpty ? '' : ' $unit';
  if (x.isEmpty && y.isEmpty) return 'İstənilən';
  if (x.isEmpty) return '≤ $y$u';
  if (y.isEmpty) return '≥ $x$u';
  return '$x – $y$u';
}

/// Seçim pəncərəsində çiplər.
Widget chipWrap<T>(Iterable<T> all, bool Function(T) isOn, String Function(T) label, void Function(T) onTap) => Wrap(
      spacing: AppSpace.sm,
      runSpacing: AppSpace.sm,
      children: [
        for (final v in all) GlowChip(label: label(v), selected: isOn(v), onTap: () => onTap(v)),
      ],
    );

/// Aşağıda sabit "Axtar" düyməsi (+ gedişat).
class BottomAction extends StatelessWidget {
  const BottomAction({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.palette.bg1,
      border: Border(top: BorderSide(color: context.palette.border, width: AppSize.line)),
    ),
    child: SafeArea(top: false, child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.md),
      child: child,
    )),
  );
}

class SearchBarButton extends StatelessWidget {
  const SearchBarButton({
    super.key,
    required this.label,
    required this.onTap,
    this.busy = false,
    this.progress = '',
    this.icon = Icons.search_rounded,
  });
  final String label;
  final VoidCallback onTap;
  final bool busy;
  final String progress;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        if (busy && progress.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.sm),
            child: Glass(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.inset, vertical: AppSpace.control),
              child: Row(children: [
                const LoadingMark(),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Text(progress, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.type.footnote),
                ),
              ]),
            ),
          ),
        GradientButton(label: busy ? 'Axtarılır...' : label, icon: icon, loading: busy, onTap: busy ? null : onTap),
      ]);
}

/// İki-üç seçimli düymə sırası (Satış / Kirayə / Günlük).
class SegmentRow<T> extends StatelessWidget {
  const SegmentRow({super.key, required this.options, required this.selected, required this.onChanged});
  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Row(children: [
        for (var i = 0; i < options.length; i++) ...[
          if (i > 0) const SizedBox(width: AppSpace.sm),
          Expanded(
            child: GestureDetector(
              onTap: () {
                if (options[i].$1 == selected) return;
                HapticFeedback.selectionClick();
                onChanged(options[i].$1);
              },
              child: AnimatedContainer(
                duration: AppMotion.of(context, AppMotion.toggle),
                constraints: const BoxConstraints(minHeight: AppSize.tap),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: options[i].$1 == selected ? fade(context.palette.green, .14) : context.palette.card,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(
                    color: options[i].$1 == selected ? fade(context.palette.green, .6) : context.palette.border,
                    width: .8,
                  ),
                ),
                child: Text(options[i].$2,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: options[i].$1 == selected ? context.palette.text : context.palette.muted,
                    )),
              ),
            ),
          ),
        ],
      ]);
}

// ───────────────────────── Nəticələr ─────────────────────────

/// Geri düyməsi + böyük başlıq + alt sətir + xətalar.
class ResultsHeader extends StatelessWidget {
  const ResultsHeader({super.key, required this.title, this.subtitle, this.errors = const [], this.trailing});
  final String title;
  final String? subtitle;
  final List<String> errors;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const GlassBackButton(),
          const Spacer(),
          if (trailing != null) trailing!,
        ]),
        const SizedBox(height: AppSpace.md),
        Text(title, style: context.type.largeTitle.copyWith(fontFeatures: AppText.tab)),
        if (subtitle != null && subtitle!.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(subtitle!, style: context.type.footnote),
        ],
        for (final e in errors)
          Padding(padding: const EdgeInsets.only(top: AppSpace.sm), child: ErrorState(message: e)),
      ]);
}

/// Bölmə başlığının sağında "Ən təzə ⇅".
class SortControl extends StatelessWidget {
  const SortControl({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Sıralama: $label',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(label, style: context.type.caption.copyWith(color: context.palette.green)),
            Icon(Icons.unfold_more_rounded, size: AppSize.inlineIcon, color: context.palette.green),
          ]),
        ),
      );
}

/// Bir sıra çip, üfüqi sürüşür.
class ChipStrip extends StatelessWidget {
  const ChipStrip({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: context.largeType ? AppSize.action * 1.5 : AppSize.action,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (final c in children) Padding(padding: const EdgeInsets.only(right: AppSpace.sm), child: c),
          ],
        ),
      );
}

/// Siyahı kartındakı saxla düyməsi (kartın küncündə).
class CardSaveButton extends StatelessWidget {
  const CardSaveButton({super.key, required this.listenable, required this.isSaved, required this.onToggle});
  final Listenable listenable;
  final bool Function() isSaved;
  final Future<bool> Function() onToggle;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: listenable,
        builder: (context, _) => Transform.translate(
          offset: const Offset(6, -6),
          child: HeartButton(
            size: AppSize.icon,
            saved: isSaved(),
            onTap: () async {
              final s = await onToggle();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(SnackBar(
                  duration: const Duration(milliseconds: 1200),
                  content: Text(s ? 'Saxlanıldı' : 'Saxlanılanlardan silindi'),
                ));
            },
          ),
        ),
      );
}

// ───────────────────────── Elan səhifəsi ─────────────────────────

/// Şəkil qalereyası: tam en, yuxarıda düymələr, küncdə "3/8".
class DetailGallery extends StatefulWidget {
  const DetailGallery({
    super.key,
    required this.photos,
    this.actions,
    this.heroTag, this.thumbnail,
    this.onOpen,
    this.loading = false,
    this.height = 300,
  });
  final List<String> photos;
  final List<Widget>? actions;
  final String? heroTag, thumbnail;
  final void Function(int index)? onOpen;
  final bool loading;
  final double height;

  @override
  State<DetailGallery> createState() => _DetailGalleryState();
}

class _DetailGalleryState extends State<DetailGallery> {
  int _page = 0;

  Widget _image(String? url, int index) {
    final image = Stack(fit: StackFit.expand, children: [
      if (index == 0 && widget.thumbnail != null && widget.thumbnail != url)
        netImage(widget.thumbnail),
      netImage(url),
    ]);
    return widget.heroTag != null && index == 0 ? Hero(tag: widget.heroTag!, child: image) : image;
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final photos = widget.photos;
    return SizedBox(
      height: widget.actions == null ? null : widget.height + top,
      child: Stack(children: [
        Positioned.fill(
          child: ColoredBox(
            color: context.palette.bg2,
            child: photos.isEmpty
                ? (widget.loading && widget.thumbnail == null
                    ? const Skeleton() : _image(widget.thumbnail, 0))
                : PageView.builder(
                    itemCount: photos.length,
                    onPageChanged: (i) => setState(() => _page = i),
                    itemBuilder: (_, i) => GestureDetector(
                      onTap: widget.onOpen == null ? null : () => widget.onOpen!(i),
                      child: _image(photos[i], i),
                    ),
                  ),
          ),
        ),
        if (widget.actions != null) Positioned(
          top: top + 8,
          left: AppSpace.lg,
          right: AppSpace.lg,
          child: Row(children: [
            const GlassBackButton(),
            const Spacer(),
            for (var i = 0; i < widget.actions!.length; i++) ...[
              if (i > 0) const SizedBox(width: AppSpace.sm),
              widget.actions![i],
            ],
          ]),
        ),
        if (photos.length > 1)
          Positioned(
            right: AppSpace.md,
            bottom: AppSpace.md,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
              decoration: BoxDecoration(
                color: fade(AppColors.onPhoto, .9),
                borderRadius: BorderRadius.circular(AppRadius.xs),
              ),
              child: Text('${_page + 1}/${photos.length}',
                  style: TextStyle(
                      fontSize: AppFont.caption, fontWeight: FontWeight.w600, color: AppColors.photo, fontFeatures: AppText.tab)),
            ),
          ),

      ]),
    );
  }
}

class SquareIconButton extends StatelessWidget {
  const SquareIconButton({super.key, required this.icon, required this.onTap, required this.label});
  final IconData icon;
  final VoidCallback onTap;
  final String label;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label, onPressed: onTap,
    icon: Icon(icon, color: context.palette.text),
  );
}

/// Şəkillərə tam ekran baxış.
void openPhotoViewer(BuildContext context, List<String> photos, int index) {
  if (photos.isEmpty) return;
  Navigator.of(context).push(PageRouteBuilder(
    opaque: false,
    barrierColor: AppColors.photo,
    pageBuilder: (ctx, __, ___) => Scaffold(
      backgroundColor: AppColors.photo,
      body: Stack(children: [
        PageView(
          controller: PageController(initialPage: index),
          children: [
            for (final u in photos) InteractiveViewer(maxScale: 5, child: Center(child: Image.network(u))),
          ],
        ),
        Positioned(top: MediaQuery.paddingOf(ctx).top + 8, left: 16, child: const GlassBackButton()),
      ]),
    ),
    transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
  ));
}

/// Aşağıda sabit panel: "Saxla" + "saytda aç".
class DetailBottomBar extends StatelessWidget {
  const DetailBottomBar({
    super.key,
    required this.listenable,
    required this.isSaved,
    required this.onToggleSave,
    required this.openLabel,
    required this.onOpen,
    this.openIcon = Icons.north_east_rounded,
  });
  final Listenable listenable;
  final bool Function() isSaved;
  final Future<bool> Function() onToggleSave;
  final String openLabel;
  final VoidCallback onOpen;
  final IconData openIcon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(color: p.bg1, border: Border(top: BorderSide(color: p.border))),
      child: SafeArea(top: false, child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.md),
        child: ListenableBuilder(
          listenable: listenable,
          builder: (context, _) {
            final saved = isSaved();
            final save = OutlinedButton.icon(
              onPressed: () async {
                HapticFeedback.lightImpact();
                final result = await onToggleSave();
                if (!context.mounted) return;
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(SnackBar(
                    duration: const Duration(milliseconds: 1200),
                    content: Text(result ? 'Saxlanıldı' : 'Saxlanılanlardan silindi'),
                  ));
              },
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, AppSize.action),
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.md),
                foregroundColor: saved ? p.green : p.text,
                side: BorderSide(color: saved ? p.green : p.faint),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
              ),
              icon: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded),
              label: Text(saved ? 'Saxlanılıb' : 'Saxla'),
            );
            final open = FilledButton(
              onPressed: () { HapticFeedback.lightImpact(); onOpen(); },
              style: FilledButton.styleFrom(
                foregroundColor: p.onGreen, backgroundColor: p.primary,
                minimumSize: const Size(0, AppSize.action),
                padding: const EdgeInsets.all(AppSpace.md),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
              ),
              child: Semantics(label: openLabel, excludeSemantics: true,
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Flexible(child: Text('Satıcıya keç', textAlign: TextAlign.center,
                    style: context.type.body.copyWith(color: p.onGreen, fontWeight: FontWeight.w700))),
                  const SizedBox(width: AppSpace.sm),
                  Icon(openIcon, size: AppSize.icon),
                ])),
            );
            if (context.largeType || MediaQuery.sizeOf(context).width < 340) {
              return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [save, const SizedBox(height: AppSpace.sm), open]);
            }
            return Row(children: [
              Expanded(flex: 4, child: save), const SizedBox(width: AppSpace.sm), Expanded(flex: 6, child: open),
            ]);
          },
        ),
      )),
    );
  }
}

/// Ümumi baxış kartı: rəngli nişan + bir cümlə səbəb.
class QuickVerdictCard extends StatelessWidget {
  const QuickVerdictCard({super.key, required this.color, required this.icon, required this.label, required this.reason});
  final Color color;
  final IconData icon;
  final String label;
  final String reason;

  @override
  Widget build(BuildContext context) => Glass(
        borderColor: fade(color, .45),
        child: Row(children: [
          Container(
            width: AppSize.badge,
            height: AppSize.badge,
            decoration: BoxDecoration(color: fade(color, .14), borderRadius: BorderRadius.circular(AppRadius.sm)),
            child: Icon(icon, color: color, size: AppSize.largeIcon),
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: context.type.headline.copyWith(color: color == context.palette.muted ? context.palette.text : color)),
              const SizedBox(height: AppSpace.xxs),
              Text(reason, style: context.type.footnote),
            ]),
          ),
        ]),
      );
}

/// 2–3 göstərici xanası yan-yana.
class StatsRow extends StatelessWidget {
  const StatsRow({super.key, required this.tiles});
  final List<StatTile> tiles;

  @override
  Widget build(BuildContext context) {
    if (tiles.isEmpty) return const SizedBox.shrink();
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < tiles.length; i++) ...[
          if (i > 0) const SizedBox(width: AppSpace.sm),
          Expanded(child: tiles[i]),
        ],
      ]),
    );
  }
}

/// Ad solda, dəyər sağda (uzun dəyər alt sətirə keçir).
class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key, this.color});
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: AppSize.keyColumn, child: Text(label, style: context.type.callout.copyWith(color: context.palette.muted))),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Text(value,
                textAlign: TextAlign.right,
                style: context.type.callout.copyWith(color: color ?? context.palette.text, fontWeight: FontWeight.w500)),
          ),
        ]),
      );
}

/// [InfoRow]-ları bir kartda, aralarında xətt.
class InfoCard extends StatelessWidget {
  const InfoCard({super.key, required this.rows});
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Glass(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.xs),
        child: Column(children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            rows[i],
          ],
        ]),
      );
}

/// Risk / xəbərdarlıq sətri.
class FlagRow extends StatelessWidget {
  const FlagRow(this.icon, this.text, this.color, {super.key});
  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: color, size: AppSize.compactIcon),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Text(text,
                style: context.type.callout.copyWith(
                  color: color == context.palette.muted ? context.palette.muted : context.palette.text,
                  fontWeight: color == context.palette.red ? FontWeight.w600 : FontWeight.w400,
                )),
          ),
        ]),
      );
}

/// Təsvir kartı.
class TextCard extends StatelessWidget {
  const TextCard(this.text, {super.key, this.muted = false});
  final String text;
  final bool muted;

  @override
  Widget build(BuildContext context) => Glass(
        child: SelectableText(text, style: context.type.body.copyWith(color: muted ? context.palette.muted : context.palette.text)),
      );
}

// ───────────────────────── AI blokları ─────────────────────────

class AiHeader extends StatelessWidget {
  const AiHeader({super.key, this.trailing});
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(children: [
        Container(
          width: AppSize.brand,
          height: AppSize.brand,
          decoration: BoxDecoration(color: fade(context.palette.green, .14), borderRadius: BorderRadius.circular(AppRadius.xs)),
          child: Icon(Icons.auto_awesome_rounded, size: AppSize.inlineIcon, color: context.palette.green),
        ),
        const SizedBox(width: AppSpace.sm + 2),
        Expanded(child: Text('AI məsləhəti', style: context.type.headline)),
        if (trailing != null) trailing!,
      ]);
}

/// AI hələ işə salınmayıb: izah + "Analiz et".
class AiPromptCard extends StatelessWidget {
  const AiPromptCard({super.key, required this.description, required this.onTap, this.error});
  final String description;
  final VoidCallback? onTap;
  final String? error;

  @override
  Widget build(BuildContext context) => Glass(
        color: context.palette.bg2,
        borderColor: fade(context.palette.green, .3),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const AiHeader(),
          const SizedBox(height: AppSpace.sm),
          Text(description, style: context.type.footnote),
          if (error != null) ...[
            const SizedBox(height: AppSpace.md),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.error_outline_rounded, size: AppSize.inlineIcon, color: context.palette.red),
              const SizedBox(width: AppSpace.sm),
              Expanded(child: Text(error!, style: context.type.footnote.copyWith(color: context.palette.red))),
            ]),
          ],
          const SizedBox(height: AppSpace.md),
          GradientButton(
            label: error == null ? 'Analiz et' : 'Yenidən cəhd et',
            icon: Icons.auto_awesome_rounded,
            height: AppSize.tap,
            onTap: onTap,
          ),
        ]),
      );
}

/// AI cavab verənə qədər skeleton.
class AiLoadingCard extends StatefulWidget {
  const AiLoadingCard({super.key, this.text = 'Şəkillərə və təsvirə baxır...'});
  final String text;

  @override
  State<AiLoadingCard> createState() => _AiLoadingCardState();
}

class _AiLoadingCardState extends State<AiLoadingCard> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: AppMotion.pulse);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
      _c.value = 1;
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  Widget _bar(double w, [double h = 12]) => FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: w,
        child: Container(
          height: h,
          margin: const EdgeInsets.only(bottom: AppSpace.control),
          decoration: BoxDecoration(color: context.palette.cardHi, borderRadius: BorderRadius.circular(AppRadius.xs)),
        ),
      );

  @override
  Widget build(BuildContext context) => Glass(
        color: context.palette.bg2,
        borderColor: fade(context.palette.green, .3),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AiHeader(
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
          Text(widget.text, style: context.type.caption),
        ]),
      );
}
