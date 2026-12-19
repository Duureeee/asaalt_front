import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'app_state.dart';
import 'screens/activity_screen.dart';
import 'screens/alarm_screen.dart';
import 'screens/control_screen.dart';
import 'screens/home_screen.dart';
import 'screens/setup_screen.dart';
import 'screens/track_screen.dart';
import 'background/alarm_watch.dart';
import 'theme.dart';

/// Lets nested screens switch the bottom tab (e.g. Home → Байршил).
class ShellTabs extends InheritedWidget {
  const ShellTabs({super.key, required this.select, required super.child});
  final void Function(int tab) select;

  static ShellTabs of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ShellTabs>()!;

  @override
  bool updateShouldNotify(ShellTabs oldWidget) => false;
}

/// Bottom tabs, in the order of the design's tab bar.
class AppTab {
  static const home = 0, control = 1, track = 2, activity = 3, settings = 4;
}

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  /// The app opens on the controls.
  static const startTab = AppTab.control;

  int _tab = startTab;
  // Each tab keeps its own navigation stack so the bottom bar stays visible.
  final _navKeys = {
    for (final t in [
      AppTab.home,
      AppTab.control,
      AppTab.track,
      AppTab.activity,
      AppTab.settings,
    ])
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
    await Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder<void>(
        fullscreenDialog: true,
        transitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, _, _) => AlarmScreen(
          vehicle: v,
          onShowLocation: () => _select(AppTab.track),
        ),
        transitionsBuilder: (_, a, _, child) =>
            FadeTransition(opacity: a, child: child),
      ),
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
          body: IndexedStack(
            index: _tab,
            children: [
              _tabNavigator(AppTab.home, const HomeScreen()),
              _tabNavigator(AppTab.control, const ControlScreen()),
              _tabNavigator(AppTab.track, const TrackScreen()),
              _tabNavigator(AppTab.activity, const ActivityScreen()),
              _tabNavigator(AppTab.settings, const SetupScreen()),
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
    (LucideIcons.house, 'Нүүр'),
    (LucideIcons.power, 'Удирдлага'),
    (LucideIcons.mapPin, 'Байршил'),
    (LucideIcons.history, 'Түүх'),
    (LucideIcons.settings, 'Тохиргоо'),
  ];

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Color(0xFF0D1116),
        border: Border(top: BorderSide(color: AppColors.stroke)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: [
              for (var i = 0; i < _items.length; i++)
                Expanded(
                  child: InkResponse(
                    onTap: () => onTap(i),
                    radius: 36,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedScale(
                          duration: kFast,
                          scale: i == current ? 1.08 : 1,
                          child: Icon(
                            _items[i].$1,
                            size: 21,
                            color: i == current
                                ? AppColors.accent
                                : AppColors.muted,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          _items[i].$2,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: i == current
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: i == current
                                ? AppColors.accent
                                : AppColors.muted,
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
