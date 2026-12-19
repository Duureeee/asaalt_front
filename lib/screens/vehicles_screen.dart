import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../app_state.dart';
import 'link_car_screen.dart';
import '../theme.dart';
import '../widgets/car_diagram.dart';
import '../widgets/common.dart';

/// List of the user's vehicles. With [pickOnly], tapping a row just selects
/// it (the ↔ button); otherwise it opens that vehicle's info.
class VehiclesScreen extends StatelessWidget {
  const VehiclesScreen({super.key, this.pickOnly = false});
  final bool pickOnly;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Машинууд'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Машин нэмэх',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                // Signed in: a new car must be a real, answering one.
                builder: (_) => AppScope.read(context).realCarsOnly
                    ? const LinkCarScreen()
                    : const VehicleInfoScreen(),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        children: [
          GroupLabel(pickOnly ? 'МАШИН СОНГОХ' : 'МАШИНУУД'),
          for (var i = 0; i < state.vehicles.length; i++)
            AppCard(
              padding: EdgeInsets.zero,
              color: i == state.selectedIndex
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.7),
              onTap: () {
                if (pickOnly) {
                  state.selectVehicle(i);
                  Navigator.pop(context);
                } else {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          VehicleInfoScreen(vehicle: state.vehicles[i]),
                    ),
                  );
                }
              },
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                    child: Row(
                      children: [
                        VehicleAvatar(vehicle: state.vehicles[i], size: 52),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                state.vehicles[i].name,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(state.vehicles[i].subtitle),
                              Text(
                                state.vehicles[i].plan,
                                style: const TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Сонгох',
                          onPressed: () => state.selectVehicle(i),
                          icon: _SelectDot(selected: i == state.selectedIndex),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _SelectDot extends StatelessWidget {
  const _SelectDot({required this.selected});
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        border: Border.all(color: const Color(0xFFD5D8DB)),
        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 3)],
      ),
      alignment: Alignment.center,
      child: selected
          ? Container(
              width: 12,
              height: 12,
              decoration: const BoxDecoration(
                color: AppColors.accent,
                shape: BoxShape.circle,
              ),
            )
          : null,
    );
  }
}

/// Vehicle profile editor. With no [vehicle] it creates a new one.
class VehicleInfoScreen extends StatefulWidget {
  const VehicleInfoScreen({super.key, this.vehicle});
  final Vehicle? vehicle;

  @override
  State<VehicleInfoScreen> createState() => _VehicleInfoScreenState();
}

class _VehicleInfoScreenState extends State<VehicleInfoScreen> {
  static const _palette = [
    Color(0xFF4A5A6A),
    Color(0xFF2F6FD6),
    Color(0xFFC0304A),
    Color(0xFF1FA67A),
    Color(0xFF222222),
    Color(0xFFB0B5BA),
  ];

  late final serial = TextEditingController(text: widget.vehicle?.serial);
  late final name = TextEditingController(text: widget.vehicle?.name);
  late final year = TextEditingController(text: widget.vehicle?.year);
  late final make = TextEditingController(text: widget.vehicle?.make);
  late final model = TextEditingController(text: widget.vehicle?.model);
  late final plate = TextEditingController(text: widget.vehicle?.plate);
  late final vin = TextEditingController(text: widget.vehicle?.vin);
  late final sim = TextEditingController(text: widget.vehicle?.simNumber);
  late final device = TextEditingController(text: widget.vehicle?.deviceId);
  late Color color = widget.vehicle?.color ?? _palette.first;
  late Uint8List? photo = widget.vehicle?.photo;

  @override
  void dispose() {
    for (final c in [
      serial,
      name,
      year,
      make,
      model,
      plate,
      vin,
      sim,
      device,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (name.text.trim().isEmpty) {
      showToast(context, 'Машины нэрийг оруулна уу');
      return;
    }
    final state = AppScope.read(context);
    state.update(() {
      final v =
          widget.vehicle ??
          Vehicle(
            id: state.newVehicleId(),
            name: '',
            year: '',
            make: '',
            model: '',
            serial: '',
            location: state.phoneLocation,
            address: 'Байршил тодорхойгүй',
            color: color,
          );
      v
        ..serial = serial.text.trim()
        ..name = name.text.trim()
        ..year = year.text.trim()
        ..make = make.text.trim()
        ..model = model.text.trim()
        ..plate = plate.text.trim()
        ..vin = vin.text.trim()
        ..simNumber = sim.text.trim()
        ..color = color
        ..photo = photo;
      if (widget.vehicle == null) state.vehicles.add(v);
      // Manual linking for now: the module's ID (e.g. 8831) connects this
      // car to the real module over MQTT. Empty = no module (demo car).
      final id = device.text.trim();
      state.setDeviceId(v, id.isEmpty ? null : id);
    });
    showToast(context, 'Хадгаллаа');
    Navigator.pop(context);
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (mounted) setState(() => photo = bytes);
    } catch (_) {
      if (mounted) showToast(context, 'Зураг авч чадсангүй');
    }
  }

  void _editPicture() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) {
        void pick(ImageSource source) {
          Navigator.pop(ctx);
          _pickPhoto(source);
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Машины зураг',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const TileIcon(Icons.photo_library_outlined),
                  title: const Text('Галерейгаас сонгох'),
                  onTap: () => pick(ImageSource.gallery),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const TileIcon(Icons.photo_camera_outlined),
                  title: const Text('Камераар авах'),
                  onTap: () => pick(ImageSource.camera),
                ),
                if (photo != null)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const TileIcon(
                      Icons.delete_outline,
                      color: AppColors.red,
                      background: AppColors.redSoft,
                    ),
                    title: const Text(
                      'Зураг устгах',
                      style: TextStyle(color: AppColors.red),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      setState(() => photo = null);
                    },
                  ),
                const SizedBox(height: 12),
                const Text(
                  'Өнгө',
                  style: TextStyle(
                    color: AppColors.muted,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 10),
                _colorSwatches(ctx),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _colorSwatches(BuildContext ctx) {
    return Wrap(
      spacing: 14,
      runSpacing: 14,
      children: [
        for (final c in _palette)
          GestureDetector(
            onTap: () {
              setState(() => color = c);
              Navigator.pop(ctx);
            },
            child: CircleAvatar(
              radius: 22,
              backgroundColor: c,
              child: c == color
                  ? const Icon(Icons.check, color: Colors.white)
                  : null,
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Машины мэдээлэл'),
        actions: [AppBarTextAction('ХАДГАЛАХ', onPressed: _save)],
      ),
      body: ListView(
        children: [
          const GroupLabel('МАШИНЫ ЗУРАГ'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Material(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(kRadius),
              child: InkWell(
                borderRadius: BorderRadius.circular(kRadius),
                onTap: _editPicture,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
                  child: Column(
                    children: [
                      CarDiagram(
                        hoodOpen: false,
                        doorsOpen: false,
                        trunkOpen: false,
                        engineOn: false,
                        photo: photo,
                        height: 170,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.add_a_photo_outlined,
                            color: AppColors.accent,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            photo == null ? 'Зураг оруулах' : 'Зураг солих',
                            style: const TextStyle(
                              color: AppColors.accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const GroupLabel('МАШИНЫ ПРОФАЙЛ'),
          FieldRow(
            label: 'Серийн дугаар',
            controller: serial,
            keyboardType: TextInputType.number,
          ),
          FieldRow(label: 'Машины нэр', controller: name),
          FieldRow(
            label: 'Он',
            controller: year,
            keyboardType: TextInputType.number,
          ),
          FieldRow(label: 'Үйлдвэрлэгч', controller: make),
          FieldRow(label: 'Загвар', controller: model),
          FieldRow(label: 'Улсын дугаар', controller: plate),
          FieldRow(label: 'VIN код', controller: vin),
          FieldRow(
            label: 'Машины SIM дугаар',
            controller: sim,
            keyboardType: TextInputType.phone,
          ),
          FieldRow(label: 'Төхөөрөмжийн ID', controller: device),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
