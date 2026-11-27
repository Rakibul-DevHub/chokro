import 'package:flutter/material.dart';
import '../../../core/theme.dart';
import '../../../shared/widgets/common_widgets.dart';

class PinVerifySheet extends StatefulWidget {
  const PinVerifySheet({super.key});

  @override
  State<PinVerifySheet> createState() => _PinVerifySheetState();
}

class _PinVerifySheetState extends State<PinVerifySheet> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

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
            decoration:
            BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(3)),
          ),
          const SizedBox(height: 16),
          const Text('🔑 Passenger PIN Verification',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text('Enter the 4-digit PIN from the passenger\'s phone',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: CBColors.muted)),
          const SizedBox(height: 16),
          TextField(
            controller: _ctrl,
            maxLength: 4,
            textAlign: TextAlign.center,
            keyboardType: TextInputType.number,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: 6),
            decoration: InputDecoration(
              counterText: '',
              filled: true,
              fillColor: const Color(0xFFF4F8FF),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: CBColors.blue, width: 2)),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: CBColors.blue, width: 2)),
            ),
          ),
          const SizedBox(height: 14),
          CBPrimaryButton(
            label: '✅ Start Ride',
            gradient: CBColors.blueGrad,
            onPressed: () {
              if (_ctrl.text.length < 4) return;
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('🔑 PIN verified! Ride started')),
              );
            },
          ),
          const SizedBox(height: 8),
          CBGhostButton(
            label: 'Close',
            color: Colors.grey,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }
}