import 'package:flutter/material.dart';

class EarningItem {
  final String title;
  final String subtitle;
  final String amount;
  const EarningItem({required this.title, required this.subtitle, required this.amount});
}

class DriverEarningsController extends ChangeNotifier {
  double _balance = 1450.0;
  final List<EarningItem> _history = const [
    EarningItem(title: 'Tanvir Islam (Bike Pool)', subtitle: 'Today 8:30 AM', amount: '+৳45.00'),
    EarningItem(title: 'Rafiqul Alam (Car Pool)', subtitle: 'Yesterday 6:00 PM', amount: '+৳180.00'),
  ];

  double get balance => _balance;
  List<EarningItem> get history => _history;

  void withdraw(double amount) {
    _balance -= amount;
    if (_balance < 0) _balance = 0;
    notifyListeners();
  }
}