import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../shared/widgets/common_widgets.dart';
import '../controllers/passenger_profile_controller.dart';

class PassengerProfileScreen extends StatefulWidget {
  const PassengerProfileScreen({super.key});

  @override
  State<PassengerProfileScreen> createState() => _PassengerProfileScreenState();
}

class _PassengerProfileScreenState extends State<PassengerProfileScreen> {
  final c = PassengerProfileController();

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
                decoration: const BoxDecoration(gradient: CBColors.greenGrad, shape: BoxShape.circle),
                alignment: Alignment.center,
                child: Text(c.name[0].toUpperCase(),
                    style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(height: 10),
              Text(c.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text('✅ Verified Commuter • ${c.phone}',
                  style: const TextStyle(fontSize: 12, color: CBColors.muted)),
              const SizedBox(height: 14),
              CBPrimaryButton(
                label: '📢 Switch to Driver Mode',
                gradient: CBColors.blueGrad,
                onPressed: c.switchToDriver,
              ),
            ],
          ),
        ),
        CBCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text('⚙️ Settings', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              SizedBox(height: 8),
              Text('🌐 Language: English (Fixed)',
                  style: TextStyle(fontSize: 13, color: Color(0xFF555555))),
            ],
          ),
        ),
      ],
    );
  }
}