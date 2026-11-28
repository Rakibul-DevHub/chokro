import 'package:flutter/material.dart';

class DriverTrip {
  final String passenger;
  final String route;
  final String seats;
  final String fare;
  const DriverTrip({
    required this.passenger,
    required this.route,
    required this.seats,
    required this.fare,
  });
}

class DriverTripsController extends ChangeNotifier {
  final DriverTrip _active = const DriverTrip(
    passenger: 'Tanvir Islam',
    route: 'Mirpur 10 → Gulshan 1',
    seats: '1 Seat',
    fare: '৳45',
  );
  final bool _hasActive = true;

  DriverTrip get active => _active;
  bool get hasActive => _hasActive;

  void verifyPin(String pin) {
    if (pin.length < 4) return;
  }
}