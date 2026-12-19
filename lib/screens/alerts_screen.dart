import 'package:flutter/material.dart';

import '../app_state.dart';
import '../widgets/common.dart';

class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});

  Future<void> _editInterval(BuildContext context, AppState state) async {
    final controller = TextEditingController(
      text: state.serviceIntervalKm.toString(),
    );
    final value = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Үйлчилгээний интервал'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(suffixText: state.distanceUnit),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Болих'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(ctx, int.tryParse(controller.text.trim())),
            child: const Text('Хадгалах'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value != null && value > 0) {
      state.update(() => state.serviceIntervalKm = value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Сэрэмжлүүлэг')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          const GroupLabel('АЮУЛГҮЙ БАЙДАЛ'),
          GroupCard(
            children: [
              ToggleTile(
                icon: Icons.notifications_active_outlined,
                title: 'Дохиоллын мэдэгдэл',
                subtitle: 'Дохиолол ажиллахад мэдэгдэх',
                value: state.alarmAlert,
                onChanged: (v) => state.update(() => state.alarmAlert = v),
              ),
            ],
          ),
          const GroupLabel('МАШИНЫ БАЙДАЛ'),
          GroupCard(
            children: [
              ToggleTile(
                icon: Icons.build_outlined,
                title: 'Засвар үйлчилгээ',
                subtitle: 'Гүйлт эсвэл огноо болоход мэдэгдэх',
                value: state.maintenanceAlert,
                onChanged: (v) =>
                    state.update(() => state.maintenanceAlert = v),
              ),
              if (state.maintenanceAlert) ...[
                ValueTile(
                  label: 'Интервал',
                  value:
                      '${state.distanceValue(state.serviceIntervalKm)} ${state.distanceUnit}',
                  onTap: () => _editInterval(context, state),
                ),
                ValueTile(
                  label: 'Дараагийн огноо',
                  value: formatDate(state.serviceDueDate),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: state.serviceDueDate,
                      firstDate: DateTime.now(),
                      lastDate: DateTime(2035),
                    );
                    if (picked != null) {
                      state.update(() => state.serviceDueDate = picked);
                    }
                  },
                ),
              ],
              ToggleTile(
                icon: Icons.battery_alert_outlined,
                title: 'Аккумулятор сул',
                subtitle: 'Хүчдэл буурахад мэдэгдэх',
                value: state.lowBatteryAlert,
                onChanged: (v) => state.update(() => state.lowBatteryAlert = v),
              ),
              ToggleTile(
                icon: Icons.sim_card_alert_outlined,
                title: 'SIM үлдэгдэл бага',
                subtitle: 'Төхөөрөмжийн SIM 1,000₮-өөс доош болоход',
                value: state.lowSimAlert,
                onChanged: (v) => state.update(() => state.lowSimAlert = v),
              ),
              ToggleTile(
                icon: Icons.power_settings_new,
                title: 'Хөдөлгүүрийн хяналт',
                subtitle: 'Хөдөлгүүр асах, унтрахад мэдэгдэх',
                value: state.engineAlert,
                onChanged: (v) => state.update(() => state.engineAlert = v),
              ),
              ToggleTile(
                icon: Icons.settings_remote_outlined,
                title: 'Алсын асаалтын баталгаа',
                subtitle: 'Алсаас асах, унтрахад мэдэгдэх',
                value: state.remoteStartAlert,
                onChanged: (v) =>
                    state.update(() => state.remoteStartAlert = v),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
