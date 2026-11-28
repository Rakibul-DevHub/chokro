import 'package:flutter/material.dart';
import '../../core/app_models.dart';
import '../../shared/widgets/common_widgets.dart';
import '../core/theme.dart';
import 'controllers/passenger_profile_controller.dart';

class PassengerProfileScreen extends StatefulWidget {
  const PassengerProfileScreen({super.key});

  @override
  State<PassengerProfileScreen> createState() => _PassengerProfileScreenState();
}

class _PassengerProfileScreenState extends State<PassengerProfileScreen> {
  final c = PassengerProfileController();

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppState(),
      builder: (context, _) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 100),
          children: [
            CBCard(
              child: Column(
                children: [
                  Container(
                    width: 70,
                    height: 70,
                    decoration: const BoxDecoration(
                        gradient: CBColors.greenGrad, shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: Text(c.name[0].toUpperCase(),
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(height: 10),
                  Text(c.name,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text('✅ Verified Commuter • ${c.phone}',
                      style: const TextStyle(
                          fontSize: 12, color: CBColors.muted)),
                  const SizedBox(height: 14),

                  // 👇 Reusable role switch, full width (not compact)
                  SizedBox(
                    width: double.infinity,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: CBColors.blueGrad,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                              color: CBColors.blue.withValues(alpha: .35),
                              blurRadius: 20,
                              offset: const Offset(0, 8)),
                        ],
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: c.switchToDriver,
                          child: const Padding(
                            padding: EdgeInsets.symmetric(vertical: 14),
                            child: Center(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text('🏍️',
                                      style: TextStyle(fontSize: 16)),
                                  SizedBox(width: 8),
                                  Text('Switch to Driver Mode',
                                      style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            CBCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text('⚙️ Settings',
                      style:
                      TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  SizedBox(height: 8),
                  Text('🌐 Language: English (Fixed)',
                      style:
                      TextStyle(fontSize: 13, color: Color(0xFF555555))),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}