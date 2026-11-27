import 'package:flutter/material.dart';

class RideItem {
  final String driver;
  final String badge;
  final String meta;
  final String fare;
  const RideItem({
    required this.driver,
    required this.badge,
    required this.meta,
    required this.fare,
  });
}

class PassengerRidesController extends ChangeNotifier {
  final List<RideItem> _rides = [
    const RideItem(
      driver: 'Rafiq Ahmed',
      badge: 'Single Day',
      meta: 'Today 8:15 AM • Bike • Mirpur 10 → Gulshan 1',
      fare: '৳45',
    ),
  ];

  List<RideItem> get rides => List.unmodifiable(_rides);

  void addRide(RideItem r) {
    _rides.insert(0, r);
    notifyListeners();
  }
}