import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../shared/widgets/common_widgets.dart';
import '../controllers/driver_trips_controller.dart';
import 'modals/pin_verify_sheet.dart';

class DriverTripsScreen extends StatefulWidget {
  const DriverTripsScreen({super.key});

  @override
  State<DriverTripsScreen> createState() => _DriverTripsScreenState();
}

class _DriverTripsScreenState extends State<DriverTripsScreen> {
  final c = DriverTripsController();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 100),
      children: [
        const Row(children: [
          CBStat(value: '32', label: 'Rides Hosted', color: CBColors.blue),
          SizedBox(width: 10),
          CBStat(value: '৳8,500', label: 'Earnings', color: CBColors.blue),
          SizedBox(width: 10),
          CBStat(value: '5.0', label: 'Rating', color: CBColors.blue),
        ]),
        const SizedBox(height: 14),
        CBCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('🚗 Running Ride & Passengers',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration:
                    BoxDecoration(color: CBColors.blue, borderRadius: BorderRadius.circular(6)),
                    child: const Text('Active',
                        style: TextStyle(
                            fontSize: 9, color: Colors.white, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (c.hasActive) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: CBColors.blue, width: 2),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                            color: CBColors.blue, borderRadius: BorderRadius.circular(14)),
                        alignment: Alignment.center,
                        child: Text(c.active.passenger[0],
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 16)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(c.active.passenger,
                                style: const TextStyle(
                                    fontSize: 14, fontWeight: FontWeight.w700)),
                            Text('${c.active.route} • ${c.active.seats} (${c.active.fare})',
                                style: const TextStyle(fontSize: 11, color: CBColors.muted)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                CBPrimaryButton(
                  label: '🔑 Verify Passenger PIN',
                  gradient: CBColors.blueGrad,
                  onPressed: () => showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (_) => const PinVerifySheet(),
                  ),
                ),
              ] else
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('No active ride',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: CBColors.muted)),
                ),
            ],
          ),
        ),
        CBCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('🔁 Saved Routes',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Mirpur 10 ➔ Gulshan 1',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                            color: CBColors.blue, borderRadius: BorderRadius.circular(6)),
                        child: const Text('Full Month',
                            style: TextStyle(
                                fontSize: 9,
                                color: Colors.white,
                                fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  const Text('Sun–Thu (22 days) • 8:00 AM & 5:30 PM • Bike',
                      style: TextStyle(fontSize: 10, color: CBColors.muted)),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}