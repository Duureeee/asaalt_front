import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Remote start, alarm and anti-theft settings for the selected vehicle.
class SystemSettingsScreen extends StatelessWidget {
  const SystemSettingsScreen({super.key});

  Future<void> _choose<T>(
    BuildContext context, {
    required String title,
    required List<(T, String)> options,
    required T current,
    required ValueChanged<T> onSelected,
  }) async {
    final picked = await showModalBottomSheet<T>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            for (final (value, label) in options)
              ListTile(
                title: Text(label),
                trailing: value == current
                    ? const Icon(Icons.check_circle, color: AppColors.accent)
                    : null,
                onTap: () => Navigator.pop(ctx, value),
              ),
          ],
        ),
      ),
    );
    if (picked != null) onSelected(picked);
  }

  Future<void> _toggleImmobilizer(BuildContext context, AppState state) async {
    final v = state.vehicle;
    if (!v.immobilizer) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.gpp_maybe_outlined, color: AppColors.red),
          title: const Text('Хөдөлгүүр хориглох уу?'),
          content: const Text(
            'Дараагийн асаалтаас эхлэн машин асахгүй. Явж байгаа үед '
            'хөдөлгүүр унтрахгүй.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Болих'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.red),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Хориглох'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    state.update(() => v.immobilizer = !v.immobilizer);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final v = state.vehicle;
    const sensitivity = ['Бага', 'Дунд', 'Өндөр'];

    return Scaffold(
      appBar: AppBar(title: const Text('Системийн тохиргоо')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          const GroupLabel('АЛСЫН АСААЛТ'),
          GroupCard(
            children: [
              ValueTile(
                icon: Icons.timer_outlined,
                label: 'Ажиллах хугацаа',
                value: '${state.runtimeMinutes} мин',
                onTap: () => _choose<int>(
                  context,
                  title: 'Ажиллах хугацаа',
                  options: [
                    for (final m in [5, 10, 15, 20, 30]) (m, '$m минут'),
                  ],
                  current: state.runtimeMinutes,
                  onSelected: (m) =>
                      state.update(() => state.runtimeMinutes = m),
                ),
              ),
              ValueTile(
                icon: Icons.replay,
                label: 'Асаах оролдлого',
                value: '${state.startAttempts} удаа',
                onTap: () => _choose<int>(
                  context,
                  title: 'Асаах оролдлогын хязгаар',
                  options: [
                    for (final n in [1, 2, 3]) (n, '$n удаа'),
                  ],
                  current: state.startAttempts,
                  onSelected: (n) =>
                      state.update(() => state.startAttempts = n),
                ),
              ),
              ToggleTile(
                icon: Icons.battery_saver_outlined,
                title: 'Аккумуляторын хамгаалалт',
                subtitle: '11.8V-оос доош бол асаахгүй',
                value: state.batteryProtection,
                onChanged: (b) =>
                    state.update(() => state.batteryProtection = b),
              ),
            ],
          ),
          const GroupLabel('ДОХИОЛОЛ'),
          GroupCard(
            children: [
              ValueTile(
                icon: Icons.sensors,
                label: 'Мэдрэгчийн мэдрэмж',
                value: sensitivity[state.alarmSensitivity],
                onTap: () => _choose<int>(
                  context,
                  title: 'Мэдрэгчийн мэдрэмж',
                  options: [for (var i = 0; i < 3; i++) (i, sensitivity[i])],
                  current: state.alarmSensitivity,
                  onSelected: (i) =>
                      state.update(() => state.alarmSensitivity = i),
                ),
              ),
              ToggleTile(
                icon: Icons.campaign_outlined,
                title: 'Сирений дуу',
                subtitle: 'Дохиолол ажиллахад дуугарах',
                value: state.sirenSound,
                onChanged: (b) => state.update(() => state.sirenSound = b),
              ),
            ],
          ),
          const GroupLabel('ХУЛГАЙН ЭСРЭГ'),
          AppCard(
            color: v.immobilizer ? AppColors.redSoft : AppColors.card,
            onTap: () => _toggleImmobilizer(context, state),
            child: Row(
              children: [
                TileIcon(
                  Icons.gpp_maybe_outlined,
                  color: AppColors.red,
                  background: v.immobilizer ? Colors.white : AppColors.redSoft,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Хөдөлгүүр хориглох',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        v.immobilizer
                            ? 'Идэвхтэй — машин асахгүй'
                            : 'Хулгайд алдсан үед асаалтыг хаах',
                        style: TextStyle(
                          fontSize: 12,
                          color: v.immobilizer
                              ? AppColors.red
                              : AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: v.immobilizer,
                  activeTrackColor: AppColors.red,
                  onChanged: (_) => _toggleImmobilizer(context, state),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
