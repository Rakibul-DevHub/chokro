import 'package:flutter/material.dart';
import '../../core/app_models.dart';
import '../../core/theme.dart';

class BottomNav extends StatelessWidget {
  final int passengerIndex, driverIndex;
  final ValueChanged<int> onPassengerTap;
  final ValueChanged<int> onDriverTap;
  const BottomNav({
    super.key,
    required this.passengerIndex,
    required this.driverIndex,
    required this.onPassengerTap,
    required this.onDriverTap,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppState(),
      builder: (context, _) {
        final driver = AppState().mode == AppMode.driver;   // ✅ instance access
        final items = driver
            ? const [
          (Icons.campaign_outlined, 'Post'),
          (Icons.people_outline, 'Passengers'),
          (Icons.account_balance_wallet_outlined, 'Earnings'),
          (Icons.two_wheeler, 'Vehicle'),
        ]
            : const [
          (Icons.home_outlined, 'Home'),
          (Icons.directions_car_outlined, 'Rides'),
          (Icons.person_outline, 'Profile'),
        ];
        final idx = driver ? driverIndex : passengerIndex;
        final color = driver ? CBColors.blue : CBColors.green;

        return Container(
          height: 70,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(24), topRight: Radius.circular(24)),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withValues(alpha: .08),
                  blurRadius: 24,
                  offset: const Offset(0, -6))
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(items.length, (i) {
              final active = i == idx;
              return GestureDetector(
                onTap: () => driver ? onDriverTap(i) : onPassengerTap(i),
                child: Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: active ? color.withValues(alpha: .08) : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(items[i].$1,
                          size: 22, color: active ? color : Colors.grey),
                      const SizedBox(height: 3),
                      Text(items[i].$2,
                          style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: active ? color : Colors.grey)),
                    ],
                  ),
                ),
              );
            }),
          ),
        );
      },
    );
  }
}