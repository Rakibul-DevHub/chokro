import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../model/ride_request_model.dart';
import '../widget/driver_info_card.dart';

class RideDetailScreen extends StatefulWidget {
  final RideRequest ride;
  const RideDetailScreen({super.key, required this.ride});

  static const _bgColor = Color(0xFFF7F9FC);
  static const _textColor = Color(0xFF1A1F36);
  static const _labelColor = Color(0xFF697386);
  static const _greenColor = Color(0xFF22C55E);

  /// Single source of truth for status colors across the app.
  /// (Called from `ActiveRideBanner` too.)
  static Color statusColor(String status) {
    switch (status) {
      case 'matched':
        return const Color(0xFF3B82F6);
      case 'ongoing':
        return Colors.deepOrange;
      case 'completed':
        return _greenColor;
      case 'cancelled':
      case 'canceled':
        return const Color(0xFFEF4444);
      default:
        return const Color(0xFFF59E0B); // searching
    }
  }

  @override
  State<RideDetailScreen> createState() => _RideDetailScreenState();
}

class _RideDetailScreenState extends State<RideDetailScreen> {
  static const _bgColor = RideDetailScreen._bgColor;
  static const _textColor = RideDetailScreen._textColor;
  static const _labelColor = RideDetailScreen._labelColor;
  static const _greenColor = RideDetailScreen._greenColor;

  late RideRequest _ride;
  RealtimeChannel? _channel;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _ride = widget.ride;
    _startRealtimeSync();
  }

  @override
  void dispose() {
    if (_channel != null) {
      try {
        Supabase.instance.client.removeChannel(_channel!);
      } catch (_) {}
    }
    _pollTimer?.cancel();
    super.dispose();
  }

  void _startRealtimeSync() {
    try {
      _channel = Supabase.instance.client
          .channel('ride_detail_${_ride.id}')
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'ride_requests',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'id',
              value: _ride.id,
            ),
            callback: (payload) {
              if (payload.newRecord.isNotEmpty && mounted) {
                try {
                  setState(() {
                    _ride = RideRequest.fromJson(payload.newRecord);
                  });
                } catch (_) {}
              }
            },
          )
          .subscribe();
    } catch (_) {}

    _pollTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _pollLatest(),
    );
  }

  Future<void> _pollLatest() async {
    if (!mounted) return;
    try {
      final row = await Supabase.instance.client
          .from('ride_requests')
          .select()
          .eq('id', _ride.id)
          .maybeSingle();
      if (row != null && mounted) {
        setState(() {
          _ride = RideRequest.fromJson(row);
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final ride = _ride;
    final badgeColor = RideDetailScreen.statusColor(ride.status);

    return Scaffold(
      backgroundColor: _bgColor,
      appBar: AppBar(
        backgroundColor: _bgColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: _textColor, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Ride Details',
          style: TextStyle(
            color: _textColor,
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ride.rideType.replaceAll('_', ' ').toUpperCase(),
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: _textColor,
                          ),
                        ),
                        if (ride.poolType != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            ride.poolType!.replaceAll('_', ' ').toUpperCase(),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _labelColor,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  _StatusBadge(status: ride.status, color: badgeColor),
                ],
              ),
              const SizedBox(height: 24),

              if (DriverInfoCard.isDriverAssigned(ride.status)) ...[
                DriverInfoCard(ride: ride),
                const SizedBox(height: 16),
              ],

              _sectionCard(
                title: 'Route',
                child: Column(
                  children: [
                    _locationRow(
                      icon: Icons.trip_origin,
                      iconColor: _greenColor,
                      label: 'Pickup',
                      value: ride.pickupLocation,
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 11),
                      child: Container(
                        width: 2,
                        height: 24,
                        color: Colors.grey.shade300,
                      ),
                    ),
                    _locationRow(
                      icon: Icons.location_on,
                      iconColor: const Color(0xFFEF4444),
                      label: 'Dropoff',
                      value: ride.dropoffLocation,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              _sectionCard(
                title: 'Schedule',
                child: Column(
                  children: [
                    _infoRow('Start Date', _formatDate(ride.startDate)),
                    if (ride.endDate != null) ...[
                      const SizedBox(height: 12),
                      _infoRow('End Date', _formatDate(ride.endDate!)),
                    ],
                    const SizedBox(height: 12),
                    _infoRow(
                        'Morning Pickup', _formatTime(ride.morningPickupTime)),
                    if (ride.eveningPickupTime != null) ...[
                      const SizedBox(height: 12),
                      _infoRow('Evening Pickup',
                          _formatTime(ride.eveningPickupTime)),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),

              _sectionCard(
                title: 'Ride Details',
                child: Column(
                  children: [
                    _infoRow('Vehicle Type',
                        ride.vehicleType?.toUpperCase() ?? 'Not set'),
                    const SizedBox(height: 12),
                    _infoRow('Women Only', ride.womenOnly ? 'Yes' : 'No'),
                    if (ride.poolType != null) ...[
                      const SizedBox(height: 12),
                      _infoRow(
                          'Pool Type', ride.poolType!.replaceAll('_', ' ')),
                    ],
                    if (ride.createdAt != null) ...[
                      const SizedBox(height: 12),
                      _infoRow('Posted On', _formatDate(ride.createdAt!)),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),

              _sectionCard(
                title: 'Booking',
                child: Column(
                  children: [
                    _infoRow('Ride ID', ride.id, selectable: true),
                    const SizedBox(height: 12),
                    _infoRow('User ID', ride.userId, selectable: true),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionCard({required String title, required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: _labelColor,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _locationRow({
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: iconColor),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: _labelColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  fontSize: 14,
                  color: _textColor,
                  height: 1.4,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _infoRow(String label, String value, {bool selectable = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: _labelColor,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: selectable
              ? SelectableText(
            value,
            style: TextStyle(
              fontSize: 13,
              color: _textColor,
              fontWeight: FontWeight.w600,
            ),
          )
              : Text(
            value,
            style: TextStyle(
              fontSize: 13,
              color: _textColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  String _formatTime(String? raw) {
    if (raw == null || raw.isEmpty) return 'Not set';
    final parts = raw.split(':');
    if (parts.length < 2) return raw;
    final hour = int.tryParse(parts[0]) ?? 0;
    final minute = parts[1];
    final isPm = hour >= 12;
    final h12 = hour % 12 == 0 ? 12 : hour % 12;
    return '$h12:$minute ${isPm ? 'PM' : 'AM'}';
  }

  String _formatDate(String raw) {
    final dateOnly = raw.length >= 10 ? raw.substring(0, 10) : raw;
    final parsed = DateTime.tryParse(dateOnly);
    if (parsed == null) return raw;
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${parsed.day} ${months[parsed.month - 1]} ${parsed.year}';
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;
  final Color color;
  const _StatusBadge({required this.status, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        status,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}