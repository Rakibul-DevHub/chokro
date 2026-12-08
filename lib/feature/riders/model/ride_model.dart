class RideRequest {
  final String id;
  final String rideType;
  final String pickupLocation;
  final String dropoffLocation;
  final String status;
  final String startDate;
  final String? vehicleType;
  final String? morningPickupTime;

  RideRequest({
    required this.id,
    required this.rideType,
    required this.pickupLocation,
    required this.dropoffLocation,
    required this.status,
    required this.startDate,
    this.vehicleType,
    this.morningPickupTime,
  });

  factory RideRequest.fromJson(Map<String, dynamic> json) {
    return RideRequest(
      id: json['id'] as String,
      rideType: json['ride_type'] as String,
      pickupLocation: json['pickup_location'] as String,
      dropoffLocation: json['dropoff_location'] as String,
      status: json['status'] as String,
      startDate: json['start_date'] as String,
      vehicleType: json['vehicle_type'] as String?,
      morningPickupTime: json['morning_pickup_time'] as String?,
    );
  }

  // 方便更新状态时复制一个新对象（避免手写 copyWith 的冗余）
  RideRequest copyWith({String? status}) {
    return RideRequest(
      id: id,
      rideType: rideType,
      pickupLocation: pickupLocation,
      dropoffLocation: dropoffLocation,
      status: status ?? this.status,
      startDate: startDate,
      vehicleType: vehicleType,
      morningPickupTime: morningPickupTime,
    );
  }
}