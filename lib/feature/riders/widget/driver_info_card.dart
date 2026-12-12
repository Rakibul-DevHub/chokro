import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../model/ride_request_model.dart';

/// Displays assigned driver details once a ride request has been accepted
/// (`matched`, `accepted`, `ongoing`, `in_progress`, `completed`).
class DriverInfoCard extends StatefulWidget {
  final RideRequest ride;

  const DriverInfoCard({super.key, required this.ride});

  static bool isDriverAssigned(String status) {
    final s = status.trim().toLowerCase();
    return s == 'matched' ||
        s == 'accepted' ||
        s == 'ongoing' ||
        s == 'in_progress' ||
        s == 'completed';
  }

  @override
  State<DriverInfoCard> createState() => _DriverInfoCardState();
}

class _DriverInfoCardState extends State<DriverInfoCard> {
  static const _textColor = Color(0xFF1A1F36);
  static const _labelColor = Color(0xFF697386);
  static const _greenColor = Color(0xFF22C55E);
  static const _lightGreenBg = Color(0xFFE8F8F0);

  String? _fetchedName;
  String? _fetchedPhone;
  String? _fetchedVehicleModel;
  String? _fetchedVehicleNumber;
  double? _fetchedRating;
  bool _isLoadingDriver = false;

  @override
  void initState() {
    super.initState();
    _maybeFetchDriverProfile();
  }

  @override
  void didUpdateWidget(covariant DriverInfoCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ride.driverId != widget.ride.driverId ||
        oldWidget.ride.status != widget.ride.status) {
      _maybeFetchDriverProfile();
    }
  }

  Future<void> _maybeFetchDriverProfile() async {
    final ride = widget.ride;
    if (!DriverInfoCard.isDriverAssigned(ride.status)) return;
    if (ride.driverName != null && ride.driverName!.trim().isNotEmpty) return;

    final driverId = ride.driverId?.trim();
    if (driverId == null || driverId.isEmpty) return;

    if (mounted) setState(() => _isLoadingDriver = true);

    try {
      Map<String, dynamic>? row;
      try {
        row = await Supabase.instance.client
            .from('drivers')
            .select()
            .eq('id', driverId)
            .maybeSingle();
      } catch (_) {}

      row ??= await Supabase.instance.client
          .from('users')
          .select('name, phone')
          .eq('id', driverId)
          .maybeSingle();

      if (!mounted || row == null) return;
      setState(() {
        _fetchedName = row!['name']?.toString();
        _fetchedPhone = row['phone']?.toString();
        _fetchedVehicleModel = row['vehicle_model']?.toString();
        _fetchedVehicleNumber =
            (row['vehicle_number'] ?? row['plate_number'])?.toString();
        _fetchedRating = (row['rating'] as num?)?.toDouble();
      });
    } catch (e) {
      debugPrint('DriverInfoCard lookup skipped: $e');
    } finally {
      if (mounted) setState(() => _isLoadingDriver = false);
    }
  }

  Future<void> _callDriver(String phone) async {
    final clean = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (clean.isEmpty) return;
    final uri = Uri.parse('tel:$clean');
    try {
      await launchUrl(uri);
    } catch (e) {
      debugPrint('Call driver error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final ride = widget.ride;
    if (!DriverInfoCard.isDriverAssigned(ride.status)) {
      return const SizedBox.shrink();
    }

    final name = (ride.driverName?.trim().isNotEmpty == true)
        ? ride.driverName!.trim()
        : (_fetchedName?.trim().isNotEmpty == true
            ? _fetchedName!.trim()
            : 'Assigned Driver');
    final phone = (ride.driverPhone?.trim().isNotEmpty == true)
        ? ride.driverPhone!.trim()
        : _fetchedPhone?.trim();
    final vehicleModel = (ride.vehicleModel?.trim().isNotEmpty == true)
        ? ride.vehicleModel!.trim()
        : _fetchedVehicleModel?.trim();
    final vehicleNumber = (ride.vehicleNumber?.trim().isNotEmpty == true)
        ? ride.vehicleNumber!.trim()
        : _fetchedVehicleNumber?.trim();
    final rating = ride.driverRating ?? _fetchedRating;

    final vehicleText = [
      if (vehicleModel != null && vehicleModel.isNotEmpty) vehicleModel,
      if (vehicleNumber != null && vehicleNumber.isNotEmpty) vehicleNumber,
    ].join(' • ');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _greenColor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'DRIVER INFO',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _labelColor,
                  letterSpacing: 0.5,
                ),
              ),
              if (rating != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.star, size: 15, color: Colors.amber),
                    const SizedBox(width: 3),
                    Text(
                      rating.toStringAsFixed(1),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: _textColor,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (_isLoadingDriver)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: LinearProgressIndicator(
                minHeight: 2,
                color: _greenColor,
                backgroundColor: _lightGreenBg,
              ),
            )
          else
            Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: _lightGreenBg,
                  child: Text(
                    name.isNotEmpty ? name[0].toUpperCase() : 'D',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: _greenColor,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: _textColor,
                        ),
                      ),
                      if (vehicleText.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          vehicleText,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _labelColor,
                          ),
                        ),
                      ] else if (phone != null && phone.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          phone,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: _labelColor,
                          ),
                        ),
                      ] else ...[
                        const SizedBox(height: 2),
                        const Text(
                          'Driver assigned to your trip',
                          style: TextStyle(
                            fontSize: 12,
                            color: _labelColor,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (phone != null && phone.isNotEmpty)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _greenColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () => _callDriver(phone),
                    icon: const Icon(Icons.call, size: 16),
                    label: const Text(
                      'Call',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
