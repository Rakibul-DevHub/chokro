import 'package:flutter/material.dart';
import '../../widgets/common.dart';
import '../core/theme.dart';

class PassengerRidesScreen extends StatelessWidget {
  const PassengerRidesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 100),
      children: [
        Row(
          children: const [
            CBStat(value: '23', label: 'Total Rides'),
            SizedBox(width: 10),
            CBStat(value: '৳1,840', label: 'Savings'),
            SizedBox(width: 10),
            CBStat(value: '4.9', label: 'Rating'),
          ],
        ),
        const SizedBox(height: 14),
        CBCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('📋 Upcoming Rides', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              _rideTile('R', 'Rafiq Ahmed', 'Single Day', 'Today 8:15 AM • Bike • Mirpur 10 → Gulshan 1', '৳45', CBColors.green),
            ],
          ),
        ),
      ],
    );
  }

  Widget _rideTile(String initial, String name, String badge, String meta, String fare, Color badgeColor) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: badgeColor, borderRadius: BorderRadius.circular(14)),
            alignment: Alignment.center,
            child: Text(initial, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(child: Text(name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700))),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: badgeColor, borderRadius: BorderRadius.circular(6)),
                      child: Text(badge, style: const TextStyle(fontSize: 9, color: Colors.white, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(meta, style: const TextStyle(fontSize: 11, color: CBColors.muted)),
              ],
            ),
          ),
          Text(fare, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: CBColors.green)),
        ],
      ),
    );
  }
}