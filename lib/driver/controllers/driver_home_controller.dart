import 'package:flutter/material.dart';
import '../../core/app_models.dart';

class DriverHomeController extends ChangeNotifier {
  ServiceType _service = ServiceType.pool;
  PoolType _poolType = PoolType.single;
  VehicleType _vehicle = VehicleType.bike;
  bool _online = false;
  bool _womenOnly = false;
  int _seats = 1;
  final int _fare = 45;
  String _start = 'Mirpur 10 Circle, Dhaka';
  String _end = 'Gulshan 1 DCC Market';
  bool _showRequests = false;

  ServiceType get service => _service;
  PoolType get poolType => _poolType;
  VehicleType get vehicle => _vehicle;
  bool get online => _online;
  bool get womenOnly => _womenOnly;
  int get seats => _seats;
  int get fare => _fare;
  String get start => _start;
  String get end => _end;
  bool get showRequests => _showRequests;

  void setService(ServiceType s) {
    _service = s;
    if (s == ServiceType.share) {
      _seats = 1;
    }
    notifyListeners();
  }

  void setPoolType(PoolType p) {
    _poolType = p;
    notifyListeners();
  }

  void setVehicle(VehicleType v) {
    _vehicle = v;
    _seats = v == VehicleType.bike ? 1 : (v == VehicleType.cng ? 2 : 3);
    notifyListeners();
  }

  void toggleOnline() {
    _online = !_online;
    _showRequests = _online;
    notifyListeners();
  }

  void toggleWomenOnly(bool v) {
    _womenOnly = v;
    notifyListeners();
  }

  void incSeats() {
    if (_service == ServiceType.share) return;
    final max = _vehicle == VehicleType.bike ? 1 : (_vehicle == VehicleType.cng ? 3 : 4);
    _seats = (_seats + 1).clamp(1, max);
    notifyListeners();
  }

  void decSeats() {
    if (_service == ServiceType.share) return;
    _seats = (_seats - 1).clamp(1, 4);
    notifyListeners();
  }

  void setStart(String v) {
    _start = v;
    notifyListeners();
  }

  void setEnd(String v) {
    _end = v;
    notifyListeners();
  }

  void acceptRequest() {
    _showRequests = false;
    notifyListeners();
  }

  void declineRequest() {
    _showRequests = false;
    notifyListeners();
  }

  void postRoute() {
    _online = true;
    _showRequests = true;
    notifyListeners();
  }
}