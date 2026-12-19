import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Temporarily hands the car to an installer/mechanic: remote start is
/// disabled until the mode is turned off or expires.
class ServiceModeScreen extends StatelessWidget {
  const ServiceModeScreen({super.key});

  static const _durations = [1, 4, 24, 72];

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final until = state.serviceModeUntil;
    final active = state.serviceModeActive;

    return Scaffold(
      appBar: AppBar(title: const Text('Засварын горим')),
      body: ListView(
        padding: const EdgeInsets.only(top: 12, bottom: 24),
        children: [
          if (active)
            AppCard(
              color: AppColors.amberSoft,
              child: Row(
                children: [
                  const TileIcon(
                    Icons.build_circle,
                    color: AppColors.amber,
                    background: Colors.white,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Идэвхтэй',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '${formatStamp(until!)} хүртэл',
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
            ),
          const AppCard(
            child: Row(
              children: [
                Icon(Icons.info_outline, color: AppColors.muted),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Машинаа засварын газар, угаалга эсвэл суурилуулагчид '
                    'өгөхдөө энэ горимыг асаана уу. Идэвхтэй үед алсын асаалт '
                    'хаагдаж, дохиоллын мэдэгдэл илгээхгүй.',
                    style: TextStyle(fontSize: 13, height: 1.45),
                  ),
                ),
              ],
            ),
          ),
          const GroupLabel('ХУГАЦАА СОНГОХ'),
          GroupCard(
            children: [
              for (final h in _durations)
                NavTile(
                  icon: Icons.timelapse,
                  title: h < 24 ? '$h цаг' : '${h ~/ 24} өдөр',
                  onTap: () {
                    state.update(() {
                      state.serviceMode = true;
                      state.serviceModeUntil = DateTime.now().add(
                        Duration(hours: h),
                      );
                    });
                    showToast(
                      context,
                      'Засварын горим асаалаа',
                      icon: Icons.build_circle,
                    );
                  },
                ),
            ],
          ),
          if (active) ...[
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.dark,
                  ),
                  onPressed: () {
                    state.update(() {
                      state.serviceMode = false;
                      state.serviceModeUntil = null;
                    });
                    showToast(context, 'Засварын горим унтарлаа');
                  },
                  icon: const Icon(Icons.power_settings_new),
                  label: const Text('Горимыг унтраах'),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
