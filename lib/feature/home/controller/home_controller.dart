import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../controller/location_controller.dart';

/// GetX controller for the home screen.
///
/// Holds all booking-form state (ride type, vehicle, dates, times, ...) and
/// posts the search request to Supabase when the user hits "Search Ride".
class HomeController extends GetxController {
  /// Supabase table that stores posted ride searches.
  static const String _table = 'ride_requests';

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
  // LOCATION CONTROLLER ACCESS (lazy, safe fallback)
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

  /// Mirrors the JSON returned by AiRideAgentWidget into selection state.
  /// Pickup/dropoff text fields are handled by the screen.
  void applyAgentBookingJson(Map<String, dynamic> data) {
    // 1. Ride type first — this drives everything below.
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

    // 2. Vehicle. Intercity is always car; otherwise honour the AI.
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

    // 3. Women only — only valid for CNG/Car on non-intercity rides.
    isWomenOnly.value = selectedRideType.value != 2 &&
        (selectedVehicle.value == 1 || selectedVehicle.value == 2) &&
        data['women_only'] == true;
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

    if (isSubmitting.value) return;

    // Resolve the user *before* flipping the flag so a null user never
    // leaves isSubmitting stuck.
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

      Get.snackbar(
        'Ride Search Posted',
        'We are looking for rides matching your trip.',
        backgroundColor: const Color(0xFF22C55E),
        colorText: Colors.white,
      );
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

  /// 'HH:mm' format for Postgres `time` columns.
  String _formatTimeForDb(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:'
          '${time.minute.toString().padLeft(2, '0')}';
}