import 'package:flutter/material.dart';

extension FlipDesign on BuildContext {
  AppColors get palette => Theme.of(this).brightness == Brightness.dark
      ? AppColors.night : AppColors.day;
  AppText get type => AppText(palette);
  bool get largeType => MediaQuery.textScalerOf(this).scale(16) > 20;
}

@immutable
class AppColors {
  const AppColors._(this.dark);
  final bool dark;
  static const night = AppColors._(true);
  static const day = AppColors._(false);

  Color get bg1 => dark ? const Color(0xFF121615) : const Color(0xFFFAF9F6);
  Color get bg2 => dark ? const Color(0xFF171C19) : const Color(0xFFFFFFFF);
  Color get card => dark ? const Color(0xFF1B211F) : const Color(0xFFFFFFFF);
  Color get cardHi => dark ? const Color(0xFF242D28) : const Color(0xFFF0F1EC);
  Color get border => dark ? const Color(0xFF354039) : const Color(0xFFD9DFD9);
  Color get text => dark ? const Color(0xFFF0F2ED) : const Color(0xFF222728);
  Color get muted => dark ? const Color(0xFFB4BFB7) : const Color(0xFF535F58);
  Color get faint => dark ? const Color(0xFFA4B0A8) : const Color(0xFF626D65);
  Color get green => dark ? const Color(0xFFA8DFCB) : const Color(0xFF24766E);
  Color get primary => dark ? const Color(0xFFA8DFCB) : const Color(0xFF24766E);
  Color get onGreen => dark ? const Color(0xFF071C17) : const Color(0xFFFFFFFF);
  Color get orange => dark ? const Color(0xFFFFCC84) : const Color(0xFF8A4900);
  Color get red => dark ? const Color(0xFFFF898F) : const Color(0xFFB42135);
  Color get blue => dark ? const Color(0xFFABC8F6) : const Color(0xFF305994);
  Color get violet => dark ? const Color(0xFFCEBEFA) : const Color(0xFF62459B);
  Color get pink => dark ? const Color(0xFFF6B9D1) : const Color(0xFF973366);
  Color get accentSurface => dark ? const Color(0xFF20372D) : const Color(0xFFE4F0E8);
  Color get cyan => green;
  Color get green2 => green;
  static const marker = Color(0xFFFACC15);
  static const scrim = Colors.black54;
  static const photo = Colors.black;
  static const onPhoto = Colors.white;
  static const whatsapp = Color(0xFF25D366);
  static const telegram = Color(0xFF229ED9);
}

abstract final class AppFont {
  static const caption = 12.0;
  static const footnote = 13.0;
  static const callout = 14.0;
  static const label = 15.0;
  static const body = 16.0;
  static const headline = 17.0;
  static const subtitle = 20.0;
  static const title = 24.0;
  static const largeTitle = 30.0;
  static const display = 32.0;
  static const leading = 1.4;
}

abstract final class AppSize {
  static const listingAspect = 1.65;
  static const feedWidth = 600.0;
  static const dot = 8.0;
  static const smallIcon = 14.0;
  static const inlineIcon = 16.0;
  static const compactIcon = 18.0;
  static const navIcon = 22.0;
  static const largeIcon = 24.0;
  static const brand = 28.0;
  static const handle = 36.0;
  static const illustration = 36.0;
  static const marker = 40.0;
  static const badge = 44.0;
  static const lock = 56.0;
  static const chart = 64.0;
  static const compareImage = 92.0;
  static const keyColumn = 128.0;
  static const map = 170.0;
  static const filterPair = 205.0;
  static const advice = 260.0;
  static const inspection = 320.0;
  static const stroke = 1.5;
  static const tap = 48.0;
  static const icon = 20.0;
  static const thumb = 82.0;
  static const avatar = 54.0;
  static const action = 52.0;
  static const line = .7;
}

abstract final class AppMotion {
  static const page = Duration(milliseconds: 350);
  static const pulse = Duration(milliseconds: 900);
  static const press = Duration(milliseconds: 110);
  static const toggle = Duration(milliseconds: 160);
  static const appear = Duration(milliseconds: 200);
  static Duration of(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}

abstract final class AppRadius {
  static const indicator = 2.0;
  static const tiny = 4.0;
  static const xs = 8.0; // teqlər, nişanlar
  static const sm = 12.0; // çiplər, input-lar, kiçik düymələr
  static const md = 18.0; // kartlar, əsas düymə
  static const lg = 24.0; // bottom sheet, modal
}

class AppSpace {
  static const xxs = 2.0;
  static const compact = 6.0;
  static const control = 10.0;
  static const inset = 14.0;
  static const gutter = 20.0;
  static const section = 28.0;
  static const footer = 40.0;
  static const empty = 48.0;
  static const actions = 120.0;
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

@immutable
class AppText {
  const AppText(this.colors);
  final AppColors colors;
  static const tab = [FontFeature.tabularFigures()];

  TextStyle get largeTitle =>
      TextStyle(fontSize: AppFont.largeTitle, fontWeight: FontWeight.w700, letterSpacing: -.6, color: colors.text);
  TextStyle get title => TextStyle(fontSize: AppFont.title, fontWeight: FontWeight.w700, letterSpacing: -.3, color: colors.text);
  TextStyle get headline =>
      TextStyle(fontSize: AppFont.headline, fontWeight: FontWeight.w600, letterSpacing: -.2, color: colors.text);
  TextStyle get body => TextStyle(fontSize: AppFont.body, height: AppFont.leading, color: colors.text);
  TextStyle get callout => TextStyle(fontSize: AppFont.callout, color: colors.text);
  TextStyle get footnote => TextStyle(fontSize: AppFont.footnote, color: colors.muted);
  TextStyle get caption => TextStyle(fontSize: AppFont.caption, color: colors.muted);
  TextStyle get overline =>
      TextStyle(fontSize: AppFont.caption, fontWeight: FontWeight.w600, letterSpacing: .8, color: colors.muted);

  /// Böyük qiymət (məs. MAX BID)
  TextStyle get priceXL => TextStyle(
      fontSize: AppFont.display, fontWeight: FontWeight.w700, letterSpacing: -1, fontFeatures: tab, color: colors.text);
  TextStyle get priceL => TextStyle(
      fontSize: AppFont.subtitle, fontWeight: FontWeight.w700, letterSpacing: -.5, fontFeatures: tab, color: colors.text);
  TextStyle get priceM => TextStyle(
      fontSize: AppFont.body, fontWeight: FontWeight.w700, letterSpacing: -.2, fontFeatures: tab, color: colors.text);
}
