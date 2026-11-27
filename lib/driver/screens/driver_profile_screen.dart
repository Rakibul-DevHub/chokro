import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../shared/widgets/common_widgets.dart';
import '../controllers/driver_profile_controller.dart';

class DriverProfileScreen extends StatefulWidget {
  const DriverProfileScreen({super.key});

  @override
  State<DriverProfileScreen> createState() => _DriverProfileScreenState();
}

class _DriverProfileScreenState extends State<DriverProfileScreen> {
  final c = DriverProfileController();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 100),
      children: [
        CBCard(
          child: Column(
            children: [
              Container(
                width: 70,
                height: 70,
                decoration: const BoxDecoration(gradient: CBColors.blueGrad, shape: BoxShape.circle),
                alignment: Alignment.center,
                child: Text(c.name[0],
                    style: const TextStyle(
                        color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(height: 10),
              Text(c.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(c.rating,
                  style: const TextStyle(
                      fontSize: 12, color: CBColors.blue, fontWeight: FontWeight.w700)),
              const SizedBox(height: 14),
              CBGhostButton(
                label: '🔄 Switch to Passenger Mode',
                color: CBColors.blue,
                onPressed: c.switchToPassenger,
              ),
            ],
          ),
        ),
        CBCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('🏍️ Vehicle & Documents',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                        color: CBColors.blue, borderRadius: BorderRadius.circular(6)),
                    child: const Text('Verified',
                        style: TextStyle(
                            fontSize: 9, color: Colors.white, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text('Vehicle: ${c.vehicle}', style: const TextStyle(fontSize: 12, height: 1.8)),
              Text('Plate: ${c.plate}', style: const TextStyle(fontSize: 12, height: 1.8)),
              const Text('Driving License: ✅ Verified', style: TextStyle(fontSize: 12, height: 1.8)),
              const Text('NID: ✅ Verified', style: TextStyle(fontSize: 12, height: 1.8)),
            ],
          ),
        ),
      ],
    );
  }
}