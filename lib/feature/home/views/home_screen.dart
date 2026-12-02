// //
// // import 'package:flutter/material.dart';
// //
// // class HomeScreen extends StatefulWidget {
// //   // Callback to switch tabs from inside the home screen if needed
// //   final Function(int)? onTabChange;
// //
// //   const HomeScreen({super.key, this.onTabChange});
// //
// //   @override
// //   State<HomeScreen> createState() => _HomeScreenState();
// // }
// //
// // class _HomeScreenState extends State<HomeScreen> {
// //   // Theme Colors
// //   final Color _bgColor = const Color(0xFFF7F9FC);
// //   final Color _textColor = const Color(0xFF1A1F36);
// //   final Color _labelColor = const Color(0xFF697386);
// //   final Color _greenColor = const Color(0xFF22C55E);
// //   final Color _lightGreenBg = const Color(0xFFE8F8F0);
// //
// //   // State variables
// //   int _selectedRideType = 0;
// //   int _selectedVehicle = 0;
// //   bool _isWomenOnly = false;
// //   int _selectedTimeFilter = 0;
// //
// //   // New state for the Pool Type toggle
// //   // 0 = Instant, 1 = Single Day Pool, 2 = Full Month Regular
// //   int _selectedPoolType = 0;
// //
// //   @override
// //   Widget build(BuildContext context) {
// //     return Scaffold(
// //       backgroundColor: _bgColor,
// //       body: SafeArea(
// //         bottom: false,
// //         child: SingleChildScrollView(
// //           padding: const EdgeInsets.only(bottom: 20),
// //           child: Column(
// //             crossAxisAlignment: CrossAxisAlignment.start,
// //             children: [
// //               _buildHeader(),
// //               const SizedBox(height: 16),
// //               _buildRideTypes(),
// //               const SizedBox(height: 16),
// //               _buildPoolTypeToggle(), // Updated Toggle
// //               const SizedBox(height: 16),
// //               _buildTimeFilters(),
// //               const SizedBox(height: 16),
// //               _buildVehicleSelection(),
// //               const SizedBox(height: 16),
// //               _buildWomenOnlyToggle(),
// //               const SizedBox(height: 16),
// //               _buildRideForm(), // Dynamic Form based on Pool Type
// //             ],
// //           ),
// //         ),
// //       ),
// //     );
// //   }
// //
// //   // --- HEADER WIDGET ---
// //   Widget _buildHeader() {
// //     return Container(
// //       padding: const EdgeInsets.only(left: 20, right: 20, top: 20, bottom: 24),
// //       decoration: BoxDecoration(
// //         color: _greenColor,
// //         borderRadius: const BorderRadius.only(
// //           bottomLeft: Radius.circular(24),
// //           bottomRight: Radius.circular(24),
// //         ),
// //       ),
// //       child: Column(
// //         crossAxisAlignment: CrossAxisAlignment.start,
// //         children: [
// //           Row(
// //             mainAxisAlignment: MainAxisAlignment.spaceBetween,
// //             children: [
// //               Row(
// //                 children: [
// //                   const Text(
// //                     'CholoBondhu',
// //                     style: TextStyle(
// //                       fontSize: 22,
// //                       fontWeight: FontWeight.w800,
// //                       color: Colors.white,
// //                     ),
// //                   ),
// //                   const SizedBox(width: 8),
// //                   Image.network(
// //                     'https://cdn-icons-png.flaticon.com/512/3097/3097180.png',
// //                     height: 24,
// //                     errorBuilder: (context, error, stackTrace) =>
// //                     const Icon(Icons.directions_car, color: Colors.white, size: 24),
// //                   ),
// //                 ],
// //               ),
// //             ],
// //           ),
// //           const SizedBox(height: 6),
// //           const Text(
// //             'Good morning, rter!',
// //             style: TextStyle(color: Colors.white70, fontSize: 14),
// //           ),
// //         ],
// //       ),
// //     );
// //   }
// //
// //   // --- RIDE TYPES (TOP CARDS) ---
// //   Widget _buildRideTypes() {
// //     return Padding(
// //       padding: const EdgeInsets.symmetric(horizontal: 16),
// //       child: Row(
// //         children: [
// //           _buildRideTypeCard(0, 'Carpooling', 'Save up to 60%', Icons.eco, Colors.orange),
// //           const SizedBox(width: 10),
// //           _buildRideTypeCard(1, 'Ride Share', 'Private Direct', Icons.bolt, Colors.deepOrange),
// //           const SizedBox(width: 10),
// //           _buildRideTypeCard(2, 'Intercity', 'City to City', Icons.landscape, Colors.blue),
// //         ],
// //       ),
// //     );
// //   }
// //
// //   Widget _buildRideTypeCard(int index, String title, String subtitle, IconData icon, Color iconColor) {
// //     bool isSelected = _selectedRideType == index;
// //     return Expanded(
// //       child: GestureDetector(
// //         onTap: () => setState(() => _selectedRideType = index),
// //         child: Container(
// //           padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
// //           decoration: BoxDecoration(
// //             color: Colors.white,
// //             borderRadius: BorderRadius.circular(12),
// //             border: Border.all(
// //               color: isSelected ? _greenColor : Colors.grey.shade300,
// //               width: isSelected ? 1.5 : 1,
// //             ),
// //           ),
// //           child: Column(
// //             children: [
// //               Row(
// //                 mainAxisAlignment: MainAxisAlignment.center,
// //                 children: [
// //                   Icon(icon, color: iconColor, size: 16),
// //                   const SizedBox(width: 4),
// //                   Text(
// //                     title,
// //                     style: TextStyle(
// //                       fontWeight: FontWeight.bold,
// //                       fontSize: 12,
// //                       color: _textColor,
// //                     ),
// //                   ),
// //                 ],
// //               ),
// //               const SizedBox(height: 4),
// //               Text(
// //                 subtitle,
// //                 style: TextStyle(fontSize: 10, color: _labelColor),
// //               ),
// //             ],
// //           ),
// //         ),
// //       ),
// //     );
// //   }
// //
// //   // --- UPDATED POOL TYPE TOGGLE ---
// //   Widget _buildPoolTypeToggle() {
// //     return Container(
// //       margin: const EdgeInsets.symmetric(horizontal: 16),
// //       padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
// //       decoration: BoxDecoration(
// //         color: Colors.white,
// //         borderRadius: BorderRadius.circular(12),
// //       ),
// //       child: Row(
// //         children: [
// //           _buildPoolToggleItem(0, '⚡ Instant', Icons.flash_on),
// //           _buildPoolToggleItem(1, 'Single Day', Icons.calendar_today),
// //           _buildPoolToggleItem(2, 'Full Month', Icons.calendar_month),
// //         ],
// //       ),
// //     );
// //   }
// //
// //   Widget _buildPoolToggleItem(int index, String text, IconData icon) {
// //     bool isSelected = _selectedPoolType == index;
// //     return Expanded(
// //       child: GestureDetector(
// //         onTap: () => setState(() => _selectedPoolType = index),
// //         child: Container(
// //           padding: const EdgeInsets.symmetric(vertical: 8),
// //           decoration: BoxDecoration(
// //             color: isSelected ? _bgColor : Colors.transparent,
// //             borderRadius: BorderRadius.circular(8),
// //           ),
// //           child: Column(
// //             children: [
// //               Icon(
// //                   icon,
// //                   size: 16,
// //                   color: isSelected ? (index == 0 ? Colors.orange : Colors.blue) : Colors.grey
// //               ),
// //               const SizedBox(height: 4),
// //               Text(
// //                 text,
// //                 style: TextStyle(
// //                   fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
// //                   fontSize: 11,
// //                   color: isSelected ? _textColor : _labelColor,
// //                 ),
// //                 textAlign: TextAlign.center,
// //               ),
// //             ],
// //           ),
// //         ),
// //       ),
// //     );
// //   }
// //
// //   // --- TIME FILTERS ---
// //   Widget _buildTimeFilters() {
// //     return Column(
// //       children: [
// //         const SizedBox(height: 16),
// //         SingleChildScrollView(
// //           scrollDirection: Axis.horizontal,
// //           padding: const EdgeInsets.symmetric(horizontal: 16),
// //           child: Row(
// //             children: [
// //               _buildTimeChip(0, 'Today'),
// //               const SizedBox(width: 8),
// //               _buildTimeChip(1, 'Tomorrow'),
// //               const SizedBox(width: 8),
// //               _buildTimeChip(2, '8:30 AM'),
// //               const SizedBox(width: 8),
// //               _buildTimeChip(3, '5:30 PM'),
// //             ],
// //           ),
// //         ),
// //       ],
// //     );
// //   }
// //
// //   Widget _buildTimeChip(int index, String text) {
// //     bool isSelected = _selectedTimeFilter == index;
// //     return GestureDetector(
// //       onTap: () => setState(() => _selectedTimeFilter = index),
// //       child: Container(
// //         padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
// //         decoration: BoxDecoration(
// //           color: isSelected ? _lightGreenBg : Colors.white,
// //           borderRadius: BorderRadius.circular(20),
// //           border: Border.all(
// //             color: isSelected ? _greenColor : Colors.grey.shade300,
// //           ),
// //         ),
// //         child: Text(
// //           text,
// //           style: TextStyle(
// //             color: isSelected ? _greenColor : _textColor,
// //             fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
// //             fontSize: 13,
// //           ),
// //         ),
// //       ),
// //     );
// //   }
// //
// //   // --- VEHICLE SELECTION ---
// //   Widget _buildVehicleSelection() {
// //     return Padding(
// //       padding: const EdgeInsets.symmetric(horizontal: 16),
// //       child: Row(
// //         children: [
// //           _buildVehicleCard(0, 'Bike', Icons.motorcycle, Colors.red),
// //           const SizedBox(width: 12),
// //           _buildVehicleCard(1, 'CNG', Icons.electric_rickshaw, Colors.green),
// //           const SizedBox(width: 12),
// //           _buildVehicleCard(2, 'Car', Icons.directions_car, Colors.blue),
// //         ],
// //       ),
// //     );
// //   }
// //
// //   Widget _buildVehicleCard(int index, String label, IconData icon, Color iconColor) {
// //     bool isSelected = _selectedVehicle == index;
// //     return Expanded(
// //       child: GestureDetector(
// //         onTap: () => setState(() => _selectedVehicle = index),
// //         child: Container(
// //           height: 80,
// //           decoration: BoxDecoration(
// //             color: isSelected ? _lightGreenBg : Colors.white,
// //             borderRadius: BorderRadius.circular(12),
// //             border: Border.all(
// //               color: isSelected ? _greenColor : Colors.grey.shade300,
// //               width: isSelected ? 1.5 : 1,
// //             ),
// //           ),
// //           child: Column(
// //             mainAxisAlignment: MainAxisAlignment.center,
// //             children: [
// //               Icon(icon, color: iconColor, size: 32),
// //               const SizedBox(height: 8),
// //               Text(
// //                 label,
// //                 style: TextStyle(
// //                   fontWeight: FontWeight.bold,
// //                   fontSize: 13,
// //                   color: _textColor,
// //                 ),
// //               ),
// //             ],
// //           ),
// //         ),
// //       ),
// //     );
// //   }
// //
// //   // --- WOMEN ONLY TOGGLE ---
// //   Widget _buildWomenOnlyToggle() {
// //     return Container(
// //       margin: const EdgeInsets.symmetric(horizontal: 16),
// //       padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
// //       decoration: BoxDecoration(
// //         color: Colors.white,
// //         borderRadius: BorderRadius.circular(12),
// //       ),
// //       child: Row(
// //         children: [
// //           const Text('👩‍🦰', style: TextStyle(fontSize: 24)),
// //           const SizedBox(width: 12),
// //           Expanded(
// //             child: Column(
// //               crossAxisAlignment: CrossAxisAlignment.start,
// //               children: [
// //                 Text(
// //                   'Women Only',
// //                   style: TextStyle(
// //                     fontWeight: FontWeight.bold,
// //                     fontSize: 14,
// //                     color: _textColor,
// //                   ),
// //                 ),
// //                 Text(
// //                   'Trusted female drivers & female co-riders',
// //                   style: TextStyle(fontSize: 11, color: _labelColor),
// //                 ),
// //               ],
// //             ),
// //           ),
// //           Switch(
// //             value: _isWomenOnly,
// //             onChanged: (val) => setState(() => _isWomenOnly = val),
// //             activeColor: _greenColor,
// //           ),
// //         ],
// //       ),
// //     );
// //   }
// //
// //   // --- DYNAMIC RIDE FORM (Based on Pool Type) ---
// //   Widget _buildRideForm() {
// //     // Determine if it's a round trip (Full Month Regular)
// //     bool isRoundTrip = _selectedPoolType == 2;
// //
// //     return Container(
// //       margin: const EdgeInsets.symmetric(horizontal: 16),
// //       padding: const EdgeInsets.all(16),
// //       decoration: BoxDecoration(
// //         color: Colors.white,
// //         borderRadius: BorderRadius.circular(16),
// //         boxShadow: [
// //           BoxShadow(
// //             color: Colors.black.withOpacity(0.03),
// //             blurRadius: 10,
// //             offset: const Offset(0, 5),
// //           ),
// //         ],
// //       ),
// //       child: Column(
// //         crossAxisAlignment: CrossAxisAlignment.start,
// //         children: [
// //           Row(
// //             children: [
// //               Icon(
// //                   _selectedPoolType == 0 ? Icons.bolt : Icons.route,
// //                   color: Colors.orange,
// //                   size: 20
// //               ),
// //               const SizedBox(width: 6),
// //               Text(
// //                   isRoundTrip ? 'Plan Monthly Commute' : 'Find a ride now',
// //                   style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)
// //               ),
// //             ],
// //           ),
// //           const SizedBox(height: 16),
// //
// //           // PICKUP
// //           const Text('PICKUP', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
// //           const SizedBox(height: 6),
// //           _buildLocationInput('Select from map', Colors.green),
// //           const SizedBox(height: 16),
// //
// //           // DROPOFF
// //           const Text('DROPOFF', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
// //           const SizedBox(height: 6),
// //           _buildLocationInput('Select from map', Colors.red),
// //           const SizedBox(height: 16),
// //
// //           // OUTBOUND DATE & TIME
// //           const Text('JOURNEY DATE & TIME', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
// //           const SizedBox(height: 6),
// //           Row(
// //             children: [
// //               Expanded(
// //                 child: _buildDateTimeInput(isRoundTrip ? '01 - Dec - 2026' : '29 - Nov - 2026', Icons.calendar_month),
// //               ),
// //               const SizedBox(width: 12),
// //               Expanded(
// //                 child: _buildDateTimeInput('08:30 AM', Icons.access_time),
// //               ),
// //             ],
// //           ),
// //
// //           // RETURN DATE & TIME (Only shows for Full Month Regular)
// //           if (isRoundTrip) ...[
// //             const SizedBox(height: 16),
// //             const Text('RETURN DATE & TIME (BACK TO HOME)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
// //             const SizedBox(height: 6),
// //             Row(
// //               children: [
// //                 Expanded(
// //                   child: _buildDateTimeInput('31 - Dec - 2026', Icons.calendar_month),
// //                 ),
// //                 const SizedBox(width: 12),
// //                 Expanded(
// //                   child: _buildDateTimeInput('06:00 PM', Icons.access_time),
// //                 ),
// //               ],
// //             ),
// //           ],
// //
// //           const SizedBox(height: 20),
// //
// //           SizedBox(
// //             width: double.infinity,
// //             height: 50,
// //             child: ElevatedButton(
// //               onPressed: () {},
// //               style: ElevatedButton.styleFrom(
// //                 backgroundColor: _greenColor,
// //                 shape: RoundedRectangleBorder(
// //                   borderRadius: BorderRadius.circular(12),
// //                 ),
// //               ),
// //               child: Text(
// //                 isRoundTrip ? 'Find Monthly Pool' : 'Search Ride',
// //                 style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
// //               ),
// //             ),
// //           ),
// //         ],
// //       ),
// //     );
// //   }
// //
// //   Widget _buildLocationInput(String hint, Color dotColor) {
// //     return Container(
// //       padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
// //       decoration: BoxDecoration(
// //         color: _bgColor,
// //         borderRadius: BorderRadius.circular(10),
// //       ),
// //       child: Row(
// //         children: [
// //           Icon(Icons.circle, color: dotColor, size: 12),
// //           const SizedBox(width: 12),
// //           Text(hint, style: TextStyle(color: _labelColor, fontSize: 14)),
// //         ],
// //       ),
// //     );
// //   }
// //
// //   Widget _buildDateTimeInput(String text, IconData icon) {
// //     return Container(
// //       padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
// //       decoration: BoxDecoration(
// //         color: _bgColor,
// //         borderRadius: BorderRadius.circular(10),
// //       ),
// //       child: Row(
// //         mainAxisAlignment: MainAxisAlignment.spaceBetween,
// //         children: [
// //           Text(
// //               text,
// //               style: TextStyle(color: _textColor, fontWeight: FontWeight.bold, fontSize: 13)
// //           ),
// //           Icon(icon, color: _labelColor, size: 18),
// //         ],
// //       ),
// //     );
// //   }
// // }
//
//
// import 'package:flutter/material.dart';
// import 'package:supabase_flutter/supabase_flutter.dart'; // 👈 Supabase ইমপোর্ট
//
// class HomeScreen extends StatefulWidget {
//   final Function(int)? onTabChange;
//
//   const HomeScreen({super.key, this.onTabChange});
//
//   @override
//   State<HomeScreen> createState() => _HomeScreenState();
// }
//
// class _HomeScreenState extends State<HomeScreen> {
//   // Theme Colors
//   final Color _bgColor = const Color(0xFFF7F9FC);
//   final Color _textColor = const Color(0xFF1A1F36);
//   final Color _labelColor = const Color(0xFF697386);
//   final Color _greenColor = const Color(0xFF22C55E);
//   final Color _lightGreenBg = const Color(0xFFE8F8F0);
//
//   // State variables
//   int _selectedRideType = 0; // 0: Carpooling, 1: Ride Share, 2: Intercity
//   int _selectedVehicle = 0;
//   bool _isWomenOnly = false;
//   int _selectedTimeFilter = 0;
//   int _selectedPoolType = 0; // 0 = Instant, 1 = Single Day Pool, 2 = Full Month Regular
//
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       backgroundColor: _bgColor,
//       body: SafeArea(
//         bottom: false,
//         child: SingleChildScrollView(
//           padding: const EdgeInsets.only(bottom: 20),
//           child: Column(
//             crossAxisAlignment: CrossAxisAlignment.start,
//             children: [
//               _buildHeader(),
//               const SizedBox(height: 16),
//               _buildRideTypes(),
//               const SizedBox(height: 16),
//
//               // Only show Pool Type Toggle if Carpooling is selected
//               if (_selectedRideType == 0) ...[
//                 _buildPoolTypeToggle(),
//                 const SizedBox(height: 16),
//               ],
//
//               // Only show Time Filters if Carpooling is selected
//               if (_selectedRideType == 0) ...[
//                 _buildTimeFilters(),
//                 const SizedBox(height: 16),
//               ],
//
//               _buildVehicleSelection(),
//               const SizedBox(height: 16),
//               _buildWomenOnlyToggle(),
//               const SizedBox(height: 16),
//               _buildRideForm(),
//             ],
//           ),
//         ),
//       ),
//     );
//   }
//
//   // --- HEADER WIDGET (Fixed) ---
//   Widget _buildHeader() {
//     final user = Supabase.instance.client.auth.currentUser;
//
//     return Container(
//       padding: const EdgeInsets.only(left: 20, right: 20, top: 20, bottom: 24),
//       decoration: BoxDecoration(
//         color: _greenColor,
//         borderRadius: const BorderRadius.only(
//           bottomLeft: Radius.circular(24),
//           bottomRight: Radius.circular(24),
//         ),
//       ),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Row(
//             mainAxisAlignment: MainAxisAlignment.spaceBetween,
//             children: [
//               Row(
//                 children: [
//                   const Text(
//                     'Chokro',
//                     style: TextStyle(
//                       fontSize: 22,
//                       fontWeight: FontWeight.w800,
//                       color: Colors.white,
//                     ),
//                   ),
//                   const SizedBox(width: 8),
//                   Image.network(
//                     'https://cdn-icons-png.flaticon.com/512/3097/3097180.png',
//                     height: 24,
//                     errorBuilder: (context, error, stackTrace) =>
//                     const Icon(Icons.directions_car, color: Colors.white, size: 24),
//                   ),
//                 ],
//               ),
//             ],
//           ),
//           const SizedBox(height: 6),
//
//           // ✅ FutureBuilder দিয়ে ডেটাবেস থেকে নাম আনা হচ্ছে
//           FutureBuilder<Map<String, dynamic>?>(
//             future: Supabase.instance.client.from('users').select('name').eq('id', user!.id).maybeSingle(),
//             builder: (context, snapshot) {
//               String displayName = 'User';
//
//               if (snapshot.hasData && snapshot.data != null) {
//                 displayName = snapshot.data!['name'] ?? 'User';
//               }
//
//               return Text(
//                 'Good morning, $displayName',
//                 style: const TextStyle(color: Colors.white70, fontSize: 14),
//               );
//             },
//           ),
//         ],
//       ),
//     );
//   }
//
//   // --- RIDE TYPES (TOP CARDS) ---
//   Widget _buildRideTypes() {
//     return Padding(
//       padding: const EdgeInsets.symmetric(horizontal: 16),
//       child: Row(
//         children: [
//           _buildRideTypeCard(0, 'Carpooling', 'Save up to 60%', Icons.eco, Colors.orange),
//           const SizedBox(width: 10),
//           _buildRideTypeCard(1, 'Ride Share', 'Private Direct', Icons.bolt, Colors.deepOrange),
//           const SizedBox(width: 10),
//           _buildRideTypeCard(2, 'Intercity', 'City to City', Icons.landscape, Colors.blue),
//         ],
//       ),
//     );
//   }
//
//   Widget _buildRideTypeCard(int index, String title, String subtitle, IconData icon, Color iconColor) {
//     bool isSelected = _selectedRideType == index;
//     return Expanded(
//       child: GestureDetector(
//         onTap: () => setState(() => _selectedRideType = index),
//         child: Container(
//           padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
//           decoration: BoxDecoration(
//             color: Colors.white,
//             borderRadius: BorderRadius.circular(12),
//             border: Border.all(
//               color: isSelected ? _greenColor : Colors.grey.shade300,
//               width: isSelected ? 1.5 : 1,
//             ),
//           ),
//           child: Column(
//             children: [
//               Row(
//                 mainAxisAlignment: MainAxisAlignment.center,
//                 children: [
//                   Icon(icon, color: iconColor, size: 16),
//                   const SizedBox(width: 4),
//                   Text(
//                     title,
//                     style: TextStyle(
//                       fontWeight: FontWeight.bold,
//                       fontSize: 12,
//                       color: _textColor,
//                     ),
//                   ),
//                 ],
//               ),
//               const SizedBox(height: 4),
//               Text(
//                 subtitle,
//                 style: TextStyle(fontSize: 10, color: _labelColor),
//               ),
//             ],
//           ),
//         ),
//       ),
//     );
//   }
//
//   // --- POOL TYPE TOGGLE (Only for Carpooling) ---
//   Widget _buildPoolTypeToggle() {
//     return Container(
//       margin: const EdgeInsets.symmetric(horizontal: 16),
//       padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
//       decoration: BoxDecoration(
//         color: Colors.white,
//         borderRadius: BorderRadius.circular(12),
//       ),
//       child: Row(
//         children: [
//           _buildPoolToggleItem(0, '⚡ Instant', Icons.flash_on),
//           _buildPoolToggleItem(1, 'Single Day', Icons.calendar_today),
//           _buildPoolToggleItem(2, 'Full Month', Icons.calendar_month),
//         ],
//       ),
//     );
//   }
//
//   Widget _buildPoolToggleItem(int index, String text, IconData icon) {
//     bool isSelected = _selectedPoolType == index;
//     return Expanded(
//       child: GestureDetector(
//         onTap: () => setState(() => _selectedPoolType = index),
//         child: Container(
//           padding: const EdgeInsets.symmetric(vertical: 8),
//           decoration: BoxDecoration(
//             color: isSelected ? _bgColor : Colors.transparent,
//             borderRadius: BorderRadius.circular(8),
//           ),
//           child: Column(
//             children: [
//               Icon(
//                   icon,
//                   size: 16,
//                   color: isSelected ? (index == 0 ? Colors.orange : Colors.blue) : Colors.grey
//               ),
//               const SizedBox(height: 4),
//               Text(
//                 text,
//                 style: TextStyle(
//                   fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
//                   fontSize: 11,
//                   color: isSelected ? _textColor : _labelColor,
//                 ),
//                 textAlign: TextAlign.center,
//               ),
//             ],
//           ),
//         ),
//       ),
//     );
//   }
//
//   // --- TIME FILTERS ---
//   Widget _buildTimeFilters() {
//     return Column(
//       children: [
//         SingleChildScrollView(
//           scrollDirection: Axis.horizontal,
//           padding: const EdgeInsets.symmetric(horizontal: 16),
//           child: Row(
//             children: [
//               _buildTimeChip(0, 'Today'),
//               const SizedBox(width: 8),
//               _buildTimeChip(1, 'Tomorrow'),
//               const SizedBox(width: 8),
//               _buildTimeChip(2, '8:30 AM'),
//               const SizedBox(width: 8),
//               _buildTimeChip(3, '5:30 PM'),
//             ],
//           ),
//         ),
//       ],
//     );
//   }
//
//   Widget _buildTimeChip(int index, String text) {
//     bool isSelected = _selectedTimeFilter == index;
//     return GestureDetector(
//       onTap: () => setState(() => _selectedTimeFilter = index),
//       child: Container(
//         padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
//         decoration: BoxDecoration(
//           color: isSelected ? _lightGreenBg : Colors.white,
//           borderRadius: BorderRadius.circular(20),
//           border: Border.all(
//             color: isSelected ? _greenColor : Colors.grey.shade300,
//           ),
//         ),
//         child: Text(
//           text,
//           style: TextStyle(
//             color: isSelected ? _greenColor : _textColor,
//             fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
//             fontSize: 13,
//           ),
//         ),
//       ),
//     );
//   }
//
//   // --- VEHICLE SELECTION ---
//   Widget _buildVehicleSelection() {
//     return Padding(
//       padding: const EdgeInsets.symmetric(horizontal: 16),
//       child: Row(
//         children: [
//           _buildVehicleCard(0, 'Bike', Icons.motorcycle, Colors.red),
//           const SizedBox(width: 12),
//           _buildVehicleCard(1, 'CNG', Icons.electric_rickshaw, Colors.green),
//           const SizedBox(width: 12),
//           _buildVehicleCard(2, 'Car', Icons.directions_car, Colors.blue),
//         ],
//       ),
//     );
//   }
//
//   Widget _buildVehicleCard(int index, String label, IconData icon, Color iconColor) {
//     bool isSelected = _selectedVehicle == index;
//     return Expanded(
//       child: GestureDetector(
//         onTap: () => setState(() => _selectedVehicle = index),
//         child: Container(
//           height: 80,
//           decoration: BoxDecoration(
//             color: isSelected ? _lightGreenBg : Colors.white,
//             borderRadius: BorderRadius.circular(12),
//             border: Border.all(
//               color: isSelected ? _greenColor : Colors.grey.shade300,
//               width: isSelected ? 1.5 : 1,
//             ),
//           ),
//           child: Column(
//             mainAxisAlignment: MainAxisAlignment.center,
//             children: [
//               Icon(icon, color: iconColor, size: 32),
//               const SizedBox(height: 8),
//               Text(
//                 label,
//                 style: TextStyle(
//                   fontWeight: FontWeight.bold,
//                   fontSize: 13,
//                   color: _textColor,
//                 ),
//               ),
//             ],
//           ),
//         ),
//       ),
//     );
//   }
//
//   // --- WOMEN ONLY TOGGLE ---
//   Widget _buildWomenOnlyToggle() {
//     return Container(
//       margin: const EdgeInsets.symmetric(horizontal: 16),
//       padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
//       decoration: BoxDecoration(
//         color: Colors.white,
//         borderRadius: BorderRadius.circular(12),
//       ),
//       child: Row(
//         children: [
//           const Text('👩‍🦰', style: TextStyle(fontSize: 24)),
//           const SizedBox(width: 12),
//           Expanded(
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Text(
//                   'Women Only',
//                   style: TextStyle(
//                     fontWeight: FontWeight.bold,
//                     fontSize: 14,
//                     color: _textColor,
//                   ),
//                 ),
//                 Text(
//                   'Trusted female drivers & female co-riders',
//                   style: TextStyle(fontSize: 11, color: _labelColor),
//                 ),
//               ],
//             ),
//           ),
//           Switch(
//             value: _isWomenOnly,
//             onChanged: (val) => setState(() => _isWomenOnly = val),
//             activeColor: _greenColor,
//           ),
//         ],
//       ),
//     );
//   }
//
//   // --- DYNAMIC RIDE FORM ---
//   Widget _buildRideForm() {
//     bool isCarpooling = _selectedRideType == 0;
//     bool isInstant = isCarpooling && _selectedPoolType == 0;
//     bool isFullMonth = isCarpooling && _selectedPoolType == 2;
//
//     return Container(
//       margin: const EdgeInsets.symmetric(horizontal: 16),
//       padding: const EdgeInsets.all(16),
//       decoration: BoxDecoration(
//         color: Colors.white,
//         borderRadius: BorderRadius.circular(16),
//         boxShadow: [
//           BoxShadow(
//             color: Colors.black.withOpacity(0.03),
//             blurRadius: 10,
//             offset: const Offset(0, 5),
//           ),
//         ],
//       ),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Row(
//             children: [
//               Icon(
//                   isInstant ? Icons.bolt : Icons.route,
//                   color: Colors.orange,
//                   size: 20
//               ),
//               const SizedBox(width: 6),
//               Text(
//                   isInstant ? 'Find an instant ride' : 'Find a ride now',
//                   style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)
//               ),
//             ],
//           ),
//           const SizedBox(height: 16),
//
//           // PICKUP
//           const Text('PICKUP', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
//           const SizedBox(height: 6),
//           _buildLocationInput('Select from map', Colors.green),
//           const SizedBox(height: 16),
//
//           // DROPOFF
//           const Text('DROPOFF', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
//           const SizedBox(height: 6),
//           _buildLocationInput('Select from map', Colors.red),
//
//           // Hide Date/Time if Instant mode is active
//           if (!isInstant) ...[
//             const SizedBox(height: 16),
//             const Text('JOURNEY DATE & TIME', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
//             const SizedBox(height: 6),
//             Row(
//               children: [
//                 Expanded(
//                   child: _buildDateTimeInput('29 - Nov - 2026', Icons.calendar_month),
//                 ),
//                 const SizedBox(width: 12),
//                 Expanded(
//                   child: _buildDateTimeInput('08:30 AM', Icons.access_time),
//                 ),
//               ],
//             ),
//           ],
//
//           // Show Return Date/Time ONLY if Full Month is selected
//           if (isFullMonth) ...[
//             const SizedBox(height: 16),
//             const Text('RETURN DATE & TIME (BACK TO HOME)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
//             const SizedBox(height: 6),
//             Row(
//               children: [
//                 Expanded(
//                   child: _buildDateTimeInput('31 - Dec - 2026', Icons.calendar_month),
//                 ),
//                 const SizedBox(width: 12),
//                 Expanded(
//                   child: _buildDateTimeInput('06:00 PM', Icons.access_time),
//                 ),
//               ],
//             ),
//           ],
//
//           const SizedBox(height: 20),
//
//           SizedBox(
//             width: double.infinity,
//             height: 50,
//             child: ElevatedButton(
//               onPressed: () {},
//               style: ElevatedButton.styleFrom(
//                 backgroundColor: _greenColor,
//                 shape: RoundedRectangleBorder(
//                   borderRadius: BorderRadius.circular(12),
//                 ),
//               ),
//               child: Text(
//                 isInstant ? 'Find Instant Ride' : 'Search Ride',
//                 style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
//
//   Widget _buildLocationInput(String hint, Color dotColor) {
//     return Container(
//       padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
//       decoration: BoxDecoration(
//         color: _bgColor,
//         borderRadius: BorderRadius.circular(10),
//       ),
//       child: Row(
//         children: [
//           Icon(Icons.circle, color: dotColor, size: 12),
//           const SizedBox(width: 12),
//           Text(hint, style: TextStyle(color: _labelColor, fontSize: 14)),
//         ],
//       ),
//     );
//   }
//
//   Widget _buildDateTimeInput(String text, IconData icon) {
//     return Container(
//       padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
//       decoration: BoxDecoration(
//         color: _bgColor,
//         borderRadius: BorderRadius.circular(10),
//       ),
//       child: Row(
//         mainAxisAlignment: MainAxisAlignment.spaceBetween,
//         children: [
//           Text(
//               text,
//               style: TextStyle(color: _textColor, fontWeight: FontWeight.bold, fontSize: 13)
//           ),
//           Icon(icon, color: _labelColor, size: 18),
//         ],
//       ),
//     );
//   }
// }



import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../controller/location_controller.dart';
import '../views/map_picker_screen.dart'; // 👈 adjust path if necessary

class HomeScreen extends StatefulWidget {
  final Function(int)? onTabChange;

  const HomeScreen({super.key, this.onTabChange});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // Theme Colors
  final Color _bgColor = const Color(0xFFF7F9FC);
  final Color _textColor = const Color(0xFF1A1F36);
  final Color _labelColor = const Color(0xFF697386);
  final Color _greenColor = const Color(0xFF22C55E);
  final Color _lightGreenBg = const Color(0xFFE8F8F0);

  // State variables
  int _selectedRideType = 0;
  int _selectedVehicle = 0;
  bool _isWomenOnly = false;
  int _selectedTimeFilter = 0;
  int _selectedPoolType = 0;

  // 👈 Initialize the GetX Location Controller
  final LocationController _locController = Get.put(LocationController());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              const SizedBox(height: 16),
              _buildRideTypes(),
              const SizedBox(height: 16),

              if (_selectedRideType == 0) ...[
                _buildPoolTypeToggle(),
                const SizedBox(height: 16),
              ],

              if (_selectedRideType == 0) ...[
                _buildTimeFilters(),
                const SizedBox(height: 16),
              ],

              _buildVehicleSelection(),
              const SizedBox(height: 16),
              _buildWomenOnlyToggle(),
              const SizedBox(height: 16),
              _buildRideForm(),
            ],
          ),
        ),
      ),
    );
  }

  // --- HEADER WIDGET ---
  Widget _buildHeader() {
    final user = Supabase.instance.client.auth.currentUser;

    return Container(
      padding: const EdgeInsets.only(left: 20, right: 20, top: 20, bottom: 24),
      decoration: BoxDecoration(
        color: _greenColor,
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(24),
          bottomRight: Radius.circular(24),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Text(
                    'Chokro',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Image.network(
                    'https://cdn-icons-png.flaticon.com/512/3097/3097180.png',
                    height: 24,
                    errorBuilder: (context, error, stackTrace) =>
                    const Icon(Icons.directions_car, color: Colors.white, size: 24),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          FutureBuilder<Map<String, dynamic>?>(
            future: Supabase.instance.client.from('users').select('name').eq('id', user!.id).maybeSingle(),
            builder: (context, snapshot) {
              String displayName = 'User';
              if (snapshot.hasData && snapshot.data != null) {
                displayName = snapshot.data!['name'] ?? 'User';
              }
              return Text(
                'Good morning, $displayName',
                style: const TextStyle(color: Colors.white70, fontSize: 14),
              );
            },
          ),
        ],
      ),
    );
  }

  // --- RIDE TYPES ---
  Widget _buildRideTypes() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          _buildRideTypeCard(0, 'Carpooling', 'Save up to 60%', Icons.eco, Colors.orange),
          const SizedBox(width: 10),
          _buildRideTypeCard(1, 'Ride Share', 'Private Direct', Icons.bolt, Colors.deepOrange),
          const SizedBox(width: 10),
          _buildRideTypeCard(2, 'Intercity', 'City to City', Icons.landscape, Colors.blue),
        ],
      ),
    );
  }

  Widget _buildRideTypeCard(int index, String title, String subtitle, IconData icon, Color iconColor) {
    bool isSelected = _selectedRideType == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedRideType = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? _greenColor : Colors.grey.shade300,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: iconColor, size: 16),
                  const SizedBox(width: 4),
                  Text(title, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: _textColor)),
                ],
              ),
              const SizedBox(height: 4),
              Text(subtitle, style: TextStyle(fontSize: 10, color: _labelColor)),
            ],
          ),
        ),
      ),
    );
  }

  // --- POOL TYPE TOGGLE ---
  Widget _buildPoolTypeToggle() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          _buildPoolToggleItem(0, '⚡ Instant', Icons.flash_on),
          _buildPoolToggleItem(1, 'Single Day', Icons.calendar_today),
          _buildPoolToggleItem(2, 'Full Month', Icons.calendar_month),
        ],
      ),
    );
  }

  Widget _buildPoolToggleItem(int index, String text, IconData icon) {
    bool isSelected = _selectedPoolType == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedPoolType = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? _bgColor : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            children: [
              Icon(icon, size: 16, color: isSelected ? (index == 0 ? Colors.orange : Colors.blue) : Colors.grey),
              const SizedBox(height: 4),
              Text(
                text,
                style: TextStyle(
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  fontSize: 11,
                  color: isSelected ? _textColor : _labelColor,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- TIME FILTERS ---
  Widget _buildTimeFilters() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          _buildTimeChip(0, 'Today'),
          const SizedBox(width: 8),
          _buildTimeChip(1, 'Tomorrow'),
          const SizedBox(width: 8),
          _buildTimeChip(2, '8:30 AM'),
          const SizedBox(width: 8),
          _buildTimeChip(3, '5:30 PM'),
        ],
      ),
    );
  }

  Widget _buildTimeChip(int index, String text) {
    bool isSelected = _selectedTimeFilter == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedTimeFilter = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? _lightGreenBg : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? _greenColor : Colors.grey.shade300),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: isSelected ? _greenColor : _textColor,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  // --- VEHICLE SELECTION ---
  Widget _buildVehicleSelection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          _buildVehicleCard(0, 'Bike', Icons.motorcycle, Colors.red),
          const SizedBox(width: 12),
          _buildVehicleCard(1, 'CNG', Icons.electric_rickshaw, Colors.green),
          const SizedBox(width: 12),
          _buildVehicleCard(2, 'Car', Icons.directions_car, Colors.blue),
        ],
      ),
    );
  }

  Widget _buildVehicleCard(int index, String label, IconData icon, Color iconColor) {
    bool isSelected = _selectedVehicle == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedVehicle = index),
        child: Container(
          height: 80,
          decoration: BoxDecoration(
            color: isSelected ? _lightGreenBg : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? _greenColor : Colors.grey.shade300,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: iconColor, size: 32),
              const SizedBox(height: 8),
              Text(label, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: _textColor)),
            ],
          ),
        ),
      ),
    );
  }

  // --- WOMEN ONLY TOGGLE ---
  Widget _buildWomenOnlyToggle() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          const Text('👩‍🦰', style: TextStyle(fontSize: 24)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Women Only', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: _textColor)),
                Text('Trusted female drivers & female co-riders', style: TextStyle(fontSize: 11, color: _labelColor)),
              ],
            ),
          ),
          Switch(
            value: _isWomenOnly,
            onChanged: (val) => setState(() => _isWomenOnly = val),
            activeColor: _greenColor,
          ),
        ],
      ),
    );
  }

  // --- DYNAMIC RIDE FORM ---
  Widget _buildRideForm() {
    bool isCarpooling = _selectedRideType == 0;
    bool isInstant = isCarpooling && _selectedPoolType == 0;
    bool isFullMonth = isCarpooling && _selectedPoolType == 2;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10, offset: const Offset(0, 5))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(isInstant ? Icons.bolt : Icons.route, color: Colors.orange, size: 20),
              const SizedBox(width: 6),
              Text(isInstant ? 'Find an instant ride' : 'Find a ride now',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ],
          ),
          const SizedBox(height: 16),

          // PICKUP
          const Text('PICKUP', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
          const SizedBox(height: 6),
          _buildLocationInput(
            controller: _locController.pickupController,
            hint: 'Select pickup location',
            dotColor: Colors.green,
            isPickup: true,
          ),
          const SizedBox(height: 16),

          // DROPOFF
          const Text('DROPOFF', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
          const SizedBox(height: 6),
          _buildLocationInput(
            controller: _locController.dropoffController,
            hint: 'Select dropoff location',
            dotColor: Colors.red,
            isPickup: false,
          ),

          // Date/Time
          if (!isInstant) ...[
            const SizedBox(height: 16),
            const Text('JOURNEY DATE & TIME', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(child: _buildDateTimeInput('29 - Nov - 2026', Icons.calendar_month)),
                const SizedBox(width: 12),
                Expanded(child: _buildDateTimeInput('08:30 AM', Icons.access_time)),
              ],
            ),
          ],

          if (isFullMonth) ...[
            const SizedBox(height: 16),
            const Text('RETURN DATE & TIME (BACK TO HOME)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(child: _buildDateTimeInput('31 - Dec - 2026', Icons.calendar_month)),
                const SizedBox(width: 12),
                Expanded(child: _buildDateTimeInput('06:00 PM', Icons.access_time)),
              ],
            ),
          ],

          const SizedBox(height: 20),

          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: () {},
              style: ElevatedButton.styleFrom(
                backgroundColor: _greenColor,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(
                isInstant ? 'Find Instant Ride' : 'Search Ride',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // 👈 UPDATED LOCATION INPUT WIDGET
  Widget _buildLocationInput({
    required TextEditingController controller,
    required String hint,
    required Color dotColor,
    required bool isPickup,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: _bgColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(Icons.circle, color: dotColor, size: 12),
          const SizedBox(width: 8),

          // TextField for Manual Input
          Expanded(
            child: TextField(
              controller: controller,
              style: TextStyle(color: _textColor, fontSize: 14),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: TextStyle(color: _labelColor, fontSize: 14),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),

          // Map Icon Button on the right side
          IconButton(
            icon: const Icon(Icons.map, color: Colors.blueGrey),
            onPressed: () {
              // Open the Map Picker Screen
              Get.to(() => MapPickerScreen(
                isPickup: isPickup,
                controller: _locController,
              ));
            },
          ),
        ],
      ),
    );
  }

  Widget _buildDateTimeInput(String text, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(color: _bgColor, borderRadius: BorderRadius.circular(10)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(text, style: TextStyle(color: _textColor, fontWeight: FontWeight.bold, fontSize: 13)),
          Icon(icon, color: _labelColor, size: 18),
        ],
      ),
    );
  }
}