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

  Color get bg1 => dark ? const Color(0xFF090A0B) : const Color(0xFFF8F8F7);
  Color get bg2 => dark ? const Color(0xFF101112) : const Color(0xFFFFFFFF);
  Color get card => dark ? const Color(0xFF151719) : const Color(0xFFFFFFFF);
  Color get cardHi => dark ? const Color(0xFF212427) : const Color(0xFFE7ECEB);
  Color get border => dark ? const Color(0xFF36393B) : const Color(0xFFD7DCDA);
  Color get text => dark ? const Color(0xFFF8F8F8) : const Color(0xFF101314);
  Color get muted => dark ? const Color(0xFFB8BCBF) : const Color(0xFF51595B);
  Color get faint => dark ? const Color(0xFF979FA3) : const Color(0xFF61696C);
  Color get green => dark ? const Color(0xFF77E9CC) : const Color(0xFF006853);
  Color get primary => dark ? const Color(0xFFC8F7E4) : const Color(0xFF005E60);
  Color get onGreen => dark ? const Color(0xFF071C17) : const Color(0xFFFFFFFF);
  Color get orange => dark ? const Color(0xFFFFCC84) : const Color(0xFF8A4900);
  Color get red => dark ? const Color(0xFFFF898F) : const Color(0xFFB42135);
  Color get blue => dark ? const Color(0xFFABC8F6) : const Color(0xFF305994);
  Color get violet => dark ? const Color(0xFFCEBEFA) : const Color(0xFF62459B);
  Color get pink => dark ? const Color(0xFFF6B9D1) : const Color(0xFF973366);
  Color get cyan => green;
  Color get green2 => green;
  static const marker = Color(0xFFFACC15);
  static const scrim = Colors.black54;
  static const photo = Colors.black;
  static const onPhoto = Colors.white;
  static const whatsapp = Color(0xFF25D366);
  static const telegram = Color(0xFF229ED9);
}

abstract final class AppSize {
  static const tap = 48.0;
  static const icon = 20.0;
  static const thumb = 82.0;
  static const avatar = 54.0;
  static const action = 52.0;
  static const line = .7;
}

abstract final class AppMotion {
  static const press = Duration(milliseconds: 110);
  static const toggle = Duration(milliseconds: 160);
  static const appear = Duration(milliseconds: 200);
  static Duration of(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}

abstract final class AppRadius {
  static const xs = 8.0; // teqlər, nişanlar
  static const sm = 12.0; // çiplər, input-lar, kiçik düymələr
  static const md = 18.0; // kartlar, əsas düymə
  static const lg = 24.0; // bottom sheet, modal
}

class AppSpace {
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
      TextStyle(fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -.6, color: colors.text);
  TextStyle get title => TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -.3, color: colors.text);
  TextStyle get headline =>
      TextStyle(fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: -.2, color: colors.text);
  TextStyle get body => TextStyle(fontSize: 16, height: 1.4, color: colors.text);
  TextStyle get callout => TextStyle(fontSize: 14, color: colors.text);
  TextStyle get footnote => TextStyle(fontSize: 13, color: colors.muted);
  TextStyle get caption => TextStyle(fontSize: 12, color: colors.muted);
  TextStyle get overline =>
      TextStyle(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: .8, color: colors.muted);

  /// Böyük qiymət (məs. MAX BID)
  TextStyle get priceXL => TextStyle(
      fontSize: 32, fontWeight: FontWeight.w700, letterSpacing: -1, fontFeatures: tab, color: colors.text);
  TextStyle get priceL => TextStyle(
      fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -.5, fontFeatures: tab, color: colors.text);
  TextStyle get priceM => TextStyle(
      fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: -.2, fontFeatures: tab, color: colors.text);
}
