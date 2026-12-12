// import 'package:get/get.dart';
// import 'package:supabase_flutter/supabase_flutter.dart';
//
// import '../../home/controller/home_controller.dart';
// import '../model/ride_request_model.dart';
//
// class RidesController extends GetxController {
//   final _supabase = Supabase.instance.client;
//
//   // Reactive state
//   final rides = <RideRequest>[].obs;
//   final isLoading = true.obs;
//   final errorMessage = ''.obs;
//
//   @override
//   void onInit() {
//     super.onInit();
//     fetchRides();
//   }
//
//   /// Loads only the current user's ride requests.
//   ///
//   /// Previously this fetched every row in the table; scoping to
//   /// `user_id = auth.uid()` is both a privacy fix and what lets the
//   /// Home screen reflect the user's own active state.
//   Future<void> fetchRides() async {
//     User? user;
//     try {
//       user = _supabase.auth.currentUser;
//     } catch (e) {
//       errorMessage.value = e.toString();
//       isLoading.value = false;
//       return;
//     }
//
//     if (user == null) {
//       rides.clear();
//       isLoading.value = false;
//       return;
//     }
//
//     try {
//       isLoading.value = true;
//       errorMessage.value = '';
//
//       final response = await _supabase
//           .from('ride_requests')
//           .select()
//           .eq('user_id', user.id)
//           .order('created_at', ascending: false);
//
//       rides.value = response
//           .map((json) => RideRequest.fromJson(json))
//           .toList();
//     } catch (e) {
//       errorMessage.value = e.toString();
//     } finally {
//       isLoading.value = false;
//     }
//   }
//
//   /// Generic status update. Used for terminal transitions other than cancel
//   /// (e.g. driver completed, auto-expired).
//   Future<bool> updateRideStatus(String rideId, String newStatus) async {
//     try {
//       await _supabase
//           .from('ride_requests')
//           .update({'status': newStatus})
//           .eq('id', rideId);
//
//       // Update local state synchronously to avoid re-fetching.
//       final index = rides.indexWhere((r) => r.id == rideId);
//       if (index != -1) {
//         rides[index] = rides[index].copyWith(status: newStatus);
//         rides.refresh();
//       }
//
//       // Keep the HomeController banner in sync.
//       _refreshHomeActiveRequest();
//       return true;
//     } catch (e) {
//       Get.snackbar('Update Failed', e.toString());
//       return false;
//     }
//   }
//
//   /// Cancels a ride and syncs the HomeController. Convenience wrapper around
//   /// [updateRideStatus] used by both the Rides list and the Home banner.
//   Future<bool> cancelRide(String rideId) =>
//       updateRideStatus(rideId, 'canceled');
//
//   void _refreshHomeActiveRequest() {
//     try {
//       Get.find<HomeController>().refreshActiveRequest();
//     } catch (_) {
//       // HomeController not mounted; nothing to sync.
//     }
//   }
// }


import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../home/controller/home_controller.dart';
import '../model/ride_request_model.dart';

class RidesController extends GetxController {
  final _supabase = Supabase.instance.client;

  // Reactive state
  final rides = <RideRequest>[].obs;
  final isLoading = true.obs;
  final errorMessage = ''.obs;

  /// Count of rides with `status == 'completed'`.
  ///
  /// Reactive because it reads `rides` (an RxList), so any change to
  /// the list (fetch, cancel, status update) refreshes it automatically.
  int get completedCount =>
      rides.where((r) => r.status == 'completed').length;

  RealtimeChannel? _ridesChannel;
  StreamSubscription<AuthState>? _authSub;
  Timer? _pollTimer;

  @override
  void onInit() {
    super.onInit();
    fetchRides();
    _startRealtimeSync();
    _authSub = _supabase.auth.onAuthStateChange.listen((data) {
      if (data.session?.user != null) {
        fetchRides();
        _startRealtimeSync();
      } else {
        _stopRealtimeSync();
        rides.clear();
      }
    });
  }

  @override
  void onClose() {
    _authSub?.cancel();
    _stopRealtimeSync();
    super.onClose();
  }

  void _startRealtimeSync() {
    final user = _supabase.auth.currentUser;
    if (user == null) return;

    _stopRealtimeSync();
    try {
      _ridesChannel = _supabase
          .channel('rides_sync_${user.id}')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'ride_requests',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'user_id',
              value: user.id,
            ),
            callback: (_) => fetchRides(silent: true),
          )
          .subscribe();
    } catch (e) {
      debugPrint('RidesController realtime subscribe error: $e');
    }

    _pollTimer = Timer.periodic(
      const Duration(seconds: 6),
      (_) => fetchRides(silent: true),
    );
  }

  void _stopRealtimeSync() {
    if (_ridesChannel != null) {
      try {
        _supabase.removeChannel(_ridesChannel!);
      } catch (_) {}
      _ridesChannel = null;
    }
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  /// Loads only the current user's ride requests.
  ///
  /// Previously this fetched every row in the table; scoping to
  /// `user_id = auth.uid()` is both a privacy fix and what lets the
  /// Home screen reflect the user's own active state.
  Future<void> fetchRides({bool silent = false}) async {
    User? user;
    try {
      user = _supabase.auth.currentUser;
    } catch (e) {
      errorMessage.value = e.toString();
      if (!silent) isLoading.value = false;
      return;
    }

    if (user == null) {
      rides.clear();
      if (!silent) isLoading.value = false;
      return;
    }

    try {
      if (!silent) {
        isLoading.value = true;
        errorMessage.value = '';
      }

      final response = await _supabase
          .from('ride_requests')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false);

      rides.value = response
          .map((json) => RideRequest.fromJson(json))
          .toList();
    } catch (e) {
      if (!silent) errorMessage.value = e.toString();
    } finally {
      if (!silent) isLoading.value = false;
    }
  }

  /// Generic status update. Used for terminal transitions other than cancel
  /// (e.g. driver completed, auto-expired).
  Future<bool> updateRideStatus(String rideId, String newStatus) async {
    try {
      await _supabase
          .from('ride_requests')
          .update({'status': newStatus})
          .eq('id', rideId);

      // Update local state synchronously to avoid re-fetching.
      final index = rides.indexWhere((r) => r.id == rideId);
      if (index != -1) {
        rides[index] = rides[index].copyWith(status: newStatus);
        rides.refresh();
      }

      // Keep the HomeController banner in sync.
      _refreshHomeActiveRequest();
      return true;
    } catch (e) {
      Get.snackbar('Update Failed', e.toString());
      return false;
    }
  }

  /// Cancels a ride and syncs the HomeController. Convenience wrapper around
  /// [updateRideStatus] used by both the Rides list and the Home banner.
  Future<bool> cancelRide(String rideId) =>
      updateRideStatus(rideId, 'canceled');

  void _refreshHomeActiveRequest() {
    try {
      Get.find<HomeController>().refreshActiveRequest();
    } catch (_) {
      // HomeController not mounted; nothing to sync.
    }
  }
}