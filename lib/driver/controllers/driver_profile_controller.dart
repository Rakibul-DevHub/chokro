import 'package:flutter/material.dart';
import '../../core/app_models.dart';

class DriverProfileController extends ChangeNotifier {
  final String name = 'Rafiq Ahmed';
  final String rating = '⭐ 4.9 Driver Rating (120 Rides)';
  final String vehicle = 'Honda Livo 110cc';
  final String plate = 'DHAKA METRO-HA-12-3456';

  void switchToPassenger() {
    AppState().setMode(AppMode.passenger);
    notifyListeners();
  }
}