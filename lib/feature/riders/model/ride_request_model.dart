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
  final String? driverId;
  final String? driverName;
  final String? driverPhone;
  final String? vehicleModel;
  final String? vehicleNumber;
  final double? driverRating;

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
    this.driverId,
    this.driverName,
    this.driverPhone,
    this.vehicleModel,
    this.vehicleNumber,
    this.driverRating,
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
      driverId: json['driver_id']?.toString(),
      driverName: json['driver_name']?.toString(),
      driverPhone: json['driver_phone']?.toString(),
      vehicleModel: json['vehicle_model']?.toString(),
      vehicleNumber: (json['vehicle_number'] ?? json['plate_number'])?.toString(),
      driverRating: (json['driver_rating'] as num?)?.toDouble(),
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
      driverId: driverId,
      driverName: driverName,
      driverPhone: driverPhone,
      vehicleModel: vehicleModel,
      vehicleNumber: vehicleNumber,
      driverRating: driverRating,
    );
  }
}
