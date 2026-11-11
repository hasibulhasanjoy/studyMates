import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void main() {
  runApp(const ProviderScope(child: StudyMatesApp()));
}

/// Root widget for the app.
///
/// This is the scaffold only: theming arrives in T-03, and real screens from
/// T-07 onwards.
class StudyMatesApp extends StatelessWidget {
  const StudyMatesApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'StudyMates',
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(child: Text('StudyMates')),
      ),
    );
  }
}
