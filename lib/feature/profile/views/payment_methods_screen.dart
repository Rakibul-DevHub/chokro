import 'package:flutter/material.dart';

class PaymentMethodsScreen extends StatelessWidget {
  const PaymentMethodsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F9FC),
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF1A1F36)),
        title: const Text(
          'Payment Methods',
          style: TextStyle(color: Color(0xFF1A1F36), fontWeight: FontWeight.bold),
        ),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.credit_card, size: 80, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            const Text(
              'No payment methods added yet.',
              style: TextStyle(fontSize: 16, color: Color(0xFF697386)),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF22C55E),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () {
                // Dummy action
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Coming Soon!')),
                );
              },
              child: const Text('Add New Card', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }
}
