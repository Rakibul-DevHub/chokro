// import 'dart:async';
// import 'package:flutter/material.dart' hide SignupScreen;
// import '../../auth/views/signup.dart';
//
//
//
// class SplashScreen extends StatefulWidget {
//   const SplashScreen({super.key});
//
//   @override
//   State<SplashScreen> createState() => _SplashScreenState();
// }
//
// class _SplashScreenState extends State<SplashScreen>
//     with SingleTickerProviderStateMixin {
//   late final AnimationController _controller;
//   late final Animation<double> _scaleAnimation;
//   late final Animation<double> _fadeAnimation;
//
//   // Timer for navigation
//   Timer? _navigationTimer;
//
//   // Theme Colors matching signup.dart
//   final Color _bgColor = const Color(0xFFF7F9FC);
//   final Color _textColor = const Color(0xFF1A1F36);
//   final Color _labelColor = const Color(0xFF697386);
//   final Color _greenColor = const Color(0xFF22C55E);
//
//   @override
//   void initState() {
//     super.initState();
//
//     _controller = AnimationController(
//       vsync: this,
//       duration: const Duration(milliseconds: 1500),
//     );
//
//     // Zoom in with a slight overshoot
//     _scaleAnimation = Tween<double>(begin: 0.3, end: 1.0).animate(
//       CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
//     );
//
//     // Fade in
//     _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
//       CurvedAnimation(parent: _controller, curve: Curves.easeIn),
//     );
//
//     // Start the zoom-in animation
//     _controller.forward();
//
//     // Use a Timer instead of Future.delayed for better Hot Restart support
//     _navigationTimer?.cancel();
//     _navigationTimer = Timer(const Duration(milliseconds: 3500), () {
//       if (mounted) {
//         Navigator.of(context).pushReplacement(
//           PageRouteBuilder(
//             transitionDuration: const Duration(milliseconds: 500),
//             pageBuilder: (_, __, ___) => const SignupScreen(),
//             transitionsBuilder: (_, animation, __, child) {
//               return FadeTransition(opacity: animation, child: child);
//             },
//           ),
//         );
//       }
//     });
//   }
//
//   @override
//   void dispose() {
//     // Cancel the timer if the widget is disposed
//     _navigationTimer?.cancel();
//     _controller.dispose();
//     super.dispose();
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       backgroundColor: _bgColor,
//       body: Center(
//         child: AnimatedBuilder(
//           animation: _controller,
//           builder: (context, child) {
//             return Opacity(
//               opacity: _fadeAnimation.value.clamp(0.0, 1.0),
//               child: Transform.scale(
//                 scale: _scaleAnimation.value,
//                 child: child,
//               ),
//             );
//           },
//           child: Column(
//             mainAxisSize: MainAxisSize.min,
//             children: [
//               // Car Icon (matching signup)
//               Image.network(
//                 'https://cdn-icons-png.flaticon.com/512/3097/3097180.png',
//                 height: 80,
//                 errorBuilder: (context, error, stackTrace) {
//                   return const Icon(
//                     Icons.directions_car,
//                     size: 80,
//                     color: Colors.red,
//                   );
//                 },
//               ),
//               const SizedBox(height: 20),
//
//               // App Name
//               Text(
//                 'Chokro',
//                 style: TextStyle(
//                   fontSize: 48,
//                   fontWeight: FontWeight.w800,
//                   color: _textColor,
//                   letterSpacing: 2,
//                 ),
//               ),
//               const SizedBox(height: 10),
//
//               // Subtitle
//               Text(
//                 'Ride together, save together',
//                 style: TextStyle(
//                   fontSize: 16,
//                   color: _labelColor,
//                   fontWeight: FontWeight.w500,
//                   letterSpacing: 1,
//                 ),
//               ),
//
//               const SizedBox(height: 40),
//
//               // Optional small loading indicator
//               SizedBox(
//                 width: 24,
//                 height: 24,
//                 child: CircularProgressIndicator(
//                   strokeWidth: 2.5,
//                   valueColor: AlwaysStoppedAnimation<Color>(_greenColor),
//                 ),
//               ),
//             ],
//           ),
//         ),
//       ),
//     );
//   }
// }



import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../auth/controller/auth_controller.dart';
import '../../auth/views/signup.dart';
import '../../navigation/view/bottom_nav.dart';
import '../../home/views/home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _fadeAnimation;

  Timer? _navigationTimer;

  // Theme Colors
  final Color _bgColor = const Color(0xFFF7F9FC);
  final Color _textColor = const Color(0xFF1A1F36);
  final Color _labelColor = const Color(0xFF697386);
  final Color _greenColor = const Color(0xFF22C55E);

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );

    _scaleAnimation = Tween<double>(begin: 0.3, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeIn),
    );

    _controller.forward();

    // Start the routing check
    _navigationTimer?.cancel();
    _navigationTimer = Timer(const Duration(milliseconds: 2500), _decideRoute);
  }

  /// Decide where to go: Home if session restored, otherwise Signup
  Future<void> _decideRoute() async {
    if (!mounted) return;

    // Ensure AuthController exists exactly once
    final AuthController authController = Get.isRegistered<AuthController>()
        ? Get.find<AuthController>()
        : Get.put(AuthController(), permanent: true);

    bool isLoggedIn = false;
    try {
      isLoggedIn = await authController.tryRestoreSession();
    } catch (e) {
      debugPrint('[SPLASH] restore error: $e');
      isLoggedIn = false;
    }

    if (!mounted) return;

    if (isLoggedIn) {
      Get.offAll(
            () => const BottomNavBar(initialScreen: HomeScreen()),
        transition: Transition.fadeIn,
        duration: const Duration(milliseconds: 400),
      );
    } else {
      Get.offAll(
            () => const SignupScreen(),
        transition: Transition.fadeIn,
        duration: const Duration(milliseconds: 400),
      );
    }
  }

  @override
  void dispose() {
    _navigationTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      body: Center(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            return Opacity(
              opacity: _fadeAnimation.value.clamp(0.0, 1.0),
              child: Transform.scale(
                scale: _scaleAnimation.value,
                child: child,
              ),
            );
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Car Icon
              Image.network(
                'https://cdn-icons-png.flaticon.com/512/3097/3097180.png',
                height: 80,
                errorBuilder: (context, error, stackTrace) {
                  return const Icon(
                    Icons.directions_car,
                    size: 80,
                    color: Colors.red,
                  );
                },
              ),
              const SizedBox(height: 20),

              // App Name
              Text(
                'Chokro',
                style: TextStyle(
                  fontSize: 48,
                  fontWeight: FontWeight.w800,
                  color: _textColor,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 10),

              // Subtitle
              Text(
                'Ride together, save together',
                style: TextStyle(
                  fontSize: 16,
                  color: _labelColor,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 1,
                ),
              ),

              const SizedBox(height: 40),

              // Loading indicator
              SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  valueColor: AlwaysStoppedAnimation<Color>(_greenColor),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}