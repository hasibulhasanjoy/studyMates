import 'package:flutter/material.dart';

import 'tokens.dart';

/// Static text style definitions.
///
/// Every style includes [kFontFallback] so Bangla subject names render
/// automatically without any per-widget configuration.
///
/// Use [AppTextStyles.timer] for the 64sp timer digits, or access it via
/// [context.timerTextStyle] (see the extension below).
abstract final class AppTextStyles {
  /// 64sp / SemiBold / Inter, tabular figures.
  ///
  /// **Usage:** `AppTextStyles.timer` or `context.timerTextStyle`.
  static const TextStyle timer = TextStyle(
    fontFamily: kFontInter,
    fontFamilyFallback: kFontFallback,
    fontSize: 64,
    fontWeight: FontWeight.w600,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// 40sp / Bold / PlusJakartaSans — today's total, big numbers.
  static const TextStyle display = TextStyle(
    fontFamily: kFontPlusJakartaSans,
    fontFamilyFallback: kFontFallback,
    fontSize: 40,
    fontWeight: FontWeight.w700,
  );

  /// 24sp / SemiBold / PlusJakartaSans — screen titles.
  static const TextStyle headline = TextStyle(
    fontFamily: kFontPlusJakartaSans,
    fontFamilyFallback: kFontFallback,
    fontSize: 24,
    fontWeight: FontWeight.w600,
  );

  /// 18sp / SemiBold / PlusJakartaSans — card titles, day headers.
  static const TextStyle title = TextStyle(
    fontFamily: kFontPlusJakartaSans,
    fontFamilyFallback: kFontFallback,
    fontSize: 18,
    fontWeight: FontWeight.w600,
  );

  /// 15sp / Regular / Inter — lists, notes.
  static const TextStyle body = TextStyle(
    fontFamily: kFontInter,
    fontFamilyFallback: kFontFallback,
    fontSize: 15,
    fontWeight: FontWeight.w400,
  );

  /// 13sp / Medium / Inter — chips, captions, chart axes.
  static const TextStyle label = TextStyle(
    fontFamily: kFontInter,
    fontFamilyFallback: kFontFallback,
    fontSize: 13,
    fontWeight: FontWeight.w500,
  );
}

/// Convenient accessor for the timer text style from any [BuildContext].
///
/// ```dart
/// Text('00:00:00', style: context.timerTextStyle)
/// ```
extension TimerStyleX on BuildContext {
  /// The 64sp tabular Inter style for the focus-screen timer digits.
  /// The color is inherited from the ambient text theme.
  TextStyle get timerTextStyle => AppTextStyles.timer;
}
