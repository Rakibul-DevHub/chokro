import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../controller/location_controller.dart';

/// GetX controller for the home screen.
///
/// Holds all booking-form state (ride type, vehicle, dates, times, ...) and
/// posts the search request to Supabase when the user hits "Search Ride".
///
/// It also enforces "one active search per user": it pre-checks the
/// `ride_requests` table on open, surfaces the active row for the UI banner,
/// and catches the DB unique-violation (`23505`) as the race-condition
/// safety net.
class HomeController extends GetxController {
  /// Supabase table that stores posted ride searches.
  static const String _table = 'ride_requests';

  /// Statuses that count as "already searching / in flight".
  static const Set<String> _activeStatuses = {
    'searching',
    'matched',
    'accepted',
    'ongoing',
    'in_progress',
  };

  // --------------------------------------------------
  // SELECTION STATE
  // --------------------------------------------------

  /// 0 = Carpooling, 1 = Ride Share, 2 = Intercity.
  final selectedRideType = 0.obs;

  /// 0 = Bike, 1 = CNG, 2 = Car.
  final selectedVehicle = 0.obs;

  /// 0 = Single Day, 1 = Full Month (carpooling only).
  final selectedPoolType = 0.obs;

  final isWomenOnly = false.obs;

  // --------------------------------------------------
  // DATE / TIME STATE
  // --------------------------------------------------

  final startDate = DateUtils.dateOnly(DateTime.now()).obs;
  final endDate =
      DateUtils.dateOnly(DateTime.now().add(const Duration(days: 30))).obs;

  final morningPickupTime = const TimeOfDay(hour: 8, minute: 30).obs;
  final eveningPickupTime = const TimeOfDay(hour: 18, minute: 0).obs;

  // --------------------------------------------------
  // SUBMISSION STATE
  // --------------------------------------------------

  final isSubmitting = false.obs;

  // --------------------------------------------------
  // ACTIVE-REQUEST AWARENESS
  // --------------------------------------------------

  /// Non-null when the user already has a row whose status is active.
  final Rxn<Map<String, dynamic>> activeRequest =
  Rxn<Map<String, dynamic>>();

  /// True while the active-request query is in flight.
  final isCheckingActive = false.obs;

  // --------------------------------------------------
  // LIFECYCLE
  // --------------------------------------------------

  @override
  void onInit() {
    super.onInit();
    refreshActiveRequest();
  }

  // --------------------------------------------------
  // LOCATION CONTROLLER ACCESS
  // --------------------------------------------------

  LocationController? get locController {
    try {
      return Get.find<LocationController>();
    } catch (_) {
      return null;
    }
  }

  // --------------------------------------------------
  // MAPPED VALUES FOR SUPABASE
  // --------------------------------------------------

  String get rideTypeLabel =>
      const ['carpooling', 'ride_share', 'intercity'][selectedRideType.value];

  String get poolTypeLabel =>
      selectedPoolType.value == 1 ? 'full_month' : 'single_day';

  String? get vehicleTypeLabel => selectedRideType.value == 2
      ? 'car'
      : const ['bike', 'cng', 'car'][selectedVehicle.value];

  // --------------------------------------------------
  // USER ACTIONS
  // --------------------------------------------------

  void selectRideType(int index) {
    selectedRideType.value = index;
    if (index == 0) selectedPoolType.value = 0;
    if (index == 2) {
      selectedVehicle.value = 2;
      isWomenOnly.value = false;
    }
  }

  void selectVehicle(int index) {
    selectedVehicle.value = index;
    if (index == 0) isWomenOnly.value = false;
  }

  void selectPoolType(int index) => selectedPoolType.value = index;

  void setWomenOnly(bool value) => isWomenOnly.value = value;

  void setStartDate(DateTime date) {
    startDate.value = date;
    if (endDate.value.isBefore(date)) {
      endDate.value = date.add(const Duration(days: 30));
    }
  }

  void setEndDate(DateTime date) => endDate.value = date;

  void setMorningPickupTime(TimeOfDay time) =>
      morningPickupTime.value = time;

  void setEveningPickupTime(TimeOfDay time) =>
      eveningPickupTime.value = time;

  // --------------------------------------------------
  // AI AGENT PAYLOAD
  // --------------------------------------------------

  void applyAgentBookingJson(Map<String, dynamic> data) {
    switch (data['ride_type']?.toString()) {
      case 'carpooling':
        selectedRideType.value = 0;
        selectedPoolType.value =
        data['pool_type']?.toString() == 'full_month' ? 1 : 0;
        break;
      case 'ride_share':
        selectedRideType.value = 1;
        selectedPoolType.value = 0;
        break;
      case 'intercity':
        selectedRideType.value = 2;
        selectedPoolType.value = 0;
        break;
    }

    if (selectedRideType.value == 2) {
      selectedVehicle.value = 2;
    } else {
      switch (data['vehicle_type']?.toString()) {
        case 'bike':
          selectedVehicle.value = 0;
          break;
        case 'cng':
          selectedVehicle.value = 1;
          break;
        case 'car':
          selectedVehicle.value = 2;
          break;
      }
    }

    isWomenOnly.value = selectedRideType.value != 2 &&
        (selectedVehicle.value == 1 || selectedVehicle.value == 2) &&
        data['women_only'] == true;
  }

  // --------------------------------------------------
  // ACTIVE-REQUEST CHECK
  // --------------------------------------------------

  Future<void> refreshActiveRequest() async {
    User? user;
    try {
      user = Supabase.instance.client.auth.currentUser;
    } catch (e) {
      debugPrint('Auth lookup error in refreshActiveRequest: $e');
    }
    if (user == null) {
      activeRequest.value = null;
      return;
    }

    isCheckingActive.value = true;
    try {
      final row = await Supabase.instance.client
          .from(_table)
          .select()
          .eq('user_id', user.id)
          .inFilter('status', _activeStatuses.toList())
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();
      activeRequest.value = row;
    } catch (e) {
      debugPrint('Active request check failed: $e');
      activeRequest.value = null;
    } finally {
      isCheckingActive.value = false;
    }
  }

  // --------------------------------------------------
  // SEARCH RIDE  ->  SUPABASE INSERT
  // --------------------------------------------------

  Future<void> searchRide(String pickup, String dropoff) async {
    final pickupText = pickup.trim();
    final dropoffText = dropoff.trim();

    if (pickupText.isEmpty || dropoffText.isEmpty) {
      Get.snackbar(
        'Missing Locations',
        'Please select pickup and dropoff locations.',
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    if (isSubmitting.value || isCheckingActive.value) return;

    User? user;
    try {
      user = Supabase.instance.client.auth.currentUser;
    } catch (e) {
      debugPrint('Auth lookup error: $e');
    }

    if (user == null) {
      Get.snackbar(
        'Not Logged In',
        'Please log in to search for rides.',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return;
    }

    await refreshActiveRequest();
    if (activeRequest.value != null) {
      final shouldProceed =
      await _handleExistingActiveRequest(activeRequest.value!);
      if (!shouldProceed) return;
    }

    isSubmitting.value = true;
    try {
      final payload = <String, dynamic>{
        'user_id': user.id,
        'ride_type': rideTypeLabel,
        'pool_type': rideTypeLabel == 'carpooling' ? poolTypeLabel : null,
        'vehicle_type': vehicleTypeLabel,
        'women_only': isWomenOnly.value,
        'pickup_location': pickupText,
        'dropoff_location': dropoffText,
        'start_date': startDate.value.toIso8601String(),
        'end_date': endDate.value.toIso8601String(),
        'morning_pickup_time': _formatTimeForDb(morningPickupTime.value),
        'evening_pickup_time': _formatTimeForDb(eveningPickupTime.value),
        'status': 'searching',
      };

      debugPrint('Ride search payload: $payload');

      final response =
      await Supabase.instance.client.from(_table).insert(payload).select();

      debugPrint('Ride search inserted: $response');
      await refreshActiveRequest();

      Get.snackbar(
        'Ride Search Posted',
        'We are looking for rides matching your trip.',
        backgroundColor: const Color(0xFF22C55E),
        colorText: Colors.white,
      );
    } on PostgrestException catch (e) {
      if (e.code == '23505') {
        await refreshActiveRequest();
        Get.snackbar(
          'Already Searching',
          'You already have an active ride search. '
              'Cancel it from the banner above before posting another.',
          backgroundColor: Colors.orange,
          colorText: Colors.white,
        );
      } else {
        debugPrint('Ride search insert failed: $e');
        Get.snackbar(
          'Search Failed',
          'Could not reach the server. Please try again.',
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
      }
    } catch (e, stack) {
      debugPrint('Ride search error: $e\n$stack');
      Get.snackbar(
        'Search Failed',
        'Could not reach the server. Please try again.',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<bool> _handleExistingActiveRequest(
      Map<String, dynamic> row) async {
    final choice = await Get.dialog<String>(
      AlertDialog(
        title: const Text('You already have an active ride search'),
        content: Text(
          'Trip: ${row['pickup_location'] ?? '?'} → '
              '${row['dropoff_location'] ?? '?'}\n'
              'Status: ${row['status'] ?? 'searching'}\n\n'
              'Cancel the existing search and start a new one?',
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: 'keep'),
            child: const Text('Keep existing'),
          ),
          TextButton(
            onPressed: () => Get.back(result: 'cancel'),
            child: const Text('Cancel existing'),
          ),
        ],
      ),
      barrierDismissible: false,
    );

    if (choice != 'cancel') return false;
    return cancelActiveRequest();
  }

  // --------------------------------------------------
  // CANCEL ACTIVE REQUEST
  // --------------------------------------------------

  /// Marks the current active row as canceled.
  ///
  /// Returns `true` ONLY if the DB actually updated a row. This avoids the
  /// "looks cancelled but wasn't" bug: Supabase Dart does not throw when
  /// 0 rows match the update filter (e.g. RLS silent-deny), so we use
  /// `.select()` and inspect the returned rows.
  Future<bool> cancelActiveRequest() async {
    final row = activeRequest.value;

    if (row == null) {
      debugPrint('cancelActiveRequest: no active row to cancel');
      return false;
    }

    final id = row['id']?.toString();
    if (id == null || id.isEmpty) {
      debugPrint('cancelActiveRequest: row has no id — cannot cancel. '
          'Row keys: ${row.keys.toList()}');
      Get.snackbar(
        'Cancel failed',
        'Could not identify the ride. Please refresh and try again.',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return false;
    }

    try {
      // `.select()` returns the updated rows. If RLS blocks the update,
      // this is an empty list — the only reliable signal that it failed.
      final updated = await Supabase.instance.client
          .from(_table)
          .update({'status': 'canceled'})
          .eq('id', id)
          .select();

      if (updated.isEmpty) {
        debugPrint('cancelActiveRequest: update matched 0 rows (id=$id). '
            'Check RLS UPDATE policy on $_table.');
        Get.snackbar(
          'Cancel failed',
          'Server did not allow the cancel. Please try again or contact support.',
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
        return false;
      }

      // Success: clear local cache and confirm server-side.
      activeRequest.value = null;
      await refreshActiveRequest();
      return true;
    } on PostgrestException catch (e) {
      debugPrint(
          'cancelActiveRequest PostgrestException: ${e.code} ${e.message}');
      Get.snackbar(
        'Cancel failed',
        e.code == '42501'
            ? 'Permission denied. Your account may not have update rights.'
            : 'Could not cancel: ${e.message}',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return false;
    } catch (e) {
      debugPrint('cancelActiveRequest error: $e');
      Get.snackbar(
        'Cancel failed',
        'Network error. Please try again.',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return false;
    }
  }

  String _formatTimeForDb(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:'
          '${time.minute.toString().padLeft(2, '0')}';
}