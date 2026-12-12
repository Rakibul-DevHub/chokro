import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

class SafetyController extends GetxController with WidgetsBindingObserver {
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
  final isTriggeringSos = false.obs;
  final hasLoaded = false.obs;
  final errorMessage = ''.obs;

  String? _pendingCallAfterWhatsapp;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    loadSettings();
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    whatsappController.dispose();
    autoCallController.dispose();
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _pendingCallAfterWhatsapp != null) {
      final callNumber = _pendingCallAfterWhatsapp!;
      _pendingCallAfterWhatsapp = null;
      _launchCall(callNumber);
    }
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
  // SOS: open WhatsApp with GPS + pre-filled message, then call on return
  // ------------------------------------------------------------------
  Future<void> triggerSos() async {
    if (isTriggeringSos.value) return;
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

    isTriggeringSos.value = true;
    try {
      final locationLink = await _getQuickLocationLink();
      final message = _emergencyMessage(
        user?.email,
        locationLink: locationLink,
      );

      bool openedWhatsapp = false;
      if (wa != null && wa.isNotEmpty) {
        var digits = wa.replaceAll(RegExp(r'[^0-9]'), '');
        if (digits.startsWith('0') && !digits.startsWith('880')) {
          digits = '880${digits.substring(1)}';
        }

        final whatsappUri = Uri.parse(
          'whatsapp://send?phone=$digits&text=${Uri.encodeComponent(message)}',
        );

        try {
          if (call != null && call.isNotEmpty) {
            // Defer dialing until user returns from WhatsApp so the dialer
            // does not cover WhatsApp before they tap Send.
            _pendingCallAfterWhatsapp = call;
          }
          openedWhatsapp = await launchUrl(
            whatsappUri,
            mode: LaunchMode.externalApplication,
          );
          if (!openedWhatsapp) {
            _pendingCallAfterWhatsapp = null;
          }
        } catch (e) {
          _pendingCallAfterWhatsapp = null;
          debugPrint('WhatsApp launch error: $e');
          _snack('WhatsApp error', 'Could not open WhatsApp. Is it installed?');
        }
      }

      if (!openedWhatsapp && call != null && call.isNotEmpty) {
        await _launchCall(call);
      }
    } finally {
      isTriggeringSos.value = false;
    }
  }

  Future<void> _launchCall(String call) async {
    final telUri = Uri.parse('tel:$call');
    try {
      await launchUrl(telUri);
    } catch (e) {
      debugPrint('Tel launch error: $e');
      _snack('Call error', 'Could not open the dialer.');
    }
  }

  Future<String?> _getQuickLocationLink() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) return null;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }

      Position? pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 5),
          ),
        );
      } catch (_) {
        pos = await Geolocator.getLastKnownPosition();
      }

      if (pos == null) return null;
      return 'https://maps.google.com/?q=${pos.latitude},${pos.longitude}';
    } catch (e) {
      debugPrint('SOS GPS lookup error: $e');
      return null;
    }
  }

  // ------------------------------------------------------------------
  // HELPERS
  // ------------------------------------------------------------------
  String _digitsOnly(String raw) => raw.replaceAll(RegExp(r'[^0-9]'), '');

  String _emergencyMessage(String? email, {String? locationLink}) {
    final who = email != null && email.isNotEmpty ? ' ($email)' : '';
    final loc = locationLink != null ? '\n\nLive Location: $locationLink' : '';
    return 'EMERGENCY! I need help$who. '
        'This is an SOS alert from the Chokro app. '
        'Please contact me or send help immediately.$loc';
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
