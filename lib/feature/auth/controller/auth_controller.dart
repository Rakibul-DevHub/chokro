// import 'package:flutter/material.dart';
// import 'package:get/get.dart';
// import 'package:supabase_flutter/supabase_flutter.dart';
// import '../../home/views/home_screen.dart';
// import '../../navigation/view/bottom_nav.dart';
// import '../../auth/views/signup.dart';
// import '../../../core/services/storage_service.dart'; // adjust path
//
// class AuthController extends GetxController {
//   final SupabaseClient _supabase = Supabase.instance.client;
//   var isLoading = false.obs;
//
//   // ---------- NEW: call this once at app startup ----------
//   Future<bool> tryRestoreSession() async {
//     try {
//       final accessToken  = await StorageService.getAccessToken();
//       final refreshToken = await StorageService.getRefreshToken();
//
//       if (accessToken == null || refreshToken == null) return false;
//
//       // Restore the Supabase session
//       await _supabase.auth.setSession(refreshToken);
//
//       // If supabase still has a valid user after setSession, we're logged in
//       return _supabase.auth.currentSession != null;
//     } catch (e) {
//       debugPrint('[AUTH] restore failed: $e');
//       await StorageService.clear();
//       return false;
//     }
//   }
//
//   Future<void> sendOtp(String phone, String name) async {
//     if (phone.isEmpty) return;
//     String cleanPhone = phone.replaceAll(RegExp(r'[^\d]'), '');
//     if (cleanPhone.startsWith('0')) cleanPhone = '88' + cleanPhone;
//     final formattedPhone = '+$cleanPhone';
//
//     try {
//       isLoading.value = true;
//       await _supabase.auth.signInWithOtp(
//         phone: formattedPhone,
//         data: {'name': name},
//       );
//       Get.snackbar(
//         "Success",
//         "OTP Sent to Your Mobile Number",
//         backgroundColor: const Color(0xFF22C55E),
//         colorText: Colors.white,
//         snackPosition: SnackPosition.BOTTOM,
//         duration: const Duration(seconds: 3),
//       );
//     } on AuthException catch (e) {
//       Get.snackbar('Error', e.message,
//           backgroundColor: Colors.red, colorText: Colors.white);
//     } catch (e) {
//       Get.snackbar('Error', 'Something went wrong. Please try again.',
//           backgroundColor: Colors.red, colorText: Colors.white);
//     } finally {
//       isLoading.value = false;
//     }
//   }
//
//   Future<void> verifyOtp(String phone, String otp, {String? name}) async {
//     if (otp.length < 6) {
//       Get.snackbar('Error', 'Please enter the complete 6-digit OTP',
//           backgroundColor: Colors.red, colorText: Colors.white);
//       return;
//     }
//
//     String cleanPhone = phone.replaceAll(RegExp(r'[^\d]'), '');
//     if (cleanPhone.startsWith('0')) cleanPhone = '88' + cleanPhone;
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
//         // 🔐 SAVE TOKENS TO SECURE STORAGE
//         await StorageService.saveSession(
//           accessToken: response.session!.accessToken,
//           refreshToken: response.session!.refreshToken!,
//         );
//
//         if (name != null && name.isNotEmpty) {
//           try {
//             await _supabase.from('users').upsert({
//               'id': response.user!.id,
//               'phone': formattedPhone,
//               'name': name,
//             });
//           } catch (e) {
//             debugPrint('Failed to save name to DB: $e');
//           }
//         }
//
//         Get.snackbar('Success', 'Login successful!',
//             backgroundColor: const Color(0xFF22C55E),
//             colorText: Colors.white);
//
//         Get.offAll(() => const BottomNavBar(initialScreen: HomeScreen()));
//       } else {
//         Get.snackbar('Error', 'Session not created. Please try again.',
//             backgroundColor: Colors.red, colorText: Colors.white);
//       }
//     } on AuthException catch (e) {
//       Get.snackbar('Verification Failed', e.message,
//           backgroundColor: Colors.red, colorText: Colors.white);
//     } catch (e) {
//       Get.snackbar('Error', 'Invalid OTP. Please try again.',
//           backgroundColor: Colors.red, colorText: Colors.white);
//     } finally {
//       isLoading.value = false;
//     }
//   }
//
//   Future<void> logout() async {
//     try {
//       isLoading.value = true;
//       await _supabase.auth.signOut();
//       await StorageService.clear(); // 🔐 WIPE TOKENS
//       Get.offAll(() => const SignupScreen());
//       Get.snackbar('Logged Out', 'You have been logged out successfully.',
//           backgroundColor: Colors.orange, colorText: Colors.white);
//     } catch (e) {
//       Get.snackbar('Error', 'Logout failed: $e',
//           backgroundColor: Colors.red, colorText: Colors.white);
//     } finally {
//       isLoading.value = false;
//     }
//   }
// }



import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../home/views/home_screen.dart';
import '../../navigation/view/bottom_nav.dart';
import '../../auth/views/signup.dart';
import '../../../core/services/storage_service.dart';

class AuthController extends GetxController {
  final SupabaseClient _supabase = Supabase.instance.client;
  var isLoading = false.obs;

  // ✅ Keep cached user data in memory for instant UI loads
  final RxMap<String, dynamic> cachedUser = <String, dynamic>{}.obs;

  // ---------- CALL THIS ON APP STARTUP ----------
  Future<bool> tryRestoreSession() async {
    try {
      final accessToken  = await StorageService.getAccessToken();
      final refreshToken = await StorageService.getRefreshToken();

      if (accessToken == null || refreshToken == null) return false;

      // Restore the Supabase session
      await _supabase.auth.setSession(refreshToken);

      // Load cache into memory instantly
      final cached = await StorageService.getUserData();
      if (cached != null) cachedUser.assignAll(cached);

      // Fetch fresh data in the background to stay up to date
      if (_supabase.auth.currentUser != null) {
        _refreshUserData(_supabase.auth.currentUser!.id);
      }

      return _supabase.auth.currentSession != null;
    } catch (e) {
      debugPrint('[AUTH] restore failed: $e');
      await StorageService.clear();
      return false;
    }
  }

  // Helper to fetch & cache user profile
  Future<void> _refreshUserData(String userId) async {
    try {
      final response = await _supabase.from('users').select().eq('id', userId).maybeSingle();
      if (response != null) {
        cachedUser.assignAll(response);
        await StorageService.saveUserData(response);
      }
    } catch (e) {
      debugPrint('Failed to refresh user data: $e');
    }
  }

  // ✅ Public method so UI screens can force a refresh after editing profile
  Future<void> refreshProfile() async {
    final user = _supabase.auth.currentUser;
    if (user != null) {
      await _refreshUserData(user.id);
    }
  }

  // ---------- OTP & LOGIN FLOW ----------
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
        // 1. SAVE TOKENS TO SECURE STORAGE
        await StorageService.saveSession(
          accessToken: response.session!.accessToken,
          refreshToken: response.session!.refreshToken!,
        );

        // 2. SAVE USER DATA TO DB (If name is provided)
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

        // 3. FETCH FRESH DATA & SAVE TO SECURE STORAGE
        await _refreshUserData(response.user!.id);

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

  // ---------- LOGOUT ----------
  Future<void> logout() async {
    try {
      isLoading.value = true;
      await _supabase.auth.signOut();
      await StorageService.clear(); // 🔐 WIPE TOKENS
      cachedUser.clear();           // 🔐 WIPE MEMORY CACHE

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