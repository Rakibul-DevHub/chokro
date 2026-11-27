import 'package:flutter/material.dart';
import '../../core/models.dart';

class PassengerProfileController extends ChangeNotifier {
  String get name => AppState.userName;
  String get phone => AppState.userPhone.isEmpty ? '017XXXXXXXX' : AppState.userPhone;

  void switchToDriver() {
    AppState.mode = AppMode.driver;
    notifyListeners();
  }
}