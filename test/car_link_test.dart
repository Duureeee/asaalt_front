import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:asaaltv2/app_state.dart';
import 'package:asaaltv2/car_link/car_link.dart';
import 'package:asaaltv2/screens/home_screen.dart';
import 'package:asaaltv2/screens/track_screen.dart';
import 'package:asaaltv2/shell.dart';

/// In-memory stand-in for the broker.
class FakeCarLink extends CarLink {
  final online = <String, bool>{};
  final sent = <(String, CarCommand, int?)>[];
  Completer<CommandResult> next = Completer();

  @override
  LinkState state = LinkState.connected;

  @override
  bool? isOnline(String carId) => online[carId];

  @override
  void watch(String carId) {}

  @override
  Future<void> connect() async {}

  @override
  Future<CommandResult> send(String carId, CarCommand command, {int? minutes}) {
    sent.add((carId, command, minutes));
    // Reads are answered at once; start/stop wait for the test.
    if (command == CarCommand.status || command == CarCommand.locate) {
      return Future.value(const CommandResult(CommandOutcome.done));
    }
    return next.future;
  }

  @override
  void close() {}

  void reply(String carId, String payload) =>
      onReply?.call(carId, CarReply.parse(payload));
}

void main() {
  group('protocol', () {
    test('command payload is lowercase word, comma, unix seconds', () {
      expect(commandPayload(CarCommand.start, 1793363706), 'start,1793363706');
      expect(commandPayload(CarCommand.stop, 5), 'stop,5');
      expect(commandPayload(CarCommand.status, 5), 'status,5');
    });

    test('start carries the run time, limited to 1-30 minutes', () {
      expect(commandPayload(CarCommand.start, 7, minutes: 15), 'start,7,15');
      expect(commandPayload(CarCommand.start, 7, minutes: 45), 'start,7,30');
      expect(commandPayload(CarCommand.stop, 7, minutes: 15), 'stop,7');
    });

    test('replies split into word and fields', () {
      final r = CarReply.parse('started,1793363706');
      expect(r.word, 'started');
      expect(r.ts, 1793363706);

      final online = CarReply.parse('online');
      expect(online.word, 'online');
      expect(online.ts, isNull);

      expect(CarReply.parse(' expired,42\n').ts, 42);
      expect(CarReply.parse('bad_command').word, 'bad_command');
      expect(CarReply.parse('busy,77').ts, 77);

      final started = CarReply.parse('started,100,15');
      expect(started.ts, 100);
      expect(started.minutes, 15);

      final refused = CarReply.parse('refused,100,hood_open');
      expect(refused.ts, 100);
      expect(refused.reason, 'hood_open');
    });

    test('self-stops carry a reason instead of a timestamp', () {
      expect(CarReply.parse('stopped,timer').stopReason, StopReason.timer);
      expect(CarReply.parse('stopped,brake').stopReason, StopReason.brake);
      expect(CarReply.parse('stopped,timer').ts, isNull);
      expect(CarReply.parse('stopped,100').stopReason, isNull);
      expect(CarReply.parse('stopped,sms').stopReason, isNull);
    });

    test('status answer is parsed', () {
      final s = CarStatus.from(
        CarReply.parse('status,1793363706,running,12,14.10,charging,closed'),
      )!;
      expect(s.running, isTrue);
      expect(s.minutesLeft, 12);
      expect(s.volts, 14.10);
      expect(s.battery, 'charging');
      expect(s.hoodOpen, isFalse);
      final noSensor = CarStatus.from(
        CarReply.parse('status,1,off,0,-,unknown,open'),
      )!;
      expect(noSensor.volts, isNull);
      expect(noSensor.hoodOpen, isTrue);
      expect(CarStatus.from(CarReply.parse('status,1')), isNull);
    });

    test('location answer is parsed', () {
      expect(commandPayload(CarCommand.locate, 9), 'locate,9');
      final r = CarReply.parse('location,1,47.91852,106.91722,8,0.0,9,0.9');
      final f = CarFix.from(r)!;
      expect(r.ts, 1);
      expect(f.lat, 47.91852);
      expect(f.lon, 106.91722);
      expect(f.age, const Duration(seconds: 8));
      expect(f.satellites, 9);
      expect(f.accuracyMeters, closeTo(4.5, 1e-9));
      expect(CarFix.isNone(r), isFalse);

      final none = CarReply.parse('location,1,none');
      expect(CarFix.isNone(none), isTrue);
      expect(CarFix.from(none), isNull);
    });

    test('SMS replies are recognised and carry no timestamp', () {
      final r = CarReply.parse('started,sms,15');
      expect(r.word, 'started');
      expect(r.viaSms, isTrue);
      expect(r.ts, isNull);
      expect(r.minutes, 15);
      expect(CarReply.parse('started,123').viaSms, isFalse);
    });
  });

  group('AppState with a car link', () {
    late FakeCarLink link;
    late AppState state;
    late Vehicle car;

    setUp(() {
      link = FakeCarLink();
      state = AppState(link: link);
      car = state.vehicles.firstWhere((v) => v.deviceId == '8831');
    });

    tearDown(() => state.dispose());

    test('only the car with a module is linked', () {
      expect(state.isLinked(car), isTrue);
      expect(state.vehicles.where(state.isLinked).length, 1);
      expect(AppState().isLinked(AppState().vehicles.first), isFalse);
    });

    test('online state comes from the link', () {
      expect(state.isOnline(car), isNull);
      link.online['8831'] = false;
      expect(state.isOnline(car), isFalse);
    });

    test('started / stopped replies drive the engine state', () {
      link.reply('8831', 'started,100');
      expect(car.engineOn, isTrue);
      link.reply('8831', 'stopped,101');
      expect(car.engineOn, isFalse);
    });

    test('sendToCar shows the pending command until the car answers', () async {
      final result = state.sendToCar(car, CarCommand.start);
      expect(car.sending, CarCommand.start);
      expect(link.sent.single, ('8831', CarCommand.start, null));

      link.next.complete(const CommandResult(CommandOutcome.expired));
      expect((await result).outcome, CommandOutcome.expired);
      expect(car.sending, isNull);
      // A rejected command must not flip the engine on.
      expect(car.engineOn, isFalse);
    });

    test('a start by SMS updates the car but is not logged as mine', () {
      link.reply('8831', 'started,sms,10');
      expect(car.engineOn, isTrue);
      expect(state.events.first.type, EventType.start);
      expect(state.events.first.by, isNull);
    });

    test('a reply to my own command is logged as mine', () async {
      final result = state.sendToCar(car, CarCommand.start);
      link.reply('8831', 'started,100');
      link.next.complete(const CommandResult(CommandOutcome.done));
      await result;
      expect(car.engineOn, isTrue);
      expect(state.events.first.by, same(state.drivers.first));
    });

    test('started uses the run time the car reports', () {
      link.reply('8831', 'started,100,20');
      expect(car.engineRemaining.inMinutes, inInclusiveRange(19, 20));
      // A second start only moves the end time; it is not a new start.
      final starts = state.events.where((e) => e.type == EventType.start);
      link.reply('8831', 'started,101,5');
      expect(car.engineRemaining.inMinutes, inInclusiveRange(4, 5));
      expect(
        state.events.where((e) => e.type == EventType.start).length,
        starts.length,
      );
    });

    test('starting shows until the final answer', () {
      link.reply('8831', 'starting,100');
      expect(car.starting, isTrue);
      expect(car.engineOn, isFalse);
      link.reply('8831', 'start_failed,100,no_start');
      expect(car.starting, isFalse);
      expect(car.engineOn, isFalse);
    });

    test('a refusal by the car is announced when nobody here asked', () async {
      final notices = <CarNotice>[];
      final sub = state.notices.listen(notices.add);
      link.reply('8831', 'refused,sms,hood_open');
      await Future<void>.delayed(Duration.zero);
      expect(car.hoodOpen, isTrue);
      expect(notices.single.message, contains('Капот'));
      await sub.cancel();
    });

    test('self-stops are logged and announced with the reason', () async {
      final notices = <CarNotice>[];
      final sub = state.notices.listen(notices.add);
      link.reply('8831', 'started,100,10');
      link.reply('8831', 'stopped,brake');
      await Future<void>.delayed(Duration.zero);
      expect(car.engineOn, isFalse);
      expect(state.events.first.type, EventType.safetyStop);
      expect(notices.single.message, contains('тоормос'));

      link.reply('8831', 'started,102,10');
      link.reply('8831', 'stopped,timer');
      expect(state.events.first.type, EventType.autoStop);
      await sub.cancel();
    });

    test('online asks for status, and status syncs the car quietly', () {
      link.reply('8831', 'online');
      expect(link.sent.last, ('8831', CarCommand.status, null));

      final logged = state.events.length;
      link.reply('8831', 'status,5,running,12,14.10,charging,closed');
      expect(car.engineOn, isTrue);
      expect(car.engineRemaining.inMinutes, inInclusiveRange(11, 12));
      expect(car.battery, 14.10);
      expect(state.events.length, logged);

      link.reply('8831', 'status,6,off,0,12.64,good,open');
      expect(car.engineOn, isFalse);
      expect(car.hoodOpen, isTrue);
      expect(state.events.length, logged);
    });

    test('online then asks where the car is', () async {
      link.reply('8831', 'online');
      await Future<void>.delayed(Duration.zero);
      expect(link.sent.map((s) => s.$2), [
        CarCommand.status,
        CarCommand.locate,
      ]);
    });

    test('location moves the car; none keeps the last known fix', () {
      expect(car.hasFix, isFalse);
      link.reply('8831', 'location,1,none');
      expect(car.noGps, isTrue);

      link.reply('8831', 'location,2,47.5,106.5,300,42.5,7,2.0');
      expect(car.location.latitude, 47.5);
      expect(car.location.longitude, 106.5);
      expect(car.noGps, isFalse);
      expect(car.fix!.speedKmh, 42.5);
      expect(
        DateTime.now().difference(car.fixAt!).inSeconds,
        inInclusiveRange(299, 302),
      );

      link.reply('8831', 'location,3,none');
      expect(car.noGps, isFalse);
      expect(car.location.latitude, 47.5);
    });

    test('fix age reads as minutes / hours', () {
      expect(fixAgeText(const Duration(seconds: 20)), contains('Дөнгөж'));
      expect(fixAgeText(const Duration(minutes: 5)), contains('5 мин'));
      expect(fixAgeText(const Duration(hours: 3)), contains('3 цаг'));
    });

    test('stop_failed keeps the engine on and warns others', () async {
      final notices = <CarNotice>[];
      final sub = state.notices.listen(notices.add);
      link.reply('8831', 'started,100,10');
      link.reply('8831', 'stop_failed,timer');
      await Future<void>.delayed(Duration.zero);
      expect(car.engineOn, isTrue);
      expect(car.engineEndsAt, isNull);
      expect(notices.single.message, contains('унтрааж чадсангүй'));
      expect(CarReply.parse('stop_failed,hood').stopReason, StopReason.hood);
      await sub.cancel();
    });

    test(
      'my own stop_failed is reported by the sender, not as a notice',
      () async {
        final notices = <CarNotice>[];
        final sub = state.notices.listen(notices.add);
        link.reply('8831', 'started,100,10');
        final result = state.sendToCar(car, CarCommand.stop);
        link.reply('8831', 'stop_failed,101');
        link.next.complete(const CommandResult(CommandOutcome.stopFailed));
        expect((await result).outcome, CommandOutcome.stopFailed);
        expect(car.engineOn, isTrue);
        expect(notices, isEmpty);
        await sub.cancel();
      },
    );

    test('lock / unlock send commands and follow the car', () async {
      expect(commandPayload(CarCommand.lock, 3), 'lock,3');
      expect(commandPayload(CarCommand.unlock, 3), 'unlock,3');

      final result = state.sendToCar(car, CarCommand.unlock);
      expect(link.sent.last, ('8831', CarCommand.unlock, null));
      expect(car.sending, CarCommand.unlock);
      link.reply('8831', 'unlocked,100');
      link.next.complete(const CommandResult(CommandOutcome.done));
      await result;
      expect(car.locked, isFalse);
      expect(state.events.first.type, EventType.unlock);
      expect(state.events.first.by, same(state.drivers.first));

      // By SMS: follows the car, not logged as mine.
      link.reply('8831', 'locked,sms');
      expect(car.locked, isTrue);
      expect(state.events.first.by, isNull);
    });

    test('a busy car leaves the lock state alone', () async {
      final before = car.locked;
      final result = state.sendToCar(car, CarCommand.unlock);
      link.reply('8831', 'busy,100');
      link.next.complete(const CommandResult(CommandOutcome.busy));
      expect((await result).outcome, CommandOutcome.busy);
      expect(car.locked, before);
    });

    test('engine,on / engine,off: started and switched off by hand', () {
      link.reply('8831', 'engine,on');
      expect(car.engineOn, isTrue);
      expect(car.runsByHand, isTrue);
      expect(state.events.first.type, EventType.manualStart);
      expect(state.events.first.by, isNull);

      link.reply('8831', 'engine,off');
      expect(car.engineOn, isFalse);
      expect(state.events.first.type, EventType.manualStop);

      // Repeats don't add more history.
      final logged = state.events.length;
      link.reply('8831', 'engine,off');
      expect(state.events.length, logged);
    });

    test('engine alert setting decides the hand-start notice', () async {
      final notices = <CarNotice>[];
      final sub = state.notices.listen(notices.add);
      state.engineAlert = false;
      link.reply('8831', 'engine,on');
      state.engineAlert = true;
      link.reply('8831', 'engine,off');
      await Future<void>.delayed(Duration.zero);
      expect(notices.single.message, contains('унтарлаа'));
      await sub.cancel();
    });

    test('one engine flag from every message', () {
      link.reply('8831', 'refused,100,engine_on');
      expect(car.engineOn, isTrue);
      link.reply('8831', 'status,101,off,0,12.6,good,-');
      expect(car.engineOn, isFalse);
      link.reply('8831', 'start_failed,102,engine_on');
      expect(car.engineOn, isTrue);
      link.reply('8831', 'start_failed,103,no_start');
      expect(car.engineOn, isFalse);
      link.reply('8831', 'status,104,manual,0,14.1,charging,-');
      expect(car.engineOn, isTrue);
      expect(car.runsByHand, isTrue);
      link.reply('8831', 'status,105,stopping,0,14.1,charging,-');
      expect(car.stopping, isTrue);
      link.reply('8831', 'status,106,running,8,14.1,charging,-');
      expect(car.stopping, isFalse);
      expect(car.runsByHand, isFalse);
      expect(car.engineRemaining.inMinutes, inInclusiveRange(7, 8));
    });

    test('hood "-" (no switch) leaves the hood alone', () {
      expect(
        CarStatus.from(CarReply.parse('status,1,off,0,12.6,good,-'))!.hoodOpen,
        isNull,
      );
      car.hoodOpen = false;
      link.reply('8831', 'status,1,off,0,12.6,good,-');
      expect(car.hoodOpen, isFalse);
    });

    test('status is asked again after a reconnect, once', () async {
      link.state = LinkState.disconnected;
      link.notifyListeners();
      link.state = LinkState.connected;
      link.notifyListeners();
      // The retained `online` right after doesn't ask a second time.
      link.reply('8831', 'online');
      await Future<void>.delayed(Duration.zero);
      expect(link.sent.where((s) => s.$2 == CarCommand.status).length, 1);
    });

    test('status 7th field: doors open / closed / none', () {
      CarStatus parse(String p) => CarStatus.from(CarReply.parse(p))!;
      expect(parse('status,1,off,0,12.6,good,-,open').doorsOpen, isTrue);
      expect(parse('status,1,off,0,12.6,good,-,closed').doorsOpen, isFalse);
      expect(parse('status,1,off,0,12.6,good,-,-').doorsOpen, isNull);
      // Older firmware: no 7th field at all.
      expect(parse('status,1,off,0,12.6,good,-').doorsOpen, isNull);
    });

    test('doors flag follows status and doors,open / doors,closed', () {
      // Unknown until the car reports: nothing shown.
      expect(car.doorsKnown, isFalse);

      link.reply('8831', 'status,1,off,0,12.6,good,-,closed');
      expect(car.doorsKnown, isTrue);
      expect(car.doorsOpen, isFalse);

      link.reply('8831', 'doors,open');
      expect(car.doorsOpen, isTrue);
      // Parked: an opening is logged.
      expect(state.events.first.type, EventType.doorsOpened);
      expect(state.events.first.by, isNull);

      link.reply('8831', 'doors,closed');
      expect(car.doorsOpen, isFalse);

      // No door wire: back to showing nothing.
      link.reply('8831', 'status,2,off,0,12.6,good,-,-');
      expect(car.doorsKnown, isFalse);
      expect(car.doorsOpen, isFalse);
    });

    test('doors opening while the engine runs is not logged', () {
      link.reply('8831', 'engine,on');
      final logged = state.events.length;
      link.reply('8831', 'doors,open');
      expect(car.doorsOpen, isTrue);
      expect(state.events.length, logged);
    });

    test(
      'door opening while parked notifies with the alarm alert on',
      () async {
        final notices = <CarNotice>[];
        final sub = state.notices.listen(notices.add);
        state.alarmAlert = true;
        link.reply('8831', 'doors,open');
        link.reply('8831', 'doors,open'); // repeat: no second notice
        await Future<void>.delayed(Duration.zero);
        expect(notices.single.message, contains('хаалга нээгдлээ'));
        await sub.cancel();
      },
    );

    test('status 8th field: alarm disarmed / armed / on / missing', () {
      CarStatus parse(String p) => CarStatus.from(CarReply.parse(p))!;
      expect(parse('status,1,off,0,12.6,good,-,closed,armed').alarm, 'armed');
      expect(parse('status,1,off,0,12.6,good,-,closed,on').alarm, 'on');
      expect(parse('status,1,off,0,12.6,good,-,closed').alarm, isNull);
      expect(commandPayload(CarCommand.arm, 5), 'arm,5');
      expect(commandPayload(CarCommand.disarm, 5), 'disarm,5');
    });

    test('alarm flag follows status, armed / disarmed and alarm on / off', () {
      expect(car.alarmKnown, isFalse);
      link.reply('8831', 'status,1,off,0,12.6,good,-,closed,disarmed');
      expect(car.alarmKnown, isTrue);
      expect(car.armed, isFalse);

      link.reply('8831', 'armed,sms');
      expect(car.armed, isTrue);
      expect(state.events.first.type, EventType.armed);
      expect(state.events.first.by, isNull);

      link.reply('8831', 'alarm,on,door');
      expect(car.alarming, isTrue);
      expect(car.alarmCause, 'door');
      expect(state.events.first.type, EventType.alarm);

      link.reply('8831', 'alarm,off');
      expect(car.alarming, isFalse);
      expect(car.armed, isTrue); // stays on guard

      link.reply('8831', 'status,2,off,0,12.6,good,-,closed,on');
      expect(car.alarming, isTrue);
      link.reply('8831', 'disarmed,3');
      expect(car.armed, isFalse);
      expect(car.alarming, isFalse);

      // Older firmware: no alarm shown at all.
      link.reply('8831', 'status,4,off,0,12.6,good,-,closed');
      expect(car.alarmKnown, isFalse);
    });

    test('alarm,on raises one urgent alert; repeats do not', () async {
      int alarmEvents() =>
          state.events.where((e) => e.type == EventType.alarm).length;
      final before = alarmEvents();
      final alarms = <Vehicle>[];
      final sub = state.alarms.listen(alarms.add);
      link.reply('8831', 'armed,1');
      link.reply('8831', 'alarm,on,sensor');
      link.reply('8831', 'alarm,on,door');
      await Future<void>.delayed(Duration.zero);
      expect(alarms, [car]);
      expect(car.alarmCause, 'door');
      expect(alarmEvents(), before + 1);
      await sub.cancel();
    });

    test('an armed car raises the alarm instead of the door notice', () async {
      final notices = <CarNotice>[];
      final sub = state.notices.listen(notices.add);
      state.alarmAlert = true;
      link.reply('8831', 'armed,1');
      link.reply('8831', 'doors,open');
      await Future<void>.delayed(Duration.zero);
      expect(notices, isEmpty);
      await sub.cancel();
    });

    test('disarm is sent and confirmed by the car', () async {
      link.reply('8831', 'armed,1');
      final result = state.sendToCar(car, CarCommand.disarm);
      expect(link.sent.last, ('8831', CarCommand.disarm, null));
      link.reply('8831', 'disarmed,2');
      link.next.complete(const CommandResult(CommandOutcome.done));
      await result;
      expect(car.armed, isFalse);
      expect(state.events.first.by, same(state.drivers.first));
    });

    test('battery_low updates the voltage and logs an alert', () {
      link.reply('8831', 'battery_low,12.05');
      expect(car.battery, 12.05);
      expect(state.events.first.type, EventType.lowBattery);
    });

    test('start sends the chosen run time', () {
      state.runtimeMinutes = 20;
      state.sendToCar(car, CarCommand.start, minutes: state.runtimeMinutes);
      expect(link.sent.last, ('8831', CarCommand.start, 20));
    });

    test('SMS fallback is offered only when the car is unreachable', () {
      link.online['8831'] = true;
      expect(state.needsSmsFallback(car), isFalse);
      link.online['8831'] = false;
      expect(state.needsSmsFallback(car), isTrue);
      link
        ..online['8831'] = true
        ..state = LinkState.failed;
      expect(state.needsSmsFallback(car), isTrue);
      expect(AppState().needsSmsFallback(AppState().vehicles.first), isFalse);
    });
  });

  testWidgets('map shows "no GPS" instead of a made-up position', (
    tester,
  ) async {
    final link = FakeCarLink();
    final state = AppState(link: link);
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: const MaterialApp(home: TrackScreen()),
      ),
    );
    await tester.pump();
    // Opening the map asks the car where it is.
    expect(link.sent.last.$2, CarCommand.locate);
    expect(find.text('Байршил авч байна…'), findsOneWidget);

    link.reply('8831', 'location,1,none');
    await tester.pump();
    expect(find.text('GPS байршил одоогоор алга'), findsOneWidget);
    expect(find.textContaining('Сүхбаатарын талбай'), findsNothing);

    // Stops the 45 s poll.
    await tester.pumpWidget(const SizedBox());
    state.dispose();
  });

  testWidgets('alarm,on shows an urgent alert whose Disarm works', (
    tester,
  ) async {
    final link = FakeCarLink();
    final state = AppState(link: link);
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: const MaterialApp(home: Shell()),
      ),
    );
    await tester.pump();
    link.reply('8831', 'armed,1');
    link.reply('8831', 'alarm,on,door');
    await tester.pump();
    await tester.pump();
    expect(find.text('ДОХИОЛОЛ АЖИЛЛАЖ БАЙНА'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Унтраах'));
    await tester.pump();
    expect(link.sent.last.$2, CarCommand.disarm);

    // The car confirms: the alarm stops and the alert closes by itself.
    link.reply('8831', 'disarmed,2');
    link.next.complete(const CommandResult(CommandOutcome.done));
    await tester.pumpAndSettle();
    expect(find.text('ДОХИОЛОЛ АЖИЛЛАЖ БАЙНА'), findsNothing);
    expect(state.vehicle.armed, isFalse);

    await tester.pumpWidget(const SizedBox());
    state.dispose();
  });

  testWidgets('home screen has the arm switch once the car reports it', (
    tester,
  ) async {
    final link = FakeCarLink();
    final state = AppState(link: link);
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    expect(find.byType(AlarmSwitchCard), findsNothing);
    link.reply('8831', 'status,1,off,0,12.6,good,-,closed,disarmed');
    await tester.pump();
    expect(find.byType(AlarmSwitchCard), findsOneWidget);
    expect(find.text('Хамгаалалтгүй'), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await tester.pump();
    expect(link.sent.last.$2, CarCommand.arm);
    link.reply('8831', 'armed,2');
    link.next.complete(const CommandResult(CommandOutcome.done));
    await tester.pumpAndSettle();
    expect(find.text('Хамгаалалтад байна'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    state.dispose();
  });
}
