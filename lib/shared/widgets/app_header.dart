import 'package:flutter/material.dart';
import '../../core/models.dart';
import '../../core/theme.dart';

class AppHeader extends StatelessWidget {
  final VoidCallback onToggleMode;
  const AppHeader({super.key, required this.onToggleMode});

  @override
  Widget build(BuildContext context) {
    final driver = AppState.mode == AppMode.driver;
    final firstName = AppState.userName.split(' ').first;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      decoration: BoxDecoration(
        gradient: driver ? CBColors.blueDeepGrad : CBColors.greenGrad,
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(24),
          bottomRight: Radius.circular(24),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(driver ? 'CholoBondhu 🏍️ Driver' : 'CholoBondhu 🚗',
                  style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: -.3)),
              const SizedBox(height: 2),
              Text('Good morning, $firstName!',
                  style: const TextStyle(fontSize: 11, color: Colors.white70)),
            ],
          ),
          GestureDetector(
            onTap: onToggleMode,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(.2),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withOpacity(.3)),
              ),
              child: Row(
                children: [
                  Text(driver ? '👤' : '🏍️', style: const TextStyle(fontSize: 12)),
                  const SizedBox(width: 6),
                  Text(driver ? 'Passenger Mode' : 'Driver Mode',
                      style: const TextStyle(
                          fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}