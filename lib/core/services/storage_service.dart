// import 'package:flutter_secure_storage/flutter_secure_storage.dart';
//
// class StorageService {
//   static const _accessTokenKey = 'sb_access_token';
//   static const _refreshTokenKey = 'sb_refresh_token';
//
//   static const _storage = FlutterSecureStorage(
//     aOptions: AndroidOptions(),
//     iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
//   );
//
//   /// Save tokens after successful login / OTP verify
//   static Future<void> saveSession({
//     required String accessToken,
//     required String refreshToken,
//   }) async {
//     await _storage.write(key: _accessTokenKey, value: accessToken);
//     await _storage.write(key: _refreshTokenKey, value: refreshToken);
//   }
//
//   /// Read the stored access token (null if none)
//   static Future<String?> getAccessToken() =>
//       _storage.read(key: _accessTokenKey);
//
//   static Future<String?> getRefreshToken() =>
//       _storage.read(key: _refreshTokenKey);
//
//   /// Wipe everything (call on logout)
//   static Future<void> clear() async {
//     await _storage.delete(key: _accessTokenKey);
//     await _storage.delete(key: _refreshTokenKey);
//   }
// }

import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class StorageService {
  static const _accessTokenKey = 'sb_access_token';
  static const _refreshTokenKey = 'sb_refresh_token';

  // ✅ NEW: Key for the user profile cache
  static const _userDataKey = 'cached_user_data';

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );

  // --- TOKENS ---
  static Future<void> saveSession({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _storage.write(key: _accessTokenKey, value: accessToken);
    await _storage.write(key: _refreshTokenKey, value: refreshToken);
  }

  static Future<String?> getAccessToken() =>
      _storage.read(key: _accessTokenKey);

  static Future<String?> getRefreshToken() =>
      _storage.read(key: _refreshTokenKey);

  // --- ✅ NEW: USER DATA CACHE ---
  static Future<void> saveUserData(Map<String, dynamic> userData) async {
    await _storage.write(key: _userDataKey, value: jsonEncode(userData));
  }

  static Future<Map<String, dynamic>?> getUserData() async {
    try {
      final data = await _storage.read(key: _userDataKey);
      if (data == null) return null;
      return jsonDecode(data) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  // --- SAVED ADDRESSES ---
  static Future<void> saveSavedAddresses(
    String userId,
    List<Map<String, dynamic>> addresses,
  ) async {
    await _storage.write(
      key: 'saved_addresses_$userId',
      value: jsonEncode(addresses),
    );
  }

  static Future<List<Map<String, dynamic>>?> getSavedAddresses(
    String userId,
  ) async {
    try {
      final raw = await _storage.read(key: 'saved_addresses_$userId');
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded.whereType<Map<String, dynamic>>().toList();
    } catch (_) {
      return null;
    }
  }

  // --- AI SAVED TRIPS (FUTURE CALL) ---
  static Future<void> saveAiTripPresets(
    String userId,
    List<Map<String, dynamic>> presets,
  ) async {
    await _storage.write(
      key: 'ai_saved_trips_$userId',
      value: jsonEncode(presets),
    );
  }

  static Future<List<Map<String, dynamic>>?> getAiTripPresets(
    String userId,
  ) async {
    try {
      final raw = await _storage.read(key: 'ai_saved_trips_$userId');
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded.whereType<Map<String, dynamic>>().toList();
    } catch (_) {
      return null;
    }
  }

  // --- AI LEARNED PREFERENCES & PLACE ALIASES ---
  static Future<void> saveAiLearnedProfile(
    String userId,
    Map<String, dynamic> profile,
  ) async {
    await _storage.write(
      key: 'ai_learned_profile_$userId',
      value: jsonEncode(profile),
    );
  }

  static Future<Map<String, dynamic>?> getAiLearnedProfile(
    String userId,
  ) async {
    try {
      final raw = await _storage.read(key: 'ai_learned_profile_$userId');
      if (raw == null || raw.isEmpty) return null;
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  // --- PENDING SCHEDULED AI RIDE ---
  static Future<void> savePendingScheduledBooking(
    String userId,
    Map<String, dynamic> booking,
  ) async {
    await _storage.write(
      key: 'ai_pending_scheduled_$userId',
      value: jsonEncode(booking),
    );
  }

  static Future<Map<String, dynamic>?> getPendingScheduledBooking(
    String userId,
  ) async {
    try {
      final raw = await _storage.read(key: 'ai_pending_scheduled_$userId');
      if (raw == null || raw.isEmpty) return null;
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearPendingScheduledBooking(String userId) async {
    await _storage.delete(key: 'ai_pending_scheduled_$userId');
  }

  // --- CLEANUP ---
  static Future<void> clear() async {
    await _storage.delete(key: _accessTokenKey);
    await _storage.delete(key: _refreshTokenKey);
    await _storage.delete(key: _userDataKey); // ✅ Wipe cache too
  }
}