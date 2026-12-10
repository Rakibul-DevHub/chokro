import 'package:flutter/material.dart';

// --- HELP & SUPPORT SCREEN ---
class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F9FC),
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF1A1F36)),
        title: const Text('Help & Support', style: TextStyle(color: Color(0xFF1A1F36), fontWeight: FontWeight.bold)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          ListTile(
            leading: const Icon(Icons.question_answer, color: Color(0xFF22C55E)),
            title: const Text('FAQs'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {},
          ),
          ListTile(
            leading: const Icon(Icons.email, color: Color(0xFF22C55E)),
            title: const Text('Email Support'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {},
          ),
          ListTile(
            leading: const Icon(Icons.phone, color: Color(0xFF22C55E)),
            title: const Text('Call Us'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {},
          ),
        ],
      ),
    );
  }
}