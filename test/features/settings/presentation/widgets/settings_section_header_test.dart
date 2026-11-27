@Timeout(Duration(seconds: 20))
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/app_colors.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/text_styles.dart';
import 'package:studymates/features/settings/presentation/widgets/settings_section_header.dart';

void main() {
  testWidgets('uses the Label style and the Text Secondary colour', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lightTheme,
        home: const Scaffold(body: SettingsSectionHeader('Study day')),
      ),
    );

    final Text text = tester.widget<Text>(find.text('Study day'));
    expect(text.style?.fontSize, AppTextStyles.label.fontSize);
    expect(text.style?.fontWeight, AppTextStyles.label.fontWeight);
    expect(text.style?.color, AppColors.light.textSecondary);
    expect(tester.takeException(), isNull);
  });

  testWidgets('follows the dark theme', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: darkTheme,
        home: const Scaffold(body: SettingsSectionHeader('Session handling')),
      ),
    );

    final Text text = tester.widget<Text>(find.text('Session handling'));
    expect(text.style?.color, AppColors.dark.textSecondary);
    expect(tester.takeException(), isNull);
  });
}
