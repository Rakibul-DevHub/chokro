import 'package:flutter/material.dart';

import '../theme/home_theme.dart';

/// Vehicle picker (Bike / CNG / Car) with minimum fare hints.
/// In Intercity mode only Car is shown.
class VehicleSelection extends StatelessWidget {
  final int selectedRideType;
  final int selectedVehicle;
  final ValueChanged<int> onVehicleSelected;

  const VehicleSelection({
    super.key,
    required this.selectedRideType,
    required this.selectedVehicle,
    required this.onVehicleSelected,
  });

  @override
  Widget build(BuildContext context) {
    if (selectedRideType == 2) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            _VehicleCard(
              label: 'Intercity Car',
              priceHint: 'From ৳500',
              icon: Icons.directions_car,
              iconColor: Colors.blue,
              isSelected: true,
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          _VehicleCard(
            label: 'Bike',
            priceHint: 'From ৳50',
            icon: Icons.motorcycle,
            iconColor: Colors.red,
            isSelected: selectedVehicle == 0,
            onTap: () => onVehicleSelected(0),
          ),
          const SizedBox(width: 12),
          _VehicleCard(
            label: 'CNG',
            priceHint: 'From ৳80',
            icon: Icons.electric_rickshaw,
            iconColor: Colors.green,
            isSelected: selectedVehicle == 1,
            onTap: () => onVehicleSelected(1),
          ),
          const SizedBox(width: 12),
          _VehicleCard(
            label: 'Car',
            priceHint: 'From ৳130',
            icon: Icons.directions_car,
            iconColor: Colors.blue,
            isSelected: selectedVehicle == 2,
            onTap: () => onVehicleSelected(2),
          ),
        ],
      ),
    );
  }
}

class _VehicleCard extends StatelessWidget {
  final String label;
  final String priceHint;
  final IconData icon;
  final Color iconColor;
  final bool isSelected;
  final VoidCallback? onTap;

  const _VehicleCard({
    required this.label,
    required this.priceHint,
    required this.icon,
    required this.iconColor,
    required this.isSelected,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 88,
          decoration: BoxDecoration(
            color: isSelected ? HomeColors.lightGreenBg : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? HomeColors.green : Colors.grey.shade200,
              width: isSelected ? 1.6 : 1,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: HomeColors.green.withValues(alpha: 0.12),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: iconColor, size: 28),
              const SizedBox(height: 6),
              Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: HomeColors.text,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                priceHint,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: HomeColors.label,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
