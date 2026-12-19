import 'package:asaaltv2/app_state.dart';
import 'package:asaaltv2/auth/auth_service.dart';
import 'package:asaaltv2/data/codec.dart';
import 'package:asaaltv2/data/store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

class _Auth extends AuthService {
  _Auth(this.uid);
  @override
  String? uid;
  @override
  String? get phone => uid == null ? null : '+97699001122';
  @override
  Future<void> sendCode(String phone) async {}
  @override
  Future<void> confirmCode(String code) async {}
  @override
  Future<void> signOut() async {
    uid = null;
    notifyListeners();
  }

  void signIn(String id) {
    uid = id;
    notifyListeners();
  }
}

/// Lets the loading and the 1 s save timer finish.
Future<void> settle(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(seconds: 2));
}

/// Adds a linked car, as linkCar does once the car has answered.
void addCar(AppState s, String device) => s.update(() {
  s.vehicles.add(
    Vehicle(
      id: s.newVehicleId(),
      name: 'Car $device',
      year: '',
      make: '',
      model: '',
      serial: '',
      location: const LatLng(47.9, 106.9),
      address: '',
      color: const Color(0xFF000000),
      deviceId: device,
    ),
  );
  s.selectedIndex = s.vehicles.length - 1;
});

void main() {
  testWidgets('first sign-in starts with no cars; a linked car is saved', (
    t,
  ) async {
    final store = MemoryStore();
    final s = AppState(auth: _Auth('u1'), store: store);
    await settle(t);
    expect(store.users.keys, ['u1']);
    expect(s.vehicles, isEmpty);
    expect(s.events, isEmpty);

    addCar(s, '861234567890123');
    await settle(t);
    final m = store.vehicles.values.single;
    expect(m['deviceId'], '861234567890123');
    expect(m['ownerUid'], 'u1');
    expect(m['memberUids'], ['u1']);
    s.dispose();
  });

  testWidgets('old sample cars without a module are deleted', (t) async {
    final store = MemoryStore()
      ..users['u1'] = {}
      ..vehicles['old'] = {
        'name': 'Sample',
        'ownerUid': 'u1',
        'memberUids': ['u1'],
      }
      ..vehicles['real'] = {
        'name': 'Real',
        'deviceId': '8831',
        'ownerUid': 'u1',
        'memberUids': ['u1'],
      };
    final s = AppState(auth: _Auth('u1'), store: store);
    await settle(t);
    expect(s.vehicles.map((v) => v.name), ['Real']);
    expect(store.vehicles.keys, ['real']);
    s.dispose();
  });

  testWidgets('changes are saved and come back on the next launch', (t) async {
    final store = MemoryStore();
    final a = AppState(auth: _Auth('u1'), store: store);
    await settle(t);
    addCar(a, '8831');

    a.update(() {
      a.vehicle.name = 'Ээжийн Приус';
      a.profile.firstName = 'Тэмүүлэн';
      a.runtimeMinutes = 20;
      a.metric = false;
      a.hiddenSections = {HomeSection.driving};
      a.schedules.add(
        StartSchedule(time: const TimeOfDay(hour: 6, minute: 5), days: {6, 7}),
      );
      a.drivers.add(
        Driver(
          name: 'Сараа',
          contact: '+976 8800 1122',
          role: DriverRole.family,
          color: const Color(0xFF22AA55),
        ),
      );
    });
    a.siren(a.vehicle);
    await settle(t);
    a.dispose();

    final b = AppState(auth: _Auth('u1'), store: store);
    await settle(t);
    expect(b.vehicles.map((v) => v.name), contains('Ээжийн Приус'));
    expect(b.profile.firstName, 'Тэмүүлэн');
    expect(b.runtimeMinutes, 20);
    expect(b.metric, isFalse);
    expect(b.hiddenSections, {HomeSection.driving});
    expect(b.schedules, hasLength(1)); // new accounts start with none
    expect(b.schedules.single.days, {6, 7});
    expect(b.drivers.map((d) => d.name), contains('Сараа'));
    expect(b.drivers.where((d) => d.isMe), hasLength(1));
    expect(b.events.single.type, EventType.siren);
    expect(b.events.single.by?.isMe, isTrue);
    b.dispose();
  });

  testWidgets('live readings do not cause writes', (t) async {
    final store = MemoryStore();
    final s = AppState(auth: _Auth('u1'), store: store);
    await settle(t);
    addCar(s, '8831');
    await settle(t);
    final before = store.writes;

    s.update(() {
      s.vehicle.battery = 13.9;
      s.vehicle.insideTemp = 4;
      s.vehicle.doorsOpen = true;
    });
    await settle(t);
    expect(store.writes, before);
    s.dispose();
  });

  testWidgets('each user only gets their own cars', (t) async {
    final store = MemoryStore();
    final a = AppState(auth: _Auth('u1'), store: store);
    await settle(t);
    addCar(a, '8831');
    a.update(() => a.vehicle.name = 'Миний');
    await settle(t);
    a.dispose();

    final b = AppState(auth: _Auth('u2'), store: store);
    await settle(t);
    expect(store.vehicles, hasLength(1));
    expect(b.vehicles, isEmpty);
    b.dispose();
  });

  testWidgets('nothing is saved while signed out', (t) async {
    final store = MemoryStore();
    final auth = _Auth(null);
    final s = AppState(auth: auth, store: store);
    await settle(t);
    s.update(() => s.vehicle.name = 'x');
    s.siren(s.vehicle);
    await settle(t);
    expect(store.writes, 0);

    // Signing in later loads (here: first-time saves) the account.
    auth.signIn('u9');
    await settle(t);
    expect(store.users.keys, ['u9']);
    s.dispose();
  });

  test('a car record survives the round trip', () {
    final v = Vehicle(
      id: 'c1',
      name: 'N',
      year: '2010',
      make: 'Toyota',
      model: 'Prius',
      serial: 'S',
      plate: '1111 УБА',
      deviceId: '8831',
      simNumber: '+97688000000',
      location: const LatLng(47.9, 106.9),
      address: 'A',
      color: const Color(0xFF123456),
    );
    final back = vehicleFromMap('c1', vehicleToMap(v));
    expect(vehicleToMap(back), vehicleToMap(v));
  });

  test('old or broken records still load', () {
    final v = vehicleFromMap('c1', {'name': 'Only a name'});
    expect(v.name, 'Only a name');
    expect(v.deviceId, isNull);
    final me = Driver(
      name: 'me',
      contact: '',
      role: DriverRole.owner,
      color: const Color(0xFF000000),
      isMe: true,
    );
    expect(
      eventFromMap({'type': 'noSuchType', 'time': DateTime(2026)}, v, me),
      isNull,
    );
    expect(eventFromMap({'type': 'start'}, v, me), isNull);
  });
}
