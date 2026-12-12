import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/services/ride_notification_service.dart';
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
    anonKey: dotenv.env['SUPABASE_ANON_KEY'] ?? '',
  );

  await RideNotificationService.instance.init();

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