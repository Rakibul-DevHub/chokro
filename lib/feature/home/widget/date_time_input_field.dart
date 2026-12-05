import 'package:flutter/material.dart';

import '../theme/home_theme.dart';


/// Read-only date/time row that opens a picker on tap.
class DateTimeInputField extends StatelessWidget {
  final String text;
  final IconData icon;
  final VoidCallback? onTap;

  const DateTimeInputField(
    this.text,
    this.icon, {
    super.key,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: HomeColors.bg,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                text,
                style: const TextStyle(
                  color: HomeColors.text,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 6),
            Icon(icon, color: HomeColors.label, size: 18),
          ],
        ),
      ),
    );
  }
}
