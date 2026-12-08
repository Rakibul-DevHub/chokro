// class RideBookingContext {
//   String? pickupLocation;
//   String? dropoffLocation;
//   String? rideTime;
//   String? vehicleType;
//
//   // Dynamically calculate what we still need from the user
//   List<String> get missingFields {
//     final fields = <String>[];
//     if (pickupLocation == null || pickupLocation!.trim().isEmpty) fields.add('pickup location');
//     if (dropoffLocation == null || dropoffLocation!.trim().isEmpty) fields.add('dropoff location');
//     if (rideTime == null || rideTime!.trim().isEmpty) fields.add('time');
//     if (vehicleType == null || vehicleType!.trim().isEmpty) fields.add('vehicle type');
//     return fields;
//   }
//
//   bool get isComplete => missingFields.isEmpty;
//
//   Map<String, dynamic> toJson() {
//     return {
//       'pickup': pickupLocation,
//       'dropoff': dropoffLocation,
//       'time': rideTime,
//       'vehicle': vehicleType,
//     };
//   }
//
//   // Merge new data extracted by the AI into the existing state
//   void updateFromJson(Map<String, dynamic> newData) {
//     if (newData['pickup'] != null) pickupLocation = newData['pickup'];
//     if (newData['dropoff'] != null) dropoffLocation = newData['dropoff'];
//     if (newData['time'] != null) rideTime = newData['time'];
//     if (newData['vehicle'] != null) vehicleType = newData['vehicle'];
//   }
//
//   void clear() {
//     pickupLocation = null;
//     dropoffLocation = null;
//     rideTime = null;
//     vehicleType = null;
//   }
// }