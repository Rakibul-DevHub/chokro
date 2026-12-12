import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Listens in real time for ride status updates on `ride_requests` and
/// displays system notifications (with an in-app banner fallback).
class RideNotificationService {
  RideNotificationService._();
  static final RideNotificationService instance = RideNotificationService._();

  static const String _table = 'ride_requests';
  static const String _channelId = 'ride_status_channel_v2';
  static const String _channelName = 'Ride Status Updates';
  static const String _channelDesc =
      'Notifications when a driver accepts or updates your ride.';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  RealtimeChannel? _realtimeChannel;
  StreamSubscription<AuthState>? _authSub;
  Timer? _pollTimer;
  final Map<String, String> _lastStatuses = {};
  bool _initialSnapshotLoaded = false;

  Future<void> init() async {
    if (_initialized) return;

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    try {
      await _plugin.initialize(initSettings);

      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: _channelDesc,
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
        ),
      );

      _initialized = true;
    } catch (e) {
      debugPrint('RideNotificationService init error: $e');
    }

    startListening();
    _authSub ??= Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      if (data.session?.user != null) {
        startListening();
      } else {
        stopListening();
      }
    });
  }

  /// Requests OS notification permission once an Activity/UI is mounted.
  Future<void> requestPermission() async {
    if (!_initialized) return;
    try {
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final granted = await androidPlugin?.requestNotificationsPermission();
      debugPrint('Notification permission granted: $granted');
    } catch (e) {
      debugPrint('Notification permission request error: $e');
    }
  }

  void startListening() {
    User? user;
    try {
      user = Supabase.instance.client.auth.currentUser;
    } catch (_) {}
    if (user == null) return;

    _cleanupListeners();
    _initialSnapshotLoaded = false;

    // 1. Instant Supabase Realtime Postgres Changes subscription.
    try {
      _realtimeChannel = Supabase.instance.client
          .channel('ride_status_${user.id}')
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: _table,
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'user_id',
              value: user.id,
            ),
            callback: (payload) {
              final row = payload.newRecord;
              if (row.isNotEmpty) {
                notifyIfStatusChanged(row);
              }
            },
          )
          .subscribe();
    } catch (e) {
      debugPrint('RideNotificationService realtime subscribe error: $e');
    }

    // 2. Seed initial snapshot immediately, then poll every 3s as fallback
    // in case Realtime is disabled on `ride_requests` in Supabase.
    _pollLatestRides();
    _pollTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => _pollLatestRides(),
    );
  }

  Future<void> _pollLatestRides() async {
    User? user;
    try {
      user = Supabase.instance.client.auth.currentUser;
    } catch (_) {}
    if (user == null) return;

    try {
      final rows = await Supabase.instance.client
          .from(_table)
          .select('id, status, pickup_location, dropoff_location')
          .eq('user_id', user.id)
          .order('created_at', ascending: false)
          .limit(5);
      _processSnapshot(List<Map<String, dynamic>>.from(rows));
    } catch (e) {
      debugPrint('RideNotificationService poll error: $e');
    }
  }

  void _processSnapshot(List<Map<String, dynamic>> rows) {
    if (!_initialSnapshotLoaded) {
      for (final row in rows) {
        final id = row['id']?.toString();
        final status = row['status']?.toString().trim().toLowerCase();
        if (id == null || status == null) continue;

        if (_lastStatuses.containsKey(id)) {
          notifyIfStatusChanged(row);
        } else {
          _lastStatuses[id] = status;
        }
      }
      _initialSnapshotLoaded = true;
      return;
    }

    for (final row in rows) {
      notifyIfStatusChanged(row);
    }
  }

  void _cleanupListeners() {
    if (_realtimeChannel != null) {
      try {
        Supabase.instance.client.removeChannel(_realtimeChannel!);
      } catch (_) {}
      _realtimeChannel = null;
    }
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  void stopListening() {
    _cleanupListeners();
    _lastStatuses.clear();
    _initialSnapshotLoaded = false;
  }

  /// Checks a `ride_requests` row and shows a notification if its status
  /// changed from the previously recorded status.
  Future<void> notifyIfStatusChanged(Map<String, dynamic> row) async {
    final id = row['id']?.toString();
    final newStatus = row['status']?.toString().trim().toLowerCase();
    if (id == null || newStatus == null || newStatus.isEmpty) return;

    final prevStatus = _lastStatuses[id];
    _lastStatuses[id] = newStatus;

    // Only notify when transitioning from a known previous status.
    if (prevStatus == null || prevStatus == newStatus) return;

    final pickup = (row['pickup_location'] as String?)?.trim() ?? '';
    final dropoff = (row['dropoff_location'] as String?)?.trim() ?? '';
    final routeHint =
        (pickup.isNotEmpty && dropoff.isNotEmpty) ? ' ($pickup → $dropoff)' : '';

    final ({String title, String body, Color color}) content = switch (newStatus) {
      'matched' || 'accepted' => (
          title: 'Driver Accepted Your Ride!',
          body: 'A driver accepted your request$routeHint.',
          color: const Color(0xFF22C55E),
        ),
      'ongoing' || 'in_progress' => (
          title: 'Ride Started',
          body: 'Your ride is now ongoing$routeHint.',
          color: Colors.deepOrange,
        ),
      'completed' => (
          title: 'Ride Completed',
          body: 'You have arrived at your destination$routeHint.',
          color: const Color(0xFF22C55E),
        ),
      'canceled' || 'cancelled' => (
          title: 'Ride Canceled',
          body: 'Your ride request was canceled$routeHint.',
          color: const Color(0xFFEF4444),
        ),
      _ => (
          title: 'Ride Status Updated',
          body: 'Your ride status is now ${newStatus.toUpperCase()}$routeHint.',
          color: const Color(0xFF3B82F6),
        ),
    };

    await showNotification(
      id: id.hashCode & 0x7FFFFFFF,
      title: content.title,
      body: content.body,
      bannerColor: content.color,
    );
  }

  Future<void> showNotification({
    required int id,
    required String title,
    required String body,
    Color bannerColor = const Color(0xFF22C55E),
  }) async {
    bool osShown = false;

    if (_initialized) {
      const androidDetails = AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDesc,
        importance: Importance.max,
        priority: Priority.max,
        playSound: true,
        enableVibration: true,
      );
      const iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBanner: true,
        presentList: true,
        presentSound: true,
      );
      const details = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      try {
        await _plugin.show(id, title, body, details);
        osShown = true;
      } catch (e) {
        debugPrint('RideNotificationService show error: $e');
      }
    }

    // Also show an in-app banner if OS notification failed or as immediate
    // foreground feedback.
    if (!osShown || Get.context != null) {
      Get.snackbar(
        title,
        body,
        backgroundColor: bannerColor,
        colorText: Colors.white,
        duration: const Duration(seconds: 4),
      );
    }
  }
}
