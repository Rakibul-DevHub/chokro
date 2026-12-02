import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;

class LocationController extends GetxController {
  // Text Editing Controllers
  final pickupController = TextEditingController();
  final dropoffController = TextEditingController();

  // Reactive variables for map center
  var mapCenter = LatLng(23.8103, 90.4125).obs; // Default: Dhaka
  var currentAddress = 'Search location...'.obs;
  var isLoading = false.obs;

  // Set initial text if user already typed something
  void init(String? initialPickup, String? initialDropoff) {
    if (initialPickup != null) pickupController.text = initialPickup;
    if (initialDropoff != null) dropoffController.text = initialDropoff;
  }

  // ✅ REVERSE GEOCODING: Convert Coordinates to Address (Using OSM Nominatim)
  Future<void> getAddressFromLatLng(LatLng position) async {
    isLoading.value = true;
    mapCenter.value = position;

    try {
      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=json&lat=${position.latitude}&lon=${position.longitude}&zoom=18&addressdetails=1',
      );

      final response = await http.get(
        url,
        headers: {'User-Agent': 'com.example.chokro'}, // Required by OSM policy
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['display_name'] != null) {
          currentAddress.value = data['display_name'];
        } else {
          currentAddress.value = 'Unknown location';
        }
      } else {
        currentAddress.value = 'Could not get address';
      }
    } catch (e) {
      print('Geocoding Error: $e');
      currentAddress.value = 'Network error. Check connection.';
    } finally {
      isLoading.value = false;
    }
  }

  // ✅ FORWARD GEOCODING: Convert Address to Coordinates (Using OSM Nominatim)
  Future<void> searchLocation(String query) async {
    if (query.isEmpty) return;
    isLoading.value = true;

    try {
      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/search?q=${Uri.encodeComponent(query)}&format=json&limit=1',
      );

      final response = await http.get(
        url,
        headers: {'User-Agent': 'com.example.chokro'},
      );

      if (response.statusCode == 200) {
        final List data = jsonDecode(response.body);

        if (data.isNotEmpty) {
          final loc = data.first;
          final lat = double.parse(loc['lat']);
          final lon = double.parse(loc['lon']);

          final newLatLng = LatLng(lat, lon);
          mapCenter.value = newLatLng;
          currentAddress.value = loc['display_name'] ?? query;
        } else {
          Get.snackbar('Not Found', 'Location not found. Try a different name.',
              backgroundColor: Colors.red, colorText: Colors.white);
        }
      } else {
        Get.snackbar('Error', 'Could not search location',
            backgroundColor: Colors.red, colorText: Colors.white);
      }
    } catch (e) {
      print('Search Error: $e');
      Get.snackbar('Error', 'Network error while searching',
          backgroundColor: Colors.red, colorText: Colors.white);
    } finally {
      isLoading.value = false;
    }
  }

  @override
  void onClose() {
    pickupController.dispose();
    dropoffController.dispose();
    super.onClose();
  }
}