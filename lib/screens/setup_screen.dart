import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'account_screen.dart';
import 'alerts_screen.dart';
import 'schedules_screen.dart';
import 'settings_screen.dart';
import 'sharing_screen.dart';
import 'system_settings_screen.dart';
import 'vehicles_screen.dart';

/// "Тохиргоо" tab ("12 Settings"): profile, cars, alerts, sign out.
class SetupScreen extends StatelessWidget {
  const SetupScreen({super.key});

  /// "+976 9911 2233" → "+976 9911 ••••".
  static String _masked(String phone) {
    final p = prettyPhone(phone);
    if (p.length < 4) return p;
    return '${p.substring(0, p.length - 4)}••••';
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final v = state.vehicle;
    final auth = state.auth;
    final me = state.drivers.where((d) => d.isMe).firstOrNull;
    final phone = auth?.phone ?? state.profile.phone;
    void open(Widget screen) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            const ScreenHeader(title: 'Тохиргоо'),
            AppCard(
              onTap: () => open(const AccountScreen()),
              padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
              child: Row(
                children: [
                  me != null
                      ? PersonAvatar(driver: me, size: 46)
                      : CircleAvatar(
                          radius: 23,
                          backgroundColor: AppColors.violet,
                          child: Text(
                            state.profile.firstName.characters.firstOrNull ??
                                '?',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 18,
                            ),
                          ),
                        ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          state.profile.fullName.trim().isEmpty
                              ? 'Миний бүртгэл'
                              : state.profile.fullName,
                          style: AppText.h3,
                        ),
                        if (phone.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              _masked(phone),
                              style: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const Icon(
                    LucideIcons.chevronRight,
                    size: 18,
                    color: AppColors.muted,
                  ),
                ],
              ),
            ),
            const GroupLabel('Машин'),
            GroupCard(
              children: [
                NavTile(
                  icon: LucideIcons.car,
                  title: 'Миний машинууд',
                  trailing: TrailingText('${state.vehicles.length}'),
                  onTap: () => open(const VehiclesScreen()),
                ),
                NavTile(
                  icon: LucideIcons.users,
                  title: 'Хуваалцах',
                  trailing: TrailingText('${state.drivers.length} жолооч'),
                  onTap: () => open(const SharingScreen()),
                ),
                NavTile(
                  icon: LucideIcons.cpu,
                  title: 'Төхөөрөмж',
                  trailing: TrailingText(v.deviceId ?? 'Холбоогүй'),
                  onTap: () => open(VehicleInfoScreen(vehicle: v)),
                ),
                NavTile(
                  icon: LucideIcons.calendarClock,
                  title: 'Хуваарьт асаалт',
                  trailing: TrailingText(
                    '${state.schedules.where((s) => s.enabled).length} идэвхтэй',
                  ),
                  onTap: () => open(const SchedulesScreen()),
                ),
              ],
            ),
            const GroupLabel('Мэдэгдэл ба аюулгүй байдал'),
            GroupCard(
              children: [
                NavTile(
                  icon: LucideIcons.bellRing,
                  title: 'Сэрэмжлүүлэг',
                  onTap: () => open(const AlertsScreen()),
                ),
                NavTile(
                  icon: LucideIcons.messageSquare,
                  title: 'SMS нөөц суваг',
                  trailing: TrailingText(
                    v.simNumber.isNotEmpty ? 'Идэвхтэй' : 'Тохируулаагүй',
                  ),
                  onTap: () => open(VehicleInfoScreen(vehicle: v)),
                ),
                NavTile(
                  icon: LucideIcons.thermometer,
                  title: 'Хэмжих нэгж',
                  trailing: TrailingText(state.metric ? '°C, км' : '°F, миль'),
                  onTap: () => state.update(() => state.metric = !state.metric),
                ),
                NavTile(
                  icon: LucideIcons.slidersHorizontal,
                  title: 'Системийн тохиргоо',
                  onTap: () => open(const SystemSettingsScreen()),
                ),
                NavTile(
                  icon: LucideIcons.smartphone,
                  title: 'Аппын тохиргоо',
                  onTap: () => open(const SettingsScreen()),
                ),
              ],
            ),
            if (auth != null && auth.signedIn)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Center(
                  child: TextButton.icon(
                    onPressed: () => confirmSignOut(context, auth),
                    style: TextButton.styleFrom(foregroundColor: AppColors.red),
                    icon: const Icon(LucideIcons.logOut, size: 17),
                    label: const Text('Гарах'),
                  ),
                ),
              ),
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Асаалт · 1.0.0',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.muted, fontSize: 11.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
