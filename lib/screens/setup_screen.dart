import 'package:flutter/material.dart';

import '../app_state.dart';
import '../shell.dart';
import '../widgets/common.dart';
import 'alerts_screen.dart';
import 'home_screen.dart';
import 'schedules_screen.dart';
import 'service_mode_screen.dart';
import 'system_settings_screen.dart';
import 'vehicles_screen.dart';

class SetupScreen extends StatelessWidget {
  const SetupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final v = state.vehicle;
    void open(Widget screen) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

    return Scaffold(
      appBar: AppBar(
        leading: const MenuButton(),
        title: const Text('Тохируулга'),
        actions: const [SwitchVehicleButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.only(top: 4, bottom: 24),
        children: [
          AppCard(
            onTap: () => open(VehicleInfoScreen(vehicle: v)),
            child: Row(
              children: [
                VehicleAvatar(vehicle: v, size: 56),
                const SizedBox(width: 14),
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
                      Text(v.subtitle),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
          const GroupLabel('МАШИН'),
          GroupCard(
            children: [
              NavTile(
                icon: Icons.directions_car_outlined,
                title: 'Машины мэдээлэл',
                subtitle: 'Машинууд, профайл, зураг',
                onTap: () => open(const VehiclesScreen()),
              ),
              NavTile(
                icon: Icons.schedule,
                title: 'Хуваарьт асаалт',
                subtitle: 'Цагийн хуваарь, хүйтэнд асаах',
                onTap: () => open(const SchedulesScreen()),
              ),
              NavTile(
                icon: Icons.notifications_outlined,
                title: 'Сэрэмжлүүлэг',
                subtitle: 'Мэдэгдлээ тохируулах',
                onTap: () => open(const AlertsScreen()),
              ),
            ],
          ),
          const GroupLabel('СИСТЕМ'),
          GroupCard(
            children: [
              NavTile(
                icon: Icons.tune,
                title: 'Системийн тохиргоо',
                subtitle: 'Алсын асаалт, дохиолол, хамгаалалт',
                onTap: () => open(const SystemSettingsScreen()),
              ),
              NavTile(
                icon: Icons.build_outlined,
                title: 'Засварын горим',
                subtitle: state.serviceModeActive
                    ? 'Идэвхтэй'
                    : 'Засварчинд түр эрх олгох',
                onTap: () => open(const ServiceModeScreen()),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
