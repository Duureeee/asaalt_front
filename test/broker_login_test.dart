import 'package:asaaltv2/app_state.dart';
import 'package:asaaltv2/auth/auth_service.dart';
import 'package:asaaltv2/car_link/car_link.dart';
import 'package:asaaltv2/data/store.dart';
import 'package:flutter_test/flutter_test.dart';

import 'car_link_test.dart' show FakeCarLink;

class _Auth extends AuthService {
  _Auth(this.uid);
  @override
  String? uid;
  @override
  String? get phone => null;
  @override
  Future<void> sendCode(String phone) async {}
  @override
  Future<void> confirmCode(String code) async {}
  @override
  Future<void> signOut() async {
    uid = null;
    notifyListeners();
  }
}

Future<void> settle(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(seconds: 2));
}

void main() {
  testWidgets('a release build connects with the login from Firestore', (
    t,
  ) async {
    final store = MemoryStore()
      ..private['u1'] = {'mqttUsername': 'user-u1', 'mqttPassword': 'p'};
    final made = <String>[];
    final auth = _Auth('u1');
    final s = AppState(auth: auth, store: store)
      ..makeLink = (u, p) {
        made.add(u);
        return FakeCarLink();
      };
    await settle(t);
    expect(made, ['user-u1']);
    expect(s.link, isNotNull);

    // Signing out drops the account's connection.
    await auth.signOut();
    await settle(t);
    expect(s.link, isNull);
    s.dispose();
  });

  testWidgets('no login stored: demo mode, no error', (t) async {
    final s = AppState(auth: _Auth('u1'), store: MemoryStore());
    await settle(t);
    expect(s.link, isNull);
    expect(s.cloudError, isNull);
    s.dispose();
  });

  testWidgets('a login built into the app is kept', (t) async {
    final built = FakeCarLink();
    final store = MemoryStore()
      ..private['u1'] = {'mqttUsername': 'x', 'mqttPassword': 'y'};
    final s = AppState(link: built, auth: _Auth('u1'), store: store);
    await settle(t);
    expect(identical(s.link, built), isTrue);
    s.dispose();
  });

  testWidgets('signed in: a car is linked only if it answers', (t) async {
    final store = MemoryStore()
      ..private['u1'] = {'mqttUsername': 'u', 'mqttPassword': 'p'};
    final link = FakeCarLink();
    final s = AppState(auth: _Auth('u1'), store: store)
      ..makeLink = (u, p) => link;
    await settle(t);
    expect(s.realCarsOnly, isTrue);
    expect(s.vehicles, isEmpty);

    expect(await s.linkCar('Prius', '861234567890123'), isNull);
    expect(s.vehicles.single.deviceId, '861234567890123');
    expect(await s.linkCar('Again', '861234567890123'), isNotNull);

    // Controls stay blocked until the car is online.
    final v = s.vehicles.single;
    expect(s.canControl(v), isFalse);
    expect(s.needsSmsFallback(v), isTrue);
    link.online['861234567890123'] = true;
    expect(s.canControl(v), isTrue);
    s.dispose();
  });

  testWidgets('signed in without a broker login: no linking, no control', (
    t,
  ) async {
    final s = AppState(auth: _Auth('u1'), store: MemoryStore());
    await settle(t);
    expect(await s.linkCar('Prius', '8831'), contains('эрх'));
    expect(s.vehicles, isEmpty);
    s.dispose();
  });

  testWidgets('demo mode (not signed in) is not blocked', (t) async {
    final s = AppState();
    expect(s.canControl(s.vehicle), isTrue);
    s.dispose();
  });

  test('the siren command is siren,<unix seconds>', () {
    expect(commandPayload(CarCommand.siren, 1793363706), 'siren,1793363706');
  });
}
