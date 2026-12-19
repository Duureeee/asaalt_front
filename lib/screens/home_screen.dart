import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app_state.dart';
import '../car_link/car_link.dart';
import '../commands.dart';
import '../shell.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/slide_to_act.dart';
import 'account_screen.dart';
import 'control_screen.dart';
import 'home_edit_screen.dart';
import 'schedules_screen.dart';
import 'service_mode_screen.dart';
import 'sharing_screen.dart';
import 'vehicles_screen.dart';

/// Home cards the user can still show, hide and reorder ("Нүүрийг засах").
/// Battery, inside temperature, doors and the next start are always in the
/// status grid at the top; the driving and system cards are gone.
const kEditableHomeSections = {HomeSection.location, HomeSection.drivers};

/// "04 Home": the car at a glance, slide to start, quick actions.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final v = state.vehicle;
    final run = CommandRunner(
      context,
      (msg, icon) => showToast(context, msg, icon: icon),
    );
    final extra = state.visibleSections
        .where(kEditableHomeSections.contains)
        .toList();
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.accent,
          onRefresh: () async {
            await Future<void>.delayed(const Duration(milliseconds: 600));
            state.refresh();
          },
          child: Ticker(
            active: v.engineOn,
            builder: (_) => ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                _Header(state: state, vehicle: v),
                if (v.alarming)
                  _Banner(
                    icon: LucideIcons.siren,
                    text: 'ДОХИОЛОЛ: ${alarmCauseText(v.alarmCause)}',
                    color: Colors.white,
                    background: AppColors.red,
                    action: 'Унтраах',
                    onAction: () => run.setArmed(v, false),
                  ),
                // Its Settings row is gone, so this is the way back out.
                if (state.serviceModeActive)
                  _Banner(
                    icon: LucideIcons.wrench,
                    text: 'Засварын горим идэвхтэй — алсын асаалт хаалттай',
                    color: AppColors.amber,
                    background: AppColors.amberSoft,
                    action: 'Унтраах',
                    onAction: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const ServiceModeScreen(),
                      ),
                    ),
                  ),
                if (v.simBalance < 1000)
                  _Banner(
                    icon: LucideIcons.cardSim,
                    text:
                        'Төхөөрөмжийн SIM үлдэгдэл бага: ${thousands(v.simBalance)}₮',
                    color: AppColors.red,
                    background: AppColors.redSoft,
                    action: 'Цэнэглэх',
                    onAction: () => showToast(context, 'Төлбөр тун удахгүй'),
                  ),
                FadeInUp(
                  child: _HeroCard(state: state, vehicle: v, run: run),
                ),
                FadeInUp(
                  order: 1,
                  child: _QuickActions(state: state, vehicle: v, run: run),
                ),
                FadeInUp(
                  order: 2,
                  child: _StatusGrid(state: state, vehicle: v),
                ),
                if (v.alarmKnown)
                  FadeInUp(order: 3, child: AlarmSwitchCard(vehicle: v)),
                FadeInUp(order: 4, child: _NextStartCard(state: state)),
                for (final (i, s) in extra.indexed)
                  FadeInUp(
                    key: ValueKey(s),
                    order: i + 5,
                    child: _section(context, state, s),
                  ),
                Center(
                  child: TextButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const HomeEditScreen()),
                    ),
                    icon: const Icon(LucideIcons.slidersHorizontal, size: 16),
                    label: const Text('Нүүрийг засах'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _section(BuildContext context, AppState state, HomeSection s) {
    final v = state.vehicle;
    switch (s) {
      case HomeSection.location:
        final meters = const Distance().as(
          LengthUnit.Meter,
          state.phoneLocation,
          v.location,
        );
        return SectionCard(
          title: s.label,
          icon: LucideIcons.mapPin,
          stamp: v.updatedAt,
          child: GestureDetector(
            onTap: () => ShellTabs.of(context).select(AppTab.track),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    height: 140,
                    child: AbsorbPointer(
                      child: VehicleMap(key: ValueKey(v.id), vehicle: v),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        v.address,
                        maxLines: 2,
                        style: const TextStyle(fontSize: 13.5),
                      ),
                    ),
                    StatusPill(
                      icon: LucideIcons.navigation,
                      label: 'Танаас ${state.distance(meters)}',
                      color: AppColors.blue,
                      textColor: AppColors.text,
                      background: AppColors.dark,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      case HomeSection.drivers:
        return SectionCard(
          title: s.label,
          icon: LucideIcons.users,
          action: GestureDetector(
            onTap: () => Navigator.of(
              context,
              rootNavigator: true,
            ).push(MaterialPageRoute(builder: (_) => const SharingScreen())),
            child: const Text(
              'БҮГДИЙГ ХАРАХ',
              style: TextStyle(
                color: AppColors.accent,
                fontWeight: FontWeight.w700,
                fontSize: 11,
                letterSpacing: 0.8,
              ),
            ),
          ),
          child: SizedBox(
            height: 74,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final d in state.drivers)
                  _DriverChip(
                    avatar: PersonAvatar(driver: d, size: 48),
                    label: d.isMe ? 'Та' : d.name.split(' ').first,
                  ),
                _DriverChip(
                  avatar: InkResponse(
                    onTap: () => showAddDriverSheet(context),
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.dark,
                        border: Border.all(color: AppColors.stroke),
                      ),
                      child: const Icon(
                        LucideIcons.plus,
                        color: AppColors.muted,
                        size: 20,
                      ),
                    ),
                  ),
                  label: 'Нэмэх',
                ),
              ],
            ),
          ),
        );
      case HomeSection.battery:
      case HomeSection.temperature:
      case HomeSection.schedule:
      case HomeSection.status:
      case HomeSection.driving:
      case HomeSection.system:
        return const SizedBox.shrink();
    }
  }
}

/// "Prius ⌄ / Төхөөрөмж 8831 · Улаанбаатар", bell and avatar.
class _Header extends StatelessWidget {
  const _Header({required this.state, required this.vehicle});
  final AppState state;
  final Vehicle vehicle;

  @override
  Widget build(BuildContext context) {
    final v = vehicle;
    final city = state.profile.city;
    final sub = [
      v.deviceId != null ? 'Төхөөрөмж ${v.deviceId}' : v.subtitle,
      if (city.isNotEmpty) city,
    ].join(' · ');
    final dayAgo = DateTime.now().subtract(const Duration(days: 1));
    final newAlerts = state.events.any(
      (e) => e.isAlert && e.time.isAfter(dayAgo),
    );
    final me = state.drivers.where((d) => d.isMe).firstOrNull;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 16, 14),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const VehiclesScreen(pickOnly: true),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          v.name,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.h2.copyWith(fontSize: 21),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        LucideIcons.chevronDown,
                        size: 18,
                        color: AppColors.muted,
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
          CircleIconButton(
            icon: LucideIcons.bell,
            tooltip: 'Сэрэмжлүүлэг',
            badge: newAlerts,
            onTap: () => ShellTabs.of(context).select(AppTab.activity),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: () => Navigator.of(
              context,
              rootNavigator: true,
            ).push(MaterialPageRoute(builder: (_) => const AccountScreen())),
            child: me != null
                ? PersonAvatar(driver: me, size: 40)
                : CircleAvatar(
                    radius: 20,
                    backgroundColor: AppColors.violet,
                    child: Text(
                      state.profile.firstName.characters.firstOrNull ?? '?',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// The big card: car photo, status headline and slide-to-start.
class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.state,
    required this.vehicle,
    required this.run,
  });
  final AppState state;
  final Vehicle vehicle;
  final CommandRunner run;

  @override
  Widget build(BuildContext context) {
    final v = vehicle;
    final open = [
      if (v.doorsKnown && v.doorsOpen) 'Хаалга',
      if (v.trunkOpen) 'Тээш',
      if (v.hoodOpen) 'Капот',
    ];
    final protectedNow = state.isRealCar(v)
        ? v.alarmKnown && v.armed
        : v.locked;
    final showGuard = !state.isLinked(v) || v.alarmKnown;
    final (title, titleColor) = v.alarming
        ? ('Дохиолол!', AppColors.red)
        : v.engineOn
        ? (
            v.engineEndsAt == null
                ? 'Асаалттай'
                : 'Асаалттай · ${formatCountdown(v.engineRemaining)}',
            AppColors.accent,
          )
        : open.isNotEmpty
        ? ('${open.join(', ')} онгорхой', AppColors.amber)
        : ('Бүгд хэвийн', AppColors.text);
    final guard = [
      if (!state.isRealCar(v)) v.locked ? 'Түгжээтэй' : 'Түгжээгүй',
      if (showGuard) protectedNow ? 'Хамгаалалттай' : 'Хамгаалалтгүй',
    ];
    final guardColor = protectedNow ? AppColors.green : AppColors.amber;
    final busy =
        v.starting ||
        v.stopping ||
        v.sending == CarCommand.start ||
        v.sending == CarCommand.stop;
    final blocked = state.controlBlockReason(v);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.stroke),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF1B2430), Color(0xFF10151C)],
            ),
          ),
          child: Stack(
            children: [
              Positioned.fill(child: _HeroPhoto(vehicle: v)),
              // Darken the left side so the text stays readable.
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [Color(0xEE0A0D12), Color(0x330A0D12)],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        connectionPill(state, v) ??
                            StatusPill(
                              icon: LucideIcons.carFront,
                              label: v.plate.isEmpty ? v.model : v.plate,
                              color: AppColors.muted,
                              textColor: AppColors.text,
                              background: const Color(0x99141A21),
                            ),
                        StatusPill(
                          icon: LucideIcons.thermometer,
                          label: 'Дотор ${state.temp(v.insideTemp)}',
                          color: AppColors.blue,
                          textColor: AppColors.text,
                          background: const Color(0x99141A21),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    AnimatedSwitcher(
                      duration: kFast,
                      child: Text(
                        title,
                        key: ValueKey(title),
                        maxLines: 2,
                        style: AppText.h1.copyWith(
                          color: titleColor,
                          fontSize: 27,
                        ),
                      ),
                    ),
                    if (guard.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            protectedNow
                                ? LucideIcons.lock
                                : LucideIcons.lockOpen,
                            size: 13,
                            color: guardColor,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            guard.join(' · '),
                            style: TextStyle(
                              color: guardColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 22),
                    if (blocked != null)
                      _BlockedNote(text: blocked)
                    else if (busy)
                      SizedBox(
                        height: 56,
                        child: Center(
                          child: Text(
                            v.starting
                                ? 'Машин асааж байна…'
                                : v.stopping
                                ? 'Машин унтарч байна…'
                                : 'Команд илгээж байна…',
                            style: const TextStyle(
                              color: AppColors.accent,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      )
                    else
                      SlideToAct(
                        key: ValueKey(v.engineOn),
                        height: 56,
                        label: v.engineOn
                            ? 'Гулсуулж унтраах'
                            : 'Гулсуулж асаах',
                        icon: v.engineOn
                            ? LucideIcons.powerOff
                            : LucideIcons.power,
                        color: v.engineOn ? AppColors.red : AppColors.accent,
                        onSubmit: () => run.toggleEngine(v),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The user's own photo of the car, or the default car picture.
class _HeroPhoto extends StatelessWidget {
  const _HeroPhoto({required this.vehicle});
  final Vehicle vehicle;

  @override
  Widget build(BuildContext context) {
    final photo = vehicle.photo;
    if (photo != null) return Image.memory(photo, fit: BoxFit.cover);
    return Align(
      alignment: const Alignment(1.25, -0.35),
      child: FractionallySizedBox(
        widthFactor: 0.62,
        child: Opacity(
          opacity: 0.55,
          child: RotatedBox(
            quarterTurns: 1,
            child: Image.asset('assets/car_top.png', fit: BoxFit.contain),
          ),
        ),
      ),
    );
  }
}

class _BlockedNote extends StatelessWidget {
  const _BlockedNote({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.redSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.unlink, color: AppColors.red, size: 18),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }
}

/// Түгжих · Тайлах · Дуут дохио · Байршил.
class _QuickActions extends StatelessWidget {
  const _QuickActions({
    required this.state,
    required this.vehicle,
    required this.run,
  });
  final AppState state;
  final Vehicle vehicle;
  final CommandRunner run;

  @override
  Widget build(BuildContext context) {
    final v = vehicle;
    final off = state.controlBlockReason(v) != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
      child: Opacity(
        opacity: off ? 0.4 : 1,
        child: IgnorePointer(
          ignoring: off,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              QuickAction(
                icon: LucideIcons.lock,
                label: 'Түгжих',
                busy: v.sending == CarCommand.lock,
                onTap: () => run.setLocked(v, true),
              ),
              QuickAction(
                icon: LucideIcons.lockOpen,
                label: 'Тайлах',
                busy: v.sending == CarCommand.unlock,
                onTap: () => run.setLocked(v, false),
              ),
              QuickAction(
                icon: LucideIcons.volume2,
                label: 'Дуут дохио',
                onTap: () => run.siren(v),
              ),
              QuickAction(
                icon: LucideIcons.mapPin,
                label: 'Байршил',
                onTap: () => ShellTabs.of(context).select(AppTab.track),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Хөдөлгүүр · Аккумулятор · Хаалга · Дотор.
class _StatusGrid extends StatelessWidget {
  const _StatusGrid({required this.state, required this.vehicle});
  final AppState state;
  final Vehicle vehicle;

  @override
  Widget build(BuildContext context) {
    final v = vehicle;
    final lastStart = state.events
        .where(
          (e) =>
              e.vehicle == v &&
              (e.type == EventType.start || e.type == EventType.manualStart),
        )
        .fold<DateTime?>(
          null,
          (t, e) => t == null || e.time.isAfter(t) ? e.time : t,
        );
    final (health, healthColor) = v.battery >= 12.4
        ? ('Сайн', AppColors.green)
        : v.battery >= 12.0
        ? ('Анхаарах', AppColors.amber)
        : ('Сул', AppColors.red);
    String door(bool open) => open ? 'онгорхой' : 'хаалттай';
    final bodyOpen = v.hoodOpen || v.trunkOpen;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  label: 'Хөдөлгүүр',
                  icon: LucideIcons.carFront,
                  value: v.engineOn ? 'Асаалттай' : 'Унтарсан',
                  valueColor: v.engineOn ? AppColors.accent : null,
                  sub: v.engineOn && v.engineEndsAt != null
                      ? '${formatCountdown(v.engineRemaining)} үлдсэн'
                      : lastStart != null
                      ? 'Сүүлд ${two(lastStart.hour)}:${two(lastStart.minute)}-д'
                      : v.subtitle,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatTile(
                  label: 'Аккумулятор',
                  icon: LucideIcons.batteryMedium,
                  iconColor: healthColor,
                  value: '${v.battery.toStringAsFixed(1)} V',
                  sub: health,
                  subColor: healthColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  label: 'Хаалга',
                  icon: v.doorsKnown && v.doorsOpen
                      ? LucideIcons.doorOpen
                      : LucideIcons.doorClosed,
                  value: !v.doorsKnown
                      ? (state.isRealCar(v)
                            ? '—'
                            : v.locked
                            ? 'Түгжээтэй'
                            : 'Түгжээгүй')
                      : v.doorsOpen
                      ? 'Онгорхой'
                      : 'Хаалттай',
                  valueColor: v.doorsKnown && v.doorsOpen
                      ? AppColors.red
                      : null,
                  sub: v.hoodOpen == v.trunkOpen
                      ? 'Капот, тээш ${door(v.hoodOpen)}'
                      : 'Капот ${door(v.hoodOpen)}, тээш ${door(v.trunkOpen)}',
                  subColor: bodyOpen ? AppColors.amber : null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatTile(
                  label: 'Дотор',
                  icon: LucideIcons.thermometer,
                  iconColor: AppColors.blue,
                  value: state.temp(v.insideTemp),
                  valueColor: AppColors.blue,
                  sub: 'Машины доторх',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.icon,
    required this.value,
    required this.sub,
    this.iconColor = AppColors.muted,
    this.valueColor,
    this.subColor,
  });
  final String label;
  final IconData icon;
  final Color iconColor;
  final String value;
  final Color? valueColor;
  final String sub;
  final Color? subColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 11.5,
                  ),
                ),
              ),
              Icon(icon, size: 15, color: iconColor),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: valueColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: subColor ?? AppColors.muted,
              fontSize: 11.5,
              fontWeight: subColor != null ? FontWeight.w600 : null,
            ),
          ),
        ],
      ),
    );
  }
}

const _weekdayNames = [
  'Даваа',
  'Мягмар',
  'Лхагва',
  'Пүрэв',
  'Баасан',
  'Бямба',
  'Ням',
];

/// When the next scheduled start happens, if any.
(DateTime, StartSchedule)? nextScheduledStart(List<StartSchedule> list) {
  final now = DateTime.now();
  (DateTime, StartSchedule)? best;
  for (final s in list) {
    if (!s.enabled || s.days.isEmpty) continue;
    for (var d = 0; d < 8; d++) {
      final at = DateTime(
        now.year,
        now.month,
        now.day + d,
        s.time.hour,
        s.time.minute,
      );
      if (!s.days.contains(at.weekday) || !at.isAfter(now)) continue;
      if (best == null || at.isBefore(best.$1)) best = (at, s);
      break;
    }
  }
  return best;
}

/// "Маргааш 07:30" / "Өнөөдөр 17:45" / "Баасан 07:30".
String describeStartDay(DateTime at) {
  final now = DateTime.now();
  final days = DateTime(
    at.year,
    at.month,
    at.day,
  ).difference(DateTime(now.year, now.month, now.day)).inDays;
  final day = switch (days) {
    0 => 'Өнөөдөр',
    1 => 'Маргааш',
    _ => _weekdayNames[at.weekday - 1],
  };
  return '$day ${two(at.hour)}:${two(at.minute)}';
}

class _NextStartCard extends StatelessWidget {
  const _NextStartCard({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final next = nextScheduledStart(state.schedules);
    return InfoRowCard(
      icon: LucideIcons.calendarClock,
      label: 'Дараагийн асаалт',
      value: next != null
          ? '${describeStartDay(next.$1)} · ${next.$2.minutes} мин'
          : state.coldStart
          ? 'Хүйтэнд автоматаар · ${state.temp(state.coldStartThreshold)}'
          : 'Хуваарь алга',
      onTap: () =>
          Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const SchedulesScreen())),
    );
  }
}

/// Arm / disarm switch for the car alarm (PROTOCOL.md item 16).
class AlarmSwitchCard extends StatelessWidget {
  const AlarmSwitchCard({super.key, required this.vehicle});
  final Vehicle vehicle;

  @override
  Widget build(BuildContext context) {
    final v = vehicle;
    final busy = v.sending == CarCommand.arm || v.sending == CarCommand.disarm;
    final run = CommandRunner(
      context,
      (msg, icon) => showToast(context, msg, icon: icon),
    );
    final color = v.alarming
        ? AppColors.red
        : v.armed
        ? AppColors.green
        : AppColors.muted;
    return InfoRowCard(
      icon: v.armed ? LucideIcons.shieldCheck : LucideIcons.shieldOff,
      iconColor: color,
      iconBackground: v.alarming
          ? AppColors.redSoft
          : v.armed
          ? AppColors.greenSoft
          : AppColors.dark,
      label: 'Дохиолол',
      value: v.alarming
          ? 'Ажиллаж байна!'
          : v.armed
          ? 'Хамгаалалтад байна'
          : 'Хамгаалалтгүй',
      trailing: busy
          ? const Padding(
              padding: EdgeInsets.all(12),
              child: SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          : Switch(value: v.armed, onChanged: (arm) => run.setArmed(v, arm)),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.icon,
    required this.text,
    required this.color,
    required this.background,
    this.action,
    this.onAction,
  });
  final IconData icon;
  final String text;
  final Color color;
  final Color background;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: background,
      borderColor: color.withValues(alpha: 0.25),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
          if (action != null)
            TextButton(
              onPressed: onAction,
              child: Text(action!, style: TextStyle(color: color)),
            ),
        ],
      ),
    );
  }
}

class _DriverChip extends StatelessWidget {
  const _DriverChip({required this.avatar, required this.label});
  final Widget avatar;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 16),
      child: Column(
        children: [
          avatar,
          const SizedBox(height: 6),
          Text(label, style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }
}

/// App name in pushed screens' app bars.
class AppTitle extends StatelessWidget {
  const AppTitle({super.key});

  @override
  Widget build(BuildContext context) {
    return const Text(
      'Асаалт',
      style: TextStyle(
        color: AppColors.accent,
        fontWeight: FontWeight.w800,
        fontSize: 20,
      ),
    );
  }
}

class SwitchVehicleButton extends StatelessWidget {
  const SwitchVehicleButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(LucideIcons.arrowLeftRight, size: 20),
      tooltip: 'Машин солих',
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const VehiclesScreen(pickOnly: true)),
      ),
    );
  }
}
