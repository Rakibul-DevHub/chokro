/**

import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

typedef JsonMap = Map<String, dynamic>;

class LocationController extends GetxController {
  final TextEditingController pickupController = TextEditingController();
  final TextEditingController dropoffController = TextEditingController();

  final Rx<LatLng> mapCenter = const LatLng(23.8103, 90.4125).obs;
  final RxString currentAddress = 'Select your location'.obs;

  final RxBool isLoading = false.obs;
  final RxBool isSearching = false.obs;
  final RxBool isGettingLocation = false.obs;

  final RxList<JsonMap> searchSuggestions = <JsonMap>[].obs;

  final RxString searchQuery = ''.obs;

  Timer? _searchDebounce;
  Timer? _reverseDebounce;

  http.Client? _activeSearchClient;

  int _searchRequestId = 0;
  int _reverseRequestId = 0;

  static const String _userAgent = 'ChokroApp/1.0';

  void init(String? initialPickup, String? initialDropoff) {
    if (initialPickup != null) {
      pickupController.text = initialPickup;
    }
    if (initialDropoff != null) {
      dropoffController.text = initialDropoff;
    }
  }

  void onSearchChanged(String query) {
    searchQuery.value = query;
    _searchDebounce?.cancel();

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
            searchSuggestions.value = List<JsonMap>.from(data);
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

  Future<List<JsonMap>> searchPlacesOnce(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    final client = http.Client();
    try {
      final uri = Uri.https(
        'nominatim.openstreetmap.org',
        '/search',
        {
          'q': trimmed,
          'format': 'jsonv2',
          'addressdetails': '1',
          'limit': '5',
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
          .timeout(const Duration(seconds: 12));

      if (response.statusCode != 200) {
        debugPrint('AI Location Search HTTP Error: ${response.statusCode}');
        return const [];
      }

      final List<dynamic> decoded = jsonDecode(response.body);
      return decoded.whereType<JsonMap>().toList();
    } catch (e) {
      debugPrint('AI Location Search Error: $e');
      return const [];
    } finally {
      client.close();
    }
  }

  Future<JsonMap?> resolveCurrentGpsPlace() async {
    try {
      final bool serviceEnabled =
      await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }

      final Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );

      String address = 'Current GPS Location';
      final client = http.Client();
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

        final response = await client
            .get(
          uri,
          headers: {
            'User-Agent': _userAgent,
            'Accept': 'application/json',
          },
        )
            .timeout(const Duration(seconds: 12));

        if (response.statusCode == 200) {
          final JsonMap data = jsonDecode(response.body) as JsonMap;
          address = data['display_name']?.toString() ?? address;
        }
      } catch (e) {
        debugPrint('AI Reverse Geocoding Error: $e');
      } finally {
        client.close();
      }

      return {
        'display_name': address,
        'lat': position.latitude,
        'lng': position.longitude,
      };
    } catch (e) {
      debugPrint('AI Current GPS Error: $e');
      return null;
    }
  }

  void selectSuggestion(JsonMap suggestion) {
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

    _reverseDebounce?.cancel();
    _reverseRequestId++;

    mapCenter.value = selectedLocation;
    currentAddress.value =
        suggestion['display_name']?.toString() ?? 'Unknown location';
    isLoading.value = false;
    searchQuery.value = suggestion['display_name']?.toString() ?? '';
    searchSuggestions.clear();
  }

  void updateMapCenter(LatLng position) {
    mapCenter.value = position;
  }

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

          if (requestId != _reverseRequestId) return;

          if (response.statusCode == 200) {
            final JsonMap data = jsonDecode(response.body);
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

      final LatLng newLocation = LatLng(
        position.latitude,
        position.longitude,
      );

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

  void confirmPickupLocation() {
    pickupController.text = currentAddress.value;
  }

  void confirmDropoffLocation() {
    dropoffController.text = currentAddress.value;
  }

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
*/




import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

typedef JsonMap = Map<String, dynamic>;

class LocationController extends GetxController {
  final TextEditingController pickupController = TextEditingController();
  final TextEditingController dropoffController = TextEditingController();

  final Rx<LatLng> mapCenter = const LatLng(23.8103, 90.4125).obs;
  final RxString currentAddress = 'Select your location'.obs;

  final RxBool isLoading = false.obs;
  final RxBool isSearching = false.obs;
  final RxBool isGettingLocation = false.obs;

  final RxList<JsonMap> searchSuggestions = <JsonMap>[].obs;

  final RxString searchQuery = ''.obs;

  Timer? _searchDebounce;
  Timer? _reverseDebounce;

  http.Client? _activeSearchClient;

  int _searchRequestId = 0;
  int _reverseRequestId = 0;

  static const String _userAgent = 'ChokroApp/1.0';

  void init(String? initialPickup, String? initialDropoff) {
    if (initialPickup != null) {
      pickupController.text = initialPickup;
    }
    if (initialDropoff != null) {
      dropoffController.text = initialDropoff;
    }
  }

  void onSearchChanged(String query) {
    searchQuery.value = query;
    _searchDebounce?.cancel();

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
            searchSuggestions.value = List<JsonMap>.from(data);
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

  Future<List<JsonMap>> searchPlacesOnce(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    final client = http.Client();
    try {
      final uri = Uri.https(
        'nominatim.openstreetmap.org',
        '/search',
        {
          'q': trimmed,
          'format': 'jsonv2',
          'addressdetails': '1',
          'limit': '5',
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
          .timeout(const Duration(seconds: 12));

      if (response.statusCode != 200) {
        debugPrint('AI Location Search HTTP Error: ${response.statusCode}');
        return const [];
      }

      final List<dynamic> decoded = jsonDecode(response.body);
      return decoded.whereType<JsonMap>().toList();
    } catch (e) {
      debugPrint('AI Location Search Error: $e');
      return const [];
    } finally {
      client.close();
    }
  }

  Future<JsonMap?> resolveCurrentGpsPlace() async {
    try {
      final bool serviceEnabled =
      await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }

      final Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );

      String address = 'Current GPS Location';
      final client = http.Client();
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

        final response = await client
            .get(
          uri,
          headers: {
            'User-Agent': _userAgent,
            'Accept': 'application/json',
          },
        )
            .timeout(const Duration(seconds: 12));

        if (response.statusCode == 200) {
          final JsonMap data = jsonDecode(response.body) as JsonMap;
          address = data['display_name']?.toString() ?? address;
        }
      } catch (e) {
        debugPrint('AI Reverse Geocoding Error: $e');
      } finally {
        client.close();
      }

      return {
        'display_name': address,
        'lat': position.latitude,
        'lng': position.longitude,
      };
    } catch (e) {
      debugPrint('AI Current GPS Error: $e');
      return null;
    }
  }

  void selectSuggestion(JsonMap suggestion) {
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

    _reverseDebounce?.cancel();
    _reverseRequestId++;

    mapCenter.value = selectedLocation;
    currentAddress.value =
        suggestion['display_name']?.toString() ?? 'Unknown location';
    isLoading.value = false;
    searchQuery.value = suggestion['display_name']?.toString() ?? '';
    searchSuggestions.clear();
  }

  void updateMapCenter(LatLng position) {
    mapCenter.value = position;
  }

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

          if (requestId != _reverseRequestId) return;

          if (response.statusCode == 200) {
            final JsonMap data = jsonDecode(response.body);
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

      final LatLng newLocation = LatLng(
        position.latitude,
        position.longitude,
      );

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

  void confirmPickupLocation() {
    pickupController.text = currentAddress.value;
  }

  void confirmDropoffLocation() {
    dropoffController.text = currentAddress.value;
  }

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
