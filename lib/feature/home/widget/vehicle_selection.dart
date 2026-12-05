import 'package:flutter/material.dart';

import '../theme/home_theme.dart';

/// Vehicle picker (Bike / CNG / Car). In Intercity mode only Car is shown.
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
              label: 'Car',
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
            icon: Icons.motorcycle,
            iconColor: Colors.red,
            isSelected: selectedVehicle == 0,
            onTap: () => onVehicleSelected(0),
          ),
          const SizedBox(width: 12),
          _VehicleCard(
            label: 'CNG',
            icon: Icons.electric_rickshaw,
            iconColor: Colors.green,
            isSelected: selectedVehicle == 1,
            onTap: () => onVehicleSelected(1),
          ),
          const SizedBox(width: 12),
          _VehicleCard(
            label: 'Car',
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
  final IconData icon;
  final Color iconColor;
  final bool isSelected;
  final VoidCallback? onTap;

  const _VehicleCard({
    required this.label,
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
        child: Container(
          height: 80,
          decoration: BoxDecoration(
            color: isSelected ? HomeColors.lightGreenBg : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? HomeColors.green : Colors.grey.shade300,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: iconColor, size: 32),
              const SizedBox(height: 8),
              Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: HomeColors.text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
