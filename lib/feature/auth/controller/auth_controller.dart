// import 'package:flutter/material.dart';
// import 'package:get/get.dart';
// import 'package:supabase_flutter/supabase_flutter.dart';
// import '../../home/views/home_screen.dart';
// import '../../navigation/view/bottom_nav.dart';
// import '../../auth/views/signup.dart';
//
// class AuthController extends GetxController {
//   final SupabaseClient _supabase = Supabase.instance.client;
//
//   var isLoading = false.obs;
//
//   // ✅ FIX: Send OTP with proper formatting
//   Future<void> sendOtp(String phone,String name) async {
//     if (phone.isEmpty) return;
//
//     // Remove any + or spaces, ensure 880 prefix
//     String cleanPhone = phone.replaceAll(RegExp(r'[^\d]'), '');
//     if (cleanPhone.startsWith('0')) {
//       cleanPhone = '88' + cleanPhone; // 01960... → 8801960...
//     }
//     final formattedPhone = '+$cleanPhone'; // +8801960...
//
//     print('[AUTH] Sending OTP to: $formattedPhone');
//
//     try {
//       isLoading.value = true;
//       await _supabase.auth.signInWithOtp(phone: formattedPhone,
//         data: {'name': name},
//       );
//       print('[AUTH] OTP sent successfully');
//       Get.snackbar(
//         "Success", // টাইটেল
//         "OTP Sent to Your Mobile Number", // মেসেজ
//         backgroundColor: const Color(0xFF22C55E),
//         colorText: Colors.white,
//         snackPosition: SnackPosition.BOTTOM,
//         duration: const Duration(seconds: 3),
//       );
//     } on AuthException catch (e) {
//       print('[AUTH] AuthException: ${e.message}');
//       Get.snackbar('Error', e.message, backgroundColor: Colors.red, colorText: Colors.white);
//     } catch (e) {
//       print('[AUTH] Error: $e');
//       Get.snackbar('Error', 'Something went wrong. Please try again.', backgroundColor: Colors.red, colorText: Colors.white);
//     } finally {
//       isLoading.value = false;
//     }
//   }
//
//   // ✅ নামটা পাস করার জন্য ফাংশনে একটি অপশনাল প্যারামিটার যোগ করলাম (name)
//   Future<void> verifyOtp(String phone, String otp, {String? name}) async {
//     if (otp.length < 6) {
//       Get.snackbar('Error', 'Please enter the complete 6-digit OTP', backgroundColor: Colors.red, colorText: Colors.white);
//       return;
//     }
//
//     String cleanPhone = phone.replaceAll(RegExp(r'[^\d]'), '');
//     if (cleanPhone.startsWith('0')) {
//       cleanPhone = '88' + cleanPhone;
//     }
//     final formattedPhone = '+$cleanPhone';
//
//     try {
//       isLoading.value = true;
//
//       final response = await _supabase.auth.verifyOTP(
//         type: OtpType.sms,
//         token: otp,
//         phone: formattedPhone,
//       );
//
//       if (response.session != null) {
//         // ✅ এখানে আমরা নামটা Supabase-এর ডেটাবেসে সেভ করবো
//         if (name != null && name.isNotEmpty) {
//           try {
//             await _supabase.from('users').upsert({
//               'id': response.user!.id,
//               'phone': formattedPhone,
//               'name': name,
//             });
//           } catch (e) {
//             print('Failed to save name to DB: $e');
//           }
//         }
//
//         Get.snackbar(
//           'Success',
//           'Login successful!',
//           backgroundColor: const Color(0xFF22C55E),
//           colorText: Colors.white,
//         );
//         Get.offAll(() => const BottomNavBar(initialScreen: HomeScreen()));
//       } else {
//         Get.snackbar('Error', 'Session not created. Please try again.', backgroundColor: Colors.red, colorText: Colors.white);
//       }
//     } on AuthException catch (e) {
//       Get.snackbar('Verification Failed', e.message, backgroundColor: Colors.red, colorText: Colors.white);
//     } catch (e) {
//       Get.snackbar('Error', 'Invalid OTP. Please try again.', backgroundColor: Colors.red, colorText: Colors.white);
//     } finally {
//       isLoading.value = false;
//     }
//   }
//   // ✅ Logout Function
//   Future<void> logout() async {
//     try {
//       isLoading.value = true;
//       await _supabase.auth.signOut();
//
//       // Signup/Login স্ক্রিনে ফিরে যাওয়া (পাথ আপনার প্রজেক্ট অনুযায়ী ঠিক করে নিন)
//       // যদি signup স্ক্রিনের নাম LoginScreen হয়, তবে সেটি বসাবেন।
//       Get.offAll(() => SignupScreen());
//
//       Get.snackbar(
//         'Logged Out',
//         'You have been logged out successfully.',
//         backgroundColor: Colors.orange,
//         colorText: Colors.white,
//       );
//     } catch (e) {
//       Get.snackbar('Error', 'Logout failed: $e', backgroundColor: Colors.red, colorText: Colors.white);
//     } finally {
//       isLoading.value = false;
//     }
//   }
// }
//



import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../home/views/home_screen.dart';
import '../../navigation/view/bottom_nav.dart';
import '../../auth/views/signup.dart';
import '../../../core/services/storage_service.dart'; // adjust path

class AuthController extends GetxController {
  final SupabaseClient _supabase = Supabase.instance.client;
  var isLoading = false.obs;

  // ---------- NEW: call this once at app startup ----------
  Future<bool> tryRestoreSession() async {
    try {
      final accessToken  = await StorageService.getAccessToken();
      final refreshToken = await StorageService.getRefreshToken();

      if (accessToken == null || refreshToken == null) return false;

      // Restore the Supabase session
      await _supabase.auth.setSession(refreshToken);

      // If supabase still has a valid user after setSession, we're logged in
      return _supabase.auth.currentSession != null;
    } catch (e) {
      debugPrint('[AUTH] restore failed: $e');
      await StorageService.clear();
      return false;
    }
  }

  Future<void> sendOtp(String phone, String name) async {
    if (phone.isEmpty) return;
    String cleanPhone = phone.replaceAll(RegExp(r'[^\d]'), '');
    if (cleanPhone.startsWith('0')) cleanPhone = '88' + cleanPhone;
    final formattedPhone = '+$cleanPhone';

    try {
      isLoading.value = true;
      await _supabase.auth.signInWithOtp(
        phone: formattedPhone,
        data: {'name': name},
      );
      Get.snackbar(
        "Success",
        "OTP Sent to Your Mobile Number",
        backgroundColor: const Color(0xFF22C55E),
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 3),
      );
    } on AuthException catch (e) {
      Get.snackbar('Error', e.message,
          backgroundColor: Colors.red, colorText: Colors.white);
    } catch (e) {
      Get.snackbar('Error', 'Something went wrong. Please try again.',
          backgroundColor: Colors.red, colorText: Colors.white);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> verifyOtp(String phone, String otp, {String? name}) async {
    if (otp.length < 6) {
      Get.snackbar('Error', 'Please enter the complete 6-digit OTP',
          backgroundColor: Colors.red, colorText: Colors.white);
      return;
    }

    String cleanPhone = phone.replaceAll(RegExp(r'[^\d]'), '');
    if (cleanPhone.startsWith('0')) cleanPhone = '88' + cleanPhone;
    final formattedPhone = '+$cleanPhone';

    try {
      isLoading.value = true;

      final response = await _supabase.auth.verifyOTP(
        type: OtpType.sms,
        token: otp,
        phone: formattedPhone,
      );

      if (response.session != null) {
        // 🔐 SAVE TOKENS TO SECURE STORAGE
        await StorageService.saveSession(
          accessToken: response.session!.accessToken,
          refreshToken: response.session!.refreshToken!,
        );

        if (name != null && name.isNotEmpty) {
          try {
            await _supabase.from('users').upsert({
              'id': response.user!.id,
              'phone': formattedPhone,
              'name': name,
            });
          } catch (e) {
            debugPrint('Failed to save name to DB: $e');
          }
        }

        Get.snackbar('Success', 'Login successful!',
            backgroundColor: const Color(0xFF22C55E),
            colorText: Colors.white);

        Get.offAll(() => const BottomNavBar(initialScreen: HomeScreen()));
      } else {
        Get.snackbar('Error', 'Session not created. Please try again.',
            backgroundColor: Colors.red, colorText: Colors.white);
      }
    } on AuthException catch (e) {
      Get.snackbar('Verification Failed', e.message,
          backgroundColor: Colors.red, colorText: Colors.white);
    } catch (e) {
      Get.snackbar('Error', 'Invalid OTP. Please try again.',
          backgroundColor: Colors.red, colorText: Colors.white);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> logout() async {
    try {
      isLoading.value = true;
      await _supabase.auth.signOut();
      await StorageService.clear(); // 🔐 WIPE TOKENS
      Get.offAll(() => const SignupScreen());
      Get.snackbar('Logged Out', 'You have been logged out successfully.',
          backgroundColor: Colors.orange, colorText: Colors.white);
    } catch (e) {
      Get.snackbar('Error', 'Logout failed: $e',
          backgroundColor: Colors.red, colorText: Colors.white);
    } finally {
      isLoading.value = false;
    }
  }
}