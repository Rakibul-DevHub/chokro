// import 'package:chokro/feature/riders/views/ride_detail_screen.dart';
// import 'package:flutter/material.dart';
// import 'package:get/get.dart';
// import '../controller/rides_controller.dart';
// import '../model/ride_request_model.dart';
//
// class RidesScreen extends StatefulWidget {
//   const RidesScreen({super.key});
//   @override
//   State<RidesScreen> createState() => _RidesScreenState();
// }
//
// class _RidesScreenState extends State<RidesScreen> {
//   final RidesController controller = Get.put(RidesController());
//
//   // Theme Colors
//   final Color _bgColor = const Color(0xFFF7F9FC);
//   final Color _textColor = const Color(0xFF1A1F36);
//   final Color _labelColor = const Color(0xFF697386);
//   final Color _greenColor = const Color(0xFF22C55E);
//
//   int _selectedFilter = 0;
//
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       backgroundColor: _bgColor,
//       body: SafeArea(
//         child: Obx(() {
//           if (controller.isLoading.value) {
//             return const Center(child: CircularProgressIndicator());
//           }
//           if (controller.errorMessage.value.isNotEmpty) {
//             return Center(
//               child: Text('Error: ${controller.errorMessage.value}'),
//             );
//           }
//
//           final filtered = _applyFilter(controller.rides);
//
//           return RefreshIndicator(
//             onRefresh: controller.fetchRides, // pull to re-fetch (matches manual Supabase edits)
//             child: SingleChildScrollView(
//               physics: const AlwaysScrollableScrollPhysics(),
//               padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
//               child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: [
//                   Text(
//                     'My Rides',
//                     style: TextStyle(
//                       fontSize: 28,
//                       fontWeight: FontWeight.w800,
//                       color: _textColor,
//                     ),
//                   ),
//                   const SizedBox(height: 24),
//
//                   // Stats
//                   Row(
//                     children: [
//                       _buildStatCard(
//                         '${controller.rides.length}',
//                         'Total Rides',
//                       ),
//                       const SizedBox(width: 12),
//                       _buildStatCard('4.9', 'Rating'),
//                     ],
//                   ),
//                   const SizedBox(height: 24),
//
//                   // Filters
//                   SingleChildScrollView(
//                     scrollDirection: Axis.horizontal,
//                     child: Row(
//                       children: [
//                         _buildFilterChip('All', 0),
//                         const SizedBox(width: 8),
//                         _buildFilterChip('Pooling', 1),
//                         const SizedBox(width: 8),
//                         _buildFilterChip('Ride Share', 2),
//                       ],
//                     ),
//                   ),
//                   const SizedBox(height: 20),
//
//                   Row(
//                     children: [
//                       const Text('📋', style: TextStyle(fontSize: 20)),
//                       const SizedBox(width: 8),
//                       Text(
//                         'Rides History',
//                         style: TextStyle(
//                           fontSize: 18,
//                           fontWeight: FontWeight.bold,
//                           color: _textColor,
//                         ),
//                       ),
//                     ],
//                   ),
//                   const SizedBox(height: 16),
//
//                   if (filtered.isEmpty)
//                     Padding(
//                       padding: const EdgeInsets.symmetric(vertical: 24),
//                       child: Center(
//                         child: Text(
//                           'No rides found',
//                           style: TextStyle(color: _labelColor),
//                         ),
//                       ),
//                     )
//                   else
//                     ...filtered.map(_buildRideCardFromData).toList(),
//                 ],
//               ),
//             ),
//           );
//         }),
//       ),
//     );
//   }
//
//   // Filter: 0 = All, 1 = Pooling, 2 = Ride Share
//   List<RideRequest> _applyFilter(List<RideRequest> all) {
//     List<RideRequest> filteredList;
//
//     switch (_selectedFilter) {
//       case 1:
//         filteredList = all.where((r) => r.rideType == 'carpooling').toList();
//         break;
//       case 2:
//         filteredList = all.where((r) => r.rideType == 'ride_share').toList();
//         break;
//       default:
//         filteredList = all.toList();
//     }
//
//     // Sort by startDate descending (latest first)
//     filteredList.sort((a, b) => b.startDate.compareTo(a.startDate));
//
//     return filteredList;
//   }
//
//   Widget _buildStatCard(String value, String label) {
//     return Expanded(
//       child: Container(
//         padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
//         decoration: BoxDecoration(
//           color: Colors.white,
//           borderRadius: BorderRadius.circular(16),
//           border: Border.all(color: Colors.grey.shade200),
//         ),
//         child: Column(
//           children: [
//             Text(
//               value,
//               style: TextStyle(
//                 fontSize: 18,
//                 fontWeight: FontWeight.bold,
//                 color: _greenColor,
//               ),
//             ),
//             const SizedBox(height: 6),
//             Text(
//               label,
//               style: TextStyle(
//                 fontSize: 11,
//                 color: _labelColor,
//                 fontWeight: FontWeight.w500,
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
//
//   Widget _buildFilterChip(String label, int index) {
//     final isSelected = _selectedFilter == index;
//     return GestureDetector(
//       onTap: () => setState(() => _selectedFilter = index),
//       child: Container(
//         padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
//         decoration: BoxDecoration(
//           color: isSelected ? _greenColor : Colors.white,
//           borderRadius: BorderRadius.circular(20),
//           border: Border.all(
//             color: isSelected ? _greenColor : Colors.grey.shade300,
//           ),
//         ),
//         child: Text(
//           label,
//           style: TextStyle(
//             color: isSelected ? Colors.white : _textColor,
//             fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
//             fontSize: 13,
//           ),
//         ),
//       ),
//     );
//   }
//
//   Widget _buildRideCardFromData(RideRequest ride) {
//     return GestureDetector(
//       onTap: () => Get.to(() => RideDetailScreen(ride: ride)),
//       child: Container(
//         margin: const EdgeInsets.only(bottom: 12),
//         padding: const EdgeInsets.all(16),
//         decoration: BoxDecoration(
//           color: Colors.white,
//           borderRadius: BorderRadius.circular(20),
//           border: Border.all(color: Colors.grey.shade200),
//           boxShadow: [
//             BoxShadow(
//               color: Colors.black.withOpacity(0.02),
//               blurRadius: 10,
//               offset: const Offset(0, 4),
//             ),
//           ],
//         ),
//         child: Row(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: [
//             Container(
//               width: 50,
//               height: 50,
//               decoration: BoxDecoration(
//                 color: _greenColor,
//                 borderRadius: BorderRadius.circular(12),
//               ),
//               child: const Center(
//                 child: Text(
//                   'R',
//                   style: TextStyle(
//                     color: Colors.white,
//                     fontSize: 22,
//                     fontWeight: FontWeight.bold,
//                   ),
//                 ),
//               ),
//             ),
//             const SizedBox(width: 16),
//             Expanded(
//               child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: [
//                   Row(
//                     children: [
//                       Expanded(
//                         child: Text(
//                           ride.rideType.replaceAll('_', ' ').toUpperCase(),
//                           style: TextStyle(
//                             fontSize: 16,
//                             fontWeight: FontWeight.bold,
//                             color: _textColor,
//                           ),
//                           overflow: TextOverflow.ellipsis,
//                         ),
//                       ),
//                       const SizedBox(width: 8),
//                       Container(
//                         padding: const EdgeInsets.symmetric(
//                           horizontal: 8,
//                           vertical: 2,
//                         ),
//                         decoration: BoxDecoration(
//                           color: _statusColor(ride.status),
//                           borderRadius: BorderRadius.circular(6),
//                         ),
//                         child: Text(
//                           ride.status,
//                           style: const TextStyle(
//                             color: Colors.white,
//                             fontSize: 10,
//                             fontWeight: FontWeight.bold,
//                           ),
//                         ),
//                       ),
//                     ],
//                   ),
//                   const SizedBox(height: 6),
//                   Text(
//                     '${ride.startDate} • ${ride.vehicleType ?? ""}'
//                         '\n${ride.pickupLocation} → ${ride.dropoffLocation}',
//                     style: TextStyle(
//                       fontSize: 12,
//                       color: _labelColor,
//                       height: 1.4,
//                     ),
//                     maxLines: 3,
//                     overflow: TextOverflow.ellipsis,
//                   ),
//                 ],
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
//
//   Color _statusColor(String status) {
//     switch (status) {
//       case 'matched':
//         return const Color(0xFF3B82F6);
//       case 'ongoing':
//         return Colors.deepOrange;
//       case 'completed':
//         return _greenColor;
//       case 'canceled':
//         return const Color(0xFFEF4444);
//       default:
//         return const Color(0xFFF59E0B); // searching
//     }
//   }
// }



import 'package:chokro/feature/riders/views/ride_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controller/rides_controller.dart';
import '../model/ride_request_model.dart';

class RidesScreen extends StatefulWidget {
  const RidesScreen({super.key});
  @override
  State<RidesScreen> createState() => _RidesScreenState();
}

class _RidesScreenState extends State<RidesScreen> {
  final RidesController controller = Get.put(RidesController());

  // Theme Colors
  final Color _bgColor = const Color(0xFFF7F9FC);
  final Color _textColor = const Color(0xFF1A1F36);
  final Color _labelColor = const Color(0xFF697386);
  final Color _greenColor = const Color(0xFF22C55E);

  int _selectedFilter = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      body: SafeArea(
        child: Obx(() {
          if (controller.isLoading.value) {
            return const Center(child: CircularProgressIndicator());
          }
          if (controller.errorMessage.value.isNotEmpty) {
            return Center(
              child: Text('Error: ${controller.errorMessage.value}'),
            );
          }

          final filtered = _applyFilter(controller.rides);

          return RefreshIndicator(
            onRefresh: controller.fetchRides, // pull to re-fetch (matches manual Supabase edits)
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'My Rides',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: _textColor,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // // Stats — counter now shows completed rides only.
                  // Row(
                  //   children: [
                  //     _buildStatCard(
                  //       '${controller.completedCount}',
                  //       'Completed',
                  //     ),
                  //     // const SizedBox(width: 12),
                  //     // _buildStatCard('4.9', 'Rating'),
                  //   ],
                  // ),
                  // const SizedBox(height: 24),

                  // Filters
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildFilterChip('All', 0),
                        const SizedBox(width: 8),
                        _buildFilterChip('Pooling', 1),
                        const SizedBox(width: 8),
                        _buildFilterChip('Ride Share', 2),
                        const SizedBox(width: 8),
                        _buildFilterChip('Intercity', 3),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  Row(
                    children: [
                      const Text('📋', style: TextStyle(fontSize: 20)),
                      const SizedBox(width: 8),
                      Text(
                        'Rides History',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: _textColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  if (filtered.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: Text(
                          'No rides found',
                          style: TextStyle(color: _labelColor),
                        ),
                      ),
                    )
                  else
                    ...filtered.map(_buildRideCardFromData).toList(),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  // Filter: 0 = All, 1 = Pooling, 2 = Ride Share, 3 = Intercity
  List<RideRequest> _applyFilter(List<RideRequest> all) {
    List<RideRequest> filteredList;

    switch (_selectedFilter) {
      case 1:
        filteredList = all.where((r) => r.rideType == 'carpooling').toList();
        break;
      case 2:
        filteredList = all.where((r) => r.rideType == 'ride_share').toList();
        break;
      case 3:
        filteredList = all.where((r) => r.rideType == 'intercity').toList();
        break;
      default:
        filteredList = all.toList();
    }

    // Sort by createdAt descending (most recently posted first),
    // falling back to startDate if createdAt is unavailable.
    filteredList.sort((a, b) {
      final aKey = a.createdAt ?? a.startDate;
      final bKey = b.createdAt ?? b.startDate;
      return bKey.compareTo(aKey);
    });

    return filteredList;
  }

  Widget _buildStatCard(String value, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: _greenColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: _labelColor,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(String label, int index) {
    final isSelected = _selectedFilter == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedFilter = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? _greenColor : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? _greenColor : Colors.grey.shade300,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : _textColor,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  Widget _buildRideCardFromData(RideRequest ride) {
    return GestureDetector(
      onTap: () => Get.to(() => RideDetailScreen(ride: ride)),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: _greenColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Center(
                child: Text(
                  'R',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          ride.rideType.replaceAll('_', ' ').toUpperCase(),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: _textColor,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: _statusColor(ride.status),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          ride.status,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${ride.startDate} • ${ride.vehicleType ?? ""}'
                        '\n${ride.pickupLocation} → ${ride.dropoffLocation}',
                    style: TextStyle(
                      fontSize: 12,
                      color: _labelColor,
                      height: 1.4,
                    ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'matched':
        return const Color(0xFF3B82F6);
      case 'ongoing':
        return Colors.deepOrange;
      case 'completed':
        return _greenColor;
      case 'canceled':
        return const Color(0xFFEF4444);
      default:
        return const Color(0xFFF59E0B);
    }
  }
}