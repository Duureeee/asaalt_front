import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app_state.dart';
import '../auth/auth_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'onboarding/welcome_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  void _changePassword(BuildContext context) {
    final current = TextEditingController();
    final next = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Нууц үг солих'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: current,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Одоогийн нууц үг'),
            ),
            TextField(
              controller: next,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Шинэ нууц үг'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Болих'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              showToast(context, 'Сервер холбогдсоны дараа ажиллана');
            },
            child: const Text('Солих'),
          ),
        ],
      ),
    ).whenComplete(() {
      current.dispose();
      next.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final auth = state.auth;
    return Scaffold(
      appBar: AppBar(title: const Text('Аппын тохиргоо')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          const GroupLabel('УДИРДЛАГА'),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Асаах арга',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Санамсаргүй асаахаас сэргийлэх',
                  style: TextStyle(color: AppColors.muted, fontSize: 12),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<StartGesture>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: StartGesture.hold,
                        icon: Icon(LucideIcons.pointer),
                        label: Text('2 сек дарах'),
                      ),
                      ButtonSegment(
                        value: StartGesture.slide,
                        icon: Icon(LucideIcons.chevronsRight),
                        label: Text('Гулсуулах'),
                      ),
                    ],
                    selected: {state.startGesture},
                    onSelectionChanged: (s) =>
                        state.update(() => state.startGesture = s.first),
                  ),
                ),
              ],
            ),
          ),
          GroupCard(
            children: [
              ToggleTile(
                icon: LucideIcons.circleCheck,
                title: 'Командын баталгаажуулалт',
                subtitle: 'Илгээхээс өмнө асуух',
                value: state.commandConfirmation,
                onChanged: (v) =>
                    state.update(() => state.commandConfirmation = v),
              ),
              ToggleTile(
                icon: LucideIcons.volume2,
                title: 'Дуут баталгаа',
                subtitle: 'Амжилттай болоход дуугарах',
                value: state.audibleConfirmation,
                onChanged: (v) =>
                    state.update(() => state.audibleConfirmation = v),
              ),
              ToggleTile(
                icon: LucideIcons.vibrate,
                title: 'Чичиргээт баталгаа',
                subtitle: 'Амжилттай болоход чичрэх',
                value: state.vibrationConfirmation,
                onChanged: (v) =>
                    state.update(() => state.vibrationConfirmation = v),
              ),
            ],
          ),
          const GroupLabel('АПП'),
          GroupCard(
            children: [
              ToggleTile(
                icon: LucideIcons.refreshCw,
                title: 'Автоматаар шинэчлэх',
                subtitle: 'Апп нээхэд төлөвийг шинэчлэх',
                value: state.autoRefresh,
                onChanged: (v) => state.update(() => state.autoRefresh = v),
              ),
              ValueTile(
                icon: LucideIcons.ruler,
                label: 'Хэмжих нэгж',
                value: state.metric ? 'км, °C' : 'миль, °F',
                onTap: () => state.update(() => state.metric = !state.metric),
              ),
            ],
          ),
          const GroupLabel('АЮУЛГҮЙ БАЙДАЛ'),
          GroupCard(
            children: [
              NavTile(
                icon: LucideIcons.keyRound,
                title: 'Нууц үг солих',
                onTap: () => _changePassword(context),
              ),
              ToggleTile(
                icon: LucideIcons.fingerprint,
                title: 'Царай / хурууны хээ',
                subtitle: 'Апп нээхэд шаардах',
                value: state.requireBiometrics,
                onChanged: (v) =>
                    state.update(() => state.requireBiometrics = v),
              ),
              if (auth != null && auth.signedIn)
                NavTile(
                  icon: LucideIcons.logOut,
                  color: AppColors.red,
                  title: 'Гарах',
                  subtitle: prettyPhone(auth.phone ?? ''),
                  onTap: () => confirmSignOut(context, auth),
                ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.all(20),
            child: Text(
              'Асаалт · 1.0.0 (1)',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

/// Asks, then signs out and goes back to the welcome screen.
Future<void> confirmSignOut(BuildContext context, AuthService auth) async {
  final yes = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Гарах уу?'),
      content: const Text('Дахин нэвтрэхэд утсанд тань код ирнэ.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Болих'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Гарах'),
        ),
      ],
    ),
  );
  if (yes != true) return;
  await auth.signOut();
  if (!context.mounted) return;
  Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const WelcomeScreen()),
    (_) => false,
  );
}
