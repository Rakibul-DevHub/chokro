// import 'dart:async';
// import 'dart:convert';
// import 'package:flutter/material.dart';
// import 'package:get/get.dart';
// import 'package:latlong2/latlong.dart';
// import 'package:http/http.dart' as http;
// import 'package:geolocator/geolocator.dart';
//
// class LocationController extends GetxController {
//   // Pickup and drop-off text fields
//   final TextEditingController pickupController =
//   TextEditingController();
//
//   final TextEditingController dropoffController =
//   TextEditingController();
//
//   // Default location: Dhaka, Bangladesh
//   final Rx<LatLng> mapCenter =
//       LatLng(23.8103, 90.4125).obs;
//
//   final RxString currentAddress =
//       'Select your location'.obs;
//
//   final RxBool isLoading = false.obs;
//   final RxBool isSearching = false.obs;
//   final RxBool isGettingLocation = false.obs;
//
//   final RxList<Map<String, dynamic>> searchSuggestions =
//       <Map<String, dynamic>>[].obs;
//
//   final RxString searchQuery = ''.obs;
//
//   Timer? _searchDebounce;
//   Timer? _reverseDebounce;
//
//   http.Client? _activeSearchClient;
//
//   int _searchRequestId = 0;
//   int _reverseRequestId = 0;
//
//   static const String _userAgent = 'ChokroApp/1.0';
//
//   // --------------------------------------------------
//   // INITIALIZATION
//   // --------------------------------------------------
//
//   void init(String? initialPickup, String? initialDropoff) {
//     if (initialPickup != null) {
//       pickupController.text = initialPickup;
//     }
//
//     if (initialDropoff != null) {
//       dropoffController.text = initialDropoff;
//     }
//   }
//
//   // --------------------------------------------------
//   // SEARCH LOCATION
//   // --------------------------------------------------
//
//   void onSearchChanged(String query) {
//     searchQuery.value = query;
//
//     _searchDebounce?.cancel();
//
//     // Invalidate previous search requests immediately.
//     final requestId = ++_searchRequestId;
//
//     if (query.trim().isEmpty) {
//       _activeSearchClient?.close();
//       _activeSearchClient = null;
//
//       searchSuggestions.clear();
//       isSearching.value = false;
//       return;
//     }
//
//     _searchDebounce = Timer(
//       const Duration(milliseconds: 1100),
//           () async {
//         _activeSearchClient?.close();
//
//         final client = http.Client();
//         _activeSearchClient = client;
//
//         isSearching.value = true;
//
//         try {
//           final uri = Uri.https(
//             'nominatim.openstreetmap.org',
//             '/search',
//             {
//               'q': query.trim(),
//               'format': 'jsonv2',
//               'addressdetails': '1',
//               'limit': '8',
//               'countrycodes': 'bd',
//               'accept-language': 'bn,en',
//             },
//           );
//
//           final response = await client
//               .get(
//             uri,
//             headers: {
//               'User-Agent': _userAgent,
//               'Accept': 'application/json',
//             },
//           )
//               .timeout(const Duration(seconds: 15));
//
//           if (requestId != _searchRequestId) return;
//
//           if (response.statusCode == 200) {
//             final List data = jsonDecode(response.body);
//
//             searchSuggestions.value =
//             List<Map<String, dynamic>>.from(data);
//           } else {
//             searchSuggestions.clear();
//
//             debugPrint(
//               'Search HTTP Error: ${response.statusCode}',
//             );
//           }
//         } catch (e) {
//           if (requestId == _searchRequestId) {
//             searchSuggestions.clear();
//             debugPrint('Location Search Error: $e');
//           }
//         } finally {
//           if (requestId == _searchRequestId) {
//             isSearching.value = false;
//
//             client.close();
//             _activeSearchClient = null;
//           }
//         }
//       },
//     );
//   }
//
//   // --------------------------------------------------
//   // SELECT SEARCH SUGGESTION
//   // --------------------------------------------------
//
//   void selectSuggestion(
//       Map<String, dynamic> suggestion,
//       ) {
//     final double? latitude = double.tryParse(
//       suggestion['lat']?.toString() ?? '',
//     );
//
//     final double? longitude = double.tryParse(
//       suggestion['lon']?.toString() ?? '',
//     );
//
//     if (latitude == null || longitude == null) {
//       Get.snackbar(
//         'Invalid Location',
//         'Could not read the selected location.',
//       );
//       return;
//     }
//
//     final LatLng selectedLocation =
//     LatLng(latitude, longitude);
//
//     // Cancel old address requests.
//     _reverseDebounce?.cancel();
//     _reverseRequestId++;
//
//     mapCenter.value = selectedLocation;
//
//     currentAddress.value =
//         suggestion['display_name']?.toString() ??
//             'Unknown location';
//
//     isLoading.value = false;
//
//     searchQuery.value =
//         suggestion['display_name']?.toString() ?? '';
//
//     searchSuggestions.clear();
//   }
//
//   // --------------------------------------------------
//   // UPDATE MAP CENTER
//   // --------------------------------------------------
//
//   void updateMapCenter(LatLng position) {
//     mapCenter.value = position;
//   }
//
//   // --------------------------------------------------
//   // REVERSE GEOCODING
//   // GET ADDRESS FROM MAP COORDINATES
//   // --------------------------------------------------
//
//   Future<void> getAddressFromLatLng(
//       LatLng position,
//       ) async {
//     _reverseDebounce?.cancel();
//
//     final int requestId = ++_reverseRequestId;
//
//     isLoading.value = true;
//
//     currentAddress.value = 'Finding location...';
//
//     _reverseDebounce = Timer(
//       const Duration(milliseconds: 1200),
//           () async {
//         try {
//           final uri = Uri.https(
//             'nominatim.openstreetmap.org',
//             '/reverse',
//             {
//               'format': 'jsonv2',
//               'lat': position.latitude.toString(),
//               'lon': position.longitude.toString(),
//               'zoom': '18',
//               'addressdetails': '1',
//               'accept-language': 'bn,en',
//             },
//           );
//
//           final response = await http
//               .get(
//             uri,
//             headers: {
//               'User-Agent': _userAgent,
//               'Accept': 'application/json',
//             },
//           )
//               .timeout(const Duration(seconds: 15));
//
//           // Ignore outdated responses.
//           if (requestId != _reverseRequestId) return;
//
//           if (response.statusCode == 200) {
//             final Map<String, dynamic> data =
//             jsonDecode(response.body);
//
//             currentAddress.value =
//                 data['display_name']?.toString() ??
//                     'Unknown location';
//           } else {
//             currentAddress.value =
//             'Unable to find address';
//           }
//         } catch (e) {
//           if (requestId == _reverseRequestId) {
//             debugPrint('Reverse Geocoding Error: $e');
//
//             currentAddress.value =
//             'Network error. Please try again.';
//           }
//         } finally {
//           if (requestId == _reverseRequestId) {
//             isLoading.value = false;
//           }
//         }
//       },
//     );
//   }
//
//   // --------------------------------------------------
//   // GET CURRENT GPS LOCATION
//   // --------------------------------------------------
//
//   Future<void> getCurrentLocation() async {
//     if (isGettingLocation.value) return;
//
//     isGettingLocation.value = true;
//
//     try {
//       // Check GPS service.
//       final bool serviceEnabled =
//       await Geolocator.isLocationServiceEnabled();
//
//       if (!serviceEnabled) {
//         Get.snackbar(
//           'GPS Disabled',
//           'Please enable location services on your phone.',
//           backgroundColor: Colors.red,
//           colorText: Colors.white,
//         );
//
//         await Geolocator.openLocationSettings();
//         return;
//       }
//
//       // Check permission.
//       LocationPermission permission =
//       await Geolocator.checkPermission();
//
//       if (permission == LocationPermission.denied) {
//         permission =
//         await Geolocator.requestPermission();
//       }
//
//       if (permission == LocationPermission.denied) {
//         Get.snackbar(
//           'Permission Required',
//           'Please allow location permission.',
//         );
//         return;
//       }
//
//       if (permission == LocationPermission.deniedForever) {
//         Get.snackbar(
//           'Permission Denied',
//           'Please enable location permission from app settings.',
//         );
//
//         await Geolocator.openAppSettings();
//         return;
//       }
//
//       // Get accurate device location.
//       final Position position =
//       await Geolocator.getCurrentPosition(
//         locationSettings: const LocationSettings(
//           accuracy: LocationAccuracy.bestForNavigation,
//           timeLimit: Duration(seconds: 25),
//         ),
//       );
//
//       final LatLng newLocation = LatLng(
//         position.latitude,
//         position.longitude,
//       );
//
//       // Move map to GPS coordinates.
//       mapCenter.value = newLocation;
//
//       // Cancel pending search.
//       _searchDebounce?.cancel();
//       _activeSearchClient?.close();
//       _activeSearchClient = null;
//
//       searchSuggestions.clear();
//       searchQuery.value = '';
//
//       // Get address for the new coordinates.
//       await getAddressFromLatLng(newLocation);
//
//       debugPrint('GPS Latitude: ${position.latitude}');
//       debugPrint('GPS Longitude: ${position.longitude}');
//       debugPrint('GPS Accuracy: ${position.accuracy} meters');
//
//       if (position.accuracy > 100) {
//         Get.snackbar(
//           'Low GPS Accuracy',
//           'Your location may be approximate. Try again outdoors.',
//         );
//       }
//     } on TimeoutException {
//       Get.snackbar(
//         'GPS Timeout',
//         'Could not get your location. Please try again.',
//         backgroundColor: Colors.orange,
//         colorText: Colors.white,
//       );
//     } on LocationServiceDisabledException {
//       Get.snackbar(
//         'GPS Disabled',
//         'Please turn on your device location.',
//       );
//     } catch (e) {
//       debugPrint('GPS Error: $e');
//
//       Get.snackbar(
//         'Location Error',
//         'Could not get your current location.',
//         backgroundColor: Colors.red,
//         colorText: Colors.white,
//       );
//     } finally {
//       isGettingLocation.value = false;
//     }
//   }
//
//   // --------------------------------------------------
//   // CONFIRM PICKUP LOCATION
//   // --------------------------------------------------
//
//   void confirmPickupLocation() {
//     pickupController.text = currentAddress.value;
//   }
//
//   // --------------------------------------------------
//   // CONFIRM DROPOFF LOCATION
//   // --------------------------------------------------
//
//   void confirmDropoffLocation() {
//     dropoffController.text = currentAddress.value;
//   }
//
//   // --------------------------------------------------
//   // CLEANUP
//   // --------------------------------------------------
//
//   @override
//   void onClose() {
//     _searchDebounce?.cancel();
//     _reverseDebounce?.cancel();
//
//     _activeSearchClient?.close();
//
//     pickupController.dispose();
//     dropoffController.dispose();
//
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
  // Pickup and drop-off text fields
  final TextEditingController pickupController = TextEditingController();
  final TextEditingController dropoffController = TextEditingController();

  // Default location: Dhaka, Bangladesh
  final Rx<LatLng> mapCenter = LatLng(23.8103, 90.4125).obs;

  final RxString currentAddress = 'Select your location'.obs;

  final RxBool isLoading = false.obs;
  final RxBool isSearching = false.obs;
  final RxBool isGettingLocation = false.obs;

  final RxList<Map<String, dynamic>> searchSuggestions =
      <Map<String, dynamic>>[].obs;

  final RxString searchQuery = ''.obs;

  Timer? _searchDebounce;
  Timer? _reverseDebounce;

  http.Client? _activeSearchClient;

  int _searchRequestId = 0;
  int _reverseRequestId = 0;

  static const String _userAgent = 'ChokroApp/1.0';

  // --------------------------------------------------
  // INITIALIZATION
  // --------------------------------------------------

  void init(String? initialPickup, String? initialDropoff) {
    if (initialPickup != null) {
      pickupController.text = initialPickup;
    }
    if (initialDropoff != null) {
      dropoffController.text = initialDropoff;
    }
  }

  // --------------------------------------------------
  // SEARCH LOCATION
  // --------------------------------------------------

  void onSearchChanged(String query) {
    searchQuery.value = query;

    _searchDebounce?.cancel();

    // Invalidate previous search requests immediately.
    final requestId = ++_searchRequestId;

    if (query.trim().isEmpty) {
      _activeSearchClient?.close();
      _activeSearchClient = null;

      searchSuggestions.clear();
      isSearching.value = false;
      return;
    }

    _searchDebounce = Timer(
      const Duration(milliseconds: 1100),
          () async {
        _activeSearchClient?.close();

        final client = http.Client();
        _activeSearchClient = client;

        isSearching.value = true;

        try {
          final uri = Uri.https(
            'nominatim.openstreetmap.org',
            '/search',
            {
              'q': query.trim(),
              'format': 'jsonv2',
              'addressdetails': '1',
              'limit': '8',
              'countrycodes': 'bd',
              'accept-language': 'bn,en',
            },
          );

          final response = await client
              .get(
            uri,
            headers: {
              'User-Agent': _userAgent,
              'Accept': 'application/json',
            },
          )
              .timeout(const Duration(seconds: 15));

          if (requestId != _searchRequestId) return;

          if (response.statusCode == 200) {
            final List data = jsonDecode(response.body);
            searchSuggestions.value =
            List<Map<String, dynamic>>.from(data);
          } else {
            searchSuggestions.clear();
            debugPrint('Search HTTP Error: ${response.statusCode}');
          }
        } catch (e) {
          if (requestId == _searchRequestId) {
            searchSuggestions.clear();
            debugPrint('Location Search Error: $e');
          }
        } finally {
          if (requestId == _searchRequestId) {
            isSearching.value = false;
            client.close();
            _activeSearchClient = null;
          }
        }
      },
    );
  }

  // --------------------------------------------------
  // SELECT SEARCH SUGGESTION
  // --------------------------------------------------

  void selectSuggestion(Map<String, dynamic> suggestion) {
    final double? latitude =
    double.tryParse(suggestion['lat']?.toString() ?? '');
    final double? longitude =
    double.tryParse(suggestion['lon']?.toString() ?? '');

    if (latitude == null || longitude == null) {
      Get.snackbar(
        'Invalid Location',
        'Could not read the selected location.',
      );
      return;
    }

    final LatLng selectedLocation = LatLng(latitude, longitude);

    // Cancel old address requests.
    _reverseDebounce?.cancel();
    _reverseRequestId++;

    mapCenter.value = selectedLocation;

    currentAddress.value =
        suggestion['display_name']?.toString() ?? 'Unknown location';

    isLoading.value = false;

    searchQuery.value = suggestion['display_name']?.toString() ?? '';

    searchSuggestions.clear();
  }

  // --------------------------------------------------
  // UPDATE MAP CENTER
  // --------------------------------------------------

  void updateMapCenter(LatLng position) {
    mapCenter.value = position;
  }

  // --------------------------------------------------
  // REVERSE GEOCODING
  // --------------------------------------------------

  Future<void> getAddressFromLatLng(LatLng position) async {
    _reverseDebounce?.cancel();

    final int requestId = ++_reverseRequestId;

    isLoading.value = true;
    currentAddress.value = 'Finding location...';

    _reverseDebounce = Timer(
      const Duration(milliseconds: 1200),
          () async {
        try {
          final uri = Uri.https(
            'nominatim.openstreetmap.org',
            '/reverse',
            {
              'format': 'jsonv2',
              'lat': position.latitude.toString(),
              'lon': position.longitude.toString(),
              'zoom': '18',
              'addressdetails': '1',
              'accept-language': 'bn,en',
            },
          );

          final response = await http
              .get(
            uri,
            headers: {
              'User-Agent': _userAgent,
              'Accept': 'application/json',
            },
          )
              .timeout(const Duration(seconds: 15));

          // Ignore outdated responses.
          if (requestId != _reverseRequestId) return;

          if (response.statusCode == 200) {
            final Map<String, dynamic> data = jsonDecode(response.body);
            currentAddress.value =
                data['display_name']?.toString() ?? 'Unknown location';
          } else {
            currentAddress.value = 'Unable to find address';
          }
        } catch (e) {
          if (requestId == _reverseRequestId) {
            debugPrint('Reverse Geocoding Error: $e');
            currentAddress.value = 'Network error. Please try again.';
          }
        } finally {
          if (requestId == _reverseRequestId) {
            isLoading.value = false;
          }
        }
      },
    );
  }

  // --------------------------------------------------
  // GET CURRENT GPS LOCATION
  // --------------------------------------------------

  Future<void> getCurrentLocation() async {
    if (isGettingLocation.value) return;

    isGettingLocation.value = true;

    try {
      final bool serviceEnabled =
      await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        Get.snackbar(
          'GPS Disabled',
          'Please enable location services on your phone.',
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
        await Geolocator.openLocationSettings();
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        Get.snackbar(
          'Permission Required',
          'Please allow location permission.',
        );
        return;
      }

      if (permission == LocationPermission.deniedForever) {
        Get.snackbar(
          'Permission Denied',
          'Please enable location permission from app settings.',
        );
        await Geolocator.openAppSettings();
        return;
      }

      final Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          timeLimit: Duration(seconds: 25),
        ),
      );

      final LatLng newLocation =
      LatLng(position.latitude, position.longitude);

      mapCenter.value = newLocation;

      _searchDebounce?.cancel();
      _activeSearchClient?.close();
      _activeSearchClient = null;

      searchSuggestions.clear();
      searchQuery.value = '';

      await getAddressFromLatLng(newLocation);

      debugPrint('GPS Latitude: ${position.latitude}');
      debugPrint('GPS Longitude: ${position.longitude}');
      debugPrint('GPS Accuracy: ${position.accuracy} meters');

      if (position.accuracy > 100) {
        Get.snackbar(
          'Low GPS Accuracy',
          'Your location may be approximate. Try again outdoors.',
        );
      }
    } on TimeoutException {
      Get.snackbar(
        'GPS Timeout',
        'Could not get your location. Please try again.',
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
    } on LocationServiceDisabledException {
      Get.snackbar(
        'GPS Disabled',
        'Please turn on your device location.',
      );
    } catch (e) {
      debugPrint('GPS Error: $e');
      Get.snackbar(
        'Location Error',
        'Could not get your current location.',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    } finally {
      isGettingLocation.value = false;
    }
  }

  // --------------------------------------------------
  // CONFIRM PICKUP / DROPOFF
  // (Kept for backwards compatibility — the HomeScreen now uses the
  //  return value of MapPickerScreen instead of these setters.)
  // --------------------------------------------------

  void confirmPickupLocation() {
    pickupController.text = currentAddress.value;
  }

  void confirmDropoffLocation() {
    dropoffController.text = currentAddress.value;
  }

  // --------------------------------------------------
  // CLEANUP
  // --------------------------------------------------

  @override
  void onClose() {
    _searchDebounce?.cancel();
    _reverseDebounce?.cancel();

    _activeSearchClient?.close();
    _activeSearchClient = null;

    pickupController.dispose();
    dropoffController.dispose();

    super.onClose();
  }
}