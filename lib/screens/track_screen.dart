import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../commands.dart';
import '../shell.dart';
import '../theme.dart';
import '../widgets/common.dart';

class TrackScreen extends StatefulWidget {
  const TrackScreen({super.key});

  @override
  State<TrackScreen> createState() => _TrackScreenState();
}

class _TrackScreenState extends State<TrackScreen> {
  final _map = MapController();
  final _sheet = DraggableScrollableController();

  /// Asks the car for its position while this tab is on screen. The car
  /// reads its GPS every 15 s, so faster is pointless.
  static const _pollEvery = Duration(seconds: 45);
  Timer? _poll;
  bool _visible = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // False while another bottom tab is showing.
    final visible = Visibility.of(context);
    if (visible == _visible) return;
    _visible = visible;
    _poll?.cancel();
    if (visible) {
      _locate(move: true);
      _poll = Timer.periodic(_pollEvery, (_) => _locate());
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    _sheet.dispose();
    _map.dispose();
    super.dispose();
  }

  void _moveTo(LatLng p) {
    // Throws if the map hasn't been laid out yet.
    try {
      _map.move(p, 16);
    } catch (_) {}
  }

  /// Fetches the car's GPS position. [manual] is the refresh button.
  Future<void> _locate({bool move = false, bool manual = false}) async {
    final state = AppScope.read(context);
    final v = state.vehicle;
    if (!state.isLinked(v)) {
      if (!manual) return;
      state.refresh();
      _moveTo(v.location);
      showToast(context, 'Байршил шинэчлэгдлээ', icon: Icons.check);
      return;
    }
    final result = await state.locate(v);
    if (!mounted) return;
    if (result.ok && v.hasFix && (move || manual)) _moveTo(v.location);
    if (!manual) return;
    if (!result.ok) {
      showToast(
        context,
        'Машинаас байршил авч чадсангүй',
        icon: Icons.location_off_outlined,
      );
    } else if (!v.hasFix) {
      _noFix();
    } else {
      showToast(context, 'Байршил шинэчлэгдлээ', icon: Icons.check);
    }
  }

  static Uri _mapsLink(LatLng p) => Uri.parse(
    'https://maps.google.com/?q=${p.latitude.toStringAsFixed(5)},'
    '${p.longitude.toStringAsFixed(5)}',
  );

  void _noFix() => showToast(
    context,
    'GPS байршил одоогоор алга',
    icon: Icons.location_off_outlined,
  );

  /// The real car hasn't sent a position: nothing to share or open.
  bool _hasPosition(Vehicle v) {
    if (!AppScope.read(context).isLinked(v) || v.hasFix) return true;
    _noFix();
    return false;
  }

  void _shareLocation(Vehicle v) {
    if (!_hasPosition(v)) return;
    Clipboard.setData(
      ClipboardData(text: '${v.name}: ${v.address}\n${_mapsLink(v.location)}'),
    );
    showToast(context, 'Байршлын холбоосыг хуулсан', icon: Icons.link);
  }

  /// Google Maps (or the browser), for directions to the car.
  Future<void> _openInMaps(Vehicle v) async {
    if (!_hasPosition(v)) return;
    var opened = false;
    try {
      opened = await launchUrl(
        _mapsLink(v.location),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
    if (!opened && mounted) {
      showToast(context, 'Газрын зураг нээж чадсангүй', icon: Icons.map);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final v = state.vehicle;
    final run = CommandRunner(
      context,
      (msg, icon) => showToast(context, msg, icon: icon),
    );
    final meters = const Distance().as(
      LengthUnit.Meter,
      state.phoneLocation,
      v.location,
    );
    // A real car with no GPS answer yet: don't show the made-up position.
    final known = !state.isLinked(v) || v.hasFix;
    final fixAge = v.fixAt == null ? null : DateTime.now().difference(v.fixAt!);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        leading: const _Floating(child: MenuButton()),
        title: const _Floating(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text('GPS байршил'),
          ),
        ),
        actions: [
          _Floating(
            child: IconButton(
              tooltip: 'Шинэчлэх',
              icon: const Icon(Icons.refresh),
              onPressed: () => _locate(manual: true),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, c) => Stack(
          children: [
            Positioned.fill(
              child: VehicleMap(
                key: ValueKey(v.id),
                vehicle: v,
                location: known ? null : state.phoneLocation,
                showVehicle: known,
                phone: state.phoneLocation,
                controller: _map,
                interactive: true,
                accuracyMeters: v.fix?.accuracyMeters,
              ),
            ),
            // Keep the map buttons riding just above the draggable sheet.
            ListenableBuilder(
              listenable: _sheet,
              builder: (context, child) {
                final ext = _sheet.isAttached ? _sheet.size : 0.3;
                return Positioned(
                  right: 12,
                  bottom: c.maxHeight * ext + 12,
                  child: child!,
                );
              },
              child: Column(
                children: [
                  _MapFab(
                    icon: Icons.directions_car_outlined,
                    tooltip: 'Машин',
                    onTap: () => known ? _moveTo(v.location) : _noFix(),
                  ),
                  const SizedBox(height: 10),
                  _MapFab(
                    icon: Icons.my_location,
                    tooltip: 'Миний байршил',
                    onTap: () => _map.move(state.phoneLocation, 16),
                  ),
                ],
              ),
            ),
            DraggableScrollableSheet(
              controller: _sheet,
              initialChildSize: 0.3,
              minChildSize: 0.16,
              maxChildSize: 0.55,
              snap: true,
              builder: (context, scroll) => Container(
                decoration: const BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 16)],
                ),
                child: ListView(
                  controller: scroll,
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.divider,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        VehicleAvatar(vehicle: v, size: 44),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                v.name,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                fixAge != null
                                    ? fixAgeText(fixAge)
                                    : known
                                    ? 'Шинэчилсэн ${formatStamp(v.updatedAt)}'
                                    : v.noGps
                                    ? 'GPS байршил одоогоор алга'
                                    : 'Байршил авч байна…',
                                style: const TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (known)
                          StatusPill(
                            icon: Icons.near_me_outlined,
                            label: state.distance(meters),
                            color: AppColors.blue,
                            background: AppColors.blueSoft,
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Icon(
                          known
                              ? Icons.place_outlined
                              : Icons.location_off_outlined,
                          color: AppColors.muted,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            known
                                ? v.address
                                : 'Машин GPS байршил илгээгээгүй байна. '
                                      'GPS ажиллаж эхлэхэд энд харагдана.',
                            style: const TextStyle(fontSize: 14),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (fixAge != null && fixAge.inMinutes >= 2)
                          const StatusPill(
                            icon: Icons.history,
                            label: 'Сүүлийн мэдэгдэж буй байршил',
                            color: AppColors.amber,
                            background: AppColors.amberSoft,
                          ),
                        if (v.fix != null && v.fix!.speedKmh > 5)
                          StatusPill(
                            icon: Icons.speed,
                            label:
                                'Явж байна · ${v.fix!.speedKmh.round()} км/ц',
                            color: AppColors.blue,
                            background: AppColors.blueSoft,
                          ),
                        StatusPill(
                          icon: Icons.local_parking,
                          label: v.engineOn ? 'Асаалттай' : 'Зогсоолд',
                          color: v.engineOn
                              ? AppColors.accent
                              : AppColors.muted,
                          background: v.engineOn
                              ? AppColors.accentSoft
                              : AppColors.background,
                        ),
                        // Real car: the alarm state it reports (lock state
                        // is unknown). Demo car: the pretend lock.
                        if (!state.isRealCar(v) || v.alarmKnown)
                          Builder(
                            builder: (_) {
                              final on = state.isRealCar(v)
                                  ? v.armed
                                  : v.locked;
                              return StatusPill(
                                icon: Icons.shield_outlined,
                                label: on ? 'Хамгаалалттай' : 'Хамгаалалтгүй',
                                color: on ? AppColors.accent : AppColors.amber,
                                background: on
                                    ? AppColors.accentSoft
                                    : AppColors.amberSoft,
                              );
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        QuickAction(
                          icon: Icons.campaign_outlined,
                          label: 'Дуут дохио',
                          onTap: () => run.siren(v),
                        ),
                        QuickAction(
                          icon: Icons.map_outlined,
                          label: 'Газрын зураг',
                          onTap: () => _openInMaps(v),
                        ),
                        QuickAction(
                          icon: Icons.share_outlined,
                          label: 'Хуваалцах',
                          onTap: () => _shareLocation(v),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// White rounded backdrop so app bar items stay readable over the map.
class _Floating extends StatelessWidget {
  const _Floating({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(4),
      child: Material(
        color: AppColors.card,
        elevation: 2,
        shadowColor: Colors.black26,
        borderRadius: BorderRadius.circular(24),
        child: child,
      ),
    );
  }
}

class _MapFab extends StatelessWidget {
  const _MapFab({
    required this.icon,
    required this.onTap,
    required this.tooltip,
  });
  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.card,
      shape: const CircleBorder(),
      elevation: 3,
      child: IconButton(tooltip: tooltip, icon: Icon(icon), onPressed: onTap),
    );
  }
}
