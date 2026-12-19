import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../car_link/car_link.dart';
import '../commands.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Full-screen alert while the car alarm goes off ("11 Alarm alert").
/// Closes by itself when the alarm stops.
class AlarmScreen extends StatefulWidget {
  const AlarmScreen({super.key, required this.vehicle, this.onShowLocation});
  final Vehicle vehicle;

  /// Opens the Байршил tab (after this screen has closed).
  final VoidCallback? onShowLocation;

  @override
  State<AlarmScreen> createState() => _AlarmScreenState();
}

class _AlarmScreenState extends State<AlarmScreen>
    with SingleTickerProviderStateMixin {
  bool _closing = false;
  final _at = DateTime.now();
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  void _close() {
    if (_closing) return;
    _closing = true;
    Navigator.of(context).pop();
  }

  Future<void> _call102() async {
    var opened = false;
    try {
      opened = await launchUrl(Uri(scheme: 'tel', path: '102'));
    } catch (_) {}
    if (!opened && mounted) {
      showToast(context, 'Утасны апп нээж чадсангүй', icon: LucideIcons.phone);
    }
  }

  @override
  Widget build(BuildContext context) {
    AppScope.of(context); // rebuild on every car message
    final v = widget.vehicle;
    if (!v.alarming) {
      // alarm,off or disarmed: nothing left to act on.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _close();
      });
    }
    final busy = v.sending == CarCommand.disarm;
    final place = v.address.split('\n').first;
    return Scaffold(
      backgroundColor: const Color(0xFF12060A),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.55),
            radius: 1.1,
            colors: [Color(0xFF7A1424), Color(0xFF2A0A10), Color(0xFF12060A)],
            stops: [0, 0.55, 1],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: CircleIconButton(
                    icon: LucideIcons.x,
                    size: 36,
                    tooltip: 'Хаах',
                    color: Colors.white.withValues(alpha: 0.08),
                    onTap: _close,
                  ),
                ),
                const Spacer(),
                SizedBox.square(
                  dimension: 170,
                  child: AnimatedBuilder(
                    animation: _pulse,
                    builder: (_, child) => CustomPaint(
                      painter: _RingsPainter(_pulse.value),
                      child: child,
                    ),
                    child: Center(
                      child: Container(
                        width: 78,
                        height: 78,
                        decoration: BoxDecoration(
                          color: AppColors.red,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.red.withValues(alpha: 0.6),
                              blurRadius: 30,
                            ),
                          ],
                        ),
                        child: const Icon(
                          LucideIcons.siren,
                          color: Colors.white,
                          size: 34,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                const Text(
                  'ДОХИОЛОЛ',
                  style: TextStyle(
                    color: AppColors.red,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 3,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${alarmCauseText(v.alarmCause)}!',
                  textAlign: TextAlign.center,
                  style: AppText.h1.copyWith(fontSize: 26),
                ),
                const SizedBox(height: 8),
                Text(
                  '${v.name} · ${two(_at.hour)}:${two(_at.minute)} · $place',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.6),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 26),
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: SizedBox(
                    height: 130,
                    child: AbsorbPointer(
                      child: VehicleMap(
                        vehicle: v,
                        zoom: 16,
                        markerColor: AppColors.red,
                      ),
                    ),
                  ),
                ),
                const Spacer(flex: 2),
                SoftButton(
                  label: 'Дохиолол унтраах',
                  icon: LucideIcons.bellOff,
                  color: Colors.white,
                  foreground: AppColors.red,
                  busy: busy,
                  onPressed: () => CommandRunner(
                    context,
                    (msg, icon) => showToast(context, msg, icon: icon),
                  ).setArmed(v, false),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: SoftButton(
                        label: 'Байршил',
                        icon: LucideIcons.mapPin,
                        color: Colors.white.withValues(alpha: 0.08),
                        onPressed: () {
                          _close();
                          widget.onShowLocation?.call();
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SoftButton(
                        label: '102 залгах',
                        icon: LucideIcons.phone,
                        color: Colors.white.withValues(alpha: 0.08),
                        onPressed: _call102,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Two still rings and one that pulses outward.
class _RingsPainter extends CustomPainter {
  _RingsPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = AppColors.red.withValues(alpha: 0.35);
    canvas.drawCircle(c, r * 0.72, ring);
    canvas.drawCircle(
      c,
      r * 0.98,
      ring..color = AppColors.red.withValues(alpha: 0.2),
    );
    canvas.drawCircle(
      c,
      r * (0.5 + 0.5 * t),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AppColors.red.withValues(alpha: 0.5 * (1 - t)),
    );
  }

  @override
  bool shouldRepaint(_RingsPainter old) => old.t != t;
}
