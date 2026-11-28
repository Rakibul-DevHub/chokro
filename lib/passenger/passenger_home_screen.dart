import 'package:chokro/passenger/screens/modals/booking_sheet.dart';
import 'package:chokro/passenger/screens/modals/map_picker_screen.dart';
import 'package:flutter/material.dart';
import '../../shared/widgets/common_widgets.dart';
import '../core/data.dart';
import '../core/app_models.dart';
import '../core/theme.dart';
import 'controllers/passenger_home_controller.dart';

class PassengerHomeScreen extends StatefulWidget {
  const PassengerHomeScreen({super.key});

  @override
  State<PassengerHomeScreen> createState() => _PassengerHomeScreenState();
}

class _PassengerHomeScreenState extends State<PassengerHomeScreen> {
  late final PassengerHomeController c;

  @override
  void initState() {
    super.initState();
    c = PassengerHomeController();
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  Future<void> _pick(String field) async {
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const MapPickerScreen()),
    );
    if (result != null && result.isNotEmpty) {
      field == 'pickup' ? c.setPickup(result) : c.setDrop(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: c,
      builder: (_, _) => ListView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 100),
        children: [
          _servicePills(),
          const SizedBox(height: 14),
          if (c.service == ServiceType.pool) _poolSubSwitch(),
          const SizedBox(height: 14),
          _categoryGrid(),
          const SizedBox(height: 14),
          _womenOnlyCard(),
          const SizedBox(height: 14),
          _searchCard(),
          if (c.showResults) _resultsCard(),
        ],
      ),
    );
  }

  Widget _servicePills() => Row(
    children: [
      Expanded(
        child: CBServicePill(
          top: I18N.t('srvPool'),
          sub: I18N.t('srvPoolSub'),
          active: c.service == ServiceType.pool,
          onTap: () => c.setService(ServiceType.pool),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: CBServicePill(
          top: I18N.t('srvShare'),
          sub: I18N.t('srvShareSub'),
          active: c.service == ServiceType.share,
          onTap: () => c.setService(ServiceType.share),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: CBServicePill(
          top: I18N.t('srvIntercity'),
          sub: I18N.t('srvIntercitySub'),
          active: c.service == ServiceType.intercity,
          onTap: () => c.setService(ServiceType.intercity),
        ),
      ),
    ],
  );

  Widget _poolSubSwitch() => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(12)),
    child: Row(
      children: [
        _subBtn('📅 Single Day', c.poolType == PoolType.single,
                () => c.setPoolType(PoolType.single)),
        _subBtn('🗓️ Full Month', c.poolType == PoolType.monthly,
                () => c.setPoolType(PoolType.monthly)),
      ],
    ),
  );

  Widget _subBtn(String label, bool active, VoidCallback tap) => Expanded(
    child: GestureDetector(
      onTap: tap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: active ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow: active
              ? [BoxShadow(color: Colors.black.withOpacity(.08), blurRadius: 8)]
              : [],
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: active ? CBColors.greenDark : CBColors.slate,
          ),
        ),
      ),
    ),
  );

  Widget _categoryGrid() => Row(
    children: [
      Expanded(
        child: CBCatBtn(
          icon: '🏍️',
          label: I18N.t('bike'),
          active: c.vehicle == VehicleType.bike,
          activeColor: CBColors.green,
          onTap: () => c.setVehicle(VehicleType.bike),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: CBCatBtn(
          icon: '🛺',
          label: I18N.t('cng'),
          active: c.vehicle == VehicleType.cng,
          activeColor: CBColors.orange,
          onTap: () => c.setVehicle(VehicleType.cng),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: CBCatBtn(
          icon: '🚗',
          label: I18N.t('car'),
          active: c.vehicle == VehicleType.car,
          activeColor: CBColors.blue,
          onTap: () => c.setVehicle(VehicleType.car),
        ),
      ),
    ],
  );

  Widget _womenOnlyCard() => CBCard(
    child: Row(
      children: [
        const Text('👩', style: TextStyle(fontSize: 22)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(I18N.t('womenOnly'),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(I18N.t('womenOnlySub'),
                  style: const TextStyle(fontSize: 10, color: Color(0xFFAD1457))),
            ],
          ),
        ),
        CBToggle(
          value: c.womenOnly,
          onChanged: c.toggleWomenOnly,
          onColor: CBColors.pink,
        ),
      ],
    ),
  );

  Widget _searchCard() => CBCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(I18N.t('searchTitle'),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        CBInputBox(
          label: I18N.t('pickup'),
          value: c.pickup,
          dotColor: CBColors.green,
          onTap: () => _pick('pickup'),
        ),
        const SizedBox(height: 10),
        CBInputBox(
          label: I18N.t('dropoff'),
          value: c.drop,
          dotColor: CBColors.red,
          onTap: () => _pick('drop'),
        ),
        const SizedBox(height: 16),
        CBPrimaryButton(label: I18N.t('findNow'), onPressed: c.search),
      ],
    ),
  );

  Widget _resultsCard() {
    final isWomen = c.womenOnly;
    return CBCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(I18N.t('matchTitle'),
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () => showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => BookingSheet(driver: c.driverName, price: c.fare),
            ),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(16)),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                        color: isWomen ? CBColors.pink : CBColors.green,
                        borderRadius: BorderRadius.circular(14)),
                    alignment: Alignment.center,
                    child: Text(c.driverName[0],
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 16)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(c.driverName,
                                style: const TextStyle(
                                    fontSize: 14, fontWeight: FontWeight.w700)),
                            const SizedBox(width: 6),
                            _badge(
                                isWomen ? '👩 Women Only' : '📅 Single Day',
                                isWomen ? CBColors.pink : CBColors.green),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text('1.2 km • ${c.vehicle.label} • ⭐ 4.9',
                            style: const TextStyle(fontSize: 11, color: CBColors.muted)),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('৳${c.fare}',
                          style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: CBColors.green)),
                      const Text('your share',
                          style: TextStyle(fontSize: 9, color: CBColors.muted)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _badge(String text, Color c) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(6)),
    child: Text(text,
        style: const TextStyle(
            fontSize: 9, color: Colors.white, fontWeight: FontWeight.w700)),
  );
}