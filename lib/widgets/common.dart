import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;

import '../app_state.dart';
import '../theme.dart';

void showToast(BuildContext context, String message, {IconData? icon}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, color: Colors.white, size: 20),
              const SizedBox(width: 10),
            ],
            Expanded(child: Text(message)),
          ],
        ),
        duration: const Duration(seconds: 2),
      ),
    );
}

IconData eventIcon(EventType t) => switch (t) {
  EventType.report => Icons.description_outlined,
  EventType.start => Icons.power_settings_new,
  EventType.stop => Icons.power_off_outlined,
  EventType.autoStop => Icons.timer_off_outlined,
  EventType.safetyStop => Icons.gpp_maybe_outlined,
  EventType.doorsOpened => Icons.sensor_door_outlined,
  EventType.armed => Icons.shield_outlined,
  EventType.disarmed => Icons.remove_moderator_outlined,
  EventType.manualStart => Icons.key_outlined,
  EventType.manualStop => Icons.key_off_outlined,
  EventType.lock => Icons.lock_outline,
  EventType.unlock => Icons.lock_open_outlined,
  EventType.alarm => Icons.notifications_active_outlined,
  EventType.lowBattery => Icons.battery_alert_outlined,
  EventType.siren => Icons.campaign_outlined,
  EventType.lights => Icons.highlight_outlined,
  EventType.heater => Icons.local_fire_department_outlined,
};

(Color, Color) eventColors(EventType t) => switch (t) {
  EventType.alarm => (AppColors.red, AppColors.redSoft),
  EventType.lowBattery ||
  EventType.doorsOpened ||
  EventType.safetyStop => (AppColors.amber, AppColors.amberSoft),
  EventType.start ||
  EventType.heater => (AppColors.accent, AppColors.accentSoft),
  EventType.report => (AppColors.muted, AppColors.background),
  _ => (AppColors.blue, AppColors.blueSoft),
};

/// Round vehicle photo. Shows the user's picture when set, otherwise a
/// coloured badge with a car icon.
class VehicleAvatar extends StatelessWidget {
  const VehicleAvatar({super.key, required this.vehicle, this.size = 56});
  final Vehicle vehicle;
  final double size;

  @override
  Widget build(BuildContext context) {
    final photo = vehicle.photo;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(vehicle.color, Colors.white, 0.35)!,
            vehicle.color,
          ],
        ),
        image: photo == null
            ? null
            : DecorationImage(image: MemoryImage(photo), fit: BoxFit.cover),
        border: Border.all(color: Colors.white, width: size > 40 ? 2 : 1),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
      ),
      child: photo != null
          ? null
          : Icon(
              Icons.directions_car_filled,
              color: Colors.white,
              size: size * 0.55,
            ),
    );
  }
}

class PersonAvatar extends StatelessWidget {
  const PersonAvatar({super.key, required this.driver, this.size = 48});
  final Driver driver;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: driver.color,
      child: Text(
        driver.initials,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
          fontSize: size * 0.36,
        ),
      ),
    );
  }
}

/// Avatar with the small green pencil badge used on profile screens.
class EditableAvatar extends StatelessWidget {
  const EditableAvatar({super.key, required this.child, required this.onEdit});
  final Widget child;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned(
          right: -2,
          bottom: 2,
          child: GestureDetector(
            onTap: onEdit,
            child: Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: AppColors.accent,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: const Icon(Icons.edit, size: 14, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }
}

/// White rounded surface used for every card in the app.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin = const EdgeInsets.fromLTRB(12, 0, 12, 12),
    this.onTap,
    this.color = AppColors.card,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final VoidCallback? onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(kRadius),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0F16181B),
              blurRadius: 18,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          color: color,
          borderRadius: BorderRadius.circular(kRadius),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// Home card with an uppercase title and a timestamp.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.title,
    required this.child,
    this.stamp,
    this.action,
    this.icon,
  });
  final String title;
  final IconData? icon;
  final DateTime? stamp;
  final Widget? action;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: AppColors.muted),
                const SizedBox(width: 6),
              ],
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: AppColors.muted,
                  letterSpacing: 0.4,
                ),
              ),
              const Spacer(),
              ?action,
              if (stamp != null)
                Text(
                  formatStamp(stamp!),
                  style: const TextStyle(color: AppColors.muted, fontSize: 11),
                ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

/// Rounded group of settings rows with dividers between them.
class GroupCard extends StatelessWidget {
  const GroupCard({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(indent: 16),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// Grey uppercase group header (e.g. "АЮУЛГҮЙ БАЙДАЛ").
class GroupLabel extends StatelessWidget {
  const GroupLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 12, 28, 8),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.muted,
          fontWeight: FontWeight.w700,
          fontSize: 12,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class ToggleTile extends StatelessWidget {
  const ToggleTile({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.icon,
  });
  final String title;
  final String? subtitle;
  final IconData? icon;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
        child: Row(
          children: [
            if (icon != null) ...[TileIcon(icon!), const SizedBox(width: 12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}

/// Settings row: label left, value right, chevron.
class ValueTile extends StatelessWidget {
  const ValueTile({
    super.key,
    required this.label,
    required this.value,
    this.onTap,
    this.icon,
  });
  final String label;
  final String value;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
        child: Row(
          children: [
            if (icon != null) ...[TileIcon(icon!), const SizedBox(width: 12)],
            Expanded(child: Text(label, style: const TextStyle(fontSize: 15))),
            Text(value, style: const TextStyle(color: AppColors.muted)),
            if (onTap != null)
              const Icon(Icons.chevron_right, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}

/// Small tinted rounded-square icon used at the start of rows.
class TileIcon extends StatelessWidget {
  const TileIcon(
    this.icon, {
    super.key,
    this.color = AppColors.accent,
    this.background = AppColors.accentSoft,
  });
  final IconData icon;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, color: color, size: 20),
    );
  }
}

/// Label on the left, value on the right, thin divider below.
class ValueRow extends StatelessWidget {
  const ValueRow({
    super.key,
    required this.label,
    required this.value,
    this.onTap,
    this.upperLabel = false,
    this.valueColor,
    this.showDivider = true,
  });
  final String label;
  final String value;
  final VoidCallback? onTap;
  final bool upperLabel;
  final Color? valueColor;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(
              children: [
                Text(
                  upperLabel ? label.toUpperCase() : label,
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: upperLabel ? 12 : 14,
                    letterSpacing: upperLabel ? 0.4 : 0,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    value,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 15,
                      color: valueColor,
                      fontWeight: valueColor != null ? FontWeight.w600 : null,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (showDivider) const Divider(),
        ],
      ),
    );
  }
}

/// Editable form row: grey label left, value right-aligned.
class FieldRow extends StatelessWidget {
  const FieldRow({
    super.key,
    required this.label,
    required this.controller,
    this.trailing,
    this.keyboardType,
  });
  final String label;
  final TextEditingController controller;
  final Widget? trailing;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Text(
            label,
            style: const TextStyle(color: AppColors.muted, fontSize: 13),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: controller,
              keyboardType: keyboardType,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 15),
              decoration: const InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
              ),
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );
  }
}

/// Plain underlined text field with a hint, used on the account screen.
class UnderlineField extends StatelessWidget {
  const UnderlineField({
    super.key,
    required this.controller,
    required this.hint,
    this.keyboardType,
    this.readOnly = false,
  });
  final TextEditingController controller;
  final String hint;
  final TextInputType? keyboardType;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        readOnly: readOnly,
        style: const TextStyle(fontSize: 15),
        decoration: InputDecoration(
          labelText: hint,
          labelStyle: const TextStyle(color: AppColors.muted),
          border: const UnderlineInputBorder(
            borderSide: BorderSide(color: AppColors.divider),
          ),
          enabledBorder: const UnderlineInputBorder(
            borderSide: BorderSide(color: AppColors.divider),
          ),
          focusedBorder: const UnderlineInputBorder(
            borderSide: BorderSide(color: AppColors.accent, width: 2),
          ),
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
        ),
      ),
    );
  }
}

class NavTile extends StatelessWidget {
  const NavTile({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.trailing,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
        child: Row(
          children: [
            TileIcon(icon),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
            ),
            ?trailing,
            const Icon(Icons.chevron_right, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}

/// Green text button for the app bar ("ХАДГАЛАХ").
class AppBarTextAction extends StatelessWidget {
  const AppBarTextAction(this.label, {super.key, required this.onPressed});
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      child: Text(
        label,
        style: const TextStyle(
          color: AppColors.accent,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Rounded status chip, e.g. "Хамгаалалттай".
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.background,
  });
  final IconData icon;
  final String label;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: kFast,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Circular quick-action button with a label below (Tesla-style row).
/// Dips slightly and fires a light haptic on press so commands feel tactile.
class QuickAction extends StatefulWidget {
  const QuickAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
    this.dark = false,
    this.size = 56,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;
  final bool dark;
  final double size;

  @override
  State<QuickAction> createState() => _QuickActionState();
}

class _QuickActionState extends State<QuickAction> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final bg = w.active
        ? AppColors.accent
        : w.dark
        ? AppColors.darkSurface
        : AppColors.background;
    final fg = w.active || w.dark ? Colors.white : AppColors.text;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedScale(
          scale: _down ? 0.9 : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: Material(
            color: bg,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () {
                HapticFeedback.lightImpact();
                w.onTap();
              },
              onTapDown: (_) => setState(() => _down = true),
              onTapUp: (_) => setState(() => _down = false),
              onTapCancel: () => setState(() => _down = false),
              child: SizedBox(
                width: w.size,
                height: w.size,
                child: AnimatedSwitcher(
                  duration: kFast,
                  transitionBuilder: (c, a) =>
                      ScaleTransition(scale: a, child: c),
                  child: Icon(
                    w.icon,
                    key: ValueKey(w.icon),
                    color: fg,
                    size: 24,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          w.label,
          style: TextStyle(
            fontSize: 12,
            color: w.dark ? Colors.white70 : AppColors.text,
          ),
        ),
      ],
    );
  }
}

/// One-shot fade + slide-up entrance; [order] staggers siblings.
class FadeInUp extends StatefulWidget {
  const FadeInUp({super.key, required this.child, this.order = 0});
  final Widget child;
  final int order;

  @override
  State<FadeInUp> createState() => _FadeInUpState();
}

class _FadeInUpState extends State<FadeInUp>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final Animation<double> _a = CurvedAnimation(
    parent: _c,
    curve: Curves.easeOutCubic,
  );
  Timer? _delay;

  @override
  void initState() {
    super.initState();
    _delay = Timer(
      Duration(milliseconds: 40 * widget.order),
      () => _c.forward(),
    );
  }

  @override
  void dispose() {
    _delay?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _a,
      builder: (_, child) => Opacity(
        opacity: _a.value,
        child: Transform.translate(
          offset: Offset(0, (1 - _a.value) * 16),
          child: child,
        ),
      ),
      child: widget.child,
    );
  }
}

/// Centered icon + message used when a list has nothing to show.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.message});
  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(
              color: AppColors.background,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 34, color: AppColors.muted),
          ),
          const SizedBox(height: 14),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted, fontSize: 15),
          ),
        ],
      ),
    );
  }
}

/// Rebuilds once a second while [active]; used for engine countdowns.
class Ticker extends StatefulWidget {
  const Ticker({super.key, required this.active, required this.builder});
  final bool active;
  final WidgetBuilder builder;

  @override
  State<Ticker> createState() => _TickerState();
}

class _TickerState extends State<Ticker> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(Ticker oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (widget.active && _timer == null) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else if (!widget.active) {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

/// Teardrop pin with the vehicle avatar inside.
class VehicleMarker extends StatelessWidget {
  const VehicleMarker({super.key, required this.vehicle});
  final Vehicle vehicle;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        VehicleAvatar(vehicle: vehicle, size: 44),
        CustomPaint(size: const Size(12, 8), painter: _PinTipPainter()),
      ],
    );
  }
}

class _PinTipPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class PhoneMarker extends StatelessWidget {
  const PhoneMarker({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0x332F80ED),
        shape: BoxShape.circle,
      ),
      padding: const EdgeInsets.all(6),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.blue,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
        ),
      ),
    );
  }
}

class VehicleMap extends StatelessWidget {
  const VehicleMap({
    super.key,
    required this.vehicle,
    this.location,
    this.interactive = false,
    this.controller,
    this.phone,
    this.zoom = 15,
    this.accuracyMeters,
    this.showVehicle = true,
  });
  final Vehicle vehicle;
  final LatLng? location;
  final bool interactive;
  final MapController? controller;
  final LatLng? phone;
  final double zoom;

  /// Draws a circle of this radius around the car: rough GPS accuracy.
  final double? accuracyMeters;

  /// False when the car's position is unknown: no car pin is drawn.
  final bool showVehicle;

  @override
  Widget build(BuildContext context) {
    final at = location ?? vehicle.location;
    return FlutterMap(
      mapController: controller,
      options: MapOptions(
        initialCenter: at,
        initialZoom: zoom,
        interactionOptions: InteractionOptions(
          flags: interactive
              ? InteractiveFlag.all & ~InteractiveFlag.rotate
              : InteractiveFlag.none,
        ),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'mn.asaalt.asaaltv2',
          // Dark map to match the app (as in the design).
          tileBuilder: darkModeTileBuilder,
        ),
        if (accuracyMeters != null)
          CircleLayer(
            circles: [
              CircleMarker(
                point: at,
                radius: accuracyMeters!,
                useRadiusInMeter: true,
                color: AppColors.blue.withValues(alpha: 0.12),
                borderColor: AppColors.blue.withValues(alpha: 0.4),
                borderStrokeWidth: 1.5,
              ),
            ],
          ),
        MarkerLayer(
          markers: [
            if (phone != null)
              Marker(
                point: phone!,
                width: 30,
                height: 30,
                child: const PhoneMarker(),
              ),
            if (showVehicle)
              Marker(
                point: at,
                width: 48,
                height: 56,
                alignment: Alignment.topCenter,
                child: VehicleMarker(vehicle: vehicle),
              ),
          ],
        ),
      ],
    );
  }
}
