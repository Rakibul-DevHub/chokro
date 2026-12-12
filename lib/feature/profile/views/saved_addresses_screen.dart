import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/storage_service.dart';
import '../../home/controller/location_controller.dart';
import '../../home/views/map_picker_screen.dart';

class SavedAddressesScreen extends StatefulWidget {
  const SavedAddressesScreen({super.key});

  @override
  State<SavedAddressesScreen> createState() => _SavedAddressesScreenState();
}

class _SavedAddressesScreenState extends State<SavedAddressesScreen> {
  static const _bgColor = Color(0xFFF7F9FC);
  static const _textColor = Color(0xFF1A1F36);
  static const _labelColor = Color(0xFF697386);
  static const _greenColor = Color(0xFF22C55E);
  static const _lightGreenBg = Color(0xFFE8F8F0);

  static const List<Map<String, String>> _placeCategories = [
    {'key': 'other', 'label': 'Other'},
    {'key': 'school', 'label': 'University'},
    {'key': 'fitness', 'label': 'Gym'},
    {'key': 'shopping', 'label': 'Shopping'},
    {'key': 'hospital', 'label': 'Hospital'},
    {'key': 'flight', 'label': 'Airport'},
  ];

  bool _isLoading = true;
  String _homeAddress = '';
  String _officeAddress = '';
  List<Map<String, dynamic>> _otherPlaces = [];

  String get _userId {
    try {
      return Supabase.instance.client.auth.currentUser?.id ?? 'guest';
    } catch (_) {
      return 'guest';
    }
  }

  @override
  void initState() {
    super.initState();
    _loadAddresses();
  }

  Future<void> _loadAddresses() async {
    final stored = await StorageService.getSavedAddresses(_userId);
    if (!mounted) return;

    if (stored == null) {
      setState(() {
        _homeAddress = 'Mirpur 11, Dhaka';
        _officeAddress = 'Gulshan 1, Dhaka';
        _otherPlaces = [];
        _isLoading = false;
      });
      await _persist();
      return;
    }

    String home = '';
    String office = '';
    final others = <Map<String, dynamic>>[];

    for (final item in stored) {
      final type = item['type']?.toString() ?? 'other';
      if (type == 'home') {
        home = item['address']?.toString() ?? '';
      } else if (type == 'office') {
        office = item['address']?.toString() ?? '';
      } else {
        others.add(Map<String, dynamic>.from(item));
      }
    }

    setState(() {
      _homeAddress = home;
      _officeAddress = office;
      _otherPlaces = others;
      _isLoading = false;
    });
  }

  Future<void> _persist() async {
    final all = <Map<String, dynamic>>[
      {'type': 'home', 'label': 'Home', 'address': _homeAddress},
      {'type': 'office', 'label': 'Office', 'address': _officeAddress},
      ..._otherPlaces,
    ];
    await StorageService.saveSavedAddresses(_userId, all);
  }

  IconData _iconForCategory(String? key) {
    switch (key) {
      case 'home':
        return Icons.home;
      case 'office':
        return Icons.work;
      case 'school':
        return Icons.school;
      case 'fitness':
        return Icons.fitness_center;
      case 'shopping':
        return Icons.shopping_bag;
      case 'hospital':
        return Icons.local_hospital;
      case 'flight':
        return Icons.flight;
      default:
        return Icons.place;
    }
  }

  Future<String?> _pickAddressOnMap(String initialText) async {
    final loc = Get.isRegistered<LocationController>()
        ? Get.find<LocationController>()
        : Get.put(LocationController());

    loc.searchQuery.value = initialText;
    final picked = await Get.to<String>(
      () => MapPickerScreen(isPickup: true, controller: loc),
    );
    if (picked == null || picked.trim().isEmpty) return null;
    return picked.trim();
  }

  Future<void> _editPrimaryAddress({
    required bool isHome,
  }) async {
    final label = isHome ? 'Home' : 'Office';
    final controller = TextEditingController(
      text: isHome ? _homeAddress : _officeAddress,
    );

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'Update $label Address',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: controller,
              maxLines: 2,
              decoration: InputDecoration(
                hintText: 'Enter $label address',
                filled: true,
                fillColor: _bgColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.map_outlined, size: 18),
                label: const Text('Pick on Map'),
                onPressed: () async {
                  final picked = await _pickAddressOnMap(controller.text);
                  if (picked != null) {
                    controller.text = picked;
                  }
                },
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _greenColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved == true && mounted) {
      setState(() {
        if (isHome) {
          _homeAddress = controller.text.trim();
        } else {
          _officeAddress = controller.text.trim();
        }
      });
      await _persist();
    }
    controller.dispose();
  }

  Future<void> _addOrEditOtherPlace({int? editIndex}) async {
    final existing = editIndex != null ? _otherPlaces[editIndex] : null;
    final labelCtrl = TextEditingController(
      text: existing?['label']?.toString() ?? '',
    );
    final addressCtrl = TextEditingController(
      text: existing?['address']?.toString() ?? '',
    );
    String selectedCategory = existing?['category']?.toString() ?? 'other';

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(
            existing == null ? 'Add New Place' : 'Edit Place',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'CATEGORY',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: _labelColor,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _placeCategories.map((cat) {
                    final key = cat['key']!;
                    final isSelected = selectedCategory == key;
                    return ChoiceChip(
                      avatar: Icon(
                        _iconForCategory(key),
                        size: 15,
                        color: isSelected ? _greenColor : _labelColor,
                      ),
                      label: Text(cat['label']!),
                      selected: isSelected,
                      selectedColor: _lightGreenBg,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isSelected ? _greenColor : _textColor,
                      ),
                      onSelected: (_) {
                        setDialogState(() {
                          selectedCategory = key;
                          if (labelCtrl.text.trim().isEmpty && key != 'other') {
                            labelCtrl.text = cat['label']!;
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: labelCtrl,
                  decoration: InputDecoration(
                    labelText: 'Place Name',
                    hintText: 'e.g. University, Gym, Mom\'s House',
                    filled: true,
                    fillColor: _bgColor,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: addressCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: 'Address',
                    hintText: 'Enter or pick address on map',
                    filled: true,
                    fillColor: _bgColor,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.map_outlined, size: 18),
                    label: const Text('Pick on Map'),
                    onPressed: () async {
                      final picked = await _pickAddressOnMap(addressCtrl.text);
                      if (picked != null) {
                        addressCtrl.text = picked;
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _greenColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () {
                if (labelCtrl.text.trim().isEmpty ||
                    addressCtrl.text.trim().isEmpty) {
                  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                    const SnackBar(
                      content: Text('Please enter both name and address.'),
                      backgroundColor: Colors.orange,
                    ),
                  );
                  return;
                }
                Navigator.of(ctx).pop(true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && mounted) {
      final entry = <String, dynamic>{
        'type': 'other',
        'category': selectedCategory,
        'label': labelCtrl.text.trim(),
        'address': addressCtrl.text.trim(),
      };
      setState(() {
        if (editIndex != null) {
          _otherPlaces[editIndex] = entry;
        } else {
          _otherPlaces.add(entry);
        }
      });
      await _persist();
    }

    labelCtrl.dispose();
    addressCtrl.dispose();
  }

  Future<void> _deleteOtherPlace(int index) async {
    setState(() {
      _otherPlaces.removeAt(index);
    });
    await _persist();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      appBar: AppBar(
        backgroundColor: _bgColor,
        elevation: 0,
        iconTheme: const IconThemeData(color: _textColor),
        title: const Text(
          'Saved Addresses',
          style: TextStyle(color: _textColor, fontWeight: FontWeight.bold),
        ),
        actions: [
          TextButton.icon(
            onPressed: () => _addOrEditOtherPlace(),
            icon: const Icon(Icons.add, color: _greenColor, size: 20),
            label: const Text(
              'Add Place',
              style: TextStyle(
                color: _greenColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text(
                  'PRIMARY PLACES',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: _labelColor,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 10),
                _buildAddressCard(
                  label: 'Home',
                  address: _homeAddress.isEmpty
                      ? 'Tap edit to set your Home address'
                      : _homeAddress,
                  isPlaceholder: _homeAddress.isEmpty,
                  icon: Icons.home,
                  onEdit: () => _editPrimaryAddress(isHome: true),
                  onDelete: _homeAddress.isEmpty
                      ? null
                      : () async {
                          setState(() => _homeAddress = '');
                          await _persist();
                        },
                ),
                const SizedBox(height: 12),
                _buildAddressCard(
                  label: 'Office',
                  address: _officeAddress.isEmpty
                      ? 'Tap edit to set your Office address'
                      : _officeAddress,
                  isPlaceholder: _officeAddress.isEmpty,
                  icon: Icons.work,
                  onEdit: () => _editPrimaryAddress(isHome: false),
                  onDelete: _officeAddress.isEmpty
                      ? null
                      : () async {
                          setState(() => _officeAddress = '');
                          await _persist();
                        },
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'OTHER PLACES',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: _labelColor,
                        letterSpacing: 0.5,
                      ),
                    ),
                    Text(
                      '${_otherPlaces.length} saved',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: _labelColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_otherPlaces.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.add_location_alt_outlined,
                          size: 36,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'No other places added yet',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: _textColor,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Add places like University, Gym, Airport, or any frequent stop.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: _labelColor),
                        ),
                        const SizedBox(height: 14),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _greenColor,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () => _addOrEditOtherPlace(),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Add Other Place'),
                        ),
                      ],
                    ),
                  )
                else ...[
                  ...List.generate(_otherPlaces.length, (index) {
                    final place = _otherPlaces[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _buildAddressCard(
                        label: place['label']?.toString() ?? 'Other',
                        address: place['address']?.toString() ?? '',
                        icon: _iconForCategory(place['category']?.toString()),
                        onEdit: () => _addOrEditOtherPlace(editIndex: index),
                        onDelete: () => _deleteOtherPlace(index),
                      ),
                    );
                  }),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _greenColor,
                        side: const BorderSide(color: _greenColor),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () => _addOrEditOtherPlace(),
                      icon: const Icon(Icons.add),
                      label: const Text(
                        'Add Another Place',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _buildAddressCard({
    required String label,
    required String address,
    required IconData icon,
    required VoidCallback onEdit,
    VoidCallback? onDelete,
    bool isPlaceholder = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _lightGreenBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: _greenColor),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15.5,
                    color: _textColor,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  address,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isPlaceholder ? Colors.grey.shade400 : _labelColor,
                    fontSize: 13,
                    fontStyle:
                        isPlaceholder ? FontStyle.italic : FontStyle.normal,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit_outlined, size: 20, color: _labelColor),
            onPressed: onEdit,
          ),
          if (onDelete != null)
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline, size: 20, color: Colors.red),
              onPressed: onDelete,
            ),
        ],
      ),
    );
  }
}
