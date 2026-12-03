// import 'dart:convert';
// import 'package:flutter/material.dart';
// import 'package:geolocator/geolocator.dart';
// import 'package:get/get.dart';
// import 'package:latlong2/latlong.dart';
// import 'package:http/http.dart' as http;
//
// class LocationController extends GetxController {
//   // Text Editing Controllers
//   final pickupController = TextEditingController();
//   final dropoffController = TextEditingController();
//
//   // Reactive variables for map center
//   var mapCenter = LatLng(23.8103, 90.4125).obs; // Default: Dhaka
//   var currentAddress = 'Search location...'.obs;
//   var isLoading = false.obs;
//
//   // Set initial text if user already typed something
//   void init(String? initialPickup, String? initialDropoff) {
//     if (initialPickup != null) pickupController.text = initialPickup;
//     if (initialDropoff != null) dropoffController.text = initialDropoff;
//   }
//
//   // ✅ REVERSE GEOCODING: Convert Coordinates to Address (Using OSM Nominatim)
//   Future<void> getAddressFromLatLng(LatLng position) async {
//     isLoading.value = true;
//     mapCenter.value = position;
//
//     try {
//       final url = Uri.parse(
//         'https://nominatim.openstreetmap.org/reverse?format=json&lat=${position.latitude}&lon=${position.longitude}&zoom=18&addressdetails=1',
//       );
//
//       final response = await http.get(
//         url,
//         headers: {'User-Agent': 'com.example.chokro'}, // Required by OSM policy
//       );
//
//       if (response.statusCode == 200) {
//         final data = jsonDecode(response.body);
//         if (data['display_name'] != null) {
//           currentAddress.value = data['display_name'];
//         } else {
//           currentAddress.value = 'Unknown location';
//         }
//       } else {
//         currentAddress.value = 'Could not get address';
//       }
//     } catch (e) {
//       print('Geocoding Error: $e');
//       currentAddress.value = 'Network error. Check connection.';
//     } finally {
//       isLoading.value = false;
//     }
//   }
//
//   // ✅ FORWARD GEOCODING: Convert Address to Coordinates (Using OSM Nominatim)
//   Future<void> searchLocation(String query) async {
//     if (query.isEmpty) return;
//     isLoading.value = true;
//
//     try {
//       final url = Uri.parse(
//         'https://nominatim.openstreetmap.org/search?q=${Uri.encodeComponent(query)}&format=json&limit=1',
//       );
//
//       final response = await http.get(
//         url,
//         headers: {'User-Agent': 'com.example.chokro'},
//       );
//
//       if (response.statusCode == 200) {
//         final List data = jsonDecode(response.body);
//
//         if (data.isNotEmpty) {
//           final loc = data.first;
//           final lat = double.parse(loc['lat']);
//           final lon = double.parse(loc['lon']);
//
//           final newLatLng = LatLng(lat, lon);
//           mapCenter.value = newLatLng;
//           currentAddress.value = loc['display_name'] ?? query;
//         } else {
//           Get.snackbar('Not Found', 'Location not found. Try a different name.',
//               backgroundColor: Colors.red, colorText: Colors.white);
//         }
//       } else {
//         Get.snackbar('Error', 'Could not search location',
//             backgroundColor: Colors.red, colorText: Colors.white);
//       }
//     } catch (e) {
//       print('Search Error: $e');
//       Get.snackbar('Error', 'Network error while searching',
//           backgroundColor: Colors.red, colorText: Colors.white);
//     } finally {
//       isLoading.value = false;
//     }
//   }
//
//
//   Future<void> getCurrentLocation() async {
//     isLoading.value = true;
//     try {
//       // 1. Check if location services are enabled
//       bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
//       if (!serviceEnabled) {
//         Get.snackbar('Error', 'Location services are disabled. Please enable GPS.',
//             backgroundColor: Colors.red, colorText: Colors.white);
//         return;
//       }
//
//       // 2. Check permissions
//       LocationPermission permission = await Geolocator.checkPermission();
//       if (permission == LocationPermission.denied) {
//         permission = await Geolocator.requestPermission();
//         if (permission == LocationPermission.denied) {
//           Get.snackbar('Error', 'Location permission denied.',
//               backgroundColor: Colors.red, colorText: Colors.white);
//           return;
//         }
//       }
//
//       if (permission == LocationPermission.deniedForever) {
//         Get.snackbar('Error', 'Location permissions are permanently denied. Please enable from settings.',
//             backgroundColor: Colors.red, colorText: Colors.white);
//         return;
//       }
//
//       // 3. Get the position
//       Position position = await Geolocator.getCurrentPosition(
//         desiredAccuracy: LocationAccuracy.high,
//       );
//
//       // 4. Update the map center and fetch the address
//       final newLatLng = LatLng(position.latitude, position.longitude);
//       mapCenter.value = newLatLng;
//
//       // This will automatically fetch the address using the OSM API we set up earlier
//       await getAddressFromLatLng(newLatLng);
//
//     } catch (e) {
//       print('GPS Error: $e');
//       Get.snackbar('Error', 'Could not get current location.',
//           backgroundColor: Colors.red, colorText: Colors.white);
//     } finally {
//       isLoading.value = false;
//     }
//   }
//
//   @override
//   void onClose() {
//     pickupController.dispose();
//     dropoffController.dispose();
//     super.onClose();
//   }
// }




import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';

class LocationController extends GetxController {
  final pickupController = TextEditingController();
  final dropoffController = TextEditingController();

  var mapCenter = LatLng(23.8103, 90.4125).obs;
  var currentAddress = 'Search location...'.obs;
  var isLoading = false.obs;

  // Holds search results for the dropdown
  var searchSuggestions = <Map<String, dynamic>>[].obs;

  // Passes text from Home Screen to Map Screen
  var searchQuery = ''.obs;

  Timer? _debounce;

  void init(String? initialPickup, String? initialDropoff) {
    if (initialPickup != null) pickupController.text = initialPickup;
    if (initialDropoff != null) dropoffController.text = initialDropoff;
  }

  void onSearchChanged(String query) {
    searchQuery.value = query;
    if (_debounce?.isActive ?? false) _debounce!.cancel();

    if (query.isEmpty) {
      searchSuggestions.clear();
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 500), () async {
      try {
        final url = Uri.parse(
          'https://nominatim.openstreetmap.org/search?q=${Uri.encodeComponent(query)}&format=json&limit=5&addressdetails=1',
        );

        final response = await http.get(
          url,
          headers: {'User-Agent': 'com.example.chokro'},
        );

        if (response.statusCode == 200) {
          final List data = jsonDecode(response.body);
          searchSuggestions.value = List<Map<String, dynamic>>.from(data);
        }
      } catch (e) {
        print('Search Error: $e');
      }
    });
  }

  void selectSuggestion(Map<String, dynamic> suggestion) {
    final lat = double.parse(suggestion['lat']);
    final lon = double.parse(suggestion['lon']);

    mapCenter.value = LatLng(lat, lon);
    currentAddress.value = suggestion['display_name'];
    searchSuggestions.clear();
  }

  Future<void> getAddressFromLatLng(LatLng position) async {
    isLoading.value = true;
    mapCenter.value = position;

    try {
      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=json&lat=${position.latitude}&lon=${position.longitude}&zoom=18&addressdetails=1',
      );

      final response = await http.get(
        url,
        headers: {'User-Agent': 'com.example.chokro'},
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

  // ✅ FIXED: Bypassed the faulty isLocationServiceEnabled check
  Future<void> getCurrentLocation() async {
    isLoading.value = true;
    try {
      // 1. Check and Request Permission
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.deniedForever) {
        Get.snackbar('Permission Denied', 'Please enable location permissions from app settings.',
            backgroundColor: Colors.red, colorText: Colors.white);
        return;
      }

      // 2. Try to get the position directly (with a timeout)
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 15),
      );

      final newLatLng = LatLng(position.latitude, position.longitude);
      mapCenter.value = newLatLng;
      await getAddressFromLatLng(newLatLng);

    } on TimeoutException {
      Get.snackbar('GPS Timeout', 'Could not get a GPS signal. Ensure you are near a window or use an emulator mock location.',
          backgroundColor: Colors.orange, colorText: Colors.white);
    } on LocationServiceDisabledException {
      Get.snackbar('GPS Disabled', 'Please turn ON your device location/GPS from settings.',
          backgroundColor: Colors.red, colorText: Colors.white);
    } catch (e) {
      print('GPS Error: $e');
      Get.snackbar('Error', 'Could not get current location.',
          backgroundColor: Colors.red, colorText: Colors.white);
    } finally {
      isLoading.value = false;
    }
  }

  @override
  void onClose() {
    pickupController.dispose();
    dropoffController.dispose();
    _debounce?.cancel();
    super.onClose();
  }
}