import 'package:flutter/material.dart';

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

/// Reactive global state — the whole app listens to this for mode changes.
class AppState extends ChangeNotifier {
  static final AppState _instance = AppState._();
  factory AppState() => _instance;
  AppState._();

  AppMode _mode = AppMode.passenger;
  String _userName = 'Alex Rivera';
  String _userPhone = '';

  AppMode get mode => _mode;
  String get userName => _userName;
  String get userPhone => _userPhone;

  set userName(String v) { _userName = v; notifyListeners(); }
  set userPhone(String v) { _userPhone = v; notifyListeners(); }

  void toggleMode() {
    _mode = _mode == AppMode.passenger ? AppMode.driver : AppMode.passenger;
    notifyListeners();
  }

  void setMode(AppMode m) {
    if (_mode == m) return;
    _mode = m;
    notifyListeners();
  }
}