import 'package:flutter/material.dart';
import '../../core/app_models.dart';

class PassengerProfileController extends ChangeNotifier {
  String get name => AppState().userName;
  String get phone =>
      AppState().userPhone.isEmpty ? '017XXXXXXXX' : AppState().userPhone;

  void switchToDriver() {
    AppState().setMode(AppMode.driver);
    notifyListeners();
  }
}