class RideRequest {
  final String id;
  final String userId;
  final String rideType;
  final String? poolType;          // 'single_day' | 'full_month' | null
  final String? vehicleType;
  final bool womenOnly;
  final String pickupLocation;
  final String dropoffLocation;
  final String startDate;
  final String? endDate;
  final String? morningPickupTime;
  final String? eveningPickupTime;
  final String status;
  final String? createdAt;

  RideRequest({
    required this.id,
    required this.userId,
    required this.rideType,
    this.poolType,
    this.vehicleType,
    required this.womenOnly,
    required this.pickupLocation,
    required this.dropoffLocation,
    required this.startDate,
    this.endDate,
    this.morningPickupTime,
    this.eveningPickupTime,
    required this.status,
    this.createdAt,
  });

  factory RideRequest.fromJson(Map<String, dynamic> json) {
    return RideRequest(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      rideType: json['ride_type'] as String,
      poolType: json['pool_type'] as String?,
      vehicleType: json['vehicle_type'] as String?,
      womenOnly: json['women_only'] as bool? ?? false,
      pickupLocation: json['pickup_location'] as String,
      dropoffLocation: json['dropoff_location'] as String,
      startDate: json['start_date'] as String,
      endDate: json['end_date'] as String?,
      morningPickupTime: json['morning_pickup_time'] as String?,
      eveningPickupTime: json['evening_pickup_time'] as String?,
      status: json['status'] as String,
      createdAt: json['created_at'] as String?,
    );
  }

  RideRequest copyWith({String? status}) {
    return RideRequest(
      id: id,
      userId: userId,
      rideType: rideType,
      poolType: poolType,
      vehicleType: vehicleType,
      womenOnly: womenOnly,
      pickupLocation: pickupLocation,
      dropoffLocation: dropoffLocation,
      startDate: startDate,
      endDate: endDate,
      morningPickupTime: morningPickupTime,
      eveningPickupTime: eveningPickupTime,
      status: status ?? this.status,
      createdAt: createdAt,
    );
  }
}