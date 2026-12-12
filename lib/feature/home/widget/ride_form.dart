// import 'package:flutter/material.dart';
// import 'package:intl/intl.dart';
// import '../theme/home_theme.dart';
// import 'date_time_input_field.dart';
// import 'location_input_field.dart';
//
// /// The white "Find a ride now" card: location fields, date/time pickers and
// /// the search button. Purely presentational — all state and navigation
// /// callbacks are supplied by the parent screen.
// class RideForm extends StatelessWidget {
//   final bool isCarpooling;
//   final bool isFullMonth;
//
//   /// Shows a spinner on the Search button while the request is submitting.
//   final bool isLoading;
//
//   final TextEditingController pickupController;
//   final TextEditingController dropoffController;
//   final void Function(bool isPickup) onMapPressed;
//   final void Function(bool isPickup, String value) onLocationSubmitted;
//
//   final DateTime startDate;
//   final DateTime endDate;
//   final TimeOfDay morningPickupTime;
//   final TimeOfDay eveningPickupTime;
//
//   final VoidCallback onStartDateTap;
//   final VoidCallback onEndDateTap;
//   final VoidCallback onMorningTimeTap;
//   final VoidCallback onEveningTimeTap;
//
//   final VoidCallback onSearchPressed;
//
//   const RideForm({
//     super.key,
//     required this.isCarpooling,
//     required this.isFullMonth,
//     this.isLoading = false,
//     required this.pickupController,
//     required this.dropoffController,
//     required this.onMapPressed,
//     required this.onLocationSubmitted,
//     required this.startDate,
//     required this.endDate,
//     required this.morningPickupTime,
//     required this.eveningPickupTime,
//     required this.onStartDateTap,
//     required this.onEndDateTap,
//     required this.onMorningTimeTap,
//     required this.onEveningTimeTap,
//     required this.onSearchPressed,
//   });
//
//   String _formatDate(DateTime date) =>
//       DateFormat('dd - MMM - yyyy').format(date);
//
//   String _formatTime(TimeOfDay time) {
//     final now = DateTime.now();
//     final dt = DateTime(now.year, now.month, now.day, time.hour, time.minute);
//     return DateFormat('hh:mm a').format(dt);
//   }
//
//   @override
//   Widget build(BuildContext context) {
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
//           const Row(
//             children: [
//               Icon(Icons.route, color: Colors.orange, size: 20),
//               SizedBox(width: 6),
//               Text(
//                 'Find a ride now',
//                 style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
//               ),
//             ],
//           ),
//           const SizedBox(height: 16),
//           const _FormLabel('PICKUP'),
//           const SizedBox(height: 6),
//           LocationInputField(
//             controller: pickupController,
//             hint: 'Select pickup location',
//             dotColor: Colors.green,
//             isPickup: true,
//             onMapPressed: () => onMapPressed(true),
//             onSubmitted: (value) => onLocationSubmitted(true, value),
//           ),
//           const SizedBox(height: 16),
//           const _FormLabel('DROPOFF'),
//           const SizedBox(height: 6),
//           LocationInputField(
//             controller: dropoffController,
//             hint: 'Select dropoff location',
//             dotColor: Colors.red,
//             isPickup: false,
//             onMapPressed: () => onMapPressed(false),
//             onSubmitted: (value) => onLocationSubmitted(false, value),
//           ),
//           if (isCarpooling && !isFullMonth) ...[
//             const SizedBox(height: 16),
//             const _FormLabel('COMMUTE DATE'),
//             const SizedBox(height: 6),
//             DateTimeInputField(
//               _formatDate(startDate),
//               Icons.calendar_today,
//               onTap: onStartDateTap,
//             ),
//             const SizedBox(height: 16),
//             Row(
//               children: [
//                 Expanded(
//                   child: Column(
//                     crossAxisAlignment: CrossAxisAlignment.start,
//                     children: [
//                       const _FormLabel('MORNING PICKUP', fontSize: 10),
//                       const SizedBox(height: 6),
//                       DateTimeInputField(
//                         _formatTime(morningPickupTime),
//                         Icons.wb_sunny_outlined,
//                         onTap: onMorningTimeTap,
//                       ),
//                     ],
//                   ),
//                 ),
//                 const SizedBox(width: 12),
//                 Expanded(
//                   child: Column(
//                     crossAxisAlignment: CrossAxisAlignment.start,
//                     children: [
//                       const _FormLabel('EVENING PICKUP', fontSize: 10),
//                       const SizedBox(height: 6),
//                       DateTimeInputField(
//                         _formatTime(eveningPickupTime),
//                         Icons.nights_stay_outlined,
//                         onTap: onEveningTimeTap,
//                       ),
//                     ],
//                   ),
//                 ),
//               ],
//             ),
//           ],
//           if (isFullMonth) ...[
//             const SizedBox(height: 16),
//             const _FormLabel('START DATE & MORNING PICKUP'),
//             const SizedBox(height: 6),
//             Row(
//               children: [
//                 Expanded(
//                   child: DateTimeInputField(
//                     _formatDate(startDate),
//                     Icons.calendar_month,
//                     onTap: onStartDateTap,
//                   ),
//                 ),
//                 const SizedBox(width: 12),
//                 Expanded(
//                   child: DateTimeInputField(
//                     _formatTime(morningPickupTime),
//                     Icons.wb_sunny_outlined,
//                     onTap: onMorningTimeTap,
//                   ),
//                 ),
//               ],
//             ),
//             const SizedBox(height: 16),
//             const _FormLabel('END DATE & EVENING PICKUP'),
//             const SizedBox(height: 6),
//             Row(
//               children: [
//                 Expanded(
//                   child: DateTimeInputField(
//                     _formatDate(endDate),
//                     Icons.calendar_month,
//                     onTap: onEndDateTap,
//                   ),
//                 ),
//                 const SizedBox(width: 12),
//                 Expanded(
//                   child: DateTimeInputField(
//                     _formatTime(eveningPickupTime),
//                     Icons.nights_stay_outlined,
//                     onTap: onEveningTimeTap,
//                   ),
//                 ),
//               ],
//             ),
//           ],
//           const SizedBox(height: 20),
//           SizedBox(
//             width: double.infinity,
//             height: 50,
//             child: ElevatedButton(
//               onPressed: onSearchPressed,
//               style: ElevatedButton.styleFrom(
//                 backgroundColor: HomeColors.green,
//                 shape: RoundedRectangleBorder(
//                   borderRadius: BorderRadius.circular(12),
//                 ),
//               ),
//               child: isLoading
//                   ? const SizedBox(
//                 height: 22,
//                 width: 22,
//                 child: CircularProgressIndicator(
//                   color: Colors.white,
//                   strokeWidth: 2.5,
//                 ),
//               )
//                   : const Text(
//                 'Search Ride',
//                 style: TextStyle(
//                   fontSize: 16,
//                   fontWeight: FontWeight.bold,
//                   color: Colors.white,
//                 ),
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }
//
// /// Small uppercase grey label used above form fields.
// class _FormLabel extends StatelessWidget {
//   final String text;
//   final double fontSize;
//
//   const _FormLabel(this.text, {this.fontSize = 11});
//
//   @override
//   Widget build(BuildContext context) {
//     return Text(
//       text,
//       style: TextStyle(
//         fontSize: fontSize,
//         fontWeight: FontWeight.bold,
//         color: Colors.grey,
//       ),
//     );
//   }
// }


import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../theme/home_theme.dart';
import 'date_time_input_field.dart';
import 'location_input_field.dart';

/// The white "Find a ride now" card: location fields, date/time pickers and
/// the search button. Purely presentational — all state and navigation
/// callbacks are supplied by the parent screen.
class RideForm extends StatelessWidget {
  final bool isCarpooling;
  final bool isFullMonth;

  /// Shows a spinner on the Search button while the request is submitting.
  final bool isLoading;

  final TextEditingController pickupController;
  final TextEditingController dropoffController;
  final void Function(bool isPickup) onMapPressed;
  final void Function(bool isPickup, String value) onLocationSubmitted;

  final DateTime startDate;
  final DateTime endDate;

  // FIXED: Changed to nullable so they don't auto-fill by default.
  final TimeOfDay? morningPickupTime;
  final TimeOfDay? eveningPickupTime;

  final VoidCallback onStartDateTap;
  final VoidCallback onEndDateTap;
  final VoidCallback onMorningTimeTap;
  final VoidCallback onEveningTimeTap;

  final VoidCallback onSearchPressed;

  const RideForm({
    super.key,
    required this.isCarpooling,
    required this.isFullMonth,
    this.isLoading = false,
    required this.pickupController,
    required this.dropoffController,
    required this.onMapPressed,
    required this.onLocationSubmitted,
    required this.startDate,
    required this.endDate,
    required this.morningPickupTime,
    required this.eveningPickupTime,
    required this.onStartDateTap,
    required this.onEndDateTap,
    required this.onMorningTimeTap,
    required this.onEveningTimeTap,
    required this.onSearchPressed,
  });

  String _formatDate(DateTime date) =>
      DateFormat('dd - MMM - yyyy').format(date);

  // FIXED: Accepts nullable TimeOfDay and shows a placeholder if null.
  String _formatTime(TimeOfDay? time) {
    if (time == null) return 'Select Time';
    final now = DateTime.now();
    final dt = DateTime(now.year, now.month, now.day, time.hour, time.minute);
    return DateFormat('hh:mm a').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.route, color: Colors.orange, size: 20),
              SizedBox(width: 6),
              Text(
                'Find a ride now',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const _FormLabel('PICKUP'),
          const SizedBox(height: 6),
          LocationInputField(
            controller: pickupController,
            hint: 'Select pickup location',
            dotColor: Colors.green,
            isPickup: true,
            onMapPressed: () => onMapPressed(true),
            onSubmitted: (value) => onLocationSubmitted(true, value),
          ),
          const SizedBox(height: 16),
          const _FormLabel('DROPOFF'),
          const SizedBox(height: 6),
          LocationInputField(
            controller: dropoffController,
            hint: 'Select dropoff location',
            dotColor: Colors.red,
            isPickup: false,
            onMapPressed: () => onMapPressed(false),
            onSubmitted: (value) => onLocationSubmitted(false, value),
          ),
          if (isCarpooling && !isFullMonth) ...[
            const SizedBox(height: 16),
            const _FormLabel('COMMUTE DATE'),
            const SizedBox(height: 6),
            DateTimeInputField(
              _formatDate(startDate),
              Icons.calendar_today,
              onTap: onStartDateTap,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _FormLabel('MORNING PICKUP', fontSize: 10),
                      const SizedBox(height: 6),
                      DateTimeInputField(
                        _formatTime(morningPickupTime),
                        Icons.wb_sunny_outlined,
                        onTap: onMorningTimeTap,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _FormLabel('EVENING PICKUP', fontSize: 10),
                      const SizedBox(height: 6),
                      DateTimeInputField(
                        _formatTime(eveningPickupTime),
                        Icons.nights_stay_outlined,
                        onTap: onEveningTimeTap,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
          if (isFullMonth) ...[
            const SizedBox(height: 16),
            const _FormLabel('START DATE & MORNING PICKUP'),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: DateTimeInputField(
                    _formatDate(startDate),
                    Icons.calendar_month,
                    onTap: onStartDateTap,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DateTimeInputField(
                    _formatTime(morningPickupTime),
                    Icons.wb_sunny_outlined,
                    onTap: onMorningTimeTap,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const _FormLabel('END DATE & EVENING PICKUP'),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: DateTimeInputField(
                    _formatDate(endDate),
                    Icons.calendar_month,
                    onTap: onEndDateTap,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DateTimeInputField(
                    _formatTime(eveningPickupTime),
                    Icons.nights_stay_outlined,
                    onTap: onEveningTimeTap,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: onSearchPressed,
              style: ElevatedButton.styleFrom(
                backgroundColor: HomeColors.green,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: isLoading
                  ? const SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2.5,
                ),
              )
                  : const Text(
                'Search Ride',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Small uppercase grey label used above form fields.
class _FormLabel extends StatelessWidget {
  final String text;
  final double fontSize;

  const _FormLabel(this.text, {this.fontSize = 11});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.bold,
        color: Colors.grey,
      ),
    );
  }
}