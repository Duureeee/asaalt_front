import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../app_state.dart';
import '../car_link/car_link.dart';
import '../commands.dart';
import '../shell.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'home_edit_screen.dart';
import 'schedules_screen.dart';
import 'sharing_screen.dart';
import 'vehicles_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final v = state.vehicle;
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
          children: [
            if (state.serviceModeActive)
              const _Banner(
                icon: Icons.build_circle_outlined,
                text: 'Засварын горим идэвхтэй — алсын асаалт хаалттай',
                color: AppColors.amber,
                background: AppColors.amberSoft,
              ),
            if (v.simBalance < 1000)
              _Banner(
                icon: Icons.sim_card_alert_outlined,
                text:
                    'Төхөөрөмжийн SIM үлдэгдэл бага: ${thousands(v.simBalance)}₮',
                color: AppColors.red,
                background: AppColors.redSoft,
                action: 'Цэнэглэх',
                onAction: () => showToast(context, 'Төлбөр тун удахгүй'),
              ),
            if (v.alarming)
              _Banner(
                icon: Icons.notifications_active,
                text: 'ДОХИОЛОЛ: ${alarmCauseText(v.alarmCause)}',
                color: Colors.white,
                background: AppColors.red,
                action: 'Унтраах',
                onAction: () => CommandRunner(
                  context,
                  (msg, icon) => showToast(context, msg, icon: icon),
                ).setArmed(v, false),
              ),
            if (v.alarmKnown) AlarmSwitchCard(vehicle: v),
            if (v.doorsKnown && v.doorsOpen)
              _Banner(
                icon: Icons.sensor_door_outlined,
                text: 'Машины хаалга онгорхой байна',
                color: AppColors.red,
                background: AppColors.redSoft,
              ),
            for (final (i, s) in state.visibleSections.indexed)
              FadeInUp(
                key: ValueKey(s),
                order: i + 1,
                child: _section(context, state, s),
              ),
            Center(
              child: TextButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const HomeEditScreen()),
                ),
                icon: const Icon(Icons.tune, size: 18),
                label: const Text('Нүүрийг засах'),
                style: TextButton.styleFrom(foregroundColor: AppColors.muted),
              ),
            ),
          ],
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
          icon: Icons.place_outlined,
          stamp: v.updatedAt,
          child: GestureDetector(
            onTap: () => ShellTabs.of(context).select(1),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    height: 150,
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
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                    StatusPill(
                      icon: Icons.near_me_outlined,
                      label: state.distance(meters),
                      color: AppColors.blue,
                      background: AppColors.blueSoft,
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
          icon: Icons.group_outlined,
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
                fontSize: 12,
              ),
            ),
          ),
          child: SizedBox(
            height: 78,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final d in state.drivers)
                  _DriverChip(
                    avatar: PersonAvatar(driver: d, size: 50),
                    label: d.isMe ? 'Та' : d.name.split(' ').first,
                  ),
                _DriverChip(
                  avatar: InkResponse(
                    onTap: () => showAddDriverSheet(context),
                    child: Container(
                      width: 50,
                      height: 50,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.background,
                      ),
                      child: const Icon(Icons.add, color: AppColors.muted),
                    ),
                  ),
                  label: 'Нэмэх',
                ),
              ],
            ),
          ),
        );
      case HomeSection.battery:
        final (health, color) = v.battery >= 12.4
            ? ('Сайн', AppColors.accent)
            : v.battery >= 12.0
            ? ('Анхаарах', AppColors.amber)
            : ('Сул', AppColors.red);
        return SectionCard(
          title: s.label,
          icon: Icons.battery_charging_full,
          stamp: v.updatedAt,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    v.battery.toStringAsFixed(1),
                    style: const TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.w300,
                      height: 1,
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(left: 2, bottom: 3),
                    child: Text('V', style: TextStyle(fontSize: 15)),
                  ),
                  const Spacer(),
                  StatusPill(
                    icon: Icons.favorite_outline,
                    label: health,
                    color: color,
                    background: color.withValues(alpha: 0.12),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              BatteryBar(voltage: v.battery),
            ],
          ),
        );
      case HomeSection.temperature:
        return SectionCard(
          title: s.label,
          icon: Icons.thermostat_outlined,
          stamp: v.updatedAt,
          child: Row(
            children: [
              _TempTile(
                icon: Icons.airline_seat_recline_normal_outlined,
                label: 'Дотор',
                value: state.temp(v.insideTemp),
              ),
              const SizedBox(width: 8),
              _TempTile(
                icon: Icons.ac_unit,
                label: 'Гадна',
                value: state.temp(v.outsideTemp),
              ),
              const SizedBox(width: 8),
              _TempTile(
                icon: Icons.settings_input_component_outlined,
                label: 'Хөдөлгүүр',
                value: state.temp(v.engineTemp),
              ),
            ],
          ),
        );
      case HomeSection.schedule:
        final active = state.schedules.where((s) => s.enabled).toList();
        return SectionCard(
          title: s.label,
          icon: Icons.schedule,
          action: GestureDetector(
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const SchedulesScreen())),
            child: const Text(
              'ЗАСАХ',
              style: TextStyle(
                color: AppColors.accent,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
          child: active.isEmpty
              ? const Text(
                  'Идэвхтэй хуваарь алга',
                  style: TextStyle(color: AppColors.muted),
                )
              : Column(
                  children: [
                    for (final sc in active)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Text(
                              formatTimeOfDay(sc.time),
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                '${describeDays(sc.days)} · ${sc.minutes} мин',
                                style: const TextStyle(color: AppColors.muted),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (state.coldStart)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.ac_unit,
                              size: 16,
                              color: AppColors.blue,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${state.temp(state.coldStartThreshold)}-аас хүйтэн бол автоматаар',
                              style: const TextStyle(
                                color: AppColors.blue,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        );
      case HomeSection.status:
        String door(bool open) => open ? 'Онгорхой' : 'Хаалттай';
        Color? warn(bool open) => open ? AppColors.red : null;
        return SectionCard(
          title: s.label,
          icon: Icons.fact_check_outlined,
          stamp: v.updatedAt,
          child: Column(
            children: [
              ValueRow(
                label: 'Хөдөлгүүр',
                value: v.engineOn ? 'Асаалттай' : 'Унтарсан',
              ),
              // Unknown on a real car (it only gets the lock signal).
              if (!state.isRealCar(v))
                ValueRow(
                  label: 'Хаалга',
                  value: v.locked ? 'Түгжээтэй' : 'Түгжээгүй',
                  valueColor: v.locked ? null : AppColors.amber,
                ),
              if (v.doorsKnown)
                ValueRow(
                  label: 'Хаалганы төлөв',
                  value: door(v.doorsOpen),
                  valueColor: warn(v.doorsOpen),
                ),
              ValueRow(
                label: 'Тээш',
                value: door(v.trunkOpen),
                valueColor: warn(v.trunkOpen),
              ),
              ValueRow(
                label: 'Капот',
                value: door(v.hoodOpen),
                valueColor: warn(v.hoodOpen),
                showDivider: false,
              ),
            ],
          ),
        );
      case HomeSection.driving:
        return SectionCard(
          title: s.label,
          icon: Icons.speed,
          stamp: v.updatedAt,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                state.distanceValue(v.odometerKm),
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w300,
                  height: 1,
                ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  state.distanceUnit,
                  style: const TextStyle(color: AppColors.muted),
                ),
              ),
            ],
          ),
        );
      case HomeSection.system:
        final lowSim = v.simBalance < 1000;
        return SectionCard(
          title: s.label,
          icon: Icons.memory,
          stamp: v.updatedAt,
          child: Column(
            children: [
              ValueRow(label: 'Модуль', value: v.module),
              ValueRow(label: 'Програм хангамж', value: v.firmware),
              ValueRow(label: 'Сүлжээний хүч', value: v.signal),
              ValueRow(
                label: 'SIM үлдэгдэл',
                value: '${thousands(v.simBalance)}₮',
                valueColor: lowSim ? AppColors.red : null,
                showDivider: false,
              ),
            ],
          ),
        );
    }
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
        ? AppColors.accent
        : AppColors.muted;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: v.alarming
                  ? AppColors.redSoft
                  : v.armed
                  ? AppColors.accentSoft
                  : AppColors.background,
              shape: BoxShape.circle,
            ),
            child: Icon(
              v.armed ? Icons.shield : Icons.shield_outlined,
              color: color,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Дохиолол',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                ),
                Text(
                  v.alarming
                      ? 'Ажиллаж байна!'
                      : v.armed
                      ? 'Хамгаалалтад байна'
                      : 'Хамгаалалтгүй',
                  style: TextStyle(color: color, fontSize: 13),
                ),
              ],
            ),
          ),
          if (busy)
            const Padding(
              padding: EdgeInsets.all(14),
              child: SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            Switch(value: v.armed, onChanged: (arm) => run.setArmed(v, arm)),
        ],
      ),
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
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: color, fontWeight: FontWeight.w600),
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

class _TempTile extends StatelessWidget {
  const _TempTile({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Icon(icon, color: AppColors.muted, size: 20),
            const SizedBox(height: 6),
            Text(
              value,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            Text(
              label,
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ],
        ),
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
          Text(label, style: const TextStyle(fontSize: 13)),
        ],
      ),
    );
  }
}

/// Segmented voltage meter: red (weak) → amber → green (healthy).
class BatteryBar extends StatelessWidget {
  const BatteryBar({super.key, required this.voltage});
  final double voltage;

  static const _segments = 18;
  static const _min = 11.0, _max = 14.4;

  @override
  Widget build(BuildContext context) {
    final filled = (((voltage - _min) / (_max - _min)) * _segments)
        .round()
        .clamp(0, _segments);
    return Row(
      children: [
        for (var i = 0; i < _segments; i++)
          Expanded(
            child: AnimatedContainer(
              duration: kFast,
              height: 22,
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(
                color: i < filled
                    ? (i < 6
                          ? AppColors.red
                          : i < 10
                          ? AppColors.amber
                          : AppColors.accent)
                    : AppColors.background,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
      ],
    );
  }
}

class AppTitle extends StatelessWidget {
  const AppTitle({super.key});

  @override
  Widget build(BuildContext context) {
    return const Text(
      'asaaltv2',
      style: TextStyle(
        color: AppColors.accent,
        fontWeight: FontWeight.w800,
        fontSize: 20,
        letterSpacing: 0.5,
      ),
    );
  }
}

class SwitchVehicleButton extends StatelessWidget {
  const SwitchVehicleButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.swap_horiz),
      tooltip: 'Машин солих',
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const VehiclesScreen(pickOnly: true)),
      ),
    );
  }
}
