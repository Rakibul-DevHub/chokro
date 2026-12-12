import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../auth/controller/auth_controller.dart';
import '../../profile/views/safety/safety_center_screen.dart';
import '../../profile/views/saved_addresses_screen.dart';
import '../theme/home_theme.dart';

/// Dynamic gradient header with time-aware greeting, user name from
/// AuthController, and quick shortcuts to Safety SOS & Saved Addresses.
class HomeHeader extends StatelessWidget {
  final VoidCallback? onAddressesClosed;

  const HomeHeader({super.key, this.onAddressesClosed});

  String _timeGreeting() {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 12) return 'Good morning';
    if (hour >= 12 && hour < 17) return 'Good afternoon';
    if (hour >= 17 && hour < 21) return 'Good evening';
    return 'Good night';
  }

  @override
  Widget build(BuildContext context) {
    final authController = Get.find<AuthController>();

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF16A34A), HomeColors.green],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(26),
          bottomRight: Radius.circular(26),
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x2822C55E),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.directions_car_filled,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Chokro',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: 0.2,
                      ),
                    ),
                    Text(
                      'Smart commute & rides',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.white70,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              _HeaderIconButton(
                icon: Icons.bookmarks_outlined,
                tooltip: 'Saved Addresses',
                onTap: () async {
                  await Get.to(() => const SavedAddressesScreen());
                  onAddressesClosed?.call();
                },
              ),
              const SizedBox(width: 8),
              _HeaderIconButton(
                icon: Icons.sos_rounded,
                tooltip: 'Safety Center & SOS',
                bgColor: Colors.red.withValues(alpha: 0.25),
                onTap: () => Get.to(() => const SafetyCenterScreen()),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Obx(() {
            final cachedUser = authController.cachedUser;

            String displayName = cachedUser['name'] ?? '';
            if (displayName.isEmpty) {
              final phone = cachedUser['phone'] ?? 'User';
              displayName = phone.length >= 4
                  ? 'User ${phone.substring(phone.length - 4)}'
                  : 'User';
            }

            return Text(
              '${_timeGreeting()}, $displayName',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15.5,
                fontWeight: FontWeight.w600,
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? bgColor;

  const _HeaderIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: bgColor ?? Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(9),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
        ),
      ),
    );
  }
}
