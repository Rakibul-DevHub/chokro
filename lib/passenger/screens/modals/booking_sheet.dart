import 'package:flutter/material.dart';
import '../../../core/theme.dart';
import '../../../shared/widgets/common_widgets.dart';

class BookingSheet extends StatelessWidget {
  final String driver;
  final int price;
  const BookingSheet({super.key, required this.driver, required this.price});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 30),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(topLeft: Radius.circular(28), topRight: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 46, height: 5,
            decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(3)),
          ),
          const SizedBox(height: 16),
          const Text('🏍️', style: TextStyle(fontSize: 36)),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: CBColors.green, borderRadius: BorderRadius.circular(6)),
            child: const Text('🤝 Carpooling', style: TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 6),
          Text(driver, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text('1.2 km • 3 min', style: TextStyle(fontSize: 12, color: CBColors.muted)),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(14)),
            child: Column(
              children: [
                _row('Schedule Type', 'Single Day', false),
                const SizedBox(height: 6),
                _row('Fare (your share)', '৳$price', true),
                const SizedBox(height: 6),
                _row('Platform Fee', '৳5', false),
              ],
            ),
          ),
          const SizedBox(height: 14),
          CBPrimaryButton(
            label: '✅ Confirm Booking',
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('✅ Ride booked! PIN: 4821')),
              );
            },
          ),
          const SizedBox(height: 8),
          CBPrimaryButton(
            label: 'Cancel',
            color: Colors.white,
            textColor: CBColors.green,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }

  Widget _row(String k, String v, bool green) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(k, style: const TextStyle(fontSize: 12, color: CBColors.muted)),
        Text(v, style: TextStyle(fontSize: green ? 16 : 13, fontWeight: FontWeight.w700, color: green ? CBColors.green : CBColors.ink)),
      ],
    );
  }
}