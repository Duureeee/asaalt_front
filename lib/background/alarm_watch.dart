// Car alarm notifications while the app is closed (Android only).
//
// A small background service (a "foreground service": Android shows a quiet
// permanent notification while it runs) keeps its own broker connection and
// listens to the user's cars. When a car sends `alarm,on,<cause>`, it shows an
// urgent notification with sound, even on the lock screen.
//
// No server is needed. Costs: some battery, and Samsung and other phones may
// stop it unless battery optimisation is off for the app. iPhone doesn't allow
// this at all; real push (FCM) needs a server and comes later.

import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart'
    hide NotificationVisibility;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

import '../app_state.dart';
import '../car_link/car_link.dart' show MqttConfig;

const _kConfig = 'alarmWatchConfig';

/// Keeps the background service in step with the app: running while the
/// user is signed in with real cars and alarm alerts are on, stopped
/// otherwise.
class AlarmWatch {
  AlarmWatch._(this._state);

  final AppState _state;
  String? _running; // the config the service was started with

  static bool get supported => !kIsWeb && Platform.isAndroid;

  /// Starts following [state]. Call once, from main().
  static void attach(AppState state) {
    if (!supported) return;
    FlutterForegroundTask.initCommunicationPort();
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'asaalt_watch',
        channelName: 'Хамгаалалт (байнгын)',
        channelDescription: 'Машины дохиоллыг арын горимд сонсож байна',
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
      ),
      iosNotificationOptions: const IOSNotificationOptions(),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.repeat(60000),
        autoRunOnBoot: true,
        allowWakeLock: true,
        allowWifiLock: true,
      ),
    );
    final w = AlarmWatch._(state);
    state.addListener(w._sync);
    w._sync();
  }

  /// Asks for the notification permission and to be left running by the
  /// battery saver. Call from the UI (Android shows dialogs).
  static Future<void> askPermissions() async {
    if (!supported) return;
    if (await FlutterForegroundTask.checkNotificationPermission() !=
        NotificationPermission.granted) {
      await FlutterForegroundTask.requestNotificationPermission();
    }
    if (!await FlutterForegroundTask.isIgnoringBatteryOptimizations) {
      await FlutterForegroundTask.requestIgnoreBatteryOptimization();
    }
  }

  /// What the service needs, as JSON; null when it shouldn't run.
  String? _wanted() {
    final s = _state;
    final login = s.brokerLogin;
    if (!s.realCarsOnly || !s.alarmAlert || login == null) return null;
    final cars = [
      for (final v in s.vehicles)
        if (v.deviceId != null) {'id': v.deviceId, 'name': v.name},
    ];
    if (cars.isEmpty) return null;
    return jsonEncode({
      'host': MqttConfig.host,
      'user': login.username,
      'pass': login.password,
      'cars': cars,
    });
  }

  Future<void> _sync() async {
    final want = _wanted();
    if (want == _running) return;
    _running = want;
    try {
      if (want == null) {
        if (await FlutterForegroundTask.isRunningService) {
          await FlutterForegroundTask.stopService();
        }
        return;
      }
      await FlutterForegroundTask.saveData(key: _kConfig, value: want);
      if (await FlutterForegroundTask.isRunningService) {
        await FlutterForegroundTask.restartService();
      } else {
        await FlutterForegroundTask.startService(
          serviceId: 4242,
          notificationTitle: 'Asaalt хамгаалж байна',
          notificationText: 'Машины дохиоллыг сонсож байна',
          callback: alarmWatchStart,
        );
      }
    } catch (e) {
      debugPrint('[watch] $e');
    }
  }
}

/// Runs in the background service's own isolate.
@pragma('vm:entry-point')
void alarmWatchStart() => FlutterForegroundTask.setTaskHandler(_WatchHandler());

class _WatchHandler extends TaskHandler {
  MqttClient? _client;
  StreamSubscription? _sub;
  final _names = <String, String>{};
  final _notes = FlutterLocalNotificationsPlugin();

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    await _notes.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    await _connect();
  }

  Future<void> _connect() async {
    final raw = await FlutterForegroundTask.getData<String>(key: _kConfig);
    if (raw == null) return;
    final cfg = jsonDecode(raw) as Map<String, dynamic>;
    _names
      ..clear()
      ..addEntries([
        for (final c in cfg['cars'] as List)
          MapEntry(c['id'] as String, c['name'] as String),
      ]);
    final id = 'watch_${Random().nextInt(1 << 32).toRadixString(16)}';
    final client = MqttServerClient.withPort(cfg['host'] as String, id, 8883)
      ..secure = true
      ..keepAlivePeriod = 60
      ..autoReconnect = true
      ..logging(on: false);
    client.connectionMessage = MqttConnectMessage()
        .withClientIdentifier(id)
        .startClean();
    _client = client;
    try {
      await client.connect(cfg['user'] as String, cfg['pass'] as String);
    } catch (e) {
      debugPrint('[watch] connect: $e');
      return;
    }
    client.onAutoReconnected = _subscribe;
    _subscribe();
    _sub = client.updates?.listen((msgs) {
      for (final m in msgs) {
        final p = m.payload;
        if (p is! MqttPublishMessage) continue;
        final text = MqttPublishPayload.bytesToStringAsString(
          p.payload.message,
        );
        final carId = m.topic.split('/').elementAtOrNull(1);
        if (carId != null) _onMessage(carId, text.trim());
      }
    });
  }

  void _subscribe() {
    for (final id in _names.keys) {
      _client?.subscribe('asaalt/$id/status', MqttQos.atLeastOnce);
    }
  }

  Future<void> _onMessage(String carId, String text) async {
    final f = text.split(',');
    if (f.length < 2 || f[0] != 'alarm' || f[1] != 'on') return;
    final cause = f.length > 2 ? f[2] : null;
    await _notes.show(
      carId.hashCode & 0x7fffffff,
      'ДОХИОЛОЛ: ${_names[carId] ?? carId}',
      alarmCauseText(cause),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'asaalt_alarm',
          'Машины дохиолол',
          channelDescription: 'Машины дохиолол ажиллахад',
          importance: Importance.max,
          priority: Priority.max,
          category: AndroidNotificationCategory.alarm,
          visibility: NotificationVisibility.public,
        ),
      ),
    );
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    // Safety net: reconnect if the connection was lost for good.
    final state = _client?.connectionStatus?.state;
    if (state == null || state == MqttConnectionState.faulted) {
      _sub?.cancel();
      _client?.disconnect();
      _connect();
    }
  }

  @override
  void onNotificationPressed() => FlutterForegroundTask.launchApp();

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {
    await _sub?.cancel();
    _client?.disconnect();
  }
}
