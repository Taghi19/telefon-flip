/// Telefon Flip dizayn sistemi.
///
/// Premium dark · fintech · marketplace. Əsas qaydalar:
///  • Rəng funksional məna daşıyır: yaşıl = qazanc/müsbət, qırmızı = risk/mənfi,
///    sarı = xəbərdarlıq. Qalan hər şey neytral tonlardadır.
///  • Gradient, neon, parıltı və kölgə yoxdur. Kartlar düz fon + incə sərhəddir.
///  • Radiuslar sabitdir ([AppRadius]); boşluqlar 4-lük şəbəkədədir ([AppSpace]).
///  • Rəqəmlər sabit enli (tabular) göstərilir ki, qiymətlər "atılmasın".
///
/// Köhnə komponent adları (Glass, GradientButton, GlowChip, ...) API uyğunluğu
/// üçün saxlanılıb — ekranlar dəyişmədən yeni görünüşə keçir.
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// ───────────────────────── Tokenlər ─────────────────────────

class AppColors {
  // Səthlər
  static const bg1 = Color(0xFF101312); // əsas fon
  static const bg2 = Color(0xFF171C19); // ikinci fon, panellər, sheet-lər
  static const card = Color(0xFF1D2420); // kart fonu
  static const cardHi = Color(0xFF242C27); // basılı / seçilmiş kart
  static const border = Color(0xFF303A34); // sərhəd, ayırıcı

  // Mətn
  static const text = Color(0xFFF5F7F5);
  static const muted = Color(0xFF929B95);
  static const faint = Color(0xFF5F6963);

  // Funksional
  static const green = Color(0xFF19C784); // brend, qazanc, müsbət
  static const green2 = Color(0xFF0FA968);
  static const orange = Color(0xFFF0B44D); // xəbərdarlıq
  static const red = Color(0xFFEF6464); // risk, mənfi

  // Köhnə dekorativ adlar → sakit neytral tonlar (ayrıca məna daşımır)
  static const blue = Color(0xFF9DB0BC);
  static const cyan = green;
  static const violet = Color(0xFFB4BCB7);
  static const pink = Color(0xFFC9D1CC);

  /// Yalnız köhnə API üçün — demək olar ki, düz yaşıl.
  static const accent = LinearGradient(
    colors: [green, green2],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  /// Yaşıl fon üstündə mətn
  static const onGreen = Color(0xFF07130D);
}

class AppRadius {
  static const xs = 6.0; // teqlər, nişanlar
  static const sm = 10.0; // çiplər, input-lar, kiçik düymələr
  static const md = 14.0; // kartlar, əsas düymə
  static const lg = 20.0; // bottom sheet, modal
}

class AppSpace {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

class AppText {
  static const tab = [FontFeature.tabularFigures()];

  static const largeTitle =
      TextStyle(fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -.6, color: AppColors.text);
  static const title = TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -.3, color: AppColors.text);
  static const headline =
      TextStyle(fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: -.2, color: AppColors.text);
  static const body = TextStyle(fontSize: 15, height: 1.4, color: AppColors.text);
  static const callout = TextStyle(fontSize: 14, color: AppColors.text);
  static const footnote = TextStyle(fontSize: 13, color: AppColors.muted);
  static const caption = TextStyle(fontSize: 12, color: AppColors.muted);
  static const overline =
      TextStyle(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: .8, color: AppColors.muted);

  /// Böyük qiymət (məs. MAX BID)
  static const priceXL = TextStyle(
      fontSize: 40, fontWeight: FontWeight.w700, letterSpacing: -1, fontFeatures: tab, color: AppColors.text);
  static const priceL = TextStyle(
      fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: -.5, fontFeatures: tab, color: AppColors.text);
  static const priceM = TextStyle(
      fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -.2, fontFeatures: tab, color: AppColors.text);
}

/// Rəngə şəffaflıq (bütün Flutter versiyalarında işləyir).
Color fade(Color c, double opacity) => c.withAlpha((opacity.clamp(0, 1) * 255).round());

// ───────────────────────── Tema ─────────────────────────

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.green,
      onPrimary: AppColors.onGreen,
      secondary: AppColors.green,
      onSecondary: AppColors.onGreen,
      surface: AppColors.bg2,
      onSurface: AppColors.text,
      error: AppColors.red,
      outline: AppColors.border,
    ),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
  );
  OutlineInputBorder ob(Color c, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        borderSide: BorderSide(color: c, width: w),
      );
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.bg1,
    canvasColor: AppColors.bg2,
    dividerColor: AppColors.border,
    dividerTheme: const DividerThemeData(color: AppColors.border, thickness: .6, space: 1),
    textTheme: base.textTheme.apply(bodyColor: AppColors.text, displayColor: AppColors.text),
    iconTheme: const IconThemeData(color: AppColors.muted, size: 20),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.bg1,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      foregroundColor: AppColors.text,
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.android: CupertinoPageTransitionsBuilder(),
    }),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.cardHi,
      elevation: 0,
      contentTextStyle: AppText.callout,
      actionTextColor: AppColors.green,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        side: const BorderSide(color: AppColors.border),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.bg2,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.bg2,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: const BorderSide(color: AppColors.border),
      ),
      titleTextStyle: AppText.headline,
      contentTextStyle: AppText.body,
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.green,
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.green,
      linearTrackColor: AppColors.border,
      circularTrackColor: Colors.transparent,
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.green : null),
      checkColor: WidgetStateProperty.all(AppColors.onGreen),
      side: const BorderSide(color: AppColors.faint, width: 1.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
    ),
    listTileTheme: const ListTileThemeData(iconColor: AppColors.muted, textColor: AppColors.text),
    sliderTheme: base.sliderTheme.copyWith(
      activeTrackColor: AppColors.green,
      thumbColor: AppColors.text,
      inactiveTrackColor: AppColors.border,
      overlayColor: fade(AppColors.green, .12),
      trackHeight: 4,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.all(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? AppColors.green : AppColors.border),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.card,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      hintStyle: const TextStyle(color: AppColors.faint),
      labelStyle: const TextStyle(color: AppColors.muted),
      floatingLabelStyle: const TextStyle(color: AppColors.green),
      prefixIconColor: AppColors.muted,
      suffixIconColor: AppColors.muted,
      border: ob(AppColors.border),
      enabledBorder: ob(AppColors.border),
      focusedBorder: ob(AppColors.green, 1.2),
      errorBorder: ob(AppColors.red),
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: AppColors.green,
      selectionColor: Color(0x5519C784),
      selectionHandleColor: AppColors.green,
    ),
  );
}

// ───────────────────────── Fon ─────────────────────────

/// Əvvəllər hərəkətli aurora idi; indi sakit düz fon (performans üçün də yaxşıdır).
class AuroraBackground extends StatelessWidget {
  const AuroraBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(color: AppColors.bg1, child: child);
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
    final edge = borderColor ?? (glow != null ? fade(glow!, .45) : AppColors.border);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? AppColors.card,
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
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: AnimatedOpacity(
            opacity: _down ? .85 : 1,
            duration: const Duration(milliseconds: 120),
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
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 220));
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
  Widget build(BuildContext context) => AnimatedBuilder(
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
class GradientButton extends StatefulWidget {
  const GradientButton({
    super.key,
    required this.label,
    required this.icon,
    this.onTap,
    this.loading = false,
    this.gradient = AppColors.accent,
    this.height = 52,
    this.secondary = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool loading;
  final Gradient gradient; // köhnə API — rəngi müəyyən etmir
  final double height;
  final bool secondary;

  @override
  State<GradientButton> createState() => _GradientButtonState();
}

class _GradientButtonState extends State<GradientButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null && !widget.loading;
    final sec = widget.secondary;
    final active = enabled || widget.loading;
    final bg = sec ? AppColors.card : (active ? AppColors.green : AppColors.border);
    final fg = sec ? AppColors.text : (active ? AppColors.onGreen : AppColors.muted);
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: enabled
            ? (_) {
                setState(() => _down = false);
                HapticFeedback.lightImpact();
                widget.onTap!();
              }
            : null,
        child: AnimatedOpacity(
          opacity: _down ? .8 : 1,
          duration: const Duration(milliseconds: 100),
          child: Container(
            height: widget.height,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: sec ? Border.all(color: AppColors.border) : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.loading)
                  SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: fg))
                else
                  Icon(widget.icon, color: fg, size: 20),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: fg, fontWeight: FontWeight.w600, fontSize: 16, letterSpacing: -.1)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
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
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: selected ? fade(AppColors.green, .14) : AppColors.card,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: selected ? fade(AppColors.green, .6) : AppColors.border, width: .8),
            ),
            child: Text(label,
                style: TextStyle(
                  fontSize: 14,
                  color: selected ? AppColors.green : AppColors.text,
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
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Center(
        child: spinning
            ? SizedBox(width: s * .36, height: s * .36, child: const CircularProgressIndicator(strokeWidth: 2))
            : Icon(Icons.phone_iphone_rounded, size: s * .5, color: AppColors.green),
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
        decoration: BoxDecoration(color: AppColors.green, borderRadius: BorderRadius.circular(size * .28)),
        child: Icon(Icons.swap_vert_rounded, size: size * .66, color: AppColors.onGreen),
      );
}

// ───────────────────────── Saxla düyməsi ─────────────────────────

class HeartButton extends StatelessWidget {
  const HeartButton({super.key, required this.saved, required this.onTap, this.size = 22});
  final bool saved;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 150),
            transitionBuilder: (c, a) => ScaleTransition(scale: Tween(begin: .8, end: 1.0).animate(a), child: c),
            child: Icon(
              saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              key: ValueKey(saved),
              size: size,
              color: saved ? AppColors.green : AppColors.muted,
            ),
          ),
        ),
      );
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
          color: color ?? (style.color == null || style.color == Colors.white ? AppColors.text : style.color),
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

  static bool _semantic(Color c) => c == AppColors.green || c == AppColors.red || c == AppColors.orange;

  @override
  Widget build(BuildContext context) {
    final sem = _semantic(color);
    final fg = sem ? color : AppColors.muted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: sem ? fade(color, .12) : fade(AppColors.text, .05),
        borderRadius: BorderRadius.circular(AppRadius.xs),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 12, color: fg), const SizedBox(width: 4)],
        Flexible(
          child: Text(text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: fg, fontWeight: FontWeight.w500, fontFeatures: AppText.tab)),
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
    final c = good ? AppColors.green : AppColors.red;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: big ? 10 : 6, vertical: big ? 5 : 3),
      decoration: BoxDecoration(color: fade(c, .14), borderRadius: BorderRadius.circular(AppRadius.xs)),
      child: Text(
        '${good ? '−' : '+'}${(discount.abs() * 100).round()}%',
        style: TextStyle(color: c, fontWeight: FontWeight.w700, fontSize: big ? 15 : 12, fontFeatures: AppText.tab),
      ),
    );
  }
}

// ───────────────────────── Ümumi komponentlər ─────────────────────────

/// Bölmə başlığı: "BAZAR MƏLUMATLARI" + istəyə görə sağda əməliyyat.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title,
      {super.key, this.trailing, this.padding = const EdgeInsets.fromLTRB(4, 20, 4, 8)});
  final String title;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Padding(
        padding: padding,
        child: Row(children: [
          Expanded(child: Text(title.toUpperCase(), style: AppText.overline)),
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
              Text(title, style: AppText.largeTitle),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(subtitle!, style: AppText.footnote),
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
            if (icon != null) ...[Icon(icon, size: 14, color: AppColors.muted), const SizedBox(width: 6)],
            Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption)),
          ]),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: AppText.priceM.copyWith(color: color ?? AppColors.text)),
          ),
          if (hint != null) ...[
            const SizedBox(height: 2),
            Text(hint!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.caption),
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
            padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.md, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(icon, size: 18, color: count > 0 ? AppColors.green : AppColors.muted),
                const Spacer(),
                Text('$count',
                    style: AppText.headline.copyWith(
                      fontFeatures: AppText.tab,
                      color: count > 0 ? AppColors.text : AppColors.faint,
                    )),
              ]),
              const SizedBox(height: 6),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnote),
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
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(label, style: AppText.callout.copyWith(color: AppColors.muted))),
          const SizedBox(width: AppSpace.md),
          Text(value,
              textAlign: TextAlign.right,
              style: AppText.callout.copyWith(
                color: color ?? AppColors.text,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                fontFeatures: AppText.tab,
              )),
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
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 36, color: AppColors.faint),
          const SizedBox(height: AppSpace.md),
          Text(title, textAlign: TextAlign.center, style: AppText.headline),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(message!, textAlign: TextAlign.center, style: AppText.footnote),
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
        borderColor: fade(AppColors.orange, .4),
        child: Row(children: [
          const Icon(Icons.error_outline_rounded, color: AppColors.orange, size: 20),
          const SizedBox(width: AppSpace.md),
          Expanded(child: Text(message, style: AppText.callout)),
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
          Padding(padding: const EdgeInsets.fromLTRB(4, 6, 4, 0), child: Text(footer!, style: AppText.caption)),
      ]);
}

// ───────────────────────── Keçid və şəkil ─────────────────────────

/// iOS üslubunda səhifə keçidi (kənardan sürüşdürüb geri qayıtmaq işləyir).
Route<T> fadeScaleRoute<T>(Widget page) => CupertinoPageRoute<T>(builder: (_) => page);

/// Şəkil, yer tutucusu ilə.
Widget netImage(String? url, {BoxFit fit = BoxFit.cover}) {
  Widget ph(IconData i) =>
      ColoredBox(color: AppColors.bg2, child: Center(child: Icon(i, color: AppColors.faint, size: 22)));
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
