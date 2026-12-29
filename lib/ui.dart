/// Shared widgets. The active palette is read from the nearest Material theme.
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'design/tokens.dart';
export 'design/tokens.dart';
export 'design/appearance.dart';

/// Rəngə şəffaflıq (bütün Flutter versiyalarında işləyir).
Color fade(Color c, double opacity) => c.withAlpha((opacity.clamp(0, 1) * 255).round());

// ───────────────────────── Tema ─────────────────────────

ThemeData buildTheme(AppColors colors) {
  final type = AppText(colors);
  final scheme = ColorScheme.fromSeed(
    seedColor: colors.green,
    brightness: colors.dark ? Brightness.dark : Brightness.light,
  ).copyWith(
    primary: colors.green, onPrimary: colors.onGreen,
    secondary: colors.green, onSecondary: colors.onGreen,
    surface: colors.bg2, onSurface: colors.text,
    onSurfaceVariant: colors.muted, error: colors.red, outline: colors.border,
    surfaceContainerHighest: colors.cardHi,
  );
  final base = ThemeData(
    useMaterial3: true,
    brightness: scheme.brightness,
    colorScheme: scheme,
    cupertinoOverrideTheme: CupertinoThemeData(brightness: scheme.brightness),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
  );
  OutlineInputBorder ob(Color c, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        borderSide: BorderSide(color: c, width: w),
      );
  return base.copyWith(
    scaffoldBackgroundColor: colors.bg1,
    canvasColor: colors.bg2,
    dividerColor: colors.border,
    dividerTheme: DividerThemeData(color: colors.border, thickness: .6, space: 1),
    textTheme: base.textTheme.apply(bodyColor: colors.text, displayColor: colors.text),
    iconTheme: IconThemeData(color: colors.muted, size: AppSize.icon),
    appBarTheme: AppBarTheme(
      backgroundColor: colors.bg1,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      foregroundColor: colors.text,
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.android: CupertinoPageTransitionsBuilder(),
    }),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: colors.cardHi,
      elevation: 0,
      contentTextStyle: type.callout,
      actionTextColor: colors.green,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        side: BorderSide(color: colors.border),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.bg2,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.bg2,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: colors.border),
      ),
      titleTextStyle: type.headline,
      contentTextStyle: type.body,
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: colors.green,
        textStyle: base.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600, fontSize: AppFont.label),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: colors.green,
      linearTrackColor: colors.border,
      circularTrackColor: Colors.transparent,
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? colors.green : null),
      checkColor: WidgetStateProperty.all(colors.onGreen),
      side: BorderSide(color: colors.faint, width: AppSize.stroke),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.tiny)),
    ),
    listTileTheme: ListTileThemeData(iconColor: colors.muted, textColor: colors.text),
    sliderTheme: base.sliderTheme.copyWith(
      activeTrackColor: colors.green,
      thumbColor: colors.text,
      inactiveTrackColor: colors.border,
      overlayColor: fade(colors.green, .12),
      trackHeight: 4,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.all(AppColors.onPhoto),
      trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? colors.green : colors.border),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.card,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.inset, vertical: AppSpace.inset),
      hintStyle: TextStyle(color: colors.faint),
      labelStyle: TextStyle(color: colors.muted),
      floatingLabelStyle: TextStyle(color: colors.green),
      prefixIconColor: colors.muted,
      suffixIconColor: colors.muted,
      border: ob(colors.border),
      enabledBorder: ob(colors.border),
      focusedBorder: ob(colors.green, 1.2),
      errorBorder: ob(colors.red),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: colors.green,
      selectionColor: fade(colors.green, .3),
      selectionHandleColor: colors.green,
    ),
  );
}

// ───────────────────────── Fon ─────────────────────────

/// Əvvəllər hərəkətli aurora idi; indi sakit düz fon (performans üçün də yaxşıdır).
class AuroraBackground extends StatelessWidget {
  const AuroraBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(color: context.palette.bg1, child: child);
}

// ───────────────────────── Kart ─────────────────────────

/// Standart kart: düz fon, incə sərhəd, kölgəsiz.
/// [glow] artıq parıltı deyil — sərhədi funksional rəngə boyayır (məs. risk = qırmızı).
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpace.lg),
    this.radius = AppRadius.md,
    this.blur = false,
    this.borderColor,
    this.glow,
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final bool blur; // köhnə API — istifadə olunmur
  final Color? borderColor;
  final Color? glow;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final r = radius > AppRadius.md ? AppRadius.md : radius;
    final edge = borderColor ?? (glow != null ? fade(glow!, .45) : context.palette.border);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? context.palette.card,
        borderRadius: BorderRadius.circular(r),
        border: Border.all(color: edge, width: .8),
      ),
      child: child,
    );
  }
}

/// [Glass] üçün aydın ad.
typedef AppCard = Glass;

// ───────────────────────── Basma reaksiyası ─────────────────────────

/// Əvvəl 3D əyilmə idi; indi yüngül sıxılma + haptik.
class Tilt3D extends StatefulWidget {
  const Tilt3D({super.key, required this.child, this.onTap, this.maxAngle = 0});
  final Widget child;
  final VoidCallback? onTap;
  final double maxAngle; // köhnə API

  @override
  State<Tilt3D> createState() => _Tilt3DState();
}

class _Tilt3DState extends State<Tilt3D> {
  bool _down = false;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) {
          setState(() => _down = false);
          if (widget.onTap != null) {
            HapticFeedback.selectionClick();
            widget.onTap!();
          }
        },
        child: AnimatedScale(
          scale: _down ? .985 : 1,
          duration: AppMotion.of(context, AppMotion.press),
          curve: Curves.easeOut,
          child: AnimatedOpacity(
            opacity: _down ? .85 : 1,
            duration: AppMotion.of(context, AppMotion.press),
            child: widget.child,
          ),
        ),
      );
}

// ───────────────────────── Giriş animasiyası ─────────────────────────

/// Qısa, sakit görünmə: 220 ms, 6 px yuxarı.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({super.key, required this.child, this.delay = Duration.zero, this.offset = 6});
  final Widget child;
  final Duration delay;
  final double offset;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: AppMotion.appear);
  late final Animation<double> _a = CurvedAnimation(parent: _c, curve: Curves.easeOut);

  @override
  void initState() {
    super.initState();
    const cap = Duration(milliseconds: 160);
    final d = widget.delay > cap ? cap : widget.delay;
    if (d == Duration.zero) {
      _c.forward();
    } else {
      Future.delayed(d, () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MediaQuery.disableAnimationsOf(context) ? widget.child : AnimatedBuilder(
        animation: _a,
        child: widget.child,
        builder: (context, child) => Opacity(
          opacity: _a.value,
          child: Transform.translate(offset: Offset(0, (1 - _a.value) * widget.offset), child: child),
        ),
      );
}

// ───────────────────────── Düymələr ─────────────────────────

/// Əsas düymə (primary). Düz yaşıl, parıltısız. [secondary] = kart fonu + sərhəd.
class GradientButton extends StatelessWidget {
  const GradientButton({
    super.key, required this.label, required this.icon,
    this.onTap, this.loading = false, this.gradient,
    this.height = AppSize.action, this.secondary = false,
  });
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool loading;
  final Gradient? gradient;
  final double height;
  final bool secondary;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final foreground = secondary ? c.text : c.onGreen;
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: secondary ? c.card : c.primary,
        foregroundColor: foreground,
        disabledBackgroundColor: c.cardHi,
        disabledForegroundColor: c.muted,
        side: secondary ? BorderSide(color: c.border) : null,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
        minimumSize: Size(double.infinity, height < AppSize.tap ? AppSize.tap : height),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.md),
      ),
      onPressed: loading || onTap == null ? null : () {
        HapticFeedback.lightImpact();
        onTap!();
      },
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        if (loading) const LoadingMark() else Icon(icon, size: AppSize.icon),
        const SizedBox(width: AppSpace.sm),
        Flexible(child: Text(label, textAlign: TextAlign.center,
            style: context.type.body.copyWith(
              color: loading || onTap == null ? c.muted : foreground, fontWeight: FontWeight.w600))),
      ]),
    );
  }
}

/// Static skeletons keep long lists inexpensive to paint.
class Skeleton extends StatelessWidget {
  const Skeleton({super.key, this.width, this.height = AppSpace.md});
  final double? width;
  final double height;
  @override
  Widget build(BuildContext context) => Container(
    width: width, height: height,
    decoration: BoxDecoration(
      color: context.palette.cardHi, borderRadius: BorderRadius.circular(AppRadius.sm),
    ),
  );
}

class LoadingMark extends StatelessWidget {
  const LoadingMark({super.key});
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Yüklənir',
    child: Icon(Icons.more_horiz_rounded, size: AppSize.icon, color: context.palette.muted),
  );
}

class LoadingRows extends StatelessWidget {
  const LoadingRows({super.key, this.label = 'Yüklənir', this.count = 3});
  final String label;
  final int count;
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true, label: label,
    child: ExcludeSemantics(child: Column(mainAxisSize: MainAxisSize.min, children: [
      for (var i=0; i<count; i++)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
          child: Row(children: [
            const Skeleton(height: AppSize.avatar, width: AppSize.avatar),
            const SizedBox(width: AppSpace.md),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FractionallySizedBox(widthFactor: i.isEven ? .72 : .58, child: const Skeleton()),
              const SizedBox(height: AppSpace.sm),
              const FractionallySizedBox(widthFactor: .4, child: Skeleton()),
            ])),
          ]),
        ),
    ])),
  );
}

class PageSkeleton extends StatelessWidget {
  const PageSkeleton({super.key});
  @override
  Widget build(BuildContext context) => const Scaffold(
    body: SafeArea(child: Padding(padding: EdgeInsets.all(AppSpace.lg), child: LoadingRows(count: 4))),
  );
}

// ───────────────────────── Seçim çipi ─────────────────────────

class GlowChip extends StatelessWidget {
  const GlowChip({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        child: GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: AnimatedContainer(
            constraints: const BoxConstraints(minHeight: AppSize.tap),
            duration: AppMotion.of(context, AppMotion.press),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.inset),
            decoration: BoxDecoration(
              color: selected ? fade(context.palette.green, .14) : context.palette.card,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: selected ? fade(context.palette.green, .6) : context.palette.border, width: .8),
            ),
            child: Text(label,
                style: TextStyle(
                  fontSize: AppFont.callout,
                  color: selected ? context.palette.green : context.palette.text,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                )),
          ),
        ),
      );
}

// ───────────────────────── Brend nişanları ─────────────────────────

/// Əvvəl fırlanan 3D telefon idi. İndi sakit nişan; [spinning] = yüklənir.
class Phone3D extends StatelessWidget {
  const Phone3D({super.key, this.size = 110, this.spinning = false});
  final double size;
  final bool spinning;

  @override
  Widget build(BuildContext context) {
    final s = size * .5;
    return Container(
      width: s,
      height: s,
      decoration: BoxDecoration(
        color: context.palette.card,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: context.palette.border),
      ),
      child: Center(
        child: spinning
            ? SizedBox(width: s * .36, height: s * .36, child: const LoadingMark())
            : Icon(Icons.phone_iphone_rounded, size: s * .5, color: context.palette.green),
      ),
    );
  }
}

/// Tətbiqin loqosu: yaşıl kvadrat içində flip işarəsi.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 28});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: context.palette.primary, borderRadius: BorderRadius.circular(size * .28)),
        child: Icon(Icons.swap_vert_rounded, size: size * .66, color: context.palette.onGreen),
      );
}

// ───────────────────────── Saxla düyməsi ─────────────────────────

class HeartButton extends StatelessWidget {
  const HeartButton({super.key, required this.saved, required this.onTap, this.size = 22});
  final bool saved;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
      button: true, selected: saved, label: saved ? 'Saxlanılıb' : 'Saxla',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        child: Padding(
          padding: EdgeInsets.all((AppSize.tap - size) / 2),
          child: AnimatedSwitcher(
            duration: AppMotion.of(context, AppMotion.press),
            transitionBuilder: (c, a) => ScaleTransition(scale: Tween(begin: .8, end: 1.0).animate(a), child: c),
            child: Icon(
              saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              key: ValueKey(saved),
              size: size,
              color: saved ? context.palette.green : context.palette.muted,
            ),
          ),
        ),
      ));
}

// ───────────────────────── Mətn və nişanlar ─────────────────────────

/// Köhnə ad. Gradient yoxdur — düz mətn, rəqəmlər tabular.
class GradientText extends StatelessWidget {
  const GradientText(this.text, {super.key, required this.style, this.gradient, this.color});
  final String text;
  final TextStyle style;
  final Gradient? gradient; // köhnə API
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: style.copyWith(
          color: color ?? (style.color == null || style.color == AppColors.onPhoto ? context.palette.text : style.color),
          fontWeight: style.fontWeight == FontWeight.w900 ? FontWeight.w700 : style.fontWeight,
          letterSpacing: style.letterSpacing ?? -.3,
          fontFeatures: AppText.tab,
        ),
      );
}

/// Kiçik teq. Yalnız funksional rənglər (yaşıl/qırmızı/sarı) rəngli görünür.
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, required this.color, this.icon});
  final String text;
  final Color color;
  final IconData? icon;

  static bool _semantic(BuildContext context, Color c) => c == context.palette.green || c == context.palette.red || c == context.palette.orange;

  @override
  Widget build(BuildContext context) {
    final sem = _semantic(context, color);
    final fg = sem ? color : context.palette.muted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
      decoration: BoxDecoration(
        color: sem ? fade(color, .12) : fade(context.palette.text, .05),
        borderRadius: BorderRadius.circular(AppRadius.xs),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: AppSize.smallIcon, color: fg), const SizedBox(width: AppSpace.xs)],
        Flexible(
          child: Text(text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: AppFont.caption, color: fg, fontWeight: FontWeight.w500, fontFeatures: AppText.tab)),
        ),
      ]),
    );
  }
}

/// Bazardan fərq nişanı: −18% (yaşıl = ucuz), +6% (qırmızı = baha).
class DiscountBadge extends StatelessWidget {
  const DiscountBadge(this.discount, {super.key, this.big = false});
  final double discount;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final good = discount > 0;
    final c = good ? context.palette.green : context.palette.red;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: big ? AppSpace.control : AppSpace.compact, vertical: AppSpace.xs),
      decoration: BoxDecoration(color: fade(c, .14), borderRadius: BorderRadius.circular(AppRadius.xs)),
      child: Text(
        discount >= .995 && discount < 1 ? '>99%' : '${good ? '−' : '+'}${(discount.abs() * 100).round()}%',
        style: TextStyle(color: c, fontWeight: FontWeight.w700, fontSize: big ? 15 : 12, fontFeatures: AppText.tab),
      ),
    );
  }
}

// ───────────────────────── Ümumi komponentlər ─────────────────────────

/// Bölmə başlığı: "BAZAR MƏLUMATLARI" + istəyə görə sağda əməliyyat.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title,
      {super.key, this.trailing, this.padding = const EdgeInsets.fromLTRB(AppSpace.xs, AppSpace.gutter, AppSpace.xs, AppSpace.sm)});
  final String title;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Padding(
        padding: padding,
        child: Row(children: [
          Expanded(child: Text(title, style: context.type.headline)),
          if (trailing != null) trailing!,
        ]),
      );
}

/// Ekran başlığı (iOS large title üslubu).
class ScreenTitle extends StatelessWidget {
  const ScreenTitle(this.title, {super.key, this.subtitle, this.leading, this.trailing});
  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.sm),
        child: Row(children: [
          if (leading != null) ...[leading!, const SizedBox(width: AppSpace.md)],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: context.type.largeTitle),
              if (subtitle != null) ...[
                const SizedBox(height: AppSpace.xxs),
                Text(subtitle!, style: context.type.footnote),
              ],
            ]),
          ),
          if (trailing != null) trailing!,
        ]),
      );
}

/// Göstərici xanası: kiçik ad + böyük rəqəm (+ istəyə görə izah).
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, this.hint, this.color, this.icon});
  final String label;
  final String value;
  final String? hint;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Glass(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            if (icon != null) ...[Icon(icon, size: AppSize.smallIcon, color: context.palette.muted), const SizedBox(width: AppSpace.compact)],
            Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.type.caption)),
          ]),
          const SizedBox(height: AppSpace.compact),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: context.type.priceM.copyWith(color: color ?? context.palette.text)),
          ),
          if (hint != null) ...[
            const SizedBox(height: AppSpace.xxs),
            Text(hint!, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.type.caption),
          ],
        ]),
      );
}

/// Bölmə daxilində qısa keçid: Saxlanılan / Baxılan / Müqayisə.
class ShortcutTile extends StatelessWidget {
  const ShortcutTile({super.key, required this.icon, required this.label, required this.count, required this.onTap});
  final IconData icon;
  final String label;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: '$label, $count',
        child: Tilt3D(
          onTap: onTap,
          child: Glass(
            padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.md, AppSpace.control),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(icon, size: AppSize.compactIcon, color: count > 0 ? context.palette.green : context.palette.muted),
                const Spacer(),
                Text('$count',
                    style: context.type.headline.copyWith(
                      fontFeatures: AppText.tab,
                      color: count > 0 ? context.palette.text : context.palette.faint,
                    )),
              ]),
              const SizedBox(height: AppSpace.compact),
              Text(label, style: context.type.footnote),
            ]),
          ),
        ),
      );
}

/// Açar–dəyər sətri (cədvəl üslubu).
class KeyValueRow extends StatelessWidget {
  const KeyValueRow(this.label, this.value, {super.key, this.color, this.bold = false});
  final String label;
  final String value;
  final Color? color;
  final bool bold;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(label, style: context.type.callout.copyWith(color: context.palette.muted))),
          const SizedBox(width: AppSpace.md),
          Expanded(child: Text(value,
              textAlign: TextAlign.end,
              style: context.type.callout.copyWith(
                color: color ?? context.palette.text,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                fontFeatures: AppText.tab,
              ))),
        ]),
      );
}

/// Boş vəziyyət.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.message, this.action});
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.empty, horizontal: AppSpace.xl),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: AppSize.illustration, color: context.palette.faint),
          const SizedBox(height: AppSpace.md),
          Text(title, textAlign: TextAlign.center, style: context.type.headline),
          if (message != null) ...[
            const SizedBox(height: AppSpace.compact),
            Text(message!, textAlign: TextAlign.center, style: context.type.footnote),
          ],
          if (action != null) ...[const SizedBox(height: AppSpace.lg), action!],
        ]),
      );
}

/// Xəta vəziyyəti — yenidən cəhd düyməsi ilə.
class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Glass(
        borderColor: fade(context.palette.orange, .4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
          Icon(Icons.error_outline_rounded, color: context.palette.orange, size: AppSize.icon),
          const SizedBox(width: AppSpace.md),
          Expanded(child: Text(message, style: context.type.callout)),
          ]),
          if (onRetry != null) TextButton(onPressed: onRetry, child: const Text('Yenidən')),
        ]),
      );
}

/// Ayarlar üslubunda qruplaşdırılmış siyahı.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, this.title, required this.children, this.footer});
  final String? title;
  final List<Widget> children;
  final String? footer;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (title != null) SectionHeader(title!),
        Glass(
          padding: EdgeInsets.zero,
          child: Column(children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const Divider(indent: AppSpace.lg),
              children[i],
            ],
          ]),
        ),
        if (footer != null)
          Padding(padding: const EdgeInsets.fromLTRB(AppSpace.xs, AppSpace.compact, AppSpace.xs, 0), child: Text(footer!, style: context.type.caption)),
      ]);
}

// ───────────────────────── Keçid və şəkil ─────────────────────────

/// iOS üslubunda səhifə keçidi (kənardan sürüşdürüb geri qayıtmaq işləyir).
Route<T> fadeScaleRoute<T>(Widget page) => CupertinoPageRoute<T>(builder: (_) => page);

/// Şəkil, yer tutucusu ilə.
Widget netImage(String? url, {BoxFit fit = BoxFit.cover}) {
  Widget ph(IconData i) => Builder(builder: (context) =>
      ColoredBox(color: context.palette.bg2, child: Center(child: Icon(i, color: context.palette.faint, size: AppSize.navIcon))));
  if (url == null || url.isEmpty) return ph(Icons.image_outlined);
  return Image.network(
    url,
    fit: fit,
    gaplessPlayback: true,
    loadingBuilder: (c, child, p) =>
        p == null ? child : Stack(fit: StackFit.expand, children: [ph(Icons.image_outlined), child]),
    errorBuilder: (_, __, ___) => ph(Icons.broken_image_outlined),
  );
}
