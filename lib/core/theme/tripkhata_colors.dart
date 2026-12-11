import 'package:material_ui/material_ui.dart';

/// Custom brand, semantic, and typography tokens extending Material 3 [ThemeData].
@immutable
class TripKhataColors extends ThemeExtension<TripKhataColors> {
  const TripKhataColors({
    required this.brandTeal,
    required this.brandAmber,
    required this.success,
    required this.onSuccess,
    required this.successContainer,
    required this.onSuccessContainer,
    required this.warning,
    required this.onWarning,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.monoTextStyle,
    required this.avatarPalette,
    required this.avatarOnPalette,
    required this.chartPalette,
  });

  final Color brandTeal;
  final Color brandAmber;
  final Color success;
  final Color onSuccess;
  final Color successContainer;
  final Color onSuccessContainer;
  final Color warning;
  final Color onWarning;
  final Color warningContainer;
  final Color onWarningContainer;
  final TextStyle monoTextStyle;
  final List<Color> avatarPalette;
  final List<Color> avatarOnPalette;
  final List<Color> chartPalette;

  static const TripKhataColors light = TripKhataColors(
    brandTeal: Color(0xFF0F766E),
    brandAmber: Color(0xFFF59E0B),
    success: Color(0xFF15803D),
    onSuccess: Color(0xFFFFFFFF),
    successContainer: Color(0xFFDCFCE7),
    onSuccessContainer: Color(0xFF14532D),
    warning: Color(0xFFB45309),
    onWarning: Color(0xFFFFFFFF),
    warningContainer: Color(0xFFFEF3C7),
    onWarningContainer: Color(0xFF78350F),
    monoTextStyle: TextStyle(
      fontFamily: 'Geist Mono',
      fontSize: 13,
      fontWeight: FontWeight.w500,
      height: 18 / 13,
      color: Color(0xFF475569),
      fontFeatures: [FontFeature.tabularFigures()],
    ),
    avatarPalette: [
      Color(0xFF005C55),
      Color(0xFFF59E0B),
      Color(0xFF7F4025),
      Color(0xFF855300),
      Color(0xFF0F766E),
      Color(0xFF1E293B),
    ],
    avatarOnPalette: [
      Color(0xFFFFFFFF),
      Color(0xFF0F172A),
      Color(0xFFFFFFFF),
      Color(0xFFFFFFFF),
      Color(0xFFFFFFFF),
      Color(0xFFF8FAFC),
    ],
    chartPalette: [
      Color(0xFF005C55),
      Color(0xFFF59E0B),
      Color(0xFF0F766E),
      Color(0xFF7F4025),
      Color(0xFF855300),
      Color(0xFF15803D),
      Color(0xFF475569),
      Color(0xFFB45309),
    ],
  );

  static const TripKhataColors dark = TripKhataColors(
    brandTeal: Color(0xFF0F766E),
    brandAmber: Color(0xFFFBBF24),
    success: Color(0xFF4ADE80),
    onSuccess: Color(0xFF052E16),
    successContainer: Color(0xFF14532D),
    onSuccessContainer: Color(0xFFDCFCE7),
    warning: Color(0xFFFBBF24),
    onWarning: Color(0xFF451A03),
    warningContainer: Color(0xFF78350F),
    onWarningContainer: Color(0xFFFEF3C7),
    monoTextStyle: TextStyle(
      fontFamily: 'Geist Mono',
      fontSize: 13,
      fontWeight: FontWeight.w500,
      height: 18 / 13,
      color: Color(0xFFCBD5E1),
      fontFeatures: [FontFeature.tabularFigures()],
    ),
    avatarPalette: [
      Color(0xFF5EEAD4),
      Color(0xFFFBBF24),
      Color(0xFFFFB598),
      Color(0xFF0F766E),
      Color(0xFF78350F),
      Color(0xFF334155),
    ],
    avatarOnPalette: [
      Color(0xFF003733),
      Color(0xFF451A03),
      Color(0xFF552007),
      Color(0xFFCCFBF1),
      Color(0xFFFEF3C7),
      Color(0xFFF1F5F9),
    ],
    chartPalette: [
      Color(0xFF5EEAD4),
      Color(0xFFFBBF24),
      Color(0xFF0F766E),
      Color(0xFFFFB598),
      Color(0xFF4ADE80),
      Color(0xFF94A3B8),
      Color(0xFFCCFBF1),
      Color(0xFF7F4025),
    ],
  );

  @override
  TripKhataColors copyWith({
    Color? brandTeal,
    Color? brandAmber,
    Color? success,
    Color? onSuccess,
    Color? successContainer,
    Color? onSuccessContainer,
    Color? warning,
    Color? onWarning,
    Color? warningContainer,
    Color? onWarningContainer,
    TextStyle? monoTextStyle,
    List<Color>? avatarPalette,
    List<Color>? avatarOnPalette,
    List<Color>? chartPalette,
  }) {
    return TripKhataColors(
      brandTeal: brandTeal ?? this.brandTeal,
      brandAmber: brandAmber ?? this.brandAmber,
      success: success ?? this.success,
      onSuccess: onSuccess ?? this.onSuccess,
      successContainer: successContainer ?? this.successContainer,
      onSuccessContainer: onSuccessContainer ?? this.onSuccessContainer,
      warning: warning ?? this.warning,
      onWarning: onWarning ?? this.onWarning,
      warningContainer: warningContainer ?? this.warningContainer,
      onWarningContainer: onWarningContainer ?? this.onWarningContainer,
      monoTextStyle: monoTextStyle ?? this.monoTextStyle,
      avatarPalette: avatarPalette ?? this.avatarPalette,
      avatarOnPalette: avatarOnPalette ?? this.avatarOnPalette,
      chartPalette: chartPalette ?? this.chartPalette,
    );
  }

  @override
  TripKhataColors lerp(covariant TripKhataColors? other, double t) {
    if (other is! TripKhataColors) return this;
    return TripKhataColors(
      brandTeal: Color.lerp(brandTeal, other.brandTeal, t)!,
      brandAmber: Color.lerp(brandAmber, other.brandAmber, t)!,
      success: Color.lerp(success, other.success, t)!,
      onSuccess: Color.lerp(onSuccess, other.onSuccess, t)!,
      successContainer: Color.lerp(successContainer, other.successContainer, t)!,
      onSuccessContainer:
          Color.lerp(onSuccessContainer, other.onSuccessContainer, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      onWarning: Color.lerp(onWarning, other.onWarning, t)!,
      warningContainer: Color.lerp(warningContainer, other.warningContainer, t)!,
      onWarningContainer:
          Color.lerp(onWarningContainer, other.onWarningContainer, t)!,
      monoTextStyle: TextStyle.lerp(monoTextStyle, other.monoTextStyle, t)!,
      avatarPalette: t < 0.5 ? avatarPalette : other.avatarPalette,
      avatarOnPalette: t < 0.5 ? avatarOnPalette : other.avatarOnPalette,
      chartPalette: t < 0.5 ? chartPalette : other.chartPalette,
    );
  }
}

extension TripKhataThemeContext on BuildContext {
  TripKhataColors get tkColors =>
      Theme.of(this).extension<TripKhataColors>() ?? TripKhataColors.light;

  ColorScheme get colorScheme => Theme.of(this).colorScheme;
  TextTheme get textTheme => Theme.of(this).textTheme;
}
