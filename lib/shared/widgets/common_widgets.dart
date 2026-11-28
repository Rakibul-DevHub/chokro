import 'package:flutter/material.dart';
import '../../core/theme.dart';

class CBCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final Gradient? gradient;
  const CBCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? Colors.white) : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: .06), blurRadius: 20, offset: const Offset(0, 4))
        ],
      ),
      child: child,
    );
  }
}

class CBPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final Gradient? gradient;
  final Color? color;
  final Color textColor;
  final IconData? icon;
  final double pad;
  final double fontSize;
  const CBPrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.gradient,
    this.color,
    this.textColor = Colors.white,
    this.icon,
    this.pad = 14,
    this.fontSize = 14,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: gradient ?? (color == null ? CBColors.greenGrad : null),
        color: color,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: (color ?? CBColors.green).withOpacity(.35),
            blurRadius: 20,
            offset: const Offset(0, 8),
          )
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onPressed,
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: pad),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, color: textColor, size: 18),
                  const SizedBox(width: 8),
                ],
                Text(label,
                    style: TextStyle(
                        color: textColor, fontSize: fontSize, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class CBGhostButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final Color color;
  const CBGhostButton({
    super.key,
    required this.label,
    this.onPressed,
    this.color = CBColors.green,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        side: BorderSide(color: color, width: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.symmetric(vertical: 14),
        backgroundColor: Colors.white,
      ),
      child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w700)),
    );
  }
}

class CBToggle extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  final Color onColor;
  const CBToggle({
    super.key,
    required this.value,
    required this.onChanged,
    this.onColor = CBColors.green,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        width: 44,
        height: 24,
        decoration: BoxDecoration(
          color: value ? onColor : const Color(0xFFDDDDDD),
          borderRadius: BorderRadius.circular(12),
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 250),
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.all(2),
            width: 20,
            height: 20,
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
          ),
        ),
      ),
    );
  }
}

class CBInputBox extends StatelessWidget {
  final String label;
  final String value;
  final Color dotColor;
  final VoidCallback onTap;
  const CBInputBox({
    super.key,
    required this.label,
    required this.value,
    required this.dotColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label.toUpperCase(),
            style: const TextStyle(
                fontSize: 10, color: CBColors.muted, fontWeight: FontWeight.w600, letterSpacing: .5)),
        const SizedBox(height: 5),
        GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(12)),
            child: Row(
              children: [
                Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    value.isEmpty ? 'Select from map' : value,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: value.isEmpty ? CBColors.muted : CBColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class CBServicePill extends StatelessWidget {
  final String top, sub;
  final bool active, driver;
  final VoidCallback onTap;
  const CBServicePill({
    super.key,
    required this.top,
    required this.sub,
    required this.active,
    required this.onTap,
    this.driver = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = driver ? CBColors.blue : CBColors.green;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: active ? c.withOpacity(.1) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: active ? c : CBColors.border, width: 2),
        ),
        child: Column(
          children: [
            Text(top,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: active ? c : CBColors.ink)),
            const SizedBox(height: 2),
            Text(sub,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 9, color: CBColors.slate, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class CBCatBtn extends StatelessWidget {
  final String icon, label;
  final bool active;
  final Color activeColor;
  final VoidCallback onTap;
  const CBCatBtn({
    super.key,
    required this.icon,
    required this.label,
    required this.active,
    required this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: active ? activeColor.withOpacity(.12) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: active ? activeColor : Colors.transparent, width: 2),
        ),
        child: Column(
          children: [
            Text(icon, style: const TextStyle(fontSize: 26)),
            const SizedBox(height: 4),
            Text(label,
                style: const TextStyle(
                    fontSize: 11, fontWeight: FontWeight.w700, color: CBColors.ink)),
          ],
        ),
      ),
    );
  }
}

class CBQuickChip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;
  final Color activeColor;
  const CBQuickChip({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
    this.activeColor = CBColors.green,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? activeColor.withOpacity(.12) : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: active ? activeColor : CBColors.border),
        ),
        child: Text(label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: active ? activeColor : const Color(0xFF475569),
            )),
      ),
    );
  }
}

class CBDayChip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;
  final Color activeColor;
  const CBDayChip({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
    this.activeColor = CBColors.green,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
            color: active ? activeColor : const Color(0xFFF1F5F9), shape: BoxShape.circle),
        alignment: Alignment.center,
        child: Text(label,
            style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: active ? Colors.white : CBColors.muted)),
      ),
    );
  }
}

class CBStat extends StatelessWidget {
  final String value, label;
  final Color color;
  const CBStat({
    super.key,
    required this.value,
    required this.label,
    this.color = CBColors.green,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(.05), blurRadius: 16, offset: const Offset(0, 4))
          ],
        ),
        child: Column(
          children: [
            Text(value,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color)),
            Text(label, style: const TextStyle(fontSize: 10, color: CBColors.muted)),
          ],
        ),
      ),
    );
  }
}