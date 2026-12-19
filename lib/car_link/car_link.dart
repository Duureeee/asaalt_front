import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:mqtt_client/mqtt_client.dart';

import 'mqtt_factory_io.dart'
    if (dart.library.js_interop) 'mqtt_factory_web.dart';

// Talks to the car module. See hardware/start/PROTOCOL.md.
//
// Prototype only: the app connects straight to the broker with a shared test
// login. Production will go through the asaalt backend instead, so everything
// the app needs is behind [CarLink] and only [MqttCarLink] knows about MQTT.

/// Broker settings. Only the password is secret; it is supplied at build time
/// (`--dart-define-from-file=secrets.json`) and must never be committed.
class MqttConfig {
  static const host = String.fromEnvironment(
    'MQTT_HOST',
    defaultValue: 'k6680016.ala.asia-southeast1.emqxsl.com',
  );
  static const username = String.fromEnvironment(
    'MQTT_USERNAME',
    defaultValue: 'asaalt-app',
  );
  static const password = String.fromEnvironment('MQTT_PASSWORD');
}

/// A real link with a broker login that isn't built in (see AppState).
CarLink createCarLinkWith({
  required String username,
  required String password,
}) =>
    MqttCarLink(host: MqttConfig.host, username: username, password: password);

/// The real link when a broker password was provided at build time (desk
/// testing with secrets.json). Otherwise null: a signed-in user's own login
/// is loaded from Firestore instead, or the app runs in demo mode.
CarLink? createCarLink() => MqttConfig.password.isEmpty
    ? null
    : MqttCarLink(
        host: MqttConfig.host,
        username: MqttConfig.username,
        password: MqttConfig.password,
      );

enum CarCommand {
  start,
  stop,
  status,
  locate,
  lock,
  unlock,
  arm,
  disarm,
  siren,
}

/// Run time limits the car accepts for `start`.
const minRunMinutes = 1, maxRunMinutes = 30;

/// `start,1793363706,15`: lowercase, no spaces, UTC unix seconds, and for
/// `start` the run time in minutes.
String commandPayload(CarCommand command, int unixSeconds, {int? minutes}) {
  final base = '${command.name},$unixSeconds';
  if (command != CarCommand.start || minutes == null) return base;
  return '$base,${minutes.clamp(minRunMinutes, maxRunMinutes)}';
}

/// Why the car stopped on its own (`stopped,<reason>`).
enum StopReason { timer, brake, hood, stalled }

/// A status message from the car: `<word>[,<who>[,<extra>...]]`.
class CarReply {
  const CarReply(this.word, [this.fields = const []]);
  final String word;

  /// Everything after the word. The first one says who the message is about:
  /// a command timestamp, `sms`, `local`, or a stop reason.
  final List<String> fields;

  String? get ref => fields.firstOrNull;

  String? _field(int i) => i < fields.length ? fields[i] : null;

  /// Timestamp of the app command this answers, if any.
  int? get ts => ref == null ? null : int.tryParse(ref!);

  /// `started,sms,15` etc.: done by SMS, not by any app.
  bool get viaSms => ref == 'sms';

  /// `refused,<ts>,<reason>` / `start_failed,<ts>,<reason>`.
  String? get reason => _field(1);

  /// `started,<ts>,<minutes>`: how long the car will run.
  int? get minutes => int.tryParse(_field(1) ?? '');

  /// `stopped,timer` etc.: the car stopped by itself.
  /// Also `stop_failed,timer` etc.: it tried to stop by itself and couldn't.
  StopReason? get stopReason => word == 'stopped' || word == 'stop_failed'
      ? StopReason.values.where((r) => r.name == ref).firstOrNull
      : null;

  /// `battery_low,<volts>`.
  double? get volts => double.tryParse(ref ?? '');

  static CarReply parse(String payload) {
    final parts = payload.trim().split(',');
    return CarReply(parts.first, parts.skip(1).toList());
  }

  @override
  String toString() => [word, ...fields].join(',');
}

/// Answer to `status`: `status,<ts>,<engine>,<min_left>,<volts>,<battery>,<hood>`.
class CarStatus {
  const CarStatus({
    required this.engine,
    required this.minutesLeft,
    required this.volts,
    required this.battery,
    required this.hoodOpen,
    this.doorsOpen,
    this.alarm,
  });

  /// `off`, `starting`, `running` (remote-started) or `stopping`.
  final String engine;
  final int minutesLeft;

  /// Null when the module has no battery sensor (`-`).
  final double? volts;

  /// `good`, `warning`, `low`, `critical`, `charging` or `unknown`.
  final String battery;

  /// Null when the car has no hood switch (`-`): say nothing about it.
  final bool? hoodOpen;

  /// One wire for all doors. Null when no door wire is fitted (`-`) or the
  /// firmware is older and sends no 7th field: say nothing about doors.
  final bool? doorsOpen;

  /// `disarmed`, `armed` (on guard, quiet) or `on` (going off right now).
  /// Null on older firmware that sends no 8th field: say nothing.
  final String? alarm;

  bool get running => engine == 'running';

  static bool? _openClosed(String s) => switch (s) {
    'open' => true,
    'closed' => false,
    _ => null,
  };

  static CarStatus? from(CarReply r) {
    if (r.word != 'status' || r.fields.length < 6) return null;
    final f = r.fields;
    return CarStatus(
      engine: f[1],
      minutesLeft: int.tryParse(f[2]) ?? 0,
      volts: double.tryParse(f[3]),
      battery: f[4],
      hoodOpen: _openClosed(f[5]),
      doorsOpen: f.length > 6 ? _openClosed(f[6]) : null,
      alarm: f.length > 7 && const {'disarmed', 'armed', 'on'}.contains(f[7])
          ? f[7]
          : null,
    );
  }
}

/// Answer to `locate`:
/// `location,<ts>,<lat>,<lon>,<age_s>,<speed>,<sats>,<hdop>`.
class CarFix {
  const CarFix({
    required this.lat,
    required this.lon,
    required this.age,
    required this.speedKmh,
    required this.satellites,
    required this.hdop,
  });
  final double lat, lon;

  /// How long ago the GPS measured this. Grows while the car is under cover.
  final Duration age;
  final double speedKmh;
  final int satellites;
  final double hdop;

  /// Rough accuracy radius.
  double get accuracyMeters => hdop * 5;

  /// `location,<ts>,none`: no position since the module powered up.
  static bool isNone(CarReply r) =>
      r.word == 'location' && r._field(1) == 'none';

  static CarFix? from(CarReply r) {
    if (r.word != 'location' || r.fields.length < 7) return null;
    final f = r.fields;
    final lat = double.tryParse(f[1]), lon = double.tryParse(f[2]);
    if (lat == null || lon == null) return null;
    return CarFix(
      lat: lat,
      lon: lon,
      age: Duration(seconds: int.tryParse(f[3]) ?? 0),
      speedKmh: double.tryParse(f[4]) ?? 0,
      satellites: int.tryParse(f[5]) ?? 0,
      hdop: double.tryParse(f[6]) ?? 1,
    );
  }
}

enum CommandOutcome {
  done,
  refused,
  startFailed,
  stopFailed,
  expired,
  noClock,
  busy,
  badCommand,
  noResponse,
  carOffline,
  notConnected,
}

/// The car's final answer to one command.
class CommandResult {
  const CommandResult(this.outcome, {this.reply});
  final CommandOutcome outcome;

  /// The message that settled it; null for timeouts and local failures.
  final CarReply? reply;

  bool get ok => outcome == CommandOutcome.done;
}

enum LinkState { connecting, connected, disconnected, failed }

abstract class CarLink with ChangeNotifier {
  LinkState get state;

  /// Last known online state of [carId]; null until the car has reported.
  bool? isOnline(String carId);

  /// Called for every message from a watched car, including replies to
  /// commands sent from other phones.
  void Function(String carId, CarReply reply)? onReply;

  /// Start receiving status for [carId].
  void watch(String carId);

  Future<void> connect();

  /// Sends [command] and waits for the car's final answer. [minutes] is the
  /// run time for `start`; the car uses 10 when it is left out.
  Future<CommandResult> send(String carId, CarCommand command, {int? minutes});

  void close();
}

class _Pending {
  _Pending(this.onTimeout);
  final void Function() onTimeout;
  final result = Completer<CommandResult>();
  Timer? _timer;

  void wait(Duration d) {
    _timer?.cancel();
    _timer = Timer(d, onTimeout);
  }

  void finish(CommandResult r) {
    _timer?.cancel();
    if (!result.isCompleted) result.complete(r);
  }
}

class MqttCarLink extends CarLink {
  MqttCarLink({
    required this.host,
    required this.username,
    required this.password,
  });

  final String host;
  final String username;
  final String password;

  static const replyTimeout = Duration(seconds: 15);

  /// The car checks the engine really stopped and presses POWER up to 3
  /// times, ~7 s apart, so a stop can take ~20 s.
  static const stopTimeout = Duration(seconds: 30);

  /// After `starting`, the car may try 3 times 10 s apart before giving up.
  static const startTimeout = Duration(seconds: 75);

  MqttClient? _client;
  StreamSubscription<List<MqttReceivedMessage<MqttMessage>>>? _updates;
  final _watched = <String>{};
  final _online = <String, bool>{};
  final _pending = <String, _Pending>{};
  int _lastTs = 0;
  LinkState _state = LinkState.disconnected;
  Timer? _retry;
  bool _closed = false;

  @override
  LinkState get state => _state;

  void _setState(LinkState s) {
    if (s == _state) return;
    _state = s;
    notifyListeners();
  }

  @override
  bool? isOnline(String carId) => _online[carId];

  static String _cmdTopic(String carId) => 'asaalt/$carId/cmd';
  static String _statusTopic(String carId) => 'asaalt/$carId/status';

  /// Unique per connection; reusing the car's own ID would kick it off.
  static String _newClientId() {
    final r = Random.secure();
    final hex = List.generate(
      8,
      (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    return 'app_$hex';
  }

  @override
  void watch(String carId) {
    if (!_watched.add(carId)) return;
    if (_state == LinkState.connected) {
      _client?.subscribe(_statusTopic(carId), MqttQos.atLeastOnce);
    }
  }

  @override
  Future<void> connect() async {
    if (_closed ||
        _state == LinkState.connecting ||
        _state == LinkState.connected) {
      return;
    }
    _retry = null;
    final id = _newClientId();
    final client = createMqttClient(host, id)
      ..logging(on: false)
      ..setProtocolV311()
      ..keepAlivePeriod = 30
      ..autoReconnect = true
      ..onAutoReconnect = (() => _setState(LinkState.connecting))
      ..onAutoReconnected = (() => _setState(LinkState.connected))
      ..onDisconnected = (() => _setState(LinkState.disconnected))
      ..connectionMessage = MqttConnectMessage()
          .withClientIdentifier(id)
          .startClean();
    _client = client;
    _setState(LinkState.connecting);
    try {
      await client.connect(username, password);
    } catch (e) {
      debugPrint('CarLink: connect failed: $e');
    }
    if (client.connectionStatus?.state != MqttConnectionState.connected) {
      final code = client.connectionStatus?.returnCode;
      client.disconnect();
      _setState(LinkState.failed);
      // No network yet (e.g. opened without signal): keep trying. A wrong
      // login won't fix itself, so don't hammer the broker with it.
      final badLogin =
          code == MqttConnectReturnCode.badUsernameOrPassword ||
          code == MqttConnectReturnCode.notAuthorized;
      if (!badLogin && !_closed) {
        _retry = Timer(const Duration(seconds: 10), connect);
      }
      return;
    }
    // Retained online/offline arrives right after subscribing.
    for (final carId in _watched) {
      client.subscribe(_statusTopic(carId), MqttQos.atLeastOnce);
    }
    _updates = client.updates?.listen(_onMessages);
    _setState(LinkState.connected);
  }

  void _onMessages(List<MqttReceivedMessage<MqttMessage>> messages) {
    for (final m in messages) {
      final parts = m.topic.split('/');
      if (parts.length != 3 || parts[2] != 'status') continue;
      final carId = parts[1];
      final publish = m.payload as MqttPublishMessage;
      final reply = CarReply.parse(
        MqttPublishPayload.bytesToStringAsString(publish.payload.message),
      );
      _handle(carId, reply);
    }
  }

  void _handle(String carId, CarReply reply) {
    final pending = reply.ts == null ? null : _pending['$carId:${reply.ts}'];
    CommandOutcome? outcome;
    switch (reply.word) {
      case 'online':
        _online[carId] = true;
      case 'offline':
        _online[carId] = false;
      case 'starting':
        // Not final: wait for started / start_failed.
        pending?.wait(startTimeout);
      case 'started' ||
          'stopped' ||
          'status' ||
          'location' ||
          'locked' ||
          'unlocked' ||
          'armed' ||
          'disarmed' ||
          'siren':
        outcome = CommandOutcome.done;
      case 'stop_failed':
        outcome = CommandOutcome.stopFailed;
      case 'refused':
        outcome = CommandOutcome.refused;
      case 'start_failed':
        outcome = CommandOutcome.startFailed;
      case 'expired':
        outcome = CommandOutcome.expired;
      case 'no_clock':
        outcome = CommandOutcome.noClock;
      case 'busy':
        outcome = CommandOutcome.busy;
      case 'bad_command':
        // Carries no timestamp: fail whatever this car is waiting on.
        for (final key in _pending.keys.toList()) {
          if (key.startsWith('$carId:')) {
            _pending
                .remove(key)
                ?.finish(
                  CommandResult(CommandOutcome.badCommand, reply: reply),
                );
          }
        }
    }
    if (outcome != null) {
      pending?.finish(CommandResult(outcome, reply: reply));
    }
    onReply?.call(carId, reply);
    notifyListeners();
  }

  @override
  Future<CommandResult> send(
    String carId,
    CarCommand command, {
    int? minutes,
  }) async {
    final client = _client;
    if (client == null || _state != LinkState.connected) {
      return const CommandResult(CommandOutcome.notConnected);
    }
    if (_online[carId] == false) {
      return const CommandResult(CommandOutcome.carOffline);
    }

    // The timestamp doubles as the request ID: never reuse a second.
    var ts = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    while (ts <= _lastTs) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      ts = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    }
    _lastTs = ts;

    final key = '$carId:$ts';
    late final _Pending pending;
    pending = _Pending(
      () => pending.finish(const CommandResult(CommandOutcome.noResponse)),
    )..wait(command == CarCommand.stop ? stopTimeout : replyTimeout);
    _pending[key] = pending;
    final payload = MqttClientPayloadBuilder()
      ..addString(commandPayload(command, ts, minutes: minutes));
    try {
      // Never retained: the broker would replay it on every reconnect.
      client.publishMessage(
        _cmdTopic(carId),
        MqttQos.atLeastOnce,
        payload.payload!,
        retain: false,
      );
      return await pending.result.future;
    } catch (e) {
      debugPrint('CarLink: publish failed: $e');
      return const CommandResult(CommandOutcome.notConnected);
    } finally {
      pending.finish(const CommandResult(CommandOutcome.notConnected));
      _pending.remove(key);
    }
  }

  @override
  void close() {
    _closed = true;
    _retry?.cancel();
    _updates?.cancel();
    for (final p in _pending.values) {
      p.finish(const CommandResult(CommandOutcome.notConnected));
    }
    _client?.autoReconnect = false;
    _client?.disconnect();
    _client = null;
    _setState(LinkState.disconnected);
  }
}
