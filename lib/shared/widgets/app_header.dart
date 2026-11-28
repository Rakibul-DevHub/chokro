import 'package:flutter/material.dart';
import '../../core/app_models.dart';
import '../../core/theme.dart';
import 'role_switch_button.dart';

class AppHeader extends StatelessWidget {
  final VoidCallback onToggleMode;
  const AppHeader({super.key, required this.onToggleMode});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppState(),                    // ✅ instance notifier
      builder: (context, _) {
        final driver = AppState().mode == AppMode.driver;   // ✅ instance access
        final firstName = AppState().userName.split(' ').first;  // ✅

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
                  Text(driver ? 'Chokro 🏍️ Driver' : 'Chokro 🚗',
                      style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -.3)),
                  const SizedBox(height: 2),
                  Text('Good morning, $firstName!',
                      style: const TextStyle(
                          fontSize: 11, color: Colors.white70)),
                ],
              ),
              // const RoleSwitchButton(compact: true),
            ],
          ),
        );
      },
    );
  }
}