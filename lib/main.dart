import 'package:flutter/material.dart';
import 'core/app_router.dart';
import 'core/theme.dart';

void main() => runApp(const ChokroApp());

class ChokroApp extends StatelessWidget {
  const ChokroApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Chokro',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      initialRoute: AppRouter.splash,
      onGenerateRoute: AppRouter.onGenerateRoute,
    );
  }
}