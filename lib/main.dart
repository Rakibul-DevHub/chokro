// import 'package:flutter/material.dart';
// import 'package:get/get.dart';
// import 'package:supabase_flutter/supabase_flutter.dart';
//
// // Import your splash screen
// import 'feature/splash/views/splash_screen.dart';
//
// void main() async {
//   // 1. Ensure Flutter bindings are initialized before async operations
//   WidgetsFlutterBinding.ensureInitialized();
//
//   // 2. Initialize Supabase
//   await Supabase.initialize(
//
//     // url: 'sb_publishable_XQHEm3js4afB50_3xAQrkw_LDEnFMXu',         // <--- Paste your URL here
//     url: 'https://bforjrsbilzccgcfspjv.supabase.co',         // <--- Paste your URL here
//     anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImJmb3JqcnNiaWx6Y2NnY2ZzcGp2Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTU3NjkzNzEsImV4cCI6MjExMTM0NTM3MX0.KiIyfu5xDwQ-EHkLrv1rhyA0zHpXfet9LrWaER3wwP4', // <--- Paste your Anon Key here
//
//   );
//
//   // 3. Run the app
//   runApp(const MyApp());
// }
//
// class MyApp extends StatelessWidget {
//   const MyApp({super.key});
//
//   @override
//   Widget build(BuildContext context) {
//     return GetMaterialApp( // Changed from MaterialApp to GetMaterialApp
//       title: 'Chokro',
//       debugShowCheckedModeBanner: false,
//       theme: ThemeData(
//         colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1E6FD9)), // Standard modern theme
//         scaffoldBackgroundColor: const Color(0xFFF7F9FC),
//         fontFamily: 'Roboto',
//       ),
//       // Keep your error builder to prevent hot reload crashes
//       builder: (context, child) {
//         ErrorWidget.builder = (FlutterErrorDetails details) => const SizedBox.shrink();
//         return child!;
//       },
//       home: const SplashScreen(), // Your starting screen
//     );
//   }
// }



// lib/main.dart
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'feature/splash/views/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load .env (non-fatal if missing — AI agent falls back to local parser).
  try {
    await dotenv.load(fileName: '.env');
  } catch (_) {
    // ignore
  }

  await Supabase.initialize(
    url: 'https://bforjrsbilzccgcfspjv.supabase.co',
    anonKey:
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImJmb3JqcnNiaWx6Y2NnY2ZzcGp2Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTU3NjkzNzEsImV4cCI6MjExMTM0NTM3MX0.KiIyfu5xDwQ-EHkLrv1rhyA0zHpXfet9LrWaER3wwP4',
  );

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'Chokro',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1E6FD9),
        ),
        scaffoldBackgroundColor: const Color(0xFFF7F9FC),
        fontFamily: 'Roboto',
      ),
      // Only swallow errors in release mode so debug shows red errors.
      builder: (context, child) {
        ErrorWidget.builder = (details) {
          if (kReleaseMode) return const SizedBox.shrink();
          return ErrorWidget(details.exception);
        };
        return child ?? const SizedBox.shrink();
      },
      home: const SplashScreen(),
    );
  }
}