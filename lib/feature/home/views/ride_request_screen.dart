import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:get/get.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/ride_notification_service.dart';
import '../../riders/model/ride_request_model.dart';
import '../../riders/views/ride_detail_screen.dart';
import '../../riders/widget/driver_info_card.dart';
import '../controller/home_controller.dart';
import '../controller/location_controller.dart';
import '../services/fare_calculator.dart';
import '../theme/home_theme.dart';

/// Live request screen shown after posting a ride request until a driver
/// accepts it (or the user cancels).
class RideRequestScreen extends StatefulWidget {
  final RideRequest ride;
  final LatLng? initialPickupLatLng;
  final LatLng? initialDropoffLatLng;
  final FareBreakdown? initialFare;

  const RideRequestScreen({
    super.key,
    required this.ride,
    this.initialPickupLatLng,
    this.initialDropoffLatLng,
    this.initialFare,
  });

  @override
  State<RideRequestScreen> createState() => _RideRequestScreenState();
}

class _RideRequestScreenState extends State<RideRequestScreen>
    with SingleTickerProviderStateMixin {
  static const String _table = 'ride_requests';
  static const LatLng _defaultCenter = LatLng(23.8103, 90.4125);

  late final MapController _mapController;
  late final AnimationController _pulseController;

  late RideRequest _currentRide;
  LatLng? _pickupLatLng;
  LatLng? _dropoffLatLng;
  FareBreakdown? _fareBreakdown;
  bool _mapReady = false;
  bool _isCancelling = false;
  bool _hasTransitioned = false;

  StreamSubscription<List<Map<String, dynamic>>>? _rideStreamSub;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _currentRide = widget.ride;
    _pickupLatLng = widget.initialPickupLatLng;
    _dropoffLatLng = widget.initialDropoffLatLng;
    _fareBreakdown = widget.initialFare;
    _mapController = MapController();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();

    if (_pickupLatLng != null && _dropoffLatLng != null) {
      _fareBreakdown ??= FareCalculator.calculateFromPoints(
        pickup: _pickupLatLng!,
        dropoff: _dropoffLatLng!,
        rideType: _currentRide.rideType,
        vehicleType: _currentRide.vehicleType ?? 'car',
      );
    } else {
      _resolveRouteCoordinates();
    }
    if (_isWaitingForDriver(_currentRide.status)) {
      _startListeningForDriver();
    }
  }

  bool _isWaitingForDriver(String status) {
    final normalized = status.trim().toLowerCase();
    return normalized == 'searching' ||
        normalized == 'pending' ||
        normalized == 'requested';
  }

  @override
  void dispose() {
    _rideStreamSub?.cancel();
    _pollTimer?.cancel();
    _pulseController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  LocationController? get _locController {
    try {
      return Get.find<LocationController>();
    } catch (_) {
      return null;
    }
  }

  HomeController? get _homeController {
    try {
      return Get.find<HomeController>();
    } catch (_) {
      return null;
    }
  }

  Future<void> _resolveRouteCoordinates() async {
    final loc = _locController;
    if (loc == null) return;

    final results = await Future.wait([
      loc.searchPlacesOnce(_currentRide.pickupLocation),
      loc.searchPlacesOnce(_currentRide.dropoffLocation),
    ]);

    if (!mounted) return;

    final pickupPoint = _extractLatLng(results[0]);
    final dropoffPoint = _extractLatLng(results[1]);

    setState(() {
      _pickupLatLng = pickupPoint ?? loc.mapCenter.value;
      _dropoffLatLng = dropoffPoint;
      if (_pickupLatLng != null && _dropoffLatLng != null) {
        _fareBreakdown = FareCalculator.calculateFromPoints(
          pickup: _pickupLatLng!,
          dropoff: _dropoffLatLng!,
          rideType: _currentRide.rideType,
          vehicleType: _currentRide.vehicleType ?? 'car',
        );
      }
    });

    _fitMapToRoute();
  }

  LatLng? _extractLatLng(List<Map<String, dynamic>> places) {
    if (places.isEmpty) return null;
    final first = places.first;
    final lat = double.tryParse(first['lat']?.toString() ?? '');
    final lon = double.tryParse(first['lon']?.toString() ?? '');
    if (lat == null || lon == null) return null;
    return LatLng(lat, lon);
  }

  void _fitMapToRoute() {
    if (!_mapReady) return;

    final points = <LatLng>[
      if (_pickupLatLng != null) _pickupLatLng!,
      if (_dropoffLatLng != null) _dropoffLatLng!,
    ];

    if (points.isEmpty) {
      _mapController.move(_defaultCenter, 14.0);
      return;
    }

    if (points.length == 1) {
      _mapController.move(points.first, 15.0);
      return;
    }

    try {
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds.fromPoints(points),
          padding: const EdgeInsets.fromLTRB(48, 110, 48, 340),
        ),
      );
    } catch (e) {
      debugPrint('RideRequestScreen fitCamera error: $e');
    }
  }

  void _startListeningForDriver() {
    try {
      _rideStreamSub = Supabase.instance.client
          .from(_table)
          .stream(primaryKey: ['id'])
          .eq('id', _currentRide.id)
          .listen(
            (rows) {
              if (rows.isNotEmpty) {
                _handleRowUpdate(rows.first);
              }
            },
            onError: (Object error) {
              debugPrint('RideRequestScreen stream error: $error');
            },
          );
    } catch (e) {
      debugPrint('RideRequestScreen stream setup failed: $e');
    }

    // Periodic fallback poll in case Realtime is disabled or disconnects.
    _pollTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _pollLatestStatus(),
    );
  }

  Future<void> _pollLatestStatus() async {
    if (_hasTransitioned || !mounted) return;
    try {
      final row = await Supabase.instance.client
          .from(_table)
          .select()
          .eq('id', _currentRide.id)
          .maybeSingle();
      if (row != null && mounted) {
        _handleRowUpdate(row);
      }
    } catch (e) {
      debugPrint('RideRequestScreen poll error: $e');
    }
  }

  void _handleRowUpdate(Map<String, dynamic> row) {
    if (_hasTransitioned || !mounted) return;

    final RideRequest updated;
    try {
      updated = RideRequest.fromJson(row);
    } catch (e) {
      debugPrint('RideRequestScreen parse error: $e');
      return;
    }

    setState(() {
      _currentRide = updated;
    });

    final status = updated.status.trim().toLowerCase();
    if (_isWaitingForDriver(status)) return;

    RideNotificationService.instance.notifyIfStatusChanged(row);

    _hasTransitioned = true;
    _rideStreamSub?.cancel();
    _pollTimer?.cancel();
    _homeController?.refreshActiveRequest();

    if (status == 'canceled' || status == 'cancelled') {
      Navigator.of(context).pop();
      return;
    }

    // Driver accepted / matched / ongoing.
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(
        content: Text('Driver accepted your ride request!'),
        backgroundColor: HomeColors.green,
      ),
    );
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => RideDetailScreen(ride: updated),
      ),
    );
  }

  Future<void> _confirmAndCancel() async {
    if (_isCancelling || _hasTransitioned) return;

    final shouldCancel = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Ride Request?'),
        content: const Text(
          'Are you sure you want to cancel searching for a driver?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep Searching'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Yes, Cancel'),
          ),
        ],
      ),
    );

    if (shouldCancel != true || !mounted) return;

    setState(() => _isCancelling = true);
    try {
      final ok = await _performCancel();
      if (!mounted) return;

      if (ok) {
        _hasTransitioned = true;
        _rideStreamSub?.cancel();
        _pollTimer?.cancel();
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: Text('Your ride request was canceled.'),
            backgroundColor: HomeColors.green,
          ),
        );
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) {
        setState(() => _isCancelling = false);
      }
    }
  }

  Future<bool> _performCancel() async {
    final home = _homeController;
    if (home != null &&
        home.activeRequest.value?['id']?.toString() == _currentRide.id) {
      return home.cancelActiveRequest();
    }

    try {
      final updated = await Supabase.instance.client
          .from(_table)
          .update({'status': 'canceled'})
          .eq('id', _currentRide.id)
          .select();

      if (updated.isEmpty) {
        Get.snackbar(
          'Cancel failed',
          'Could not cancel the ride request. Please try again.',
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
        return false;
      }

      await home?.refreshActiveRequest();
      return true;
    } catch (e) {
      debugPrint('RideRequestScreen cancel error: $e');
      Get.snackbar(
        'Cancel failed',
        'Could not cancel the ride request. Please try again.',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final initialCenter =
        _pickupLatLng ?? _locController?.mapCenter.value ?? _defaultCenter;
    final normalizedStatus = _currentRide.status.trim().toLowerCase();
    final isWaiting = _isWaitingForDriver(normalizedStatus);
    final statusColor = RideDetailScreen.statusColor(normalizedStatus);
    final isOngoing =
        normalizedStatus == 'ongoing' || normalizedStatus == 'in_progress';

    return Scaffold(
      backgroundColor: HomeColors.bg,
      body: Stack(
        children: [
          // 1. Live Map View
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: initialCenter,
              initialZoom: 14.5,
              minZoom: 3.0,
              maxZoom: 19.0,
              onMapReady: () {
                _mapReady = true;
                _fitMapToRoute();
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.chokro',
                maxNativeZoom: 19,
              ),
              if (_pickupLatLng != null && _dropoffLatLng != null)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: [_pickupLatLng!, _dropoffLatLng!],
                      strokeWidth: 4.0,
                      color: const Color(0xFF1E6FD9),
                    ),
                  ],
                ),
              if (_pickupLatLng != null && isWaiting)
                AnimatedBuilder(
                  animation: _pulseController,
                  builder: (context, _) {
                    final t = _pulseController.value;
                    return CircleLayer(
                      circles: [
                        CircleMarker(
                          point: _pickupLatLng!,
                          radius: 18 + (t * 42),
                          useRadiusInMeter: false,
                          color: HomeColors.green.withValues(
                            alpha: (1 - t) * 0.28,
                          ),
                          borderColor: HomeColors.green.withValues(
                            alpha: (1 - t) * 0.5,
                          ),
                          borderStrokeWidth: 1.5,
                        ),
                      ],
                    );
                  },
                ),
              MarkerLayer(
                markers: [
                  if (_pickupLatLng != null)
                    Marker(
                      point: _pickupLatLng!,
                      width: 44,
                      height: 44,
                      child: const _MapPin(
                        icon: Icons.trip_origin,
                        color: HomeColors.green,
                      ),
                    ),
                  if (_dropoffLatLng != null)
                    Marker(
                      point: _dropoffLatLng!,
                      width: 44,
                      height: 44,
                      child: const _MapPin(
                        icon: Icons.location_on,
                        color: Color(0xFFEF4444),
                      ),
                    ),
                ],
              ),
              const RichAttributionWidget(
                attributions: [
                  TextSourceAttribution('© OpenStreetMap contributors'),
                ],
              ),
            ],
          ),

          // 2. Top Overlay Bar (Back, Status Pill, Re-center)
          Positioned(
            top: MediaQuery.of(context).padding.top + 12,
            left: 16,
            right: 16,
            child: Row(
              children: [
                _CircleMapButton(
                  icon: Icons.arrow_back_ios_new,
                  onTap: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black12,
                          blurRadius: 10,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: statusColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            isWaiting
                                ? 'Searching for driver…'
                                : isOngoing
                                    ? 'Ride Ongoing'
                                    : 'Ride ${normalizedStatus.toUpperCase()}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: HomeColors.text,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                _CircleMapButton(
                  icon: Icons.my_location,
                  onTap: _fitMapToRoute,
                ),
              ],
            ),
          ),

          // 3. Bottom Request Status & Cancel Sheet
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                MediaQuery.of(context).padding.bottom + 20,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 18,
                    offset: Offset(0, -4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isWaiting
                                  ? 'Waiting for a driver to accept'
                                  : isOngoing
                                      ? 'Ride in progress'
                                      : 'Driver accepted your ride',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: HomeColors.text,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              isWaiting
                                  ? 'Your request is live. Nearby drivers can accept it now.'
                                  : isOngoing
                                      ? 'Your trip is currently ongoing.'
                                      : 'A driver has accepted your request.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: HomeColors.label,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _currentRide.status.toUpperCase(),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: statusColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (isWaiting) ...[
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: const LinearProgressIndicator(
                        minHeight: 4,
                        backgroundColor: HomeColors.lightGreenBg,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(HomeColors.green),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),

                  if (!isWaiting && DriverInfoCard.isDriverAssigned(_currentRide.status)) ...[
                    DriverInfoCard(ride: _currentRide),
                    const SizedBox(height: 12),
                  ],

                  // Route summary
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: HomeColors.bg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      children: [
                        _RouteRow(
                          icon: Icons.trip_origin,
                          iconColor: HomeColors.green,
                          label: 'Pickup',
                          address: _currentRide.pickupLocation,
                        ),
                        const SizedBox(height: 10),
                        _RouteRow(
                          icon: Icons.location_on,
                          iconColor: const Color(0xFFEF4444),
                          label: 'Dropoff',
                          address: _currentRide.dropoffLocation,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Ride tags
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _InfoChip(
                        icon: Icons.directions_car_outlined,
                        label: _currentRide.rideType
                            .replaceAll('_', ' ')
                            .toUpperCase(),
                      ),
                      if (_currentRide.vehicleType != null)
                        _InfoChip(
                          icon: Icons.two_wheeler_outlined,
                          label: _currentRide.vehicleType!.toUpperCase(),
                        ),
                      if (_currentRide.womenOnly)
                        const _InfoChip(
                          icon: Icons.shield_outlined,
                          label: 'WOMEN ONLY',
                        ),
                      if (_fareBreakdown != null)
                        _InfoChip(
                          icon: Icons.payments_outlined,
                          label: _fareBreakdown!.isCarpooling
                              ? '৳${_fareBreakdown!.finalFare} (80% Carpool)'
                              : '৳${_fareBreakdown!.finalFare} • '
                                  '${_fareBreakdown!.distanceKm.toStringAsFixed(1)} km',
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Cancel button
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFEF4444),
                        side: const BorderSide(
                          color: Color(0xFFEF4444),
                          width: 1.4,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _isCancelling ? null : _confirmAndCancel,
                      icon: _isCancelling
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Color(0xFFEF4444),
                              ),
                            )
                          : const Icon(Icons.close, size: 20),
                      label: Text(
                        _isCancelling ? 'Cancelling…' : 'Cancel Request',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MapPin extends StatelessWidget {
  final IconData icon;
  final Color color;

  const _MapPin({required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      padding: const EdgeInsets.all(6),
      child: Icon(icon, color: color, size: 24),
    );
  }
}

class _CircleMapButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _CircleMapButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 3,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(11),
          child: Icon(icon, size: 20, color: HomeColors.text),
        ),
      ),
    );
  }
}

class _RouteRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String address;

  const _RouteRow({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.address,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 18, color: iconColor),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: HomeColors.label,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                address,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: HomeColors.text,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _InfoChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: HomeColors.bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: HomeColors.label),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: HomeColors.text,
            ),
          ),
        ],
      ),
    );
  }
}
