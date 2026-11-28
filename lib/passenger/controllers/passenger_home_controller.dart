import 'package:flutter/material.dart';
import '../../core/app_models.dart';

class PassengerHomeController extends ChangeNotifier {
  ServiceType _service = ServiceType.pool;
  PoolType _poolType = PoolType.single;
  VehicleType _vehicle = VehicleType.bike;
  bool _womenOnly = false;
  bool _showResults = false;
  String _pickup = '';
  String _drop = '';

  ServiceType get service => _service;
  PoolType get poolType => _poolType;
  VehicleType get vehicle => _vehicle;
  bool get womenOnly => _womenOnly;
  bool get showResults => _showResults;
  String get pickup => _pickup;
  String get drop => _drop;

  int get fare {
    if (_service == ServiceType.share) {
      return switch (_vehicle) {
        VehicleType.bike => 110,
        VehicleType.cng => 180,
        VehicleType.car => 320,
      };
    }
    if (_service == ServiceType.intercity) {
      return _vehicle == VehicleType.car ? 650 : 450;
    }
    return switch (_vehicle) {
      VehicleType.bike => 45,
      VehicleType.cng => 30,
      VehicleType.car => 60,
    };
  }

  String get driverName => _womenOnly ? 'Sadia Islam' : 'Rafiq Ahmed';

  void setService(ServiceType s) {
    _service = s;
    notifyListeners();
  }

  void setPoolType(PoolType p) {
    _poolType = p;
    notifyListeners();
  }

  void setVehicle(VehicleType v) {
    _vehicle = v;
    notifyListeners();
  }

  void toggleWomenOnly(bool v) {
    _womenOnly = v;
    notifyListeners();
  }

  void setPickup(String v) {
    _pickup = v;
    notifyListeners();
  }

  void setDrop(String v) {
    _drop = v;
    notifyListeners();
  }

  void search() {
    _showResults = true;
    notifyListeners();
  }
}