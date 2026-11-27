import 'package:flutter/material.dart';
import '../../core/models.dart';
import '../../widgets/common.dart';
import '../core/theme.dart';

class PassengerProfileScreen extends StatelessWidget {
  const PassengerProfileScreen({super.key});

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
                decoration: BoxDecoration(gradient: CBColors.greenGrad, shape: BoxShape.circle),
                alignment: Alignment.center,
                child: Text(AppState.userName[0].toUpperCase(),
                    style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(height: 10),
              Text(AppState.userName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text('✅ Verified Commuter • ${AppState.userPhone.isEmpty ? '017XXXXXXXX' : AppState.userPhone}',
                  style: const TextStyle(fontSize: 12, color: CBColors.muted)),
              const SizedBox(height: 14),
              CBPrimaryButton(
                label: '📢 Switch to Driver Mode',
                gradient: CBColors.blueGrad,
                onPressed: () {
                  AppState.mode = AppMode.driver;
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Switched to Driver Mode')));
                },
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
              Text('🌐 Language: English (Fixed)', style: TextStyle(fontSize: 13, color: Color(0xFF555555))),
            ],
          ),
        ),
      ],
    );
  }
}