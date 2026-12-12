/**
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../riders/model/ride_request_model.dart';
import '../controller/location_controller.dart';
import '../views/ride_request_screen.dart';

class HomeController extends GetxController {
  static const String _table = 'ride_requests';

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

  // Nullable so they don't auto-fill by default.
  final Rxn<TimeOfDay> morningPickupTime = Rxn<TimeOfDay>();
  final Rxn<TimeOfDay> eveningPickupTime = Rxn<TimeOfDay>();

  // --------------------------------------------------
  // SUBMISSION STATE
  // --------------------------------------------------

  final isSubmitting = false.obs;

  // --------------------------------------------------
  // ACTIVE-REQUEST AWARENESS
  // --------------------------------------------------

  final Rxn<Map<String, dynamic>> activeRequest =
  Rxn<Map<String, dynamic>>();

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
      // Intercity is always a car. Women Mode is available for it, so
      // it is only reset (not blocked) when the user switches to it.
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

  void setMorningPickupTime(TimeOfDay? time) => morningPickupTime.value = time;

  void setEveningPickupTime(TimeOfDay? time) => eveningPickupTime.value = time;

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

    // Women Mode applies to CNG and car for EVERY ride type
    // (intercity is always car), same as the booking screen.
    isWomenOnly.value = (selectedVehicle.value == 1 ||
        selectedVehicle.value == 2) &&
        data['women_only'] == true;

    // Apply the AI schedule_date (YYYY-MM-DD) to the start date.
    final scheduleDateRaw = data['schedule_date']?.toString() ?? '';
    if (scheduleDateRaw.isNotEmpty) {
      final parsed = DateTime.tryParse(scheduleDateRaw);
      if (parsed != null) {
        final day = DateUtils.dateOnly(parsed);
        final today = DateUtils.dateOnly(DateTime.now());
        setStartDate(day.isBefore(today) ? today : day);
        // Full-month carpool: keep the same 30-day window from the new start.
        if (selectedRideType.value == 0 && selectedPoolType.value == 1) {
          setEndDate(startDate.value.add(const Duration(days: 30)));
        }
      }
    }

    // Parse the AI schedule_time string to the UI TimeOfDay fields.
    final scheduleTimeRaw = data['schedule_time']?.toString() ?? '';
    if (scheduleTimeRaw.isNotEmpty) {
      final parsedTime = _parseAiTimeString(scheduleTimeRaw);
      if (parsedTime != null) {
        morningPickupTime.value = parsedTime;
        if (selectedRideType.value != 0) {
          eveningPickupTime.value = null;
        }
      }
    }
  }

  TimeOfDay? _parseAiTimeString(String input) {
    var text = input.toLowerCase();
    // Normalize Bangla numerals
    const bn = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];
    for (var i = 0; i < bn.length; i++) {
      text = text.replaceAll(bn[i], i.toString());
    }

    // "10 মিনিট" / "2 hours" -> now + that delay (not "10 o'clock").
    final relMin = RegExp(r'(\d+(?:\.\d+)?)\s*(?:মিনিট|minutes?|mins?)')
        .firstMatch(text);
    if (relMin != null) {
      final m = double.tryParse(relMin.group(1)!) ?? 0;
      return TimeOfDay.fromDateTime(
        DateTime.now().add(Duration(minutes: m.round())),
      );
    }
    final relHour = RegExp(r'(\d+(?:\.\d+)?)\s*(?:ঘণ্টা|ঘন্টা|hours?|hrs?)')
        .firstMatch(text);
    if (relHour != null) {
      final h = double.tryParse(relHour.group(1)!) ?? 0;
      return TimeOfDay.fromDateTime(
        DateTime.now().add(Duration(minutes: (h * 60).round())),
      );
    }

    // "now" / "এখন" -> current time.
    if (RegExp(r'\bnow\b|এখন').hasMatch(text)) {
      return TimeOfDay.fromDateTime(DateTime.now());
    }

    // Try to find a number
    final match = RegExp(r'(\d{1,2})(?::(\d{2}))?').firstMatch(text);
    if (match == null) return null;

    var hour = int.tryParse(match.group(1) ?? '') ?? 0;
    final minute = int.tryParse(match.group(2) ?? '0') ?? 0;

    final isPm = text.contains('pm') ||
        text.contains('বিকাল') ||
        text.contains('বিকেল') ||
        text.contains('সন্ধ্যা') ||
        text.contains('দুপুর') ||
        text.contains('রাত');

    if (isPm && hour < 12) hour += 12;
    if (!isPm && hour == 12) hour = 0;

    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    return TimeOfDay(hour: hour, minute: minute);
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
        // Send null to DB if times weren't selected.
        'morning_pickup_time': morningPickupTime.value != null
            ? _formatTimeForDb(morningPickupTime.value!)
            : null,
        'evening_pickup_time': eveningPickupTime.value != null
            ? _formatTimeForDb(eveningPickupTime.value!)
            : null,
        'status': 'searching',
      };

      debugPrint('Ride search payload: $payload');

      final response =
      await Supabase.instance.client.from(_table).insert(payload).select();

      debugPrint('Ride search inserted: $response');
      await refreshActiveRequest();

      final activeRow = activeRequest.value ??
          (response.isNotEmpty ? response.first : null);
      if (activeRow != null) {
        try {
          final ride = RideRequest.fromJson(activeRow);
          Get.to(() => RideRequestScreen(ride: ride));
        } catch (e) {
          debugPrint('Failed to open RideRequestScreen: $e');
        }
      }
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

  Future<bool> _handleExistingActiveRequest(Map<String, dynamic> row) async {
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
}*/



import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../riders/model/ride_request_model.dart';
import '../controller/location_controller.dart';
import '../views/ride_request_screen.dart';

class HomeController extends GetxController {
  static const String _table = 'ride_requests';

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

  // Nullable so they don't auto-fill by default.
  final Rxn<TimeOfDay> morningPickupTime = Rxn<TimeOfDay>();
  final Rxn<TimeOfDay> eveningPickupTime = Rxn<TimeOfDay>();

  // --------------------------------------------------
  // SUBMISSION STATE
  // --------------------------------------------------

  final isSubmitting = false.obs;

  // --------------------------------------------------
  // ACTIVE-REQUEST AWARENESS
  // --------------------------------------------------

  final Rxn<Map<String, dynamic>> activeRequest =
  Rxn<Map<String, dynamic>>();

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
      // Intercity is always a car. Women Mode is available only here.
      selectedVehicle.value = 2;
    } else {
      // Women Mode is Intercity-only, so force it off elsewhere.
      isWomenOnly.value = false;
    }
  }

  void selectVehicle(int index) {
    selectedVehicle.value = index;
    // Women Mode is not tied to the vehicle any more (Intercity only),
    // so this no longer touches isWomenOnly.
  }

  void selectPoolType(int index) => selectedPoolType.value = index;

  void setWomenOnly(bool value) {
    // Guard: Women Mode is only valid for Intercity.
    if (selectedRideType.value != 2) {
      isWomenOnly.value = false;
      return;
    }
    isWomenOnly.value = value;
  }

  void setStartDate(DateTime date) {
    startDate.value = date;
    if (endDate.value.isBefore(date)) {
      endDate.value = date.add(const Duration(days: 30));
    }
  }

  void setEndDate(DateTime date) => endDate.value = date;

  void setMorningPickupTime(TimeOfDay? time) => morningPickupTime.value = time;

  void setEveningPickupTime(TimeOfDay? time) => eveningPickupTime.value = time;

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

    // Women Mode is Intercity-only.
    isWomenOnly.value = selectedRideType.value == 2 &&
        data['women_only'] == true;

    // Apply the AI schedule_date (YYYY-MM-DD) to the start date.
    final scheduleDateRaw = data['schedule_date']?.toString() ?? '';
    if (scheduleDateRaw.isNotEmpty) {
      final parsed = DateTime.tryParse(scheduleDateRaw);
      if (parsed != null) {
        final day = DateUtils.dateOnly(parsed);
        final today = DateUtils.dateOnly(DateTime.now());
        setStartDate(day.isBefore(today) ? today : day);
        // Full-month carpool: keep the same 30-day window from the new start.
        if (selectedRideType.value == 0 && selectedPoolType.value == 1) {
          setEndDate(startDate.value.add(const Duration(days: 30)));
        }
      }
    }

    // Parse the AI schedule_time string to the UI TimeOfDay fields.
    final scheduleTimeRaw = data['schedule_time']?.toString() ?? '';
    if (scheduleTimeRaw.isNotEmpty) {
      final parsedTime = _parseAiTimeString(scheduleTimeRaw);
      if (parsedTime != null) {
        morningPickupTime.value = parsedTime;
        if (selectedRideType.value != 0) {
          eveningPickupTime.value = null;
        }
      }
    }
  }

  TimeOfDay? _parseAiTimeString(String input) {
    var text = input.toLowerCase();
    // Normalize Bangla numerals
    const bn = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];
    for (var i = 0; i < bn.length; i++) {
      text = text.replaceAll(bn[i], i.toString());
    }

    // "10 মিনিট" / "2 hours" -> now + that delay (not "10 o'clock").
    final relMin = RegExp(r'(\d+(?:\.\d+)?)\s*(?:মিনিট|minutes?|mins?)')
        .firstMatch(text);
    if (relMin != null) {
      final m = double.tryParse(relMin.group(1)!) ?? 0;
      return TimeOfDay.fromDateTime(
        DateTime.now().add(Duration(minutes: m.round())),
      );
    }
    final relHour = RegExp(r'(\d+(?:\.\d+)?)\s*(?:ঘণ্টা|ঘন্টা|hours?|hrs?)')
        .firstMatch(text);
    if (relHour != null) {
      final h = double.tryParse(relHour.group(1)!) ?? 0;
      return TimeOfDay.fromDateTime(
        DateTime.now().add(Duration(minutes: (h * 60).round())),
      );
    }

    // "now" / "এখন" -> current time.
    if (RegExp(r'\bnow\b|এখন').hasMatch(text)) {
      return TimeOfDay.fromDateTime(DateTime.now());
    }

    // Try to find a number
    final match = RegExp(r'(\d{1,2})(?::(\d{2}))?').firstMatch(text);
    if (match == null) return null;

    var hour = int.tryParse(match.group(1) ?? '') ?? 0;
    final minute = int.tryParse(match.group(2) ?? '0') ?? 0;

    final isPm = text.contains('pm') ||
        text.contains('বিকাল') ||
        text.contains('বিকেল') ||
        text.contains('সন্ধ্যা') ||
        text.contains('দুপুর') ||
        text.contains('রাত');

    if (isPm && hour < 12) hour += 12;
    if (!isPm && hour == 12) hour = 0;

    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    return TimeOfDay(hour: hour, minute: minute);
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
        // Send null to DB if times weren't selected.
        'morning_pickup_time': morningPickupTime.value != null
            ? _formatTimeForDb(morningPickupTime.value!)
            : null,
        'evening_pickup_time': eveningPickupTime.value != null
            ? _formatTimeForDb(eveningPickupTime.value!)
            : null,
        'status': 'searching',
      };

      debugPrint('Ride search payload: $payload');

      final response =
      await Supabase.instance.client.from(_table).insert(payload).select();

      debugPrint('Ride search inserted: $response');
      await refreshActiveRequest();

      final activeRow = activeRequest.value ??
          (response.isNotEmpty ? response.first : null);
      if (activeRow != null) {
        try {
          final ride = RideRequest.fromJson(activeRow);
          Get.to(() => RideRequestScreen(ride: ride));
        } catch (e) {
          debugPrint('Failed to open RideRequestScreen: $e');
        }
      }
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

  Future<bool> _handleExistingActiveRequest(Map<String, dynamic> row) async {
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

      activeRequest.value = null;
      await refreshActiveRequest();
      // Reset the form back to defaults after a successful cancel.
      _resetAfterCancel();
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

  /// Clears every selection + date/time after a successful cancel so
  /// the user starts from a fresh form.
  void _resetAfterCancel() {
    selectedRideType.value = 0;
    selectedVehicle.value = 0;
    selectedPoolType.value = 0;
    isWomenOnly.value = false;

    final today = DateUtils.dateOnly(DateTime.now());
    startDate.value = today;
    endDate.value = today.add(const Duration(days: 30));

    morningPickupTime.value = null;
    eveningPickupTime.value = null;
  }

  String _formatTimeForDb(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:'
          '${time.minute.toString().padLeft(2, '0')}';
}