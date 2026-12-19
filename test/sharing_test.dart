import 'package:asaaltv2/app_state.dart';
import 'package:asaaltv2/auth/auth_service.dart';
import 'package:asaaltv2/data/store.dart';
import 'package:flutter/material.dart' show Color;
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

class _Auth extends AuthService {
  _Auth(this.uid, this.phone);
  @override
  final String? uid;
  @override
  final String? phone;
  @override
  Future<void> sendCode(String phone) async {}
  @override
  Future<void> confirmCode(String code) async {}
  @override
  Future<void> signOut() async {}
}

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
  test('phone numbers are normalised', () {
    expect(normalizePhone('9911 2233'), '+97699112233');
    expect(normalizePhone('+976 9911-2233'), '+97699112233');
    expect(normalizePhone('97699112233'), '+97699112233');
    expect(normalizePhone('a@b.mn'), isNull);
    expect(normalizePhone('123'), isNull);
  });

  testWidgets('sharing by phone gives the other account the cars', (t) async {
    final store = MemoryStore();
    // The friend signs in once, so their number is known.
    final friend = AppState(auth: _Auth('u2', '+97688001122'), store: store);
    await settle(t);
    friend.dispose();

    final owner = AppState(auth: _Auth('u1', '+97699112233'), store: store);
    await settle(t);
    addCar(owner, '111');
    addCar(owner, '222');
    await settle(t);
    expect(owner.canShare, isTrue);

    final missing = await owner.shareWith('9900 0000');
    expect(missing.error, isNotNull);
    expect((await owner.shareWith('9911 2233')).error, isNotNull); // own

    final r = await owner.shareWith('8800 1122');
    expect(r.error, isNull);
    expect(r.uid, 'u2');

    final again = AppState(auth: _Auth('u2', '+97688001122'), store: store);
    await settle(t);
    final shared = again.vehicles.where((v) => v.sharedWithMe).toList();
    expect(shared, hasLength(2)); // the owner's two cars
    again.dispose();

    // Removing the driver takes the access away.
    final d = Driver(
      name: 'x',
      contact: '8800 1122',
      role: DriverRole.family,
      color: const Color(0xFF000000),
      uid: 'u2',
    );
    await owner.unshare(d);
    final after = AppState(auth: _Auth('u2', '+97688001122'), store: store);
    await settle(t);
    expect(after.vehicles.where((v) => v.sharedWithMe), isEmpty);
    after.dispose();
    owner.dispose();
  });

  testWidgets('a module ID typed in links the car', (t) async {
    final s = AppState();
    final v = s.vehicles[1];
    expect(v.deviceId, isNull);
    s.setDeviceId(v, '1234');
    expect(v.deviceId, '1234');
    s.setDeviceId(v, null);
    expect(v.deviceId, isNull);
    s.dispose();
  });
}
