import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app_state.dart';
import '../car_link/car_link.dart';
import '../commands.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/slide_to_act.dart';

const _holdDuration = Duration(seconds: 2);

/// Run times offered on the controls ("10 мин · 15 мин · 20 мин · 30 мин").
const _runTimes = [10, 15, 20, 30];

/// "Удирдлага" tab, the app's start page: "05 Control — ready" while the
/// engine is off, "06 Control — running" while it runs.
class ControlScreen extends StatelessWidget {
  const ControlScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final v = state.vehicle;
    return Scaffold(
      body: Ticker(
        active: v.engineOn,
        builder: (_) => Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 470,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 400),
                layoutBuilder: (current, previous) => Stack(
                  fit: StackFit.expand,
                  children: [...previous, ?current],
                ),
                child: v.engineOn
                    ? const _RunningGlow(key: ValueKey('glow'))
                    : const _ReadyBackdrop(key: ValueKey('photo')),
              ),
            ),
            SafeArea(
              bottom: false,
              child: RefreshIndicator(
                color: AppColors.accent,
                onRefresh: () async {
                  await Future<void>.delayed(const Duration(milliseconds: 600));
                  state.refresh();
                },
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 24),
                  children: [
                    ScreenHeader(
                      title: 'Удирдлага',
                      trailing: v.engineOn
                          ? const StatusPill(
                              icon: LucideIcons.power,
                              dot: true,
                              label: 'Ажиллаж байна',
                              color: AppColors.accent,
                              background: AppColors.accentSoft,
                            )
                          : connectionPill(state, v),
                    ),
                    FadeInUp(child: ControlCard(vehicle: v)),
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

/// The ready-state photo (a street lamp in the snow in the design).
class _ReadyBackdrop extends StatelessWidget {
  const _ReadyBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (r) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.white, Colors.white, Colors.transparent],
        stops: [0, 0.55, 1],
      ).createShader(r),
      blendMode: BlendMode.dstIn,
      child: PhotoBackdrop(
        asset: 'assets/control.jpg',
        alignment: Alignment.topCenter,
        // Night sky with a warm street-lamp glow, until a photo is added.
        fallback: const Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF1B2533), Color(0xFF0A0D12)],
                ),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0.45, -0.55),
                  radius: 0.55,
                  colors: [Color(0x66FFB061), Color(0x14FF8A2A), Color(0x00FF8A2A)],
                  stops: [0, 0.45, 1],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Warm glow behind the countdown ring while the engine runs.
class _RunningGlow extends StatelessWidget {
  const _RunningGlow({super.key});

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, 0.05),
          radius: 0.75,
          colors: [Color(0x66FF7A1F), Color(0x1AFF7A1F), Color(0x000A0D12)],
          stops: [0, 0.5, 1],
        ),
      ),
    );
  }
}

/// Every control for [vehicle], for whichever state the engine is in.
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
    final busyText = v.starting
        ? 'Машин асааж байна…'
        : v.stopping
        ? 'Машин унтарч байна…'
        : v.sending == CarCommand.stop
        ? 'Унтраах команд илгээж байна…'
        : v.engineOn
        ? 'Хугацаа сунгаж байна…'
        : 'Асаах команд илгээж байна…';

    final warnings = [
      if (v.alarming)
        StatusPill(
          icon: LucideIcons.siren,
          label: 'Дохиолол: ${alarmCauseText(v.alarmCause)}',
          color: Colors.white,
          background: AppColors.red,
        ),
      if (open.isNotEmpty)
        StatusPill(
          icon: LucideIcons.triangleAlert,
          label: '${open.join(', ')} онгорхой',
          color: AppColors.red,
          background: AppColors.redSoft,
        ),
    ];

    final children = v.engineOn
        ? _running(context, state, v, run, busy, busyText)
        : _ready(context, state, v, run, busy, busyText, slide, blocked);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (warnings.isNotEmpty) ...[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: warnings,
            ),
            const SizedBox(height: 10),
          ],
          if (blocked != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.redSoft,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(
                    LucideIcons.unlink,
                    color: AppColors.red,
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(blocked, style: const TextStyle(fontSize: 13)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          ...children,
          if (state.needsSmsFallback(v))
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: TextButton.icon(
                onPressed: () => run.smsFallback(v),
                style: TextButton.styleFrom(foregroundColor: AppColors.blue),
                icon: const Icon(LucideIcons.messageSquare, size: 17),
                label: Text(v.engineOn ? 'SMS-ээр унтраах' : 'SMS-ээр асаах'),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _ready(
    BuildContext context,
    AppState state,
    Vehicle v,
    CommandRunner run,
    bool busy,
    String busyText,
    bool slide,
    String? blocked,
  ) {
    final protectedNow = state.isRealCar(v)
        ? v.alarmKnown && v.armed
        : v.locked;
    final healthy = v.battery >= 12.4;
    final times = {..._runTimes, state.runtimeMinutes}.toList()..sort();
    return [
      const SizedBox(height: 150),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        alignment: WrapAlignment.center,
        children: [
          if (!state.isLinked(v) || v.alarmKnown || !state.isRealCar(v))
            StatusPill(
              icon: protectedNow ? LucideIcons.lock : LucideIcons.lockOpen,
              label: state.isRealCar(v)
                  ? (protectedNow ? 'Хамгаалалттай' : 'Хамгаалалтгүй')
                  : (v.locked ? 'Түгжээтэй' : 'Түгжээгүй'),
              color: protectedNow ? AppColors.green : AppColors.amber,
              textColor: AppColors.text,
              background: const Color(0xCC141A21),
            ),
          StatusPill(
            icon: LucideIcons.batteryMedium,
            label: '${v.battery.toStringAsFixed(1)} V',
            color: healthy ? AppColors.green : AppColors.amber,
            textColor: AppColors.text,
            background: const Color(0xCC141A21),
          ),
          StatusPill(
            icon: LucideIcons.thermometer,
            label: state.temp(v.insideTemp),
            color: AppColors.blue,
            textColor: AppColors.text,
            background: const Color(0xCC141A21),
          ),
        ],
      ),
      const SizedBox(height: 26),
      Center(
        child: _Off(
          off: blocked != null,
          child: slide
              ? _PowerButton(size: 140, vehicle: v, busy: busy)
              : HoldToStartButton(
                  size: 140,
                  vehicle: v,
                  busy: busy,
                  onComplete: () => run.toggleEngine(v),
                ),
        ),
      ),
      const SizedBox(height: 16),
      SizedBox(
        height: 20,
        child: Center(
          child: Text(
            busy
                ? busyText
                : slide
                ? 'Асаахын тулд гулсуулна уу'
                : 'Асаахын тулд 2 секунд дарна уу',
            style: TextStyle(
              color: busy ? AppColors.accent : AppColors.muted,
              fontSize: 13,
              fontWeight: busy ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ),
      if (slide && blocked == null && !busy) ...[
        const SizedBox(height: 12),
        SlideToAct(
          dark: false,
          height: 56,
          label: 'Гулсуулж асаах',
          onSubmit: () => run.toggleEngine(v),
        ),
      ],
      const SizedBox(height: 16),
      Row(
        children: [
          for (final (i, m) in times.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: SoftButton(
                height: 40,
                label: '$m мин',
                selected: m == state.runtimeMinutes,
                onPressed: () => state.update(() => state.runtimeMinutes = m),
              ),
            ),
          ],
        ],
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: _Off(
              off: blocked != null,
              child: SoftButton(
                label: 'Түгжих',
                icon: LucideIcons.lock,
                busy: v.sending == CarCommand.lock,
                onPressed: () => run.setLocked(v, true),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _Off(
              off: blocked != null,
              child: SoftButton(
                label: 'Тайлах',
                icon: LucideIcons.lockOpen,
                busy: v.sending == CarCommand.unlock,
                onPressed: () => run.setLocked(v, false),
              ),
            ),
          ),
          const SizedBox(width: 10),
          // SMS works without internet, so it stays on when blocked.
          SizedBox(
            width: 52,
            child: Tooltip(
              message: 'SMS-ээр асаах',
              child: SoftButton(
                label: '',
                icon: LucideIcons.messageSquare,
                foreground: AppColors.muted,
                onPressed: () => run.smsFallback(v),
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      const Text(
        'Интернэт тасарвал SMS-ээр илгээнэ',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.muted, fontSize: 12),
      ),
    ];
  }

  List<Widget> _running(
    BuildContext context,
    AppState state,
    Vehicle v,
    CommandRunner run,
    bool busy,
    String busyText,
  ) {
    final started = v.engineStartedAt;
    final ends = v.engineEndsAt;
    final total = started != null && ends != null
        ? ends.difference(started).inMinutes
        : null;
    final protectedNow = state.isRealCar(v)
        ? v.alarmKnown && v.armed
        : v.locked;
    return [
      if (started != null)
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            '${two(started.hour)}:${two(started.minute)}-д асаасан',
            style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
          ),
        ),
      const SizedBox(height: 8),
      Center(
        child: _CountdownRing(
          size: 228,
          fraction: busy ? null : (v.runsByHand ? 1 : v.engineFractionLeft),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(LucideIcons.flame, color: AppColors.accent, size: 22),
              const SizedBox(height: 4),
              Text(
                v.runsByHand ? 'Асаалттай' : formatCountdown(v.engineRemaining),
                style: TextStyle(
                  fontSize: v.runsByHand ? 26 : 48,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                  height: 1.05,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                busy
                    ? busyText
                    : v.runsByHand
                    ? 'автоматаар унтрахгүй'
                    : total != null && total > 0
                    ? 'үлдсэн · $total минутаас'
                    : 'үлдсэн',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: busy ? AppColors.accent : AppColors.muted,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 26),
      AppCard(
        margin: EdgeInsets.zero,
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: IntrinsicHeight(
          child: Row(
            children: [
              _Stat(
                label: 'Дотор',
                value: state.temp(v.insideTemp),
                sub: 'Халааж байна',
                subColor: AppColors.accent,
              ),
              const VerticalDivider(width: 1),
              _Stat(
                label: 'Аккумулятор',
                value: '${v.battery.toStringAsFixed(1)} V',
                sub: 'Цэнэглэж байна',
                subColor: AppColors.green,
              ),
              const VerticalDivider(width: 1),
              _Stat(
                label: state.isRealCar(v) ? 'Дохиолол' : 'Хаалга',
                value: state.isRealCar(v)
                    ? (protectedNow ? 'Идэвхтэй' : 'Унтраастай')
                    : (v.locked ? 'Түгжээтэй' : 'Түгжээгүй'),
                sub: protectedNow ? 'Хамгаалалттай' : 'Хамгаалалтгүй',
                subColor: protectedNow ? null : AppColors.amber,
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            flex: 2,
            child: SoftButton(
              label: '5 мин',
              icon: LucideIcons.plus,
              busy: v.sending == CarCommand.start && !v.starting,
              onPressed: busy || v.runsByHand ? null : () => run.extend(v),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 3,
            child: SoftButton(
              label: 'Унтраах',
              icon: LucideIcons.power,
              color: AppColors.red,
              busy: v.stopping || v.sending == CarCommand.stop,
              onPressed: busy ? null : () => run.toggleEngine(v),
            ),
          ),
        ],
      ),
    ];
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    required this.sub,
    this.subColor,
  });
  final String label;
  final String value;
  final String sub;
  final Color? subColor;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(color: AppColors.muted, fontSize: 11.5),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: subColor ?? AppColors.muted,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Whether the real car module is reachable, or that this is demo data.
/// Null for cars without a module.
Widget? connectionPill(AppState state, Vehicle v) {
  if (v.deviceId == null) return null;
  final link = state.link;
  const glass = Color(0xCC141A21);
  if (link == null) {
    return const StatusPill(
      icon: LucideIcons.flaskConical,
      label: 'Демо горим',
      color: AppColors.muted,
      textColor: AppColors.text,
      background: glass,
    );
  }
  final online = state.isOnline(v);
  return switch ((link.state, online)) {
    (LinkState.connected, true) => const StatusPill(
      icon: LucideIcons.wifi,
      dot: true,
      label: 'Онлайн',
      color: AppColors.green,
      textColor: AppColors.text,
      background: glass,
    ),
    (LinkState.connected, false) => const StatusPill(
      icon: LucideIcons.wifiOff,
      dot: true,
      label: 'Офлайн',
      color: AppColors.red,
      textColor: AppColors.text,
      background: glass,
    ),
    (LinkState.failed || LinkState.disconnected, _) => const StatusPill(
      icon: LucideIcons.cloudOff,
      label: 'Сервер холбогдсонгүй',
      color: AppColors.red,
      background: AppColors.redSoft,
    ),
    _ => const StatusPill(
      icon: LucideIcons.refreshCw,
      label: 'Холбогдож байна…',
      color: AppColors.muted,
      textColor: AppColors.text,
      background: glass,
    ),
  };
}

/// Orange gradient ring showing how much of the run time is left.
/// [fraction] null: waiting for the car, the ring spins.
class _CountdownRing extends StatefulWidget {
  const _CountdownRing({
    required this.size,
    required this.fraction,
    required this.child,
  });
  final double size;
  final double? fraction;
  final Widget child;

  @override
  State<_CountdownRing> createState() => _CountdownRingState();
}

class _CountdownRingState extends State<_CountdownRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_CountdownRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (widget.fraction == null) {
      if (!_spin.isAnimating) _spin.repeat();
    } else {
      _spin.stop();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: widget.size,
      child: AnimatedBuilder(
        animation: _spin,
        builder: (_, child) => CustomPaint(
          painter: _RingPainter(
            fraction: widget.fraction ?? 0.25,
            rotation: widget.fraction == null ? _spin.value : 0,
          ),
          child: child,
        ),
        child: Padding(
          padding: EdgeInsets.all(widget.size * 0.12),
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.background,
              border: Border.all(color: AppColors.stroke),
            ),
            child: Center(child: widget.child),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.fraction, required this.rotation});
  final double fraction;
  final double rotation;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 12.0;
    final rect = Offset.zero & size;
    final arcRect = rect.deflate(stroke / 2 + 2);
    canvas.drawArc(
      arcRect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = const Color(0xFF1C232C),
    );
    final f = fraction.clamp(0.0, 1.0);
    if (f <= 0) return;
    final start = -math.pi / 2 + rotation * math.pi * 2;
    final sweep = math.pi * 2 * f;
    canvas.drawArc(
      arcRect,
      start,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          startAngle: 0,
          endAngle: math.pi * 2,
          transform: GradientRotation(start),
          colors: const [
            Color(0xFFFF6A10),
            Color(0xFFFFB25E),
            Color(0xFFFF6A10),
          ],
        ).createShader(arcRect),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fraction != fraction || old.rotation != rotation;
}

/// The round "АСААХ" power button; the ring fills while it is held.
class _PowerButton extends StatelessWidget {
  const _PowerButton({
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
    return SizedBox.square(
      dimension: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.accent.withValues(alpha: 0.55),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.accent.withValues(alpha: 0.18 + hold * 0.3),
                  blurRadius: 34,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(2),
            child: CircularProgressIndicator(
              value: busy ? null : hold,
              strokeWidth: 3,
              strokeCap: StrokeCap.round,
              color: AppColors.accent,
              backgroundColor: Colors.transparent,
            ),
          ),
          Padding(
            padding: EdgeInsets.all(size * 0.09),
            child: DecoratedBox(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF232B35), Color(0xFF12171E)],
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    LucideIcons.power,
                    size: size * 0.24,
                    color: AppColors.accent,
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'АСААХ',
                    style: TextStyle(
                      color: AppColors.accent,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2.5,
                    ),
                  ),
                ],
              ),
            ),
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
          child: _PowerButton(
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
