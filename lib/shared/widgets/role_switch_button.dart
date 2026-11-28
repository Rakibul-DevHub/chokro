import 'package:flutter/material.dart';
import '../../core/app_models.dart';

/// Pill-shaped role-switch button used in header + profile pages.
/// Automatically adapts to current mode via AppState() notifier.
class RoleSwitchButton extends StatelessWidget {
  /// How tall the button should be. Header uses `compact: true`, profile uses `compact: false`.
  final bool compact;

  const RoleSwitchButton({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppState(),
      builder: (context, _) {
        final driver = AppState().mode == AppMode.driver;
        final icon = driver ? '👤' : '🏍️';
        final label = driver ? 'Passenger Mode' : 'Driver Mode';

        return GestureDetector(
          onTap: () => AppState().toggleMode(),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 10 : 16,
              vertical: compact ? 6 : 10,
            ),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: compact ? .2 : .25),
              borderRadius: BorderRadius.circular(compact ? 20 : 14),
              border: Border.all(
                color: Colors.white.withValues(alpha: compact ? .3 : .4),
                width: compact ? 1 : 1.5,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(icon, style: TextStyle(fontSize: compact ? 12 : 16)),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: compact ? 11 : 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}