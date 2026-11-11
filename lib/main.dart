import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/theme.dart';

void main() {
  runApp(const ProviderScope(child: StudyMatesApp()));
}

/// Root widget for the app.
///
/// Screens arrive in T-07 onwards; only theming and ProviderScope live here.
class StudyMatesApp extends ConsumerWidget {
  const StudyMatesApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    return MaterialApp(
      title: 'StudyMates',
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: themeMode,
      home: const Scaffold(
        body: Center(child: Text('StudyMates')),
      ),
    );
  }
}
