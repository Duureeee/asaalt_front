import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../commands.dart';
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
    final lines = v.address.split('\n');
    final place = lines.first;
    final area = lines.length > 1 ? lines.skip(1).join(', ') : '';
    final when = fixAge != null
        ? fixAgeText(fixAge)
        : known
        ? 'Шинэчилсэн ${formatStamp(v.updatedAt)}'
        : v.noGps
        ? 'GPS байршил одоогоор алга'
        : 'Байршил авч байна…';
    final accuracy = v.fix?.accuracyMeters;
    return Scaffold(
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
                accuracyMeters: accuracy,
              ),
            ),
            // Keeps the title readable over the map.
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 130,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xE60A0D12), Color(0x000A0D12)],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 16, 0),
                child: Row(
                  children: [
                    const Icon(
                      LucideIcons.mapPin,
                      size: 17,
                      color: AppColors.accent,
                    ),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'Байршил',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    CircleIconButton(
                      icon: LucideIcons.refreshCw,
                      tooltip: 'Шинэчлэх',
                      onTap: () => _locate(manual: true),
                    ),
                  ],
                ),
              ),
            ),
            // Keep the map buttons riding just above the draggable sheet.
            ListenableBuilder(
              listenable: _sheet,
              builder: (context, child) {
                final ext = _sheet.isAttached ? _sheet.size : 0.36;
                return Positioned(
                  right: 16,
                  bottom: c.maxHeight * ext + 14,
                  child: child!,
                );
              },
              child: Column(
                children: [
                  CircleIconButton(
                    icon: LucideIcons.carFront,
                    tooltip: 'Машин',
                    size: 44,
                    onTap: () => known ? _moveTo(v.location) : _noFix(),
                  ),
                  const SizedBox(height: 10),
                  CircleIconButton(
                    icon: LucideIcons.locateFixed,
                    tooltip: 'Миний байршил',
                    size: 44,
                    onTap: () => _map.move(state.phoneLocation, 16),
                  ),
                ],
              ),
            ),
            DraggableScrollableSheet(
              controller: _sheet,
              initialChildSize: 0.36,
              minChildSize: 0.18,
              maxChildSize: 0.6,
              snap: true,
              builder: (context, scroll) => Container(
                decoration: const BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  border: Border(top: BorderSide(color: AppColors.stroke)),
                  boxShadow: [BoxShadow(color: Colors.black54, blurRadius: 24)],
                ),
                child: ListView(
                  controller: scroll,
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.darkSurface,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                known ? place : v.name,
                                style: AppText.h3.copyWith(fontSize: 18),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                [
                                  if (known && area.isNotEmpty) area,
                                  when,
                                ].join(' · '),
                                style: const TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (!known) ...[
                      const SizedBox(height: 12),
                      const Text(
                        'Машин GPS байршил илгээгээгүй байна. '
                        'GPS ажиллаж эхлэхэд энд харагдана.',
                        style: TextStyle(fontSize: 13.5),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (known)
                          StatusPill(
                            icon: LucideIcons.navigation,
                            label: 'Танаас ${state.distance(meters)}',
                            color: AppColors.muted,
                            textColor: AppColors.text,
                            background: AppColors.dark,
                          ),
                        if (accuracy != null)
                          StatusPill(
                            icon: LucideIcons.signal,
                            label: 'GPS ±${accuracy.round()} м',
                            color: AppColors.muted,
                            textColor: AppColors.text,
                            background: AppColors.dark,
                          ),
                        if (fixAge != null && fixAge.inMinutes >= 2)
                          const StatusPill(
                            icon: LucideIcons.history,
                            label: 'Сүүлийн мэдэгдэж буй байршил',
                            color: AppColors.amber,
                            background: AppColors.amberSoft,
                          ),
                        if (v.fix != null && v.fix!.speedKmh > 5)
                          StatusPill(
                            icon: LucideIcons.gauge,
                            label:
                                'Явж байна · ${v.fix!.speedKmh.round()} км/ц',
                            color: AppColors.blue,
                            background: AppColors.blueSoft,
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
                                icon: on
                                    ? LucideIcons.shieldCheck
                                    : LucideIcons.shieldOff,
                                label: on ? 'Хамгаалалттай' : 'Хамгаалалтгүй',
                                color: on ? AppColors.green : AppColors.amber,
                                textColor: AppColors.text,
                                background: AppColors.dark,
                              );
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: GradientButton(
                            label: 'Чиглэл',
                            icon: LucideIcons.navigation,
                            height: 52,
                            onPressed: () => _openInMaps(v),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 52,
                          child: Tooltip(
                            message: 'Хуваалцах',
                            child: SoftButton(
                              label: '',
                              icon: LucideIcons.share2,
                              onPressed: () => _shareLocation(v),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 52,
                          child: Tooltip(
                            message: 'Дуут дохио',
                            child: SoftButton(
                              label: '',
                              icon: LucideIcons.volume2,
                              onPressed: () => run.siren(v),
                            ),
                          ),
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
