import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:lucide_icons_flutter/lucide_icons.dart';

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
  EventType.report => LucideIcons.fileText,
  EventType.start => LucideIcons.power,
  EventType.stop => LucideIcons.powerOff,
  EventType.autoStop => LucideIcons.timerOff,
  EventType.safetyStop => LucideIcons.shieldAlert,
  EventType.doorsOpened => LucideIcons.doorOpen,
  EventType.armed => LucideIcons.shieldCheck,
  EventType.disarmed => LucideIcons.shieldOff,
  EventType.manualStart => LucideIcons.keyRound,
  EventType.manualStop => LucideIcons.keyRound,
  EventType.lock => LucideIcons.lock,
  EventType.unlock => LucideIcons.lockOpen,
  EventType.alarm => LucideIcons.siren,
  EventType.lowBattery => LucideIcons.batteryLow,
  EventType.siren => LucideIcons.volume2,
  EventType.lights => LucideIcons.lightbulb,
  EventType.heater => LucideIcons.flame,
};

(Color, Color) eventColors(EventType t) => switch (t) {
  EventType.alarm => (AppColors.red, AppColors.redSoft),
  EventType.lowBattery ||
  EventType.doorsOpened ||
  EventType.safetyStop => (AppColors.amber, AppColors.amberSoft),
  EventType.start ||
  EventType.heater => (AppColors.accent, AppColors.accentSoft),
  EventType.report ||
  EventType.lock ||
  EventType.unlock => (AppColors.text, AppColors.dark),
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
            Color.lerp(vehicle.color, Colors.white, 0.25)!,
            vehicle.color,
          ],
        ),
        image: photo == null
            ? null
            : DecorationImage(image: MemoryImage(photo), fit: BoxFit.cover),
        border: Border.all(color: AppColors.stroke, width: 1),
      ),
      child: photo != null
          ? null
          : Icon(LucideIcons.carFront, color: Colors.white, size: size * 0.5),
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
      backgroundColor: driver.isMe ? AppColors.violet : driver.color,
      child: Text(
        driver.initials.isEmpty ? '?' : driver.initials.characters.first,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.4,
        ),
      ),
    );
  }
}

/// Avatar with the small orange pencil badge used on profile screens.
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
                border: Border.all(color: AppColors.background, width: 2),
              ),
              child: const Icon(
                LucideIcons.pencil,
                size: 13,
                color: AppColors.onAccent,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Dark rounded surface with a hairline outline, used for every card.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin = const EdgeInsets.fromLTRB(16, 0, 16, 12),
    this.onTap,
    this.color = AppColors.card,
    this.borderColor = AppColors.stroke,
    this.radius = kRadius,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final VoidCallback? onTap;
  final Color color;
  final Color borderColor;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: borderColor),
    );
    return Padding(
      padding: margin,
      child: Material(
        color: color,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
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
                Icon(icon, size: 16, color: AppColors.muted),
                const SizedBox(width: 6),
              ],
              Text(title, style: AppText.label),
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
            if (i > 0) const Divider(indent: 16, endIndent: 16),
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
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
      child: Text(text.toUpperCase(), style: AppText.label),
    );
  }
}

/// Settings-row leading icon: a plain outline icon, as in the design.
class _RowIcon extends StatelessWidget {
  const _RowIcon(this.icon);
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 12),
    child: Icon(icon, size: 19, color: AppColors.text),
  );
}

const _chevron = Icon(
  LucideIcons.chevronRight,
  size: 18,
  color: AppColors.muted,
);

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
        padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
        child: Row(
          children: [
            if (icon != null) _RowIcon(icon!),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppText.body),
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
        padding: const EdgeInsets.fromLTRB(16, 15, 12, 15),
        child: Row(
          children: [
            if (icon != null) _RowIcon(icon!),
            Expanded(child: Text(label, style: AppText.body)),
            Text(
              value,
              style: const TextStyle(color: AppColors.muted, fontSize: 13),
            ),
            if (onTap != null) ...[const SizedBox(width: 6), _chevron],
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
    this.size = 36,
  });
  final IconData icon;
  final Color color;
  final Color background;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(icon, color: color, size: size * 0.5),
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
                  style: upperLabel
                      ? AppText.label
                      : const TextStyle(color: AppColors.muted, fontSize: 14),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    value,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 15,
                      color: valueColor,
                      fontWeight: FontWeight.w600,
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
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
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

/// Text field in a rounded dark box, used on the account screen.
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
    const border = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide(color: AppColors.stroke),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        readOnly: readOnly,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        decoration: InputDecoration(
          labelText: hint,
          labelStyle: const TextStyle(color: AppColors.muted),
          filled: true,
          fillColor: AppColors.dark,
          border: border,
          enabledBorder: border,
          focusedBorder: border.copyWith(
            borderSide: const BorderSide(color: AppColors.accent, width: 1.5),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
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
    this.color,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback onTap;

  /// Red for destructive rows ("Гарах").
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Icon(icon, size: 19, color: color ?? AppColors.text),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppText.body.copyWith(color: color)),
                  if (subtitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        subtitle!,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (trailing != null) ...[trailing!, const SizedBox(width: 6)],
            _chevron,
          ],
        ),
      ),
    );
  }
}

/// Muted value text before a row's chevron ("3 жолооч").
class TrailingText extends StatelessWidget {
  const TrailingText(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: const TextStyle(color: AppColors.muted, fontSize: 13));
}

/// Orange text button for the app bar ("ХАДГАЛАХ").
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

/// Rounded status chip, e.g. "Онлайн" or "−27°".
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.background,
    this.textColor,
    this.dot = false,
  });
  final IconData icon;
  final String label;
  final Color color;
  final Color background;

  /// Defaults to [color].
  final Color? textColor;

  /// A small dot instead of [icon] ("● Онлайн").
  final bool dot;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: kFast,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.stroke),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot)
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            )
          else
            Icon(icon, size: 13, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: textColor ?? color,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Circular quick-action button with a label below ("Түгжих", "Байршил").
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
    this.busy = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;
  final bool dark;
  final double size;

  /// Waiting for the car to answer: a spinner instead of the icon.
  final bool busy;

  @override
  State<QuickAction> createState() => _QuickActionState();
}

class _QuickActionState extends State<QuickAction> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final fg = w.active ? AppColors.accent : AppColors.text;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedScale(
          scale: _down ? 0.9 : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: Material(
            color: w.active ? AppColors.accentSoft : AppColors.card,
            shape: CircleBorder(
              side: BorderSide(
                color: w.active
                    ? AppColors.accent.withValues(alpha: 0.6)
                    : AppColors.stroke,
              ),
            ),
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
                  child: w.busy
                      ? SizedBox.square(
                          key: const ValueKey('busy'),
                          dimension: 20,
                          child: Center(
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: fg,
                            ),
                          ),
                        )
                      : Icon(
                          w.icon,
                          key: ValueKey(w.icon),
                          color: fg,
                          size: 21,
                        ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 7),
        Text(
          w.label,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: AppColors.text,
          ),
        ),
      ],
    );
  }
}

/// Primary orange button with the gradient from the style guide.
class GradientButton extends StatelessWidget {
  const GradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.trailingIcon,
    this.busy = false,
    this.height = 54,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final IconData? trailingIcon;
  final bool busy;
  final double height;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    return AnimatedOpacity(
      duration: kFast,
      opacity: enabled || busy ? 1 : 0.45,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: kAccentGradient,
          borderRadius: BorderRadius.circular(16),
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: AppColors.accent.withValues(alpha: 0.25),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: enabled
                ? () {
                    HapticFeedback.lightImpact();
                    onPressed!();
                  }
                : null,
            child: SizedBox(
              height: height,
              child: Center(
                child: busy
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.onAccent,
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (icon != null) ...[
                            Icon(icon, size: 18, color: AppColors.onAccent),
                            const SizedBox(width: 8),
                          ],
                          Text(
                            label,
                            style: const TextStyle(
                              color: AppColors.onAccent,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (trailingIcon != null) ...[
                            const SizedBox(width: 8),
                            Icon(
                              trailingIcon,
                              size: 18,
                              color: AppColors.onAccent,
                            ),
                          ],
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Dark secondary button ("+ 5 мин", "Түгжих"), or a coloured one
/// ("Унтраах" in red) when [color] is given.
class SoftButton extends StatelessWidget {
  const SoftButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.color,
    this.foreground,
    this.busy = false,
    this.height = 52,
    this.selected = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color? color;
  final Color? foreground;
  final bool busy;
  final double height;

  /// Outlined in orange: the current choice.
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final fg =
        foreground ??
        (color != null
            ? Colors.white
            : selected
            ? AppColors.accent
            : AppColors.text);
    return AnimatedOpacity(
      duration: kFast,
      opacity: onPressed == null && !busy ? 0.45 : 1,
      child: Material(
        color: color ?? (selected ? AppColors.accentSoft : AppColors.dark),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected
                ? AppColors.accent.withValues(alpha: 0.7)
                : color == null
                ? AppColors.stroke
                : Colors.transparent,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onPressed == null || busy
              ? null
              : () {
                  HapticFeedback.lightImpact();
                  onPressed!();
                },
          child: SizedBox(
            height: height,
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (busy)
                    SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: fg,
                      ),
                    )
                  else if (icon != null)
                    Icon(icon, size: 18, color: fg),
                  if ((busy || icon != null) && label.isNotEmpty)
                    const SizedBox(width: 8),
                  if (label.isNotEmpty)
                    Flexible(
                      child: Text(
                        label,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: fg,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Small round dark button for headers ("‹", refresh, bell).
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 40,
    this.badge = false,
    this.tooltip,
    this.color = AppColors.card,
    this.iconColor = AppColors.text,
  });
  final IconData icon;
  final VoidCallback? onTap;
  final double size;

  /// Orange dot in the corner (unread alerts).
  final bool badge;
  final String? tooltip;
  final Color color;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    Widget button = Material(
      color: color,
      shape: const CircleBorder(side: BorderSide(color: AppColors.stroke)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox.square(
          dimension: size,
          child: Icon(icon, size: size * 0.45, color: iconColor),
        ),
      ),
    );
    if (tooltip != null) button = Tooltip(message: tooltip!, child: button);
    if (!badge) return button;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        button,
        Positioned(
          right: size * 0.2,
          top: size * 0.2,
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: AppColors.accent,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.card, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}

/// Big left-aligned title at the top of a tab ("Удирдлага", "Түүх").
/// Shows a back button when the screen was pushed.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({
    super.key,
    required this.title,
    this.trailing,
    this.subtitle,
    this.padding = const EdgeInsets.fromLTRB(20, 12, 16, 12),
  });
  final String title;
  final Widget? subtitle;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final canPop = ModalRoute.of(context)?.impliesAppBarDismissal ?? false;
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (canPop) ...[
                CircleIconButton(
                  icon: LucideIcons.chevronLeft,
                  size: 36,
                  tooltip: 'Буцах',
                  onTap: () => Navigator.of(context).maybePop(),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Text(
                  title,
                  style: canPop
                      ? AppText.h2
                      : AppText.h2.copyWith(fontSize: 24),
                ),
              ),
              ?trailing,
            ],
          ),
          if (subtitle != null) ...[const SizedBox(height: 4), subtitle!],
        ],
      ),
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
            decoration: BoxDecoration(
              color: AppColors.card,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.stroke),
            ),
            child: Icon(icon, size: 30, color: AppColors.muted),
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

/// The car on the map: an orange disc with a car, in a soft halo.
class VehicleMarker extends StatelessWidget {
  const VehicleMarker({super.key, required this.vehicle, this.color});
  final Vehicle vehicle;

  /// Red on the alarm screen.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.accent;
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: c.withValues(alpha: 0.22),
        border: Border.all(color: c.withValues(alpha: 0.45)),
      ),
      alignment: Alignment.center,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: c,
          boxShadow: [
            BoxShadow(color: c.withValues(alpha: 0.6), blurRadius: 12),
          ],
        ),
        child: Icon(
          LucideIcons.carFront,
          size: 18,
          color: color == null ? AppColors.onAccent : Colors.white,
        ),
      ),
    );
  }
}

class PhoneMarker extends StatelessWidget {
  const PhoneMarker({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF2F6FED).withValues(alpha: 0.25),
        shape: BoxShape.circle,
      ),
      padding: const EdgeInsets.all(6),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF3B82F6),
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
    this.markerColor,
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

  /// The car pin's colour; orange by default.
  final Color? markerColor;

  @override
  Widget build(BuildContext context) {
    final at = location ?? vehicle.location;
    return FlutterMap(
      mapController: controller,
      options: MapOptions(
        initialCenter: at,
        initialZoom: zoom,
        backgroundColor: AppColors.background,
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
                color: AppColors.accent.withValues(alpha: 0.12),
                borderColor: AppColors.accent.withValues(alpha: 0.4),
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
                width: 56,
                height: 56,
                child: VehicleMarker(vehicle: vehicle, color: markerColor),
              ),
          ],
        ),
      ],
    );
  }
}

/// Asset paths bundled with the app, read once.
final Future<Set<String>> _bundledAssets = AssetManifest.loadFromAssetBundle(
  rootBundle,
).then((m) => m.listAssets().toSet(), onError: (_) => <String>{});

/// A photo from `assets/` (e.g. one exported from the Figma file) when the
/// app ships it, otherwise [fallback]. Lets the design's photos be dropped
/// into `assets/` later without code changes.
class PhotoBackdrop extends StatelessWidget {
  const PhotoBackdrop({
    super.key,
    required this.asset,
    required this.fallback,
    this.alignment = Alignment.center,
  });
  final String asset;
  final Widget fallback;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Set<String>>(
      future: _bundledAssets,
      builder: (context, snap) {
        if (snap.data?.contains(asset) != true) return fallback;
        return Image.asset(
          asset,
          fit: BoxFit.cover,
          alignment: alignment,
          errorBuilder: (_, _, _) => fallback,
        );
      },
    );
  }
}

/// Wide row card with a tinted icon, two lines and a chevron
/// ("Дараагийн асаалт · Маргааш 07:30").
class InfoRowCard extends StatelessWidget {
  const InfoRowCard({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
    this.iconColor = AppColors.accent,
    this.iconBackground = AppColors.accentSoft,
    this.trailing,
    this.color = AppColors.card,
  });
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;
  final Color iconColor;
  final Color iconBackground;
  final Widget? trailing;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      color: color,
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
      child: Row(
        children: [
          TileIcon(
            icon,
            color: iconColor,
            background: iconBackground,
            size: 34,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 11.5,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          trailing ?? (onTap != null ? _chevron : const SizedBox.shrink()),
        ],
      ),
    );
  }
}
