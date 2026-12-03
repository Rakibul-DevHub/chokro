// import 'package:flutter/material.dart';
// import 'package:flutter_map/flutter_map.dart';
// import 'package:get/get.dart';
// import 'package:latlong2/latlong.dart';
// import '../controller/location_controller.dart';
//
// class MapPickerScreen extends StatelessWidget {
//   final bool isPickup;
//   final LocationController controller;
//
//   const MapPickerScreen({super.key, required this.isPickup, required this.controller});
//
//   @override
//   Widget build(BuildContext context) {
//     final mapController = MapController();
//
//     // Sync map when controller center changes (from search)
//     ever(controller.mapCenter, (LatLng pos) {
//       mapController.move(pos, 15.0);
//     });
//
//     return Scaffold(
//       appBar: AppBar(
//         title: Text(isPickup ? 'Select Pickup Point' : 'Select Dropoff Point'),
//         backgroundColor: Colors.white,
//         foregroundColor: Colors.black,
//         elevation: 1,
//       ),
//       body: Stack(
//         children: [
//           // 1. THE MAP
//           FlutterMap(
//             mapController: mapController,
//             options: MapOptions(
//               initialCenter: controller.mapCenter.value,
//               initialZoom: 15.0,
//               // FIXED: MapPosition changed to MapCamera in flutter_map v8+
//               onPositionChanged: (MapCamera camera, bool hasGesture) {
//                 if (hasGesture) {
//                   // Update address as user drags map
//                   controller.getAddressFromLatLng(camera.center);
//                 }
//               },
//             ),
//             children: [
//               TileLayer(
//                 urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
//                 userAgentPackageName: 'com.example.chokro',
//               ),
//             ],
//           ),
//
//           // 2. CENTER PIN
//           const Center(
//             child: Icon(Icons.location_on, color: Colors.red, size: 50),
//           ),
//
//           // 3. SEARCH BAR (TOP)
//           Positioned(
//             top: 16,
//             left: 16,
//             right: 16,
//             child: Container(
//               decoration: BoxDecoration(
//                 color: Colors.white,
//                 borderRadius: BorderRadius.circular(12),
//                 boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 10)],
//               ),
//               child: TextField(
//                 decoration: const InputDecoration(
//                   hintText: 'Search location...',
//                   border: InputBorder.none,
//                   prefixIcon: Icon(Icons.search),
//                   contentPadding: EdgeInsets.symmetric(vertical: 15),
//                 ),
//                 onSubmitted: (value) => controller.searchLocation(value),
//               ),
//             ),
//           ),
//
//           // 4. ADDRESS & CONFIRM BUTTON (BOTTOM)
//           Positioned(
//             bottom: 0,
//             left: 0,
//             right: 0,
//             child: Container(
//               padding: const EdgeInsets.all(20),
//               decoration: const BoxDecoration(
//                 color: Colors.white,
//                 borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
//                 boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10)],
//               ),
//               child: Column(
//                 mainAxisSize: MainAxisSize.min,
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: [
//                   const Text('Selected Location', style: TextStyle(color: Colors.grey, fontSize: 12)),
//                   const SizedBox(height: 5),
//                   Obx(() => controller.isLoading.value
//                       ? const LinearProgressIndicator()
//                       : Text(
//                     controller.currentAddress.value,
//                     style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
//                     maxLines: 2,
//                     overflow: TextOverflow.ellipsis,
//                   )),
//                   const SizedBox(height: 15),
//                   SizedBox(
//                     width: double.infinity,
//                     height: 50,
//                     child: ElevatedButton(
//                       onPressed: () {
//                         // Pass the address back to the Home Screen
//                         if (isPickup) {
//                           controller.pickupController.text = controller.currentAddress.value;
//                         } else {
//                           controller.dropoffController.text = controller.currentAddress.value;
//                         }
//                         Get.back(); // Close map
//                       },
//                       style: ElevatedButton.styleFrom(
//                         backgroundColor: const Color(0xFF22C55E),
//                         shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
//                       ),
//                       child: const Text('Confirm Location', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
//                     ),
//                   ),
//                 ],
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }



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
    final searchTextController = TextEditingController(text: controller.searchQuery.value);

    // Automatically search if text was passed from Home Screen
    if (controller.searchQuery.value.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        controller.onSearchChanged(controller.searchQuery.value);
      });
    }

    ever(controller.mapCenter, (LatLng pos) {
      mapController.move(pos, 16.0);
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
          FlutterMap(
            mapController: mapController,
            options: MapOptions(
              initialCenter: controller.mapCenter.value,
              initialZoom: 15.0,
              onPositionChanged: (MapCamera camera, bool hasGesture) {
                if (hasGesture) {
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

          const Center(
            child: Icon(Icons.location_on, color: Colors.red, size: 50),
          ),

          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: Column(
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 10)],
                  ),
                  child: TextField(
                    controller: searchTextController,
                    decoration: const InputDecoration(
                      hintText: 'Search location...',
                      border: InputBorder.none,
                      prefixIcon: Icon(Icons.search),
                      contentPadding: EdgeInsets.symmetric(vertical: 15),
                    ),
                    onChanged: (value) => controller.onSearchChanged(value),
                  ),
                ),

                Obx(() {
                  if (controller.searchSuggestions.isEmpty) return const SizedBox.shrink();

                  return Container(
                    margin: const EdgeInsets.only(top: 8),
                    constraints: const BoxConstraints(maxHeight: 250),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 10)],
                    ),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: controller.searchSuggestions.length,
                      itemBuilder: (context, index) {
                        final suggestion = controller.searchSuggestions[index];
                        return ListTile(
                          leading: const Icon(Icons.location_on, color: Colors.grey),
                          title: Text(
                            suggestion['display_name'] ?? 'Unknown',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13),
                          ),
                          onTap: () {
                            controller.selectSuggestion(suggestion);
                            searchTextController.text = suggestion['display_name'];
                            FocusScope.of(context).unfocus();
                          },
                        );
                      },
                    ),
                  );
                }),
              ],
            ),
          ),

          // ✅ UPDATED GPS BUTTON POSITIONING
          Align(
            alignment: const Alignment(0.9, 0.4), // Moves it to the right side, above bottom sheet
            child: FloatingActionButton(
              backgroundColor: Colors.white,
              foregroundColor: Colors.blue,
              elevation: 4,
              onPressed: () => controller.getCurrentLocation(),
              child: const Icon(Icons.my_location),
            ),
          ),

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
                        if (isPickup) {
                          controller.pickupController.text = controller.currentAddress.value;
                        } else {
                          controller.dropoffController.text = controller.currentAddress.value;
                        }
                        controller.searchQuery.value = '';
                        Get.back();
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