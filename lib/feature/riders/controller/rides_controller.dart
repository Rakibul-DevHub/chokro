import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../model/ride_model.dart';

class RidesController extends GetxController {
  final _supabase = Supabase.instance.client;

  // Reactive state
  final rides = <RideRequest>[].obs;
  final isLoading = true.obs;
  final errorMessage = ''.obs;

  @override
  void onInit() {
    super.onInit();
    fetchRides();
  }

  Future<void> fetchRides() async {
    try {
      isLoading.value = true;
      errorMessage.value = '';

      final response = await _supabase
          .from('ride_requests') // Replace with your actual table name
          .select()
          .order('created_at', ascending: false);

      rides.value = response
          .map((json) => RideRequest.fromJson(json))
          .toList();
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  // Manually update status in Supabase (for testing or manual intervention scenarios)
  Future<void> updateRideStatus(String rideId, String newStatus) async {
    try {
      await _supabase
          .from('ride_requests')
          .update({'status': newStatus})
          .eq('id', rideId); // Must use a filter to locate the row to update[citation:4]

      // Update local state synchronously to avoid re-fetching
      final index = rides.indexWhere((r) => r.id == rideId);
      if (index != -1) {
        rides[index] = RideRequest(
          id: rides[index].id,
          rideType: rides[index].rideType,
          pickupLocation: rides[index].pickupLocation,
          dropoffLocation: rides[index].dropoffLocation,
          status: newStatus,
          startDate: rides[index].startDate,
          vehicleType: rides[index].vehicleType,
          morningPickupTime: rides[index].morningPickupTime,
        );
        rides.refresh(); // Notify Obx to rebuild
      }
    } catch (e) {
      Get.snackbar('Update Failed', e.toString());
    }
  }
}