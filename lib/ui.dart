/// Modern UI dəsti: aurora fon, şüşə kartlar, 3D əyilmə, animasiyalar.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppColors {
  static const bg1 = Color(0xFF060914);
  static const bg2 = Color(0xFF120A2A);
  static const blue = Color(0xFF3B82F6);
  static const violet = Color(0xFF8B5CF6);
  static const pink = Color(0xFFEC4899);
  static const cyan = Color(0xFF22D3EE);
  static const green = Color(0xFF22C55E);
  static const red = Color(0xFFEF4444);
  static const orange = Color(0xFFF59E0B);
  static const text = Color(0xFFF4F5FB);
  static const muted = Color(0xFF9AA3B8);

  static const accent = LinearGradient(
    colors: [blue, violet, pink],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

/// Rəngə şəffaflıq (bütün Flutter versiyalarında işləyir).
Color fade(Color c, double opacity) => c.withAlpha((opacity.clamp(0, 1) * 255).round());

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorSchemeSeed: AppColors.violet,
  );
  return base.copyWith(
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: AppColors.bg2,
    textTheme: base.textTheme.apply(bodyColor: AppColors.text, displayColor: AppColors.text),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      foregroundColor: AppColors.text,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xFF1E1B3A),
      contentTextStyle: const TextStyle(color: AppColors.text),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    sliderTheme: base.sliderTheme.copyWith(
      activeTrackColor: AppColors.violet,
      thumbColor: Colors.white,
      inactiveTrackColor: fade(Colors.white, .12),
      overlayColor: fade(AppColors.violet, .2),
      trackHeight: 5,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Colors.white : AppColors.muted),
      trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? AppColors.violet : fade(Colors.white, .1)),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: fade(Colors.white, .06),
      hintStyle: const TextStyle(color: AppColors.muted),
      labelStyle: const TextStyle(color: AppColors.muted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: fade(Colors.white, .1)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: fade(Colors.white, .1)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.violet, width: 1.6),
      ),
    ),
  );
}

// ───────────────────────── Aurora fon ─────────────────────────

class AuroraBackground extends StatefulWidget {
  const AuroraBackground({super.key, required this.child});
  final Widget child;

  @override
  State<AuroraBackground> createState() => _AuroraBackgroundState();
}

class _AuroraBackgroundState extends State<AuroraBackground> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 20))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _blob(Color color, double size) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [fade(color, .45), fade(color, 0)]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.bg1, AppColors.bg2, AppColors.bg1],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final t = _c.value * 2 * math.pi;
              final s = MediaQuery.sizeOf(context);
              return Stack(children: [
                Positioned(
                  left: -120 + 60 * math.sin(t),
                  top: -80 + 50 * math.cos(t),
                  child: _blob(AppColors.violet, s.width * 1.1),
                ),
                Positioned(
                  right: -160 + 70 * math.cos(t * 1.3),
                  top: s.height * .30 + 60 * math.sin(t * .8),
                  child: _blob(AppColors.blue, s.width * 1.0),
                ),
                Positioned(
                  left: -100 + 50 * math.sin(t * .7),
                  bottom: -140 + 60 * math.cos(t * 1.1),
                  child: _blob(AppColors.pink, s.width * .9),
                ),
              ]);
            },
          ),
        ),
        Positioned.fill(child: widget.child),
      ],
    );
  }
}

// ───────────────────────── Şüşə kart ─────────────────────────

class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 22,
    this.blur = false,
    this.borderColor,
    this.glow,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final bool blur;
  final Color? borderColor;
  final Color? glow;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          colors: [fade(Colors.white, .11), fade(Colors.white, .035)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: borderColor ?? fade(Colors.white, .12)),
      ),
      child: child,
    );
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(color: fade(Colors.black, .35), blurRadius: 24, offset: const Offset(0, 12)),
          if (glow != null) BoxShadow(color: fade(glow!, .35), blurRadius: 28, spreadRadius: -4),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: blur
            ? BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18), child: box)
            : box,
      ),
    );
  }
}

// ───────────────────────── 3D əyilmə ─────────────────────────

/// Barmaqla toxunanda kart barmağa doğru 3D əyilir, buraxanda geri qayıdır.
class Tilt3D extends StatefulWidget {
  const Tilt3D({super.key, required this.child, this.onTap, this.maxAngle = .14});
  final Widget child;
  final VoidCallback? onTap;
  final double maxAngle;

  @override
  State<Tilt3D> createState() => _Tilt3DState();
}

class _Tilt3DState extends State<Tilt3D> {
  double _rx = 0, _ry = 0;
  bool _down = false;

  void _update(Offset local, Size size) {
    final dx = (local.dx / size.width - .5) * 2;
    final dy = (local.dy / size.height - .5) * 2;
    setState(() {
      _ry = dx.clamp(-1, 1) * widget.maxAngle;
      _rx = -dy.clamp(-1, 1) * widget.maxAngle;
    });
  }

  void _reset() => setState(() {
        _rx = 0;
        _ry = 0;
        _down = false;
      });

  @override
  Widget build(BuildContext context) {
    final s = _down ? .965 : 1.0;
    final m = Matrix4.identity()
      ..setEntry(3, 2, .0012)
      ..rotateX(_rx)
      ..rotateY(_ry);
    m.multiply(Matrix4.diagonal3Values(s, s, 1));
    return LayoutBuilder(
      builder: (context, c) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) {
          _down = true;
          _update(d.localPosition, Size(c.maxWidth, c.maxHeight.isFinite ? c.maxHeight : 120));
        },
        onTapUp: (_) {
          _reset();
          if (widget.onTap != null) {
            HapticFeedback.lightImpact();
            widget.onTap!();
          }
        },
        onTapCancel: _reset,
        child: AnimatedContainer(
          duration: Duration(milliseconds: _down ? 120 : 420),
          curve: _down ? Curves.easeOut : Curves.elasticOut,
          transformAlignment: Alignment.center,
          transform: m,
          child: widget.child,
        ),
      ),
    );
  }
}

// ───────────────────────── Giriş animasiyası ─────────────────────────

class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({super.key, required this.child, this.delay = Duration.zero, this.offset = 28});
  final Widget child;
  final Duration delay;
  final double offset;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 650));
  late final Animation<double> _a = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);

  @override
  void initState() {
    super.initState();
    Future.delayed(widget.delay, () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _a,
      child: widget.child,
      builder: (context, child) {
        final v = _a.value;
        final m = Matrix4.translationValues(0, (1 - v) * widget.offset, 0)
          ..setEntry(3, 2, .001)
          ..rotateX((1 - v) * .35);
        return Opacity(
          opacity: v,
          child: Transform(alignment: Alignment.topCenter, transform: m, child: child),
        );
      },
    );
  }
}

// ───────────────────────── Gradient düymə ─────────────────────────

class GradientButton extends StatefulWidget {
  const GradientButton({
    super.key,
    required this.label,
    required this.icon,
    this.onTap,
    this.loading = false,
    this.gradient = AppColors.accent,
    this.height = 58,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool loading;
  final Gradient gradient;
  final double height;

  @override
  State<GradientButton> createState() => _GradientButtonState();
}

class _GradientButtonState extends State<GradientButton> with SingleTickerProviderStateMixin {
  late final AnimationController _shine =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..repeat();
  bool _down = false;

  @override
  void dispose() {
    _shine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null && !widget.loading;
    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapCancel: () => setState(() => _down = false),
      onTapUp: enabled
          ? (_) {
              setState(() => _down = false);
              HapticFeedback.mediumImpact();
              widget.onTap!();
            }
          : null,
      child: AnimatedScale(
        scale: _down ? .95 : 1,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        child: Container(
          height: widget.height,
          decoration: BoxDecoration(
            gradient: widget.gradient,
            borderRadius: BorderRadius.circular(widget.height / 2),
            boxShadow: [
              BoxShadow(color: fade(AppColors.violet, enabled ? .55 : .2), blurRadius: 26, offset: const Offset(0, 10)),
              BoxShadow(color: fade(AppColors.pink, enabled ? .30 : .1), blurRadius: 40, spreadRadius: -6),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(widget.height / 2),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Parıltı zolağı
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: _shine,
                    builder: (context, _) => FractionalTranslation(
                      translation: Offset(_shine.value * 3 - 1.5, 0),
                      child: Transform.rotate(
                        angle: .35,
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(colors: [
                              fade(Colors.white, 0),
                              fade(Colors.white, .28),
                              fade(Colors.white, 0),
                            ]),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.loading)
                      const SizedBox(
                          width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                    else
                      Icon(widget.icon, color: Colors.white),
                    const SizedBox(width: 10),
                    Text(widget.label,
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16, letterSpacing: .3)),
                  ],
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
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutBack,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          gradient: selected ? AppColors.accent : null,
          color: selected ? null : fade(Colors.white, .06),
          border: Border.all(color: selected ? Colors.transparent : fade(Colors.white, .12)),
          boxShadow: selected
              ? [BoxShadow(color: fade(AppColors.violet, .45), blurRadius: 16, offset: const Offset(0, 6))]
              : const [],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            child: selected
                ? const Padding(
                    padding: EdgeInsets.only(right: 6),
                    child: Icon(Icons.check_rounded, size: 16, color: Colors.white),
                  )
                : const SizedBox.shrink(),
          ),
          Text(label,
              style: TextStyle(
                color: selected ? Colors.white : AppColors.text,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              )),
        ]),
      ),
    );
  }
}

// ───────────────────────── 3D fırlanan telefon ─────────────────────────

class Phone3D extends StatefulWidget {
  const Phone3D({super.key, this.size = 110, this.spinning = false});
  final double size;
  final bool spinning;

  @override
  State<Phone3D> createState() => _Phone3DState();
}

class _Phone3DState extends State<Phone3D> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.size;
    final w = h * .52;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value * 2 * math.pi;
        final angle = widget.spinning ? _c.value * 2 * math.pi * 3 : math.sin(t) * .55;
        final back = math.cos(angle) < 0;
        final m = Matrix4.translationValues(0, math.sin(t * 2) * 5, 0)
          ..setEntry(3, 2, .0025)
          ..rotateY(angle)
          ..rotateX(.12 + math.cos(t) * .06);
        return Transform(
          alignment: Alignment.center,
          transform: m,
          child: Container(
            width: w,
            height: h,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(w * .26),
              gradient: back
                  ? const LinearGradient(
                      colors: [Color(0xFF3A3F55), Color(0xFF1B1E2C)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight)
                  : const LinearGradient(
                      colors: [AppColors.blue, AppColors.violet, AppColors.pink],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight),
              border: Border.all(color: fade(Colors.white, .35), width: 1.6),
              boxShadow: [
                BoxShadow(color: fade(AppColors.violet, .55), blurRadius: 34, offset: const Offset(0, 16)),
              ],
            ),
            child: back
                ? Align(
                    alignment: Alignment.topLeft,
                    child: Container(
                      margin: EdgeInsets.all(w * .1),
                      width: w * .42,
                      height: w * .42,
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F1220),
                        borderRadius: BorderRadius.circular(w * .12),
                        border: Border.all(color: fade(Colors.white, .2)),
                      ),
                      child: GridView.count(
                        crossAxisCount: 2,
                        padding: EdgeInsets.all(w * .04),
                        physics: const NeverScrollableScrollPhysics(),
                        children: List.generate(
                          3,
                          (_) => Container(
                            margin: EdgeInsets.all(w * .015),
                            decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF2B3047)),
                          ),
                        ),
                      ),
                    ),
                  )
                : Stack(children: [
                    Align(
                      alignment: const Alignment(0, -.88),
                      child: Container(
                        width: w * .34,
                        height: w * .09,
                        decoration: BoxDecoration(
                          color: Colors.black,
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    ),
                    Center(child: Icon(Icons.bolt_rounded, color: Colors.white, size: w * .45)),
                  ]),
          ),
        );
      },
    );
  }
}

// ───────────────────────── Ürək (saxla) düyməsi ─────────────────────────

class HeartButton extends StatefulWidget {
  const HeartButton({super.key, required this.saved, required this.onTap, this.size = 24});
  final bool saved;
  final VoidCallback onTap;
  final double size;

  @override
  State<HeartButton> createState() => _HeartButtonState();
}

class _HeartButtonState extends State<HeartButton> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 520));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.mediumImpact();
        _c.forward(from: 0);
        widget.onTap();
      },
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, child) {
            final v = _c.value;
            final scale = v == 0 ? 1.0 : 1 + math.sin(v * math.pi) * .45;
            return Transform.scale(scale: scale, child: child);
          },
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
            child: widget.saved
                ? ShaderMask(
                    key: const ValueKey(true),
                    shaderCallback: (r) => AppColors.accent.createShader(r),
                    child: Icon(Icons.favorite_rounded, size: widget.size, color: Colors.white),
                  )
                : Icon(Icons.favorite_border_rounded,
                    key: const ValueKey(false), size: widget.size, color: AppColors.muted),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── Kiçik köməkçilər ─────────────────────────

class GradientText extends StatelessWidget {
  const GradientText(this.text, {super.key, required this.style, this.gradient = AppColors.accent});
  final String text;
  final TextStyle style;
  final Gradient gradient;

  @override
  Widget build(BuildContext context) => ShaderMask(
        shaderCallback: (r) => gradient.createShader(Rect.fromLTWH(0, 0, r.width, r.height)),
        child: Text(text, style: style.copyWith(color: Colors.white)),
      );
}

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, required this.color, this.icon});
  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: fade(color, .16),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: fade(color, .35)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 12, color: color), const SizedBox(width: 4)],
          Text(text, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600)),
        ]),
      );
}

/// Qiymət endirimi nişanı — parlayan.
class DiscountBadge extends StatelessWidget {
  const DiscountBadge(this.discount, {super.key, this.big = false});
  final double discount;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final good = discount > 0;
    final c = good ? AppColors.green : AppColors.red;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: big ? 12 : 8, vertical: big ? 6 : 4),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [fade(c, .9), fade(c, .6)]),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: fade(c, .5), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Text(
        '${good ? '−' : '+'}${(discount.abs() * 100).round()}%',
        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: big ? 16 : 12),
      ),
    );
  }
}

Route<T> fadeScaleRoute<T>(Widget page) => PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 480),
      reverseTransitionDuration: const Duration(milliseconds: 360),
      pageBuilder: (_, __, ___) => AuroraBackground(child: page),
      transitionsBuilder: (_, a, __, child) {
        final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: c,
          child: ScaleTransition(scale: Tween(begin: .94, end: 1.0).animate(c), child: child),
        );
      },
    );

/// Kölgəli şəkil yer tutucusu.
Widget netImage(String? url, {BoxFit fit = BoxFit.cover}) {
  if (url == null || url.isEmpty) {
    return Container(
      color: fade(Colors.white, .05),
      child: const Icon(Icons.phone_iphone_rounded, color: AppColors.muted),
    );
  }
  return Image.network(
    url,
    fit: fit,
    loadingBuilder: (c, child, p) => p == null
        ? child
        : Container(color: fade(Colors.white, .05), child: const Center(child: _Dots())),
    errorBuilder: (_, __, ___) => Container(
      color: fade(Colors.white, .05),
      child: const Icon(Icons.broken_image_outlined, color: AppColors.muted),
    ),
  );
}

class _Dots extends StatefulWidget {
  const _Dots();
  @override
  State<_Dots> createState() => _DotsState();
}

class _DotsState extends State<_Dots> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final v = math.sin((_c.value * 2 * math.pi) - i * .8) * .5 + .5;
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 2),
              width: 6,
              height: 6,
              decoration: BoxDecoration(shape: BoxShape.circle, color: fade(Colors.white, .25 + v * .6)),
            );
          }),
        ),
      );
}
