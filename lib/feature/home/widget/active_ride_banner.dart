import 'package:flutter/material.dart';

import '../../riders/model/ride_request_model.dart';
import '../../riders/views/ride_detail_screen.dart';
import '../views/ride_request_screen.dart';

/// Yellow warning banner shown at the top of the Home screen when the user
/// already has an in-flight ride request (`searching` / `matched` /
/// `ongoing` / `completed` etc.).
///
/// Tapping anywhere on the card opens [RideDetailScreen] for the active ride.
/// The "Cancel" button delegates to [onCancel] and is guarded against
/// double-taps.
class ActiveRideBanner extends StatefulWidget {
  /// The active `ride_requests` row (Supabase `Map`).
  final Map<String, dynamic> row;

  /// Invoked when the user taps "Cancel". Should return `true` on success.
  final Future<bool> Function() onCancel;

  const ActiveRideBanner({
    super.key,
    required this.row,
    required this.onCancel,
  });

  @override
  State<ActiveRideBanner> createState() => _ActiveRideBannerState();
}

class _ActiveRideBannerState extends State<ActiveRideBanner> {
  static const _greenColor = Color(0xFF22C55E);

  bool _cancelling = false;

  Map<String, dynamic> get row => widget.row;

  void _openDetails() {
    final RideRequest ride;
    try {
      ride = RideRequest.fromJson(row);
    } catch (e) {
      debugPrint('Failed to parse active ride row: $e');
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ride.status.trim().toLowerCase() == 'searching'
            ? RideRequestScreen(ride: ride)
            : RideDetailScreen(ride: ride),
      ),
    );
  }

  Future<void> _handleCancel() async {
    if (_cancelling) return;
    setState(() => _cancelling = true);
    try {
      final ok = await widget.onCancel();
      if (!mounted) return;
      if (ok) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: Text('Your ride search was canceled.'),
            backgroundColor: _greenColor,
          ),
        );
      }
      // On failure the controller already showed a red snackbar.
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // final pickup = (row['pickup_location'] as String?)?.trim();
    // final dropoff = (row['dropoff_location'] as String?)?.trim();
    final status = (row['status'] as String?)?.trim() ?? 'searching';
    // Single source of truth for status colors lives in RideDetailScreen.
    final color = RideDetailScreen.statusColor(status);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Material(
        color: const Color(0xFFFFF3CD),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: _openDetails,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFDE68A)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.info_outline,
                  color: Color(0xFFB45309),
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'You have an active ride',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                                color: Color(0xFF7A5B00),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              status,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      // const SizedBox(height: 4),
                      // Text(
                      //   '${pickup?.isNotEmpty == true ? pickup : '?'} → '
                      //       '${dropoff?.isNotEmpty == true ? dropoff : '?'}',
                      //   maxLines: 2,
                      //   overflow: TextOverflow.ellipsis,
                      //   style: const TextStyle(
                      //     fontSize: 12,
                      //     color: Color(0xFF7A5B00),
                      //   ),
                      // ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              foregroundColor: const Color(0xFFB45309),
                            ),
                            onPressed:
                            _cancelling ? null : _handleCancel,
                            icon: _cancelling
                                ? const SizedBox(
                              width: 12,
                              height: 12,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Color(0xFFB45309),
                              ),
                            )
                                : const Icon(Icons.close, size: 14),
                            label: Text(
                              _cancelling ? 'Cancelling…' : 'Cancel',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                          const Spacer(),
                          const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'View details',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFFB45309),
                                ),
                              ),
                              SizedBox(width: 2),
                              Icon(
                                Icons.chevron_right,
                                size: 16,
                                color: Color(0xFFB45309),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}