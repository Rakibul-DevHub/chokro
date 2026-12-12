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
import '../services/fare_calculator.dart';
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

  final FareBreakdown? fareEstimate;
  final bool isCalculatingFare;
  final VoidCallback? onSwapLocations;
  final List<Map<String, dynamic>> savedPlaces;
  final ValueChanged<String>? onSavedPlaceTap;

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
    this.fareEstimate,
    this.isCalculatingFare = false,
    this.onSwapLocations,
    this.savedPlaces = const [],
    this.onSavedPlaceTap,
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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const _FormLabel('PICKUP'),
              if (onSwapLocations != null)
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: onSwapLocations,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.swap_vert,
                          size: 15,
                          color: HomeColors.green,
                        ),
                        SizedBox(width: 3),
                        Text(
                          'Swap',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: HomeColors.green,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          LocationInputField(
            controller: pickupController,
            hint: 'Select pickup location',
            dotColor: Colors.green,
            isPickup: true,
            onMapPressed: () => onMapPressed(true),
            onSubmitted: (value) => onLocationSubmitted(true, value),
          ),
          const SizedBox(height: 14),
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
          if (savedPlaces.isNotEmpty && onSavedPlaceTap != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 34,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: savedPlaces.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final item = savedPlaces[index];
                  final label = item['label']?.toString() ?? 'Saved';
                  final address = item['address']?.toString() ?? '';
                  final type = item['type']?.toString() ?? 'other';
                  final icon = type == 'home'
                      ? Icons.home_outlined
                      : type == 'office'
                          ? Icons.work_outline
                          : Icons.place_outlined;

                  return ActionChip(
                    avatar: Icon(icon, size: 15, color: HomeColors.green),
                    label: Text(
                      label,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: HomeColors.text,
                      ),
                    ),
                    backgroundColor: HomeColors.bg,
                    side: BorderSide(color: Colors.grey.shade200),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    onPressed: () => onSavedPlaceTap!(address),
                  );
                },
              ),
            ),
          ],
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
          if (isCalculatingFare || fareEstimate != null) ...[
            _FareEstimateCard(
              fare: fareEstimate,
              isCalculating: isCalculatingFare,
            ),
            const SizedBox(height: 16),
          ],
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

class _FareEstimateCard extends StatelessWidget {
  final FareBreakdown? fare;
  final bool isCalculating;

  const _FareEstimateCard({
    required this.fare,
    required this.isCalculating,
  });

  @override
  Widget build(BuildContext context) {
    if (isCalculating && fare == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: HomeColors.bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: const Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: HomeColors.green,
              ),
            ),
            SizedBox(width: 10),
            Text(
              'Calculating distance & fare…',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: HomeColors.label,
              ),
            ),
          ],
        ),
      );
    }

    final estimate = fare;
    if (estimate == null) return const SizedBox.shrink();

    final distText = '${estimate.distanceKm.toStringAsFixed(1)} km';
    final timeText = '~${estimate.durationMinutes} min';
    final feesTotal = (estimate.platformFee + estimate.tollFee).round();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: HomeColors.lightGreenBg.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: HomeColors.green.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'ESTIMATED FARE',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: HomeColors.label,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$distText • $timeText',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: HomeColors.text,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      if (estimate.isCarpooling) ...[
                        Text(
                          '৳${estimate.actualFare}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: HomeColors.label,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Text(
                        '৳${estimate.finalFare}',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: HomeColors.text,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (estimate.isCarpooling)
                _FareBadge(
                  text: 'Carpool 80% fare (Save ৳${estimate.carpoolDiscount})',
                  bgColor: HomeColors.green,
                  textColor: Colors.white,
                ),
              if (estimate.surgeLabel != null)
                _FareBadge(
                  text: estimate.surgeLabel!,
                  bgColor: const Color(0xFFFEF3C7),
                  textColor: const Color(0xFFB45309),
                ),
              if (estimate.minimumFareApplied)
                _FareBadge(
                  text: 'Min fare ৳${estimate.minimumFare.round()}',
                  bgColor: Colors.white,
                  textColor: HomeColors.label,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Base ৳${estimate.baseFare.round()} • '
            'Dist ৳${estimate.distanceFare.round()} • '
            'Time ৳${estimate.timeFare.round()} • '
            'Fees/Tolls ৳$feesTotal',
            style: const TextStyle(
              fontSize: 11,
              color: HomeColors.label,
            ),
          ),
        ],
      ),
    );
  }
}

class _FareBadge extends StatelessWidget {
  final String text;
  final Color bgColor;
  final Color textColor;

  const _FareBadge({
    required this.text,
    required this.bgColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: textColor,
        ),
      ),
    );
  }
}