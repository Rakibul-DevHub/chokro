import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:get/get.dart';
import 'package:latlong2/latlong.dart';
import '../controller/location_controller.dart';

class MapPickerScreen extends StatelessWidget {
  final bool isPickup;
  final LocationController controller;

  const MapPickerScreen({super.key, required this.isPickup, required this.controller});

  @override
  Widget build(BuildContext context) {
    final mapController = MapController();

    // Sync map when controller center changes (from search)
    ever(controller.mapCenter, (LatLng pos) {
      mapController.move(pos, 15.0);
    });

    return Scaffold(
      appBar: AppBar(
        title: Text(isPickup ? 'Select Pickup Point' : 'Select Dropoff Point'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 1,
      ),
      body: Stack(
        children: [
          // 1. THE MAP
          FlutterMap(
            mapController: mapController,
            options: MapOptions(
              initialCenter: controller.mapCenter.value,
              initialZoom: 15.0,
              // FIXED: MapPosition changed to MapCamera in flutter_map v8+
              onPositionChanged: (MapCamera camera, bool hasGesture) {
                if (hasGesture) {
                  // Update address as user drags map
                  controller.getAddressFromLatLng(camera.center);
                }
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.chokro',
              ),
            ],
          ),

          // 2. CENTER PIN
          const Center(
            child: Icon(Icons.location_on, color: Colors.red, size: 50),
          ),

          // 3. SEARCH BAR (TOP)
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 10)],
              ),
              child: TextField(
                decoration: const InputDecoration(
                  hintText: 'Search location...',
                  border: InputBorder.none,
                  prefixIcon: Icon(Icons.search),
                  contentPadding: EdgeInsets.symmetric(vertical: 15),
                ),
                onSubmitted: (value) => controller.searchLocation(value),
              ),
            ),
          ),

          // 4. ADDRESS & CONFIRM BUTTON (BOTTOM)
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10)],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Selected Location', style: TextStyle(color: Colors.grey, fontSize: 12)),
                  const SizedBox(height: 5),
                  Obx(() => controller.isLoading.value
                      ? const LinearProgressIndicator()
                      : Text(
                    controller.currentAddress.value,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  )),
                  const SizedBox(height: 15),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: () {
                        // Pass the address back to the Home Screen
                        if (isPickup) {
                          controller.pickupController.text = controller.currentAddress.value;
                        } else {
                          controller.dropoffController.text = controller.currentAddress.value;
                        }
                        Get.back(); // Close map
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF22C55E),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('Confirm Location', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}