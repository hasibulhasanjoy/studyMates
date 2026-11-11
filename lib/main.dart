import 'package:flutter/material.dart';

void main() {
  runApp(const StudyMatesApp());
}

/// Root widget for the app.
///
/// This is the T-01 scaffold only: the provider scope and folder structure
/// arrive in T-02, theming in T-03, and real screens from T-07 onwards.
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
