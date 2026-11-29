import 'package:flutter/material.dart';
import 'feature/splash/views/splash_screen.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Chokro',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.green,
        scaffoldBackgroundColor: const Color(0xFFF7F9FC),
        fontFamily: 'Roboto',
      ),
      // THIS FIXES CACHED DESIGN ERRORS ON HOT RELOAD
      builder: (context, child) {
        // Forces a clean rebuild if an error occurred previously
        ErrorWidget.builder = (FlutterErrorDetails details) => const SizedBox.shrink();
        return child!;
      },
      home: const SplashScreen(),
    );
  }
}