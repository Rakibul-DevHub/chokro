import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

class SafetyController extends GetxController {
  final _supabase = Supabase.instance.client;

  static const String _table = 'safety_settings';

  // ------------------------------------------------------------------
  // TEXT CONTROLLERS
  // ------------------------------------------------------------------
  final whatsappController = TextEditingController();
  final autoCallController = TextEditingController();

  // ------------------------------------------------------------------
  // STATE
  // ------------------------------------------------------------------
  final isLoading = true.obs;
  final isSaving = false.obs;
  final hasLoaded = false.obs;
  final errorMessage = ''.obs;

  @override
  void onInit() {
    super.onInit();
    loadSettings();
  }

  @override
  void onClose() {
    whatsappController.dispose();
    autoCallController.dispose();
    super.onClose();
  }

  // ------------------------------------------------------------------
  // LOAD
  // ------------------------------------------------------------------
  Future<void> loadSettings() async {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      isLoading.value = false;
      return;
    }

    isLoading.value = true;
    errorMessage.value = '';
    try {
      final row = await _supabase
          .from(_table)
          .select()
          .eq('user_id', user.id)
          .maybeSingle();

      if (row != null) {
        whatsappController.text = (row['whatsapp_number'] ?? '').toString();
        autoCallController.text = (row['auto_call_number'] ?? '').toString();
      }
    } catch (e) {
      debugPrint('loadSafetySettings error: $e');
      errorMessage.value = 'Could not load safety settings.';
    } finally {
      isLoading.value = false;
      hasLoaded.value = true;
    }
  }

  // ------------------------------------------------------------------
  // SAVE
  // ------------------------------------------------------------------
  Future<bool> saveSettings() async {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      _snack('Not logged in', 'Please log in first.');
      return false;
    }

    final wa = whatsappController.text.trim();
    final call = autoCallController.text.trim();

    if (wa.isEmpty && call.isEmpty) {
      _snack('Nothing to save',
          'Enter at least a WhatsApp or auto-call number.');
      return false;
    }

    isSaving.value = true;
    try {
      await _supabase.from(_table).upsert({
        'user_id': user.id,
        'whatsapp_number': wa,
        'auto_call_number': call,
        'updated_at': DateTime.now().toIso8601String(),
      });

      _snack('Saved', 'Your SOS contacts have been saved.', ok: true);
      return true;
    } on PostgrestException catch (e) {
      debugPrint('saveSafetySettings PostgrestException: $e');
      _snack('Save failed', e.message);
      return false;
    } catch (e) {
      debugPrint('saveSafetySettings error: $e');
      _snack('Save failed', 'Please try again.');
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  // ------------------------------------------------------------------
  // SOS: open WhatsApp with pre-filled message, then auto-call
  // ------------------------------------------------------------------
  Future<void> triggerSos() async {
    final user = _supabase.auth.currentUser;

    final wa = whatsappController.text.trim().isEmpty
        ? null
        : whatsappController.text;
    final call = autoCallController.text.trim().isEmpty
        ? null
        : _digitsOnly(autoCallController.text);

    if (wa == null && call == null) {
      _snack('No SOS contacts',
          'Please save your WhatsApp or auto-call number first.');
      return;
    }

    // 1. WhatsApp with pre-filled emergency message.
    if (wa != null && wa.isNotEmpty) {
      // Convert local BD format (017...) to international (88017...),
      // and strip everything that WhatsApp does not accept.
      var digits = wa.replaceAll(RegExp(r'[^0-9]'), '');
      if (digits.startsWith('0') && !digits.startsWith('880')) {
        digits = '880${digits.substring(1)}';
      }

      final message = _emergencyMessage(user?.email);

      // whatsapp:// scheme goes straight to the WhatsApp app.
      final whatsappUri = Uri.parse(
        'whatsapp://send?phone=$digits&text=${Uri.encodeComponent(message)}',
      );

      try {
        await launchUrl(whatsappUri, mode: LaunchMode.externalApplication);
      } catch (e) {
        debugPrint('WhatsApp launch error: $e');
        _snack('WhatsApp error', 'Could not open WhatsApp. Is it installed?');
      }
    }

    // 2. Auto-call the second number.
    if (call != null && call.isNotEmpty) {
      final telUri = Uri.parse('tel:$call');
      try {
        await launchUrl(telUri);
      } catch (e) {
        debugPrint('Tel launch error: $e');
        _snack('Call error', 'Could not open the dialer.');
      }
    }
  }

  // ------------------------------------------------------------------
  // HELPERS
  // ------------------------------------------------------------------
  String _digitsOnly(String raw) => raw.replaceAll(RegExp(r'[^0-9]'), '');

  String _emergencyMessage(String? email) {
    final who = email != null && email.isNotEmpty ? ' ($email)' : '';
    return 'EMERGENCY! I need help$who. '
        'This is an SOS alert from the Chokro app. '
        'Please contact me or send help immediately.';
  }

  void _snack(String title, String msg, {bool ok = false}) {
    Get.snackbar(
      title,
      msg,
      backgroundColor: ok ? const Color(0xFF22C55E) : Colors.orange,
      colorText: Colors.white,
      duration: const Duration(seconds: 3),
    );
  }
}