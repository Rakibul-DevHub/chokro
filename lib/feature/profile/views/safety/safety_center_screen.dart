import 'package:chokro/feature/profile/views/safety/safety_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class SafetyCenterScreen extends StatelessWidget {
  const SafetyCenterScreen({super.key});

  static const _bgColor = Color(0xFFF7F9FC);
  static const _textColor = Color(0xFF1A1F36);
  static const _labelColor = Color(0xFF697386);
  static const _greenColor = Color(0xFF22C55E);

  @override
  Widget build(BuildContext context) {
    final c = Get.put(SafetyController());

    return Scaffold(
      backgroundColor: _bgColor,
      appBar: AppBar(
        backgroundColor: _bgColor,
        elevation: 0,
        iconTheme: const IconThemeData(color: _textColor),
        title: const Text(
          'Safety Center',
          style: TextStyle(color: _textColor, fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: Obx(() {
          if (c.isLoading.value) {
            return const Center(child: CircularProgressIndicator());
          }
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSosCard(c),
                const SizedBox(height: 20),
                _buildContactsCard(c),
                const SizedBox(height: 16),
                _buildSaveButton(c),
                if (c.errorMessage.value.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    c.errorMessage.value,
                    style: const TextStyle(color: Colors.red, fontSize: 12),
                  ),
                ],
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _buildSosCard(SafetyController c) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Column(
        children: [
          const Icon(Icons.emergency, color: Colors.red, size: 40),
          const SizedBox(height: 12),
          const Text(
            'Emergency SOS',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.red,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Opens WhatsApp with a pre-filled alert message and your live GPS '
            'location (tap Send in WhatsApp), then dials your auto-call '
            'number when you return.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: _labelColor),
          ),
          const SizedBox(height: 16),
          Obx(() {
            final sending = c.isTriggeringSos.value;
            return SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: sending ? null : () => c.triggerSos(),
                icon: sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(
                        Icons.warning_amber_rounded,
                        color: Colors.white,
                      ),
                label: Text(
                  sending ? 'Sending SOS…' : 'Trigger SOS',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildContactsCard(SafetyController c) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'SOS CONTACTS',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: _labelColor,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 16),

          const Text(
            'WhatsApp number',
            style: TextStyle(
              fontSize: 12,
              color: _labelColor,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: c.whatsappController,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              hintText: 'e.g. 01766035958 (leading 0 is fine)',
              filled: true,
              fillColor: _bgColor,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 16),

          const Text(
            'Auto-call number',
            style: TextStyle(
              fontSize: 12,
              color: _labelColor,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: c.autoCallController,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              hintText: 'e.g. 01712345678',
              filled: true,
              fillColor: _bgColor,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSaveButton(SafetyController c) {
    return Obx(() {
      final saving = c.isSaving.value;
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: _greenColor,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: saving ? null : () => c.saveSettings(),
          child: saving
              ? const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.white,
            ),
          )
              : const Text(
            'Save SOS Contacts',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      );
    });
  }
}