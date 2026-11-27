import 'package:flutter/material.dart';
import '../../../core/theme.dart';
import '../../../shared/widgets/common_widgets.dart';

class PayoutSheet extends StatefulWidget {
  final void Function(double) onWithdraw;
  const PayoutSheet({super.key, required this.onWithdraw});

  @override
  State<PayoutSheet> createState() => _PayoutSheetState();
}

class _PayoutSheetState extends State<PayoutSheet> {
  String _method = 'bKash';
  final _phone = TextEditingController(text: '01712345678');
  final _amount = TextEditingController(text: '1450');

  @override
  void dispose() {
    _phone.dispose();
    _amount.dispose();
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
          const Text('💸 Withdraw Balance',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text('Get earnings directly via bKash/Nagad',
              style: TextStyle(fontSize: 12, color: CBColors.muted)),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _payBtn('bKash', const Color(0xFFE2136E))),
              const SizedBox(width: 10),
              Expanded(child: _payBtn('Nagad', const Color(0xFFEC1C24))),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: _deco('017XXXXXXXX'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _amount,
            keyboardType: TextInputType.number,
            decoration: _deco('Amount (৳)'),
          ),
          const SizedBox(height: 16),
          CBPrimaryButton(
            label: '✅ Confirm Transfer',
            gradient: CBColors.blueGrad,
            onPressed: () {
              widget.onWithdraw(double.tryParse(_amount.text) ?? 0);
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('💸 Payout withdrawal initiated!')),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _payBtn(String label, Color color) {
    final selected = _method == label;
    return GestureDetector(
      onTap: () => setState(() => _method = label),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: selected ? CBColors.blue.withOpacity(.08) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? CBColors.blue : CBColors.border, width: 2),
        ),
        alignment: Alignment.center,
        child: Text(label,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: color)),
      ),
    );
  }

  InputDecoration _deco(String hint) => InputDecoration(
    hintText: hint,
    filled: true,
    fillColor: const Color(0xFFF1F5F9),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
  );
}