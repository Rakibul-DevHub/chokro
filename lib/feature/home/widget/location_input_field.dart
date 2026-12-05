import 'package:flutter/material.dart';

import '../theme/home_theme.dart';

/// Pickup/dropoff text field with colored dot and map shortcut.
class LocationInputField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final Color dotColor;

  /// Whether this field represents the pickup (true) or dropoff (false).
  final bool isPickup;
  final VoidCallback onMapPressed;
  final ValueChanged<String> onSubmitted;

  const LocationInputField({
    super.key,
    required this.controller,
    required this.hint,
    required this.dotColor,
    required this.isPickup,
    required this.onMapPressed,
    required this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: HomeColors.bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(Icons.circle, color: dotColor, size: 12),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              style: const TextStyle(color: HomeColors.text, fontSize: 14),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle:
                    const TextStyle(color: HomeColors.label, fontSize: 14),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onSubmitted: onSubmitted,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.map, color: Colors.blueGrey),
            onPressed: onMapPressed,
          ),
        ],
      ),
    );
  }
}
