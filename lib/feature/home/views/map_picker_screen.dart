// import 'package:flutter/material.dart';
// import 'package:flutter_map/flutter_map.dart';
// import 'package:get/get.dart';
// import 'package:latlong2/latlong.dart';
//
// import '../controller/location_controller.dart';
//
// class MapPickerScreen extends StatefulWidget {
//   final bool isPickup;
//   final LocationController controller;
//
//   const MapPickerScreen({
//     super.key,
//     required this.isPickup,
//     required this.controller,
//   });
//
//   @override
//   State<MapPickerScreen> createState() =>
//       _MapPickerScreenState();
// }
//
// class _MapPickerScreenState extends State<MapPickerScreen> {
//   late final MapController mapController;
//   late final TextEditingController searchTextController;
//
//   Worker? _centerWorker;
//
//   bool _mapReady = false;
//
//   LocationController get controller => widget.controller;
//
//   @override
//   void initState() {
//     super.initState();
//
//     mapController = MapController();
//
//     searchTextController = TextEditingController(
//       text: controller.searchQuery.value,
//     );
//
//     // Listen for GPS and search location changes.
//     _centerWorker = ever<LatLng>(
//       controller.mapCenter,
//           (LatLng position) {
//         if (!_mapReady) return;
//
//         try {
//           final currentCenter =
//               mapController.camera.center;
//
//           final bool sameLocation =
//               (currentCenter.latitude -
//                   position.latitude)
//                   .abs() <
//                   0.000001 &&
//                   (currentCenter.longitude -
//                       position.longitude)
//                       .abs() <
//                       0.000001;
//
//           if (!sameLocation) {
//             mapController.move(
//               position,
//               16.0,
//             );
//           }
//         } catch (e) {
//           debugPrint('Map movement error: $e');
//         }
//       },
//     );
//
//     // Search automatically if a query was passed
//     // from the previous screen.
//     WidgetsBinding.instance.addPostFrameCallback((_) {
//       if (!mounted) return;
//
//       final query = controller.searchQuery.value;
//
//       if (query.trim().isNotEmpty) {
//         controller.onSearchChanged(query);
//       }
//     });
//   }
//
//   @override
//   void dispose() {
//     _centerWorker?.dispose();
//
//     searchTextController.dispose();
//
//     mapController.dispose();
//
//     super.dispose();
//   }
//
//   // --------------------------------------------------
//   // MAP READY
//   // --------------------------------------------------
//
//   void _onMapReady() {
//     _mapReady = true;
//
//     final position = controller.mapCenter.value;
//
//     mapController.move(position, 16.0);
//
//     // Fetch initial address.
//     controller.getAddressFromLatLng(position);
//   }
//
//   // --------------------------------------------------
//   // MAP MOVEMENT
//   // --------------------------------------------------
//
//   void _onMapPositionChanged(
//       MapCamera camera,
//       bool hasGesture,
//       ) {
//     if (!hasGesture) return;
//
//     // Keep selected coordinates synchronized.
//     controller.updateMapCenter(camera.center);
//
//     // Get address after map stops moving.
//     controller.getAddressFromLatLng(camera.center);
//   }
//
//   // --------------------------------------------------
//   // SEARCH
//   // --------------------------------------------------
//
//   void _onSearchChanged(String value) {
//     controller.onSearchChanged(value);
//   }
//
//   void _selectSearchResult(
//       Map<String, dynamic> suggestion,
//       ) {
//     controller.selectSuggestion(suggestion);
//
//     searchTextController.text =
//         suggestion['display_name']?.toString() ?? '';
//
//     searchTextController.selection =
//         TextSelection.collapsed(
//           offset: searchTextController.text.length,
//         );
//
//     FocusScope.of(context).unfocus();
//   }
//
//   // --------------------------------------------------
//   // GPS
//   // --------------------------------------------------
//
//   Future<void> _goToCurrentLocation() async {
//     FocusScope.of(context).unfocus();
//
//     await controller.getCurrentLocation();
//   }
//
//   // --------------------------------------------------
//   // CONFIRM LOCATION
//   // --------------------------------------------------
//
//   void _confirmLocation() {
//     if (controller.isLoading.value) {
//       Get.snackbar(
//         'Please wait',
//         'Finding your selected address.',
//       );
//       return;
//     }
//
//     final address = controller.currentAddress.value;
//
//     if (address.isEmpty ||
//         address == 'Finding location...' ||
//         address == 'Select your location' ||
//         address == 'Unknown location') {
//       Get.snackbar(
//         'Invalid Location',
//         'Please select a valid location first.',
//       );
//       return;
//     }
//
//     if (widget.isPickup) {
//       controller.confirmPickupLocation();
//     } else {
//       controller.confirmDropoffLocation();
//     }
//
//     controller.searchQuery.value = '';
//     controller.searchSuggestions.clear();
//
//     Get.back();
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       backgroundColor: Colors.white,
//
//       // ------------------------------------------------
//       // APP BAR
//       // ------------------------------------------------
//
//       appBar: AppBar(
//         title: Text(
//           widget.isPickup
//               ? 'Select Pickup Point'
//               : 'Select Dropoff Point',
//         ),
//         backgroundColor: Colors.white,
//         foregroundColor: Colors.black,
//         elevation: 1,
//         centerTitle: true,
//       ),
//
//       body: Stack(
//         children: [
//
//           // ==============================================
//           // MAP
//           // ==============================================
//
//           FlutterMap(
//             mapController: mapController,
//
//             options: MapOptions(
//               initialCenter: controller.mapCenter.value,
//               initialZoom: 16.0,
//               minZoom: 3.0,
//               maxZoom: 19.0,
//
//               onMapReady: _onMapReady,
//
//               onPositionChanged:
//               _onMapPositionChanged,
//             ),
//
//             children: [
//
//               // OpenStreetMap tiles
//               TileLayer(
//                 urlTemplate:
//                 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
//
//                 userAgentPackageName:
//                 'com.example.chokro',
//
//                 maxNativeZoom: 19,
//
//                 errorTileCallback:
//                     (tile, error, stackTrace) {
//                   debugPrint(
//                     'Map Tile Error: $error',
//                   );
//                 },
//               ),
//
//               // OpenStreetMap attribution
//               RichAttributionWidget(
//                 attributions: [
//                   TextSourceAttribution(
//                     '© OpenStreetMap contributors',
//                     onTap: () {
//                       debugPrint(
//                         'OpenStreetMap attribution',
//                       );
//                     },
//                   ),
//                 ],
//               ),
//             ],
//           ),
//
//           // ==============================================
//           // FIXED CENTER MARKER
//           // ==============================================
//
//           const IgnorePointer(
//             child: Center(
//               child: Padding(
//                 padding: EdgeInsets.only(
//                   bottom: 30,
//                 ),
//                 child: Icon(
//                   Icons.location_on,
//                   color: Colors.red,
//                   size: 50,
//                 ),
//               ),
//             ),
//           ),
//
//           // ==============================================
//           // SEARCH BAR AND SUGGESTIONS
//           // ==============================================
//
//           Positioned(
//             top: 16,
//             left: 16,
//             right: 16,
//
//             child: Column(
//               children: [
//
//                 // Search field
//                 Container(
//                   decoration: BoxDecoration(
//                     color: Colors.white,
//                     borderRadius:
//                     BorderRadius.circular(12),
//                     boxShadow: const [
//                       BoxShadow(
//                         color: Colors.black12,
//                         blurRadius: 10,
//                       ),
//                     ],
//                   ),
//
//                   child: TextField(
//                     controller: searchTextController,
//
//                     textInputAction:
//                     TextInputAction.search,
//
//                     decoration: InputDecoration(
//                       hintText: 'Search location...',
//                       border: InputBorder.none,
//
//                       prefixIcon: const Icon(
//                         Icons.search,
//                       ),
//
//                       suffixIcon: Obx(() {
//                         if (controller.isSearching.value) {
//                           return const Padding(
//                             padding: EdgeInsets.all(12),
//                             child: SizedBox(
//                               width: 18,
//                               height: 18,
//                               child:
//                               CircularProgressIndicator(
//                                 strokeWidth: 2,
//                               ),
//                             ),
//                           );
//                         }
//
//                         if (searchTextController.text
//                             .isNotEmpty) {
//                           return IconButton(
//                             icon: const Icon(
//                               Icons.close,
//                             ),
//                             onPressed: () {
//                               searchTextController.clear();
//
//                               controller.onSearchChanged('');
//
//                               FocusScope.of(context)
//                                   .unfocus();
//                             },
//                           );
//                         }
//
//                         return const SizedBox.shrink();
//                       }),
//
//                       contentPadding:
//                       const EdgeInsets.symmetric(
//                         vertical: 15,
//                       ),
//                     ),
//
//                     onChanged: _onSearchChanged,
//                   ),
//                 ),
//
//                 // Search suggestions
//                 Obx(() {
//                   if (controller.searchSuggestions.isEmpty) {
//                     return const SizedBox.shrink();
//                   }
//
//                   return Container(
//                     margin: const EdgeInsets.only(
//                       top: 8,
//                     ),
//
//                     constraints:
//                     const BoxConstraints(
//                       maxHeight: 260,
//                     ),
//
//                     decoration: BoxDecoration(
//                       color: Colors.white,
//                       borderRadius:
//                       BorderRadius.circular(12),
//                       boxShadow: const [
//                         BoxShadow(
//                           color: Colors.black12,
//                           blurRadius: 10,
//                         ),
//                       ],
//                     ),
//
//                     child: ListView.separated(
//                       shrinkWrap: true,
//                       padding: EdgeInsets.zero,
//
//                       itemCount: controller
//                           .searchSuggestions.length,
//
//                       separatorBuilder: (_, __) =>
//                       const Divider(height: 1),
//
//                       itemBuilder: (context, index) {
//                         final suggestion =
//                         controller.searchSuggestions[index];
//
//                         return ListTile(
//                           leading: const Icon(
//                             Icons.location_on,
//                             color: Colors.grey,
//                           ),
//
//                           title: Text(
//                             suggestion['display_name']
//                                 ?.toString() ??
//                                 'Unknown location',
//
//                             maxLines: 2,
//
//                             overflow:
//                             TextOverflow.ellipsis,
//
//                             style: const TextStyle(
//                               fontSize: 13,
//                             ),
//                           ),
//
//                           onTap: () {
//                             _selectSearchResult(
//                               suggestion,
//                             );
//                           },
//                         );
//                       },
//                     ),
//                   );
//                 }),
//               ],
//             ),
//           ),
//
//           // ==============================================
//           // GPS BUTTON
//           // ==============================================
//
//           Positioned(
//             right: 16,
//             bottom: 190,
//
//             child: Obx(() {
//               return FloatingActionButton(
//                 heroTag: 'chokro_gps_button',
//
//                 backgroundColor: Colors.white,
//                 foregroundColor: Colors.blue,
//                 elevation: 5,
//
//                 onPressed:
//                 controller.isGettingLocation.value
//                     ? null
//                     : _goToCurrentLocation,
//
//                 child:
//                 controller.isGettingLocation.value
//                     ? const SizedBox(
//                   height: 22,
//                   width: 22,
//                   child:
//                   CircularProgressIndicator(
//                     strokeWidth: 2,
//                   ),
//                 )
//                     : const Icon(
//                   Icons.my_location,
//                 ),
//               );
//             }),
//           ),
//
//           // ==============================================
//           // BOTTOM LOCATION PANEL
//           // ==============================================
//
//           Positioned(
//             bottom: 0,
//             left: 0,
//             right: 0,
//
//             child: Container(
//               padding: const EdgeInsets.fromLTRB(
//                 20,
//                 20,
//                 20,
//                 24,
//               ),
//
//               decoration: const BoxDecoration(
//                 color: Colors.white,
//
//                 borderRadius:
//                 BorderRadius.vertical(
//                   top: Radius.circular(20),
//                 ),
//
//                 boxShadow: [
//                   BoxShadow(
//                     color: Colors.black12,
//                     blurRadius: 12,
//                   ),
//                 ],
//               ),
//
//               child: Column(
//                 mainAxisSize: MainAxisSize.min,
//                 crossAxisAlignment:
//                 CrossAxisAlignment.start,
//
//                 children: [
//
//                   // Selected location heading
//                   const Text(
//                     'Selected Location',
//
//                     style: TextStyle(
//                       color: Colors.grey,
//                       fontSize: 12,
//                       fontWeight: FontWeight.w500,
//                     ),
//                   ),
//
//                   const SizedBox(height: 8),
//
//                   // Current address
//                   Obx(() {
//                     return Row(
//                       crossAxisAlignment:
//                       CrossAxisAlignment.start,
//
//                       children: [
//
//                         const Icon(
//                           Icons.location_on,
//                           color: Color(0xFF22C55E),
//                           size: 22,
//                         ),
//
//                         const SizedBox(width: 8),
//
//                         Expanded(
//                           child: Column(
//                             crossAxisAlignment:
//                             CrossAxisAlignment.start,
//
//                             children: [
//
//                               Text(
//                                 controller.currentAddress.value,
//
//                                 maxLines: 3,
//
//                                 overflow:
//                                 TextOverflow.ellipsis,
//
//                                 style: const TextStyle(
//                                   fontSize: 15,
//                                   fontWeight:
//                                   FontWeight.bold,
//                                 ),
//                               ),
//
//                               if (controller.isLoading.value)
//                                 const Padding(
//                                   padding:
//                                   EdgeInsets.only(
//                                     top: 10,
//                                   ),
//
//                                   child:
//                                   LinearProgressIndicator(
//                                     minHeight: 2,
//                                   ),
//                                 ),
//                             ],
//                           ),
//                         ),
//                       ],
//                     );
//                   }),
//
//                   const SizedBox(height: 20),
//
//                   // Confirm button
//                   SizedBox(
//                     width: double.infinity,
//                     height: 52,
//
//                     child: ElevatedButton(
//                       onPressed: _confirmLocation,
//
//                       style:
//                       ElevatedButton.styleFrom(
//                         backgroundColor:
//                         const Color(0xFF22C55E),
//
//                         disabledBackgroundColor:
//                         Colors.grey,
//
//                         elevation: 0,
//
//                         shape:
//                         RoundedRectangleBorder(
//                           borderRadius:
//                           BorderRadius.circular(12),
//                         ),
//                       ),
//
//                       child: const Text(
//                         'Confirm Location',
//
//                         style: TextStyle(
//                           color: Colors.white,
//                           fontSize: 16,
//                           fontWeight: FontWeight.bold,
//                         ),
//                       ),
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

class MapPickerScreen extends StatefulWidget {
  final bool isPickup;
  final LocationController controller;

  const MapPickerScreen({
    super.key,
    required this.isPickup,
    required this.controller,
  });

  @override
  State<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<MapPickerScreen> {
  late final MapController mapController;
  late final TextEditingController searchTextController;
  late final FocusNode _searchFocus;

  Worker? _centerWorker;

  bool _mapReady = false;

  LocationController get controller => widget.controller;

  @override
  void initState() {
    super.initState();

    mapController = MapController();
    _searchFocus = FocusNode();

    searchTextController = TextEditingController(
      text: controller.searchQuery.value,
    );

    // Rebuild the clear-button when the user types.
    searchTextController.addListener(_onSearchTextChanged);

    // Listen for GPS and search location changes.
    _centerWorker = ever<LatLng>(
      controller.mapCenter,
          (LatLng position) {
        if (!_mapReady) return;

        try {
          final currentCenter = mapController.camera.center;

          final bool sameLocation =
              (currentCenter.latitude - position.latitude).abs() < 0.000001 &&
                  (currentCenter.longitude - position.longitude).abs() <
                      0.000001;

          if (!sameLocation) {
            mapController.move(position, 16.0);
          }
        } catch (e) {
          debugPrint('Map movement error: $e');
        }
      },
    );

    // Search automatically if a query was passed from the previous screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final query = controller.searchQuery.value;
      if (query.trim().isNotEmpty) {
        controller.onSearchChanged(query);
      }
    });
  }

  @override
  void dispose() {
    _centerWorker?.dispose();
    searchTextController.removeListener(_onSearchTextChanged);
    searchTextController.dispose();
    _searchFocus.dispose();
    mapController.dispose();
    super.dispose();
  }

  void _onSearchTextChanged() {
    // Just trigger a rebuild of the suffix icon.
    if (mounted) setState(() {});
  }

  // --------------------------------------------------
  // MAP READY
  // --------------------------------------------------

  void _onMapReady() {
    _mapReady = true;
    final position = controller.mapCenter.value;
    mapController.move(position, 16.0);
    controller.getAddressFromLatLng(position);
  }

  // --------------------------------------------------
  // MAP MOVEMENT
  // --------------------------------------------------

  void _onMapPositionChanged(MapCamera camera, bool hasGesture) {
    if (!hasGesture) return;
    controller.updateMapCenter(camera.center);
    controller.getAddressFromLatLng(camera.center);
  }

  // --------------------------------------------------
  // SEARCH
  // --------------------------------------------------

  void _onSearchChanged(String value) {
    controller.onSearchChanged(value);
  }

  void _selectSearchResult(Map<String, dynamic> suggestion) {
    controller.selectSuggestion(suggestion);

    searchTextController.text =
        suggestion['display_name']?.toString() ?? '';
    searchTextController.selection = TextSelection.collapsed(
      offset: searchTextController.text.length,
    );

    FocusScope.of(context).unfocus();
  }

  // --------------------------------------------------
  // GPS
  // --------------------------------------------------

  Future<void> _goToCurrentLocation() async {
    FocusScope.of(context).unfocus();
    await controller.getCurrentLocation();
  }

  // --------------------------------------------------
  // CONFIRM LOCATION
  // --------------------------------------------------

  void _confirmLocation() {
    if (controller.isLoading.value) {
      Get.snackbar('Please wait', 'Finding your selected address.');
      return;
    }

    final address = controller.currentAddress.value;

    if (address.isEmpty ||
        address == 'Finding location...' ||
        address == 'Select your location' ||
        address == 'Unknown location' ||
        address == 'Unable to find address' ||
        address.startsWith('Network error')) {
      Get.snackbar(
        'Invalid Location',
        'Please select a valid location first.',
      );
      return;
    }

    // Return the picked address to the caller.
    Get.back(result: address);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(
          widget.isPickup ? 'Select Pickup Point' : 'Select Dropoff Point',
        ),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 1,
        centerTitle: true,
      ),
      body: Stack(
        children: [
          // ==============================================
          // MAP
          // ==============================================
          FlutterMap(
            mapController: mapController,
            options: MapOptions(
              initialCenter: controller.mapCenter.value,
              initialZoom: 16.0,
              minZoom: 3.0,
              maxZoom: 19.0,
              onMapReady: _onMapReady,
              onPositionChanged: _onMapPositionChanged,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.chokro',
                maxNativeZoom: 19,
                errorTileCallback: (tile, error, stackTrace) {
                  debugPrint('Map Tile Error: $error');
                },
              ),
              RichAttributionWidget(
                attributions: [
                  TextSourceAttribution(
                    '© OpenStreetMap contributors',
                    onTap: () {
                      debugPrint('OpenStreetMap attribution');
                    },
                  ),
                ],
              ),
            ],
          ),

          // ==============================================
          // FIXED CENTER MARKER
          // ==============================================
          const IgnorePointer(
            child: Center(
              child: Padding(
                padding: EdgeInsets.only(bottom: 30),
                child: Icon(
                  Icons.location_on,
                  color: Colors.red,
                  size: 50,
                ),
              ),
            ),
          ),

          // ==============================================
          // SEARCH BAR AND SUGGESTIONS
          // ==============================================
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
                    boxShadow: const [
                      BoxShadow(color: Colors.black12, blurRadius: 10),
                    ],
                  ),
                  child: TextField(
                    controller: searchTextController,
                    focusNode: _searchFocus,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Search location...',
                      border: InputBorder.none,
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: Obx(() {
                        if (controller.isSearching.value) {
                          return const Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            ),
                          );
                        }

                        // searchTextController.text is read here; because
                        // _onSearchTextChanged() calls setState() on typing,
                        // this rebuilds correctly.
                        if (searchTextController.text.isNotEmpty) {
                          return IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              searchTextController.clear();
                              controller.onSearchChanged('');
                              FocusScope.of(context).unfocus();
                            },
                          );
                        }

                        return const SizedBox.shrink();
                      }),
                      contentPadding:
                      const EdgeInsets.symmetric(vertical: 15),
                    ),
                    onChanged: _onSearchChanged,
                  ),
                ),
                Obx(() {
                  if (controller.searchSuggestions.isEmpty) {
                    return const SizedBox.shrink();
                  }

                  return Container(
                    margin: const EdgeInsets.only(top: 8),
                    constraints: const BoxConstraints(maxHeight: 260),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: const [
                        BoxShadow(color: Colors.black12, blurRadius: 10),
                      ],
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      itemCount: controller.searchSuggestions.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final suggestion =
                        controller.searchSuggestions[index];
                        return ListTile(
                          leading: const Icon(
                            Icons.location_on,
                            color: Colors.grey,
                          ),
                          title: Text(
                            suggestion['display_name']?.toString() ??
                                'Unknown location',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13),
                          ),
                          onTap: () => _selectSearchResult(suggestion),
                        );
                      },
                    ),
                  );
                }),
              ],
            ),
          ),

          // ==============================================
          // GPS BUTTON
          // ==============================================
          Positioned(
            right: 16,
            bottom: 190,
            child: Obx(() {
              return FloatingActionButton(
                heroTag: 'chokro_gps_button',
                backgroundColor: Colors.white,
                foregroundColor: Colors.blue,
                elevation: 5,
                onPressed: controller.isGettingLocation.value
                    ? null
                    : _goToCurrentLocation,
                child: controller.isGettingLocation.value
                    ? const SizedBox(
                  height: 22,
                  width: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
                    : const Icon(Icons.my_location),
              );
            }),
          ),

          // ==============================================
          // BOTTOM LOCATION PANEL
          // ==============================================
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(20),
                ),
                boxShadow: [
                  BoxShadow(color: Colors.black12, blurRadius: 12),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Selected Location',
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Obx(() {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.location_on,
                          color: Color(0xFF22C55E),
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                controller.currentAddress.value,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (controller.isLoading.value)
                                const Padding(
                                  padding: EdgeInsets.only(top: 10),
                                  child: LinearProgressIndicator(minHeight: 2),
                                ),
                            ],
                          ),
                        ),
                      ],
                    );
                  }),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _confirmLocation,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF22C55E),
                        disabledBackgroundColor: Colors.grey,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Confirm Location',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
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