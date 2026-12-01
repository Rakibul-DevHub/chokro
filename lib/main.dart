// import 'package:flutter/material.dart';
// import 'feature/splash/views/splash_screen.dart';
//
// void main() {
//   runApp(const MyApp());
// }
//
// class MyApp extends StatelessWidget {
//   const MyApp({super.key});
//
//   @override
//   Widget build(BuildContext context) {
//     return MaterialApp(
//       title: 'Chokro',
//       debugShowCheckedModeBanner: false,
//       theme: ThemeData(
//         primarySwatch: Colors.green,
//         scaffoldBackgroundColor: const Color(0xFFF7F9FC),
//         fontFamily: 'Roboto',
//       ),
//       // THIS FIXES CACHED DESIGN ERRORS ON HOT RELOAD
//       builder: (context, child) {
//         // Forces a clean rebuild if an error occurred previously
//         ErrorWidget.builder = (FlutterErrorDetails details) => const SizedBox.shrink();
//         return child!;
//       },
//       home: const SplashScreen(),
//     );
//   }
// }


import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Import your splash screen
import 'feature/splash/views/splash_screen.dart';

void main() async {
  // 1. Ensure Flutter bindings are initialized before async operations
  WidgetsFlutterBinding.ensureInitialized();

  // 2. Initialize Supabase
  await Supabase.initialize(
    url: 'https://bforjrsbilzccgcfspjv.supabase.co',         // <--- Paste your URL here
    anonKey: 'sb_publishable_XQHEm3js4afB50_3xAQrkw_LDEnFMXu', // <--- Paste your Anon Key here
  );

  // 3. Run the app
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp( // Changed from MaterialApp to GetMaterialApp
      title: 'Chokro',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1E6FD9)), // Standard modern theme
        scaffoldBackgroundColor: const Color(0xFFF7F9FC),
        fontFamily: 'Roboto',
      ),
      // Keep your error builder to prevent hot reload crashes
      builder: (context, child) {
        ErrorWidget.builder = (FlutterErrorDetails details) => const SizedBox.shrink();
        return child!;
      },
      home: const SplashScreen(), // Your starting screen
    );
  }
}