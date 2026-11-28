import 'package:flutter/material.dart';
import '../../core/data.dart';
import '../../core/app_models.dart';
import '../../core/theme.dart';
import '../../shared/widgets/common_widgets.dart';
import '../controllers/driver_home_controller.dart';
import '../../passenger/screens/modals/map_picker_screen.dart';

class DriverHomeScreen extends StatefulWidget {
  const DriverHomeScreen({super.key});

  @override
  State<DriverHomeScreen> createState() => _DriverHomeScreenState();
}

class _DriverHomeScreenState extends State<DriverHomeScreen> {
  late final DriverHomeController c;

  @override
  void initState() {
    super.initState();
    c = DriverHomeController();
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  Future<void> _pick(String f) async {
    final r = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const MapPickerScreen()),
    );
    if (r != null && r.isNotEmpty) f == 'start' ? c.setStart(r) : c.setEnd(r);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: c,
      builder: (_, __) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 100),
          children: [
            _radar(),
            _postRouteCard(),
            if (c.showRequests) _incomingRequests(),
          ],
        );
      },
    );
  }

  Widget _radar() {
    return Container(
      padding: const EdgeInsets.all(18),
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        gradient: c.online ? CBColors.greenGrad : CBColors.blueDeepGrad,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
                shape: BoxShape.circle, border: Border.all(color: Colors.white38, width: 2)),
            alignment: Alignment.center,
            child: Text(c.online ? '📡' : '🛰️', style: const TextStyle(fontSize: 28)),
          ),
          const SizedBox(height: 10),
          Text(c.online ? I18N.t('driverOnline') : I18N.t('driverOffline'),
              style: const TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
          const SizedBox(height: 4),
          Text(c.online ? I18N.t('scanning') : I18N.t('postRouteHint'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: Colors.white70)),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: CBColors.blueDeep,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: c.toggleOnline,
              child: Text(c.online ? I18N.t('goOffline') : I18N.t('goOnline'),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _postRouteCard() {
    return CBCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(I18N.t('driverPost'),
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                  child: CBServicePill(
                      top: '🤝 Pool',
                      sub: 'Same-route',
                      active: c.service == ServiceType.pool,
                      driver: true,
                      onTap: () => c.setService(ServiceType.pool))),
              const SizedBox(width: 8),
              Expanded(
                  child: CBServicePill(
                      top: '⚡ Share',
                      sub: 'Private',
                      active: c.service == ServiceType.share,
                      driver: true,
                      onTap: () => c.setService(ServiceType.share))),
              const SizedBox(width: 8),
              Expanded(
                  child: CBServicePill(
                      top: '🛣️ Intercity',
                      sub: 'Long',
                      active: c.service == ServiceType.intercity,
                      driver: true,
                      onTap: () => c.setService(ServiceType.intercity))),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                  child: CBCatBtn(
                      icon: '🏍️',
                      label: I18N.t('bike'),
                      active: c.vehicle == VehicleType.bike,
                      activeColor: CBColors.green,
                      onTap: () => c.setVehicle(VehicleType.bike))),
              const SizedBox(width: 10),
              Expanded(
                  child: CBCatBtn(
                      icon: '🛺',
                      label: I18N.t('cng'),
                      active: c.vehicle == VehicleType.cng,
                      activeColor: CBColors.orange,
                      onTap: () => c.setVehicle(VehicleType.cng))),
              const SizedBox(width: 10),
              Expanded(
                  child: CBCatBtn(
                      icon: '🚗',
                      label: I18N.t('car'),
                      active: c.vehicle == VehicleType.car,
                      activeColor: CBColors.blue,
                      onTap: () => c.setVehicle(VehicleType.car))),
            ],
          ),
          const SizedBox(height: 14),
          CBInputBox(
              label: 'Start Location',
              value: c.start,
              dotColor: CBColors.green,
              onTap: () => _pick('start')),
          const SizedBox(height: 10),
          CBInputBox(
              label: 'Destination',
              value: c.end,
              dotColor: CBColors.red,
              onTap: () => _pick('end')),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Available Seats',
                        style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: CBColors.muted)),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(12)),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _seatBtn('-', c.decSeats),
                          Text('${c.seats}',
                              style: const TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w700)),
                          _seatBtn('+', c.incSeats),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Fare (৳)',
                        style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: CBColors.muted)),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(12)),
                      child: Text('৳ ${c.fare}',
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, color: CBColors.blue)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          CBPrimaryButton(
            label: '🚀 Post Route',
            gradient: CBColors.blueGrad,
            onPressed: c.postRoute,
          ),
        ],
      ),
    );
  }

  Widget _seatBtn(String l, VoidCallback tap) => GestureDetector(
    onTap: tap,
    child: Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
      alignment: Alignment.center,
      child: Text(l, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
    ),
  );

  Widget _incomingRequests() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(I18N.t('incoming'),
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration:
              BoxDecoration(color: CBColors.blue, borderRadius: BorderRadius.circular(6)),
              child: const Text('Live',
                  style: TextStyle(
                      fontSize: 9, color: Colors.white, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: CBColors.blue, width: 2),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                        color: CBColors.green, borderRadius: BorderRadius.circular(10)),
                    alignment: Alignment.center,
                    child: const Text('T',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Tanvir Islam',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                        Text('Mirpur 10 → Gulshan 1',
                            style: TextStyle(fontSize: 10, color: CBColors.muted)),
                      ],
                    ),
                  ),
                  const Text('৳45',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: CBColors.green)),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: CBPrimaryButton(
                      label: '✅ Accept',
                      gradient: CBColors.blueGrad,
                      pad: 10,
                      fontSize: 12,
                      onPressed: c.acceptRequest,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: CBPrimaryButton(
                      label: '❌',
                      gradient: const LinearGradient(
                          colors: [CBColors.red, Color(0xFFD32F2F)]),
                      pad: 10,
                      fontSize: 12,
                      onPressed: c.declineRequest,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}