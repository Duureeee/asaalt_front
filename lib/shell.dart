import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_state.dart';
import 'car_link/car_link.dart';
import 'commands.dart';
import 'screens/account_screen.dart';
import 'screens/activity_screen.dart';
import 'screens/control_screen.dart';
import 'screens/home_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/setup_screen.dart';
import 'screens/sharing_screen.dart';
import 'screens/track_screen.dart';
import 'background/alarm_watch.dart';
import 'theme.dart';
import 'widgets/common.dart';

final shellScaffoldKey = GlobalKey<ScaffoldState>();

/// Hamburger button for each tab's app bar; opens the shell's drawer.
class MenuButton extends StatelessWidget {
  const MenuButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.menu),
      onPressed: () => shellScaffoldKey.currentState?.openDrawer(),
    );
  }
}

/// Lets nested screens switch the bottom tab (e.g. Home → Track).
class ShellTabs extends InheritedWidget {
  const ShellTabs({super.key, required this.select, required super.child});
  final void Function(int tab) select;

  static ShellTabs of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ShellTabs>()!;

  @override
  bool updateShouldNotify(ShellTabs oldWidget) => false;
}

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  static const homeTab = 0,
      trackTab = 1,
      controlTab = 2,
      activityTab = 3,
      setupTab = 4;

  /// The app opens on the controls.
  static const startTab = controlTab;

  int _tab = startTab;
  // Each tab keeps its own navigation stack so the bottom bar stays visible.
  final _navKeys = {
    for (final t in [homeTab, trackTab, controlTab, activityTab, setupTab])
      t: GlobalKey<NavigatorState>(),
  };

  StreamSubscription<CarNotice>? _notices;
  StreamSubscription<Vehicle>? _alarms;
  bool _alarmShown = false;

  /// `alarm,on`: an urgent full-screen alert with a Disarm button. It
  /// closes by itself when the alarm stops.
  Future<void> _showAlarm(Vehicle v) async {
    if (_alarmShown || !mounted) return;
    _alarmShown = true;
    HapticFeedback.heavyImpact();
    SystemSound.play(SystemSoundType.alert);
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlarmDialog(vehicle: v),
    );
    _alarmShown = false;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = AppScope.read(context);
      if (state.autoRefresh) state.refresh();
      // Alarm notifications while closed need these (Android asks once).
      if (state.realCarsOnly) AlarmWatch.askPermissions();
      // The car stopped by itself, battery low, ...
      _alarms = state.alarms.listen(_showAlarm);
      _notices = state.notices.listen((n) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  Icon(n.icon, color: Colors.white, size: 20),
                  const SizedBox(width: 10),
                  Expanded(child: Text(n.message)),
                ],
              ),
              duration: const Duration(seconds: 5),
            ),
          );
      });
    });
  }

  @override
  void dispose() {
    _notices?.cancel();
    _alarms?.cancel();
    super.dispose();
  }

  void _select(int tab) {
    if (tab == _tab) {
      _navKeys[tab]!.currentState?.popUntil((r) => r.isFirst);
    } else {
      setState(() => _tab = tab);
    }
  }

  Widget _tabNavigator(int tab, Widget root) {
    return Navigator(
      key: _navKeys[tab],
      onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => root),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ShellTabs(
      select: _select,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          final nav = _navKeys[_tab]!.currentState;
          if (nav != null && nav.canPop()) {
            nav.pop();
          } else if (_tab != startTab) {
            setState(() => _tab = startTab);
          }
        },
        child: Scaffold(
          key: shellScaffoldKey,
          drawer: const AppDrawer(),
          body: IndexedStack(
            index: _tab,
            children: [
              _tabNavigator(homeTab, const HomeScreen()),
              _tabNavigator(trackTab, const TrackScreen()),
              _tabNavigator(controlTab, const ControlScreen()),
              _tabNavigator(activityTab, const ActivityScreen()),
              _tabNavigator(setupTab, const SetupScreen()),
            ],
          ),
          bottomNavigationBar: _BottomBar(current: _tab, onTap: _select),
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.current, required this.onTap});
  final int current;
  final ValueChanged<int> onTap;

  static const _items = [
    (Icons.home_outlined, 'Нүүр'),
    (Icons.location_on_outlined, 'Байршил'),
    (Icons.more_horiz, 'Удирдлага'),
    (Icons.format_list_bulleted, 'Түүх'),
    (Icons.build_outlined, 'Тохируулга'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.dark,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 58,
          child: Row(
            children: [
              for (var i = 0; i < _items.length; i++)
                Expanded(
                  child: InkResponse(
                    onTap: () => onTap(i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (i == 2)
                          AnimatedContainer(
                            duration: kFast,
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: AppColors.accent,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: i == current
                                    ? Colors.white
                                    : Colors.transparent,
                                width: 2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.accent.withValues(
                                    alpha: 0.5,
                                  ),
                                  blurRadius: 12,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.scatter_plot,
                              color: Colors.white,
                              size: 20,
                            ),
                          )
                        else
                          AnimatedContainer(
                            duration: kFast,
                            curve: Curves.easeOut,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: i == current
                                  ? Colors.white.withValues(alpha: 0.12)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              _items[i].$1,
                              size: 24,
                              color: i == current
                                  ? Colors.white
                                  : const Color(0xFF8A8F94),
                            ),
                          ),
                        const SizedBox(height: 3),
                        Text(
                          _items[i].$2,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: i == current
                                ? FontWeight.w700
                                : FontWeight.w400,
                            color: i == current || i == 2
                                ? Colors.white
                                : const Color(0xFF8A8F94),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final me = state.drivers.first;

    void open(Widget screen) {
      Navigator.of(context).pop();
      Navigator.of(
        context,
        rootNavigator: true,
      ).push(MaterialPageRoute(builder: (_) => screen));
    }

    Widget item(IconData icon, String label, VoidCallback onTap) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
                children: [
                  TileIcon(icon),
                  const SizedBox(width: 14),
                  Text(label, style: const TextStyle(fontSize: 16)),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Drawer(
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            const SizedBox(height: 4),
            Center(
              child: EditableAvatar(
                onEdit: () {
                  Navigator.of(context).pop();
                  open(const AccountScreen());
                },
                child: PersonAvatar(driver: me, size: 88),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              state.profile.fullName,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            Text(
              state.profile.email,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 24),
            const Divider(indent: 24, endIndent: 24),
            const SizedBox(height: 8),
            item(
              Icons.person_outline,
              'Бүртгэл',
              () => open(const AccountScreen()),
            ),
            item(
              Icons.group_outlined,
              'Хуваалцах',
              () => open(const SharingScreen()),
            ),
            item(Icons.place_outlined, 'Геозон', () {
              Navigator.of(context).pop();
              showToast(
                context,
                'Геозон тун удахгүй',
                icon: Icons.place_outlined,
              );
            }),
            item(
              Icons.settings_outlined,
              'Тохиргоо',
              () => open(const SettingsScreen()),
            ),
            item(Icons.help_outline, 'Тусламж', () {}),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'asaaltv2 · 1.0.0',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.muted.withValues(alpha: 0.7),
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Urgent alert while the car alarm goes off.
class AlarmDialog extends StatefulWidget {
  const AlarmDialog({super.key, required this.vehicle});
  final Vehicle vehicle;

  @override
  State<AlarmDialog> createState() => _AlarmDialogState();
}

class _AlarmDialogState extends State<AlarmDialog> {
  bool _closing = false;

  void _close() {
    if (_closing) return;
    _closing = true;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    AppScope.of(context); // rebuild on every car message
    final v = widget.vehicle;
    if (!v.alarming) {
      // alarm,off or disarmed: nothing left to act on.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _close();
      });
    }
    final busy = v.sending == CarCommand.disarm;
    return AlertDialog(
      backgroundColor: AppColors.red,
      icon: const Icon(
        Icons.notifications_active,
        color: Colors.white,
        size: 48,
      ),
      title: const Text(
        'ДОХИОЛОЛ АЖИЛЛАЖ БАЙНА',
        textAlign: TextAlign.center,
        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
      ),
      content: Text(
        '${v.name}: ${alarmCauseText(v.alarmCause)}',
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white, fontSize: 16),
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        TextButton(
          onPressed: _close,
          child: const Text('Хаах', style: TextStyle(color: Colors.white70)),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: AppColors.red,
          ),
          onPressed: busy
              ? null
              : () => CommandRunner(
                  context,
                  (msg, icon) => showToast(context, msg, icon: icon),
                ).setArmed(v, false),
          icon: busy
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.red,
                  ),
                )
              : const Icon(Icons.remove_moderator_outlined),
          label: const Text('Унтраах'),
        ),
      ],
    );
  }
}
