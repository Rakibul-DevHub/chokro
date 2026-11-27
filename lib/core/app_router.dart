import 'package:flutter/material.dart';
import '../shared/screens/main_shell.dart';
import 'splash_screen.dart';
import 'signup_screen.dart';

class AppRouter {
  static const splash = '/';
  static const signup = '/signup';
  static const main = '/main';

  static Route<dynamic> onGenerateRoute(RouteSettings s) {
    switch (s.name) {
      case splash:
        return MaterialPageRoute(builder: (_) => const SplashScreen());
      case signup:
        return MaterialPageRoute(builder: (_) => const SignupScreen());
      case main:
        return MaterialPageRoute(builder: (_) => const MainShell());
      default:
        return MaterialPageRoute(builder: (_) => const SplashScreen());
    }
  }
}