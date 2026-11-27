enum AppMode { passenger, driver }
enum ServiceType { pool, share, intercity }
enum PoolType { single, monthly }
enum VehicleType { bike, cng, car }

extension VehicleTypeX on VehicleType {
  String get label => switch (this) {
    VehicleType.bike => 'Bike',
    VehicleType.cng => 'CNG',
    VehicleType.car => 'Car',
  };
  String get icon => switch (this) {
    VehicleType.bike => '🏍️',
    VehicleType.cng => '🛺',
    VehicleType.car => '🚗',
  };
}

class AppState {
  static AppMode mode = AppMode.passenger;
  static String userName = 'Alex Rivera';
  static String userPhone = '';
}

class PassengerState {
  static ServiceType service = ServiceType.pool;
  static PoolType poolType = PoolType.single;
  static VehicleType vehicle = VehicleType.bike;
  static bool womenOnly = false;
  static String pickup = '';
  static String drop = '';
}

class DriverState {
  static ServiceType service = ServiceType.pool;
  static PoolType poolType = PoolType.single;
  static VehicleType vehicle = VehicleType.bike;
  static bool online = false;
  static bool womenOnly = false;
  static int seats = 1;
  static int fare = 45;
  static String start = 'Mirpur 10 Circle, Dhaka';
  static String end = 'Gulshan 1 DCC Market';
}