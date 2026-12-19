import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../car_link/car_link.dart';
import '../commands.dart';
import '../shell.dart';
import '../theme.dart';
import '../widgets/car_diagram.dart';
import '../widgets/common.dart';
import '../widgets/slide_to_act.dart';
import 'home_screen.dart';

const _holdDuration = Duration(seconds: 2);

/// "Удирдлага" tab — the app's start page. The car with its live status on
/// top, the remote-start and command controls right underneath.
class ControlScreen extends StatelessWidget {
  const ControlScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: const MenuButton(),
        title: const AppTitle(),
        actions: const [SwitchVehicleButton()],
      ),
      body: RefreshIndicator(
        color: AppColors.accent,
        onRefresh: () async {
          await Future<void>.delayed(const Duration(milliseconds: 600));
          state.refresh();
        },
        child: ListView(
          padding: const EdgeInsets.only(top: 4, bottom: 24),
          children: [FadeInUp(child: ControlCard(vehicle: state.vehicle))],
        ),
      ),
    );
  }
}

/// Car header, status pills, car picture and every command for [vehicle].
class ControlCard extends StatelessWidget {
  const ControlCard({super.key, required this.vehicle});
  final Vehicle vehicle;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final v = vehicle;
    final slide = state.startGesture == StartGesture.slide;
    // Lock/unlock don't spin the power dial.
    final busy =
        v.starting ||
        v.stopping ||
        v.sending == CarCommand.start ||
        v.sending == CarCommand.stop;
    final run = CommandRunner(
      context,
      (msg, icon) => showToast(context, msg, icon: icon),
    );
    // Not connected: the controls are greyed out (SMS still works below).
    final blocked = state.controlBlockReason(v);
    final open = [
      if (v.doorsKnown && v.doorsOpen) 'Хаалга',
      if (v.trunkOpen) 'Тээш',
      if (v.hoodOpen) 'Капот',
    ];
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      child: Ticker(
        active: v.engineOn,
        builder: (_) => Column(
          children: [
            Row(
              children: [
                VehicleAvatar(vehicle: v, size: 46),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        v.name,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        v.subtitle,
                        style: const TextStyle(color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
                if (v.plate.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.divider, width: 1.5),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      v.plate,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: [
                ?_connectionPill(state, v),
                if (v.alarming)
                  StatusPill(
                    icon: Icons.notifications_active,
                    label: 'Дохиолол: ${alarmCauseText(v.alarmCause)}',
                    color: Colors.white,
                    background: AppColors.red,
                  )
                // A real car's alarm when it reports one; demo cars fall
                // back to the door lock.
                else if (state.isRealCar(v)
                    ? v.alarmKnown && v.armed
                    : v.locked)
                  const StatusPill(
                    icon: Icons.shield_outlined,
                    label: 'Хамгаалалттай',
                    color: AppColors.accent,
                    background: AppColors.accentSoft,
                  )
                else if (!state.isLinked(v) || v.alarmKnown)
                  const StatusPill(
                    icon: Icons.shield_outlined,
                    label: 'Хамгаалалтгүй',
                    color: AppColors.amber,
                    background: AppColors.amberSoft,
                  ),
                v.engineOn
                    ? StatusPill(
                        icon: Icons.power_settings_new,
                        // No end time after a failed stop: it just runs.
                        label: v.engineEndsAt == null
                            ? 'Асаалттай'
                            : 'Асаалттай · ${formatCountdown(v.engineRemaining)}',
                        color: Colors.white,
                        background: AppColors.accent,
                      )
                    : const StatusPill(
                        icon: Icons.power_settings_new,
                        label: 'Унтарсан',
                        color: AppColors.muted,
                        background: AppColors.background,
                      ),
                // A real car's door wire, all closed. Nothing if it has none.
                if (v.doorsKnown && !v.doorsOpen && v.deviceId != null)
                  const StatusPill(
                    icon: Icons.sensor_door_outlined,
                    label: 'Хаалга хаалттай',
                    color: AppColors.muted,
                    background: AppColors.background,
                  ),
                if (open.isNotEmpty)
                  StatusPill(
                    icon: Icons.warning_amber_rounded,
                    label: '${open.join(', ')} онгорхой',
                    color: AppColors.red,
                    background: AppColors.redSoft,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            CarDiagram(
              hoodOpen: v.hoodOpen,
              doorsOpen: v.doorsKnown && v.doorsOpen,
              trunkOpen: v.trunkOpen,
              engineOn: v.engineOn,
              photo: v.photo,
              height: 200,
            ),
            if (blocked != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.redSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.link_off, color: AppColors.red, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        blocked,
                        style: const TextStyle(
                          color: AppColors.text,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 22),
            _Off(
              off: blocked != null,
              child: slide
                  ? _EngineDial(size: 150, vehicle: v, busy: busy)
                  : HoldToStartButton(
                      size: 150,
                      vehicle: v,
                      busy: busy,
                      onComplete: () => run.toggleEngine(v),
                    ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 40,
              child: AnimatedSwitcher(
                duration: kFast,
                child: busy
                    ? Center(
                        key: const ValueKey('sending'),
                        child: Text(
                          v.starting
                              ? 'Машин асааж байна…'
                              : v.stopping
                              ? 'Машин унтарч байна…'
                              : v.sending == CarCommand.stop
                              ? 'Унтраах команд илгээж байна…'
                              : v.engineOn
                              ? 'Хугацаа сунгаж байна…'
                              : 'Асаах команд илгээж байна…',
                          style: const TextStyle(
                            color: AppColors.accent,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      )
                    : v.runsByHand
                    ? const Center(
                        key: ValueKey('byHand'),
                        child: Text(
                          'Асаалттай · автоматаар унтрахгүй',
                          style: TextStyle(
                            color: AppColors.muted,
                            fontSize: 13,
                          ),
                        ),
                      )
                    : v.engineOn
                    ? FilledButton.icon(
                        key: const ValueKey('extend'),
                        onPressed: () => run.extend(v),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.accentSoft,
                          foregroundColor: AppColors.accent,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                        ),
                        icon: const Icon(Icons.more_time, size: 18),
                        label: const Text('+5 мин'),
                      )
                    : Row(
                        key: const ValueKey('hint'),
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              slide
                                  ? 'Асаахын тулд гулсуулна уу'
                                  : 'Асаахын тулд 2 секунд дарна уу',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _RunTimeButton(state: state),
                        ],
                      ),
              ),
            ),
            if (state.needsSmsFallback(v))
              TextButton.icon(
                onPressed: () => run.smsFallback(v),
                style: TextButton.styleFrom(foregroundColor: AppColors.blue),
                icon: const Icon(Icons.sms_outlined, size: 18),
                label: Text(v.engineOn ? 'SMS-ээр унтраах' : 'SMS-ээр асаах'),
              ),
            if (slide && blocked == null) ...[
              const SizedBox(height: 10),
              SlideToAct(
                key: ValueKey(v.engineOn),
                dark: false,
                label: v.engineOn ? 'Унтраах' : 'Асаах',
                icon: v.engineOn
                    ? Icons.power_off_outlined
                    : Icons.power_settings_new,
                color: v.engineOn ? AppColors.red : AppColors.accent,
                onSubmit: () => run.toggleEngine(v),
              ),
            ],
            const SizedBox(height: 18),
            _Off(
              off: blocked != null,
              child: Row(
                children: [
                  Expanded(
                    child: _PillButton(
                      icon: Icons.lock_outline,
                      label: 'Түгжих',
                      // A real car only gets the signal; whether it locked is
                      // unknown, so neither button lights up.
                      selected: !state.isRealCar(v) && v.locked,
                      busy: v.sending == CarCommand.lock,
                      onTap: () => run.setLocked(v, true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _PillButton(
                      icon: Icons.lock_open_outlined,
                      label: 'Тайлах',
                      selected: !state.isRealCar(v) && !v.locked,
                      busy: v.sending == CarCommand.unlock,
                      onTap: () => run.setLocked(v, false),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            _Off(
              off: blocked != null,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  QuickAction(
                    icon: Icons.campaign_outlined,
                    label: 'Дуут дохио',
                    onTap: () => run.siren(v),
                  ),
                  // Alarm on / off guard (a real car: as it last reported).
                  Builder(
                    builder: (_) {
                      final armed =
                          v.armed && (!state.isRealCar(v) || v.alarmKnown);
                      return QuickAction(
                        active: armed,
                        icon: armed
                            ? Icons.shield_outlined
                            : Icons.remove_moderator_outlined,
                        label: armed ? 'Хамгаалалттай' : 'Хамгаалах',
                        onTap: () => run.setArmed(v, !armed),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Whether the real car module is reachable, or that this is demo data.
/// Null for cars without a module.
Widget? _connectionPill(AppState state, Vehicle v) {
  if (v.deviceId == null) return null;
  final link = state.link;
  if (link == null) {
    return const StatusPill(
      icon: Icons.science_outlined,
      label: 'Демо горим',
      color: AppColors.muted,
      background: AppColors.background,
    );
  }
  final online = state.isOnline(v);
  return switch ((link.state, online)) {
    (LinkState.connected, true) => const StatusPill(
      icon: Icons.wifi,
      label: 'Онлайн',
      color: AppColors.accent,
      background: AppColors.accentSoft,
    ),
    (LinkState.connected, false) => const StatusPill(
      icon: Icons.wifi_off,
      label: 'Офлайн',
      color: AppColors.red,
      background: AppColors.redSoft,
    ),
    (LinkState.failed || LinkState.disconnected, _) => const StatusPill(
      icon: Icons.cloud_off_outlined,
      label: 'Сервер холбогдсонгүй',
      color: AppColors.red,
      background: AppColors.redSoft,
    ),
    _ => const StatusPill(
      icon: Icons.sync,
      label: 'Холбогдож байна…',
      color: AppColors.muted,
      background: AppColors.background,
    ),
  };
}

/// "15 мин ▾": how long the next remote start runs.
class _RunTimeButton extends StatelessWidget {
  const _RunTimeButton({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<int>(
      tooltip: 'Ажиллах хугацаа',
      initialValue: state.runtimeMinutes,
      onSelected: (m) => state.update(() => state.runtimeMinutes = m),
      itemBuilder: (_) => [
        for (final m in [5, 10, 15, 20, 30])
          PopupMenuItem(value: m, child: Text('$m минут')),
      ],
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 5, 6, 5),
        decoration: BoxDecoration(
          color: AppColors.accentSoft,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.timer_outlined, size: 15, color: AppColors.accent),
            const SizedBox(width: 4),
            Text(
              '${state.runtimeMinutes} мин',
              style: const TextStyle(
                color: AppColors.accent,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Icon(
              Icons.arrow_drop_down,
              size: 18,
              color: AppColors.accent,
            ),
          ],
        ),
      ),
    );
  }
}

/// Lock/unlock button: wide rounded pill, highlighted for the current state.
class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.busy = false,
  });

  /// Waiting for the car to confirm the button press.
  final bool busy;
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.accent : AppColors.text;
    return AnimatedContainer(
      duration: kFast,
      decoration: BoxDecoration(
        color: selected ? AppColors.accentSoft : AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: selected ? AppColors.accent : Colors.transparent,
          width: 1.5,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            HapticFeedback.lightImpact();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                busy
                    ? SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: fg,
                        ),
                      )
                    : Icon(icon, color: fg, size: 20),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(color: fg, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Engine state circle with the remaining run time as a ring.
class _EngineDial extends StatelessWidget {
  const _EngineDial({
    required this.size,
    required this.vehicle,
    this.hold = 0,
    this.busy = false,
  });
  final double size;
  final Vehicle vehicle;
  final double hold;

  /// Waiting for the car's reply: the ring spins.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final v = vehicle;
    final holding = hold > 0;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedContainer(
            duration: kFast,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.dark,
              boxShadow: [
                v.engineOn
                    ? BoxShadow(
                        color: AppColors.accent.withValues(alpha: 0.4),
                        blurRadius: 30,
                      )
                    : const BoxShadow(
                        color: Color(0x2916181B),
                        blurRadius: 18,
                        offset: Offset(0, 8),
                      ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(4),
            child: CircularProgressIndicator(
              value: busy
                  ? null
                  : holding
                  ? hold
                  : (v.engineOn ? v.engineFractionLeft : 0),
              strokeWidth: 5,
              strokeCap: StrokeCap.round,
              color: holding && v.engineOn ? AppColors.red : AppColors.accent,
              backgroundColor: Colors.white10,
            ),
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.power_settings_new,
                size: size * 0.3,
                color: v.engineOn ? AppColors.accent : Colors.white,
              ),
              if (v.engineOn && !v.runsByHand)
                Text(
                  formatCountdown(v.engineRemaining),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Power button that must be held for two seconds; the ring fills while held.
class HoldToStartButton extends StatefulWidget {
  const HoldToStartButton({
    super.key,
    required this.size,
    required this.vehicle,
    required this.onComplete,
    this.busy = false,
  });
  final double size;
  final Vehicle vehicle;
  final VoidCallback onComplete;
  final bool busy;

  @override
  State<HoldToStartButton> createState() => _HoldToStartButtonState();
}

class _HoldToStartButtonState extends State<HoldToStartButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _hold =
      AnimationController(vsync: this, duration: _holdDuration)
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed) {
            widget.onComplete();
            _hold.reset();
          }
        });

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  void _release() {
    if (_hold.isAnimating) {
      _hold.animateBack(0, duration: const Duration(milliseconds: 200));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) {
        if (widget.busy) return;
        HapticFeedback.selectionClick();
        _hold.forward(from: _hold.value);
      },
      onPointerUp: (_) => _release(),
      onPointerCancel: (_) => _release(),
      child: AnimatedBuilder(
        animation: _hold,
        builder: (_, _) => Transform.scale(
          scale: 1 - _hold.value * 0.05,
          child: _EngineDial(
            size: widget.size,
            vehicle: widget.vehicle,
            hold: _hold.value,
            busy: widget.busy,
          ),
        ),
      ),
    );
  }
}

/// Greys out and blocks [child] while [off].
class _Off extends StatelessWidget {
  const _Off({required this.off, required this.child});
  final bool off;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: off,
    child: AnimatedOpacity(
      duration: kFast,
      opacity: off ? 0.35 : 1,
      child: child,
    ),
  );
}
