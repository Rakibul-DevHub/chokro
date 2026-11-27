import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../shared/widgets/common_widgets.dart';
import '../controllers/driver_earnings_controller.dart';
import 'modals/payout_sheet.dart';

class DriverEarningsScreen extends StatefulWidget {
  const DriverEarningsScreen({super.key});

  @override
  State<DriverEarningsScreen> createState() => _DriverEarningsScreenState();
}

class _DriverEarningsScreenState extends State<DriverEarningsScreen> {
  final c = DriverEarningsController();

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: c,
      builder: (_, __) => ListView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 100),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            margin: const EdgeInsets.only(bottom: 14),
            decoration:
            BoxDecoration(gradient: CBColors.blueDeepGrad, borderRadius: BorderRadius.circular(18)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('CURRENT WALLET BALANCE',
                    style: TextStyle(
                        fontSize: 11,
                        color: Colors.white70,
                        fontWeight: FontWeight.w600,
                        letterSpacing: .5)),
                const SizedBox(height: 6),
                Text('৳${c.balance.toStringAsFixed(2)}',
                    style: const TextStyle(
                        fontSize: 28, fontWeight: FontWeight.w800, color: Colors.white)),
                const SizedBox(height: 12),
                CBPrimaryButton(
                  label: '💸 Withdraw (bKash/Nagad)',
                  color: Colors.white,
                  textColor: CBColors.blueDeep,
                  onPressed: () => showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (_) => PayoutSheet(onWithdraw: c.withdraw),
                  ),
                ),
              ],
            ),
          ),
          CBCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('📜 Earnings History',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                ...c.history.asMap().entries.map((e) => _row(e.value, e.key < c.history.length - 1)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(EarningItem item, bool border) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
          border: border ? const Border(bottom: BorderSide(color: CBColors.line)) : null),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              Text(item.subtitle, style: const TextStyle(fontSize: 10, color: CBColors.muted)),
            ],
          ),
          Text(item.amount,
              style: const TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w800, color: CBColors.green)),
        ],
      ),
    );
  }
}