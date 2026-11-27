import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../shared/widgets/common_widgets.dart';
import '../controllers/passenger_rides_controller.dart';

class PassengerRidesScreen extends StatefulWidget {
  const PassengerRidesScreen({super.key});

  @override
  State<PassengerRidesScreen> createState() => _PassengerRidesScreenState();
}

class _PassengerRidesScreenState extends State<PassengerRidesScreen> {
  final c = PassengerRidesController();

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: c,
      builder: (_, __) => ListView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 100),
        children: [
          Row(children: const [
            CBStat(value: '23', label: 'Total Rides'),
            SizedBox(width: 10),
            CBStat(value: '৳1,840', label: 'Savings'),
            SizedBox(width: 10),
            CBStat(value: '4.9', label: 'Rating'),
          ]),
          const SizedBox(height: 14),
          CBCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('📋 Upcoming Rides',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                ...c.rides.map((r) => _tile(r)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(RideItem r) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(16)),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                  color: r.badge == 'Full Month' ? CBColors.blue : CBColors.green,
                  borderRadius: BorderRadius.circular(14)),
              alignment: Alignment.center,
              child: Text(r.driver[0],
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.driver,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Text(r.meta, style: const TextStyle(fontSize: 11, color: CBColors.muted)),
                ],
              ),
            ),
            Text(r.fare,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w800, color: CBColors.green)),
          ],
        ),
      ),
    );
  }
}