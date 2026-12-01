import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../home/views/home_screen.dart';
import '../../navigation/view/bottom_nav.dart'; // Adjust path to your User BottomNav

class AuthController extends GetxController {
  final SupabaseClient _supabase = Supabase.instance.client;

  // State
  var isLoading = false.obs;

  // Send OTP
  Future<void> sendOtp(String phone) async {
    if (phone.isEmpty) return;

    // Ensure country code is added (Bangladesh)
    final formattedPhone = phone.startsWith('+88') ? phone : '+88$phone';

    try {
      isLoading.value = true;
      await _supabase.auth.signInWithOtp(
        phone: formattedPhone,
        // Optional: If you don't have SMS provider set up in Supabase yet,
        // you can use a test OTP by enabling it in Supabase Dashboard.
      );

      Get.snackbar(
        'OTP Sent',
        'A verification code was sent to $phone',
        backgroundColor: const Color(0xFF22C55E),
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
      );
    } on AuthException catch (e) {
      Get.snackbar('Error', e.message, backgroundColor: Colors.red, colorText: Colors.white);
    } catch (e) {
      Get.snackbar('Error', 'Something went wrong. Please try again.', backgroundColor: Colors.red, colorText: Colors.white);
    } finally {
      isLoading.value = false;
    }
  }

  // Verify OTP
  Future<void> verifyOtp(String phone, String otp) async {
    if (otp.length < 6) {
      Get.snackbar('Error', 'Please enter the complete 6-digit OTP', backgroundColor: Colors.red, colorText: Colors.white);
      return;
    }

    final formattedPhone = phone.startsWith('+88') ? phone : '+88$phone';

    try {
      isLoading.value = true;

      final response = await _supabase.auth.verifyOTP(
        type: OtpType.sms,
        token: otp,
        phone: formattedPhone,
      );

      if (response.session != null) {
        // Success! User is logged in.
        // Here you would typically check if this is a new user.
        // If it is, you might want to insert them into a 'users' or 'passengers' table in Supabase.

        // Navigate to User Home
        Get.offAll(() => const BottomNavBar(initialScreen: HomeScreen())); // Update with actual User Home widget
      }
    } on AuthException catch (e) {
      Get.snackbar('Verification Failed', e.message, backgroundColor: Colors.red, colorText: Colors.white);
    } catch (e) {
      Get.snackbar('Error', 'Invalid OTP. Please try again.', backgroundColor: Colors.red, colorText: Colors.white);
    } finally {
      isLoading.value = false;
    }
  }
}