import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../home/views/home_screen.dart';
import '../../navigation/view/bottom_nav.dart';

class AuthController extends GetxController {
  final SupabaseClient _supabase = Supabase.instance.client;

  var isLoading = false.obs;

  // ✅ FIX: Send OTP with proper formatting
  Future<void> sendOtp(String phone) async {
    if (phone.isEmpty) return;

    // Remove any + or spaces, ensure 880 prefix
    String cleanPhone = phone.replaceAll(RegExp(r'[^\d]'), '');
    if (cleanPhone.startsWith('0')) {
      cleanPhone = '88' + cleanPhone; // 01960... → 8801960...
    }
    final formattedPhone = '+$cleanPhone'; // +8801960...

    print('[AUTH] Sending OTP to: $formattedPhone');

    try {
      isLoading.value = true;
      await _supabase.auth.signInWithOtp(phone: formattedPhone);
      print('[AUTH] OTP sent successfully');
      Get.snackbar(
        "Success", // টাইটেল
        "OTP Sent to Your Mobile Number", // মেসেজ
        backgroundColor: const Color(0xFF22C55E),
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 3),
      );
    } on AuthException catch (e) {
      print('[AUTH] AuthException: ${e.message}');
      Get.snackbar('Error', e.message, backgroundColor: Colors.red, colorText: Colors.white);
    } catch (e) {
      print('[AUTH] Error: $e');
      Get.snackbar('Error', 'Something went wrong. Please try again.', backgroundColor: Colors.red, colorText: Colors.white);
    } finally {
      isLoading.value = false;
    }
  }

  // ✅ FIX: Verify OTP with proper formatting + debug
  Future<void> verifyOtp(String phone, String otp) async {
    if (otp.length < 6) {
      Get.snackbar('Error', 'Please enter the complete 6-digit OTP', backgroundColor: Colors.red, colorText: Colors.white);
      return;
    }

    // Same formatting as sendOtp
    String cleanPhone = phone.replaceAll(RegExp(r'[^\d]'), '');
    if (cleanPhone.startsWith('0')) {
      cleanPhone = '88' + cleanPhone;
    }
    final formattedPhone = '+$cleanPhone';

    print('[AUTH] Verifying OTP: $otp for $formattedPhone');

    try {
      isLoading.value = true;

      final response = await _supabase.auth.verifyOTP(
        type: OtpType.sms,
        token: otp,
        phone: formattedPhone,
      );

      print('[AUTH] Session: ${response.session}');

      if (response.session != null) {
        Get.snackbar(
          'Success',
          'Login successful!',
          backgroundColor: const Color(0xFF22C55E),
          colorText: Colors.white,
        );
        Get.offAll(() => const BottomNavBar(initialScreen: HomeScreen()));
      } else {
        Get.snackbar('Error', 'Session not created. Please try again.', backgroundColor: Colors.red, colorText: Colors.white);
      }
    } on AuthException catch (e) {
      print('[AUTH] Verify AuthException: ${e.message}');
      Get.snackbar('Verification Failed', e.message, backgroundColor: Colors.red, colorText: Colors.white);
    } catch (e) {
      print('[AUTH] Verify Error: $e');
      Get.snackbar('Error', 'Invalid OTP. Please try again.', backgroundColor: Colors.red, colorText: Colors.white);
    } finally {
      isLoading.value = false;
    }
  }
}