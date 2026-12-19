import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:asaaltv2/data/pin_store.dart';
import 'package:asaaltv2/data/store.dart';

import 'package:asaaltv2/app_state.dart';
import 'package:asaaltv2/auth/auth_service.dart';
import 'package:asaaltv2/main.dart';
import 'package:asaaltv2/screens/settings_screen.dart';

/// In-memory stand-in for Firebase sign-in. The right code is 123456.
class FakeAuth extends AuthService {
  FakeAuth({this.phone});

  final sentTo = <String>[];
  String? _codePhone;

  @override
  String? phone;

  @override
  String? get uid => phone == null ? null : 'user-1';

  @override
  Future<void> sendCode(String phone) async {
    if (phone == '+97600000000') {
      throw const AuthFailure('Утасны дугаар буруу байна.');
    }
    sentTo.add(phone);
    _codePhone = phone;
  }

  @override
  Future<void> confirmCode(String code) async {
    if (code != '123456') throw const AuthFailure('Код буруу байна.');
    autoSignIn();
  }

  /// What Android does when it reads the SMS by itself.
  void autoSignIn() {
    phone = _codePhone;
    notifyListeners();
  }

  @override
  Future<void> signOut() async {
    phone = null;
    notifyListeners();
  }
}

void main() {
  /// A phone-sized screen, so the welcome screen fits.
  void phoneScreen(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  /// Lets a tap's work and the screen change after it finish.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  /// Opens the app signed out and goes as far as the code screen.
  Future<void> openCodeScreen(WidgetTester tester, FakeAuth auth) async {
    await tester.pumpWidget(
      AsaaltApp(
        state: AppState(
          auth: auth,
          store: MemoryStore(),
          pins: MemoryPinStore(),
        ),
      ),
    );
    await tester.tap(find.text('Эхлэх'));
    await settle(tester);
    // Terms first: the button stays off until the box is ticked.
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.tap(find.text('Үргэлжлүүлэх'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), '99112233');
    await tester.pump();
    await tester.tap(find.text('Үргэлжлүүлэх'));
    await settle(tester);
    expect(find.text('Баталгаажуулах код'), findsOneWidget);
  }

  testWidgets('Nobody signed in: the app asks for sign-in', (tester) async {
    phoneScreen(tester);
    await tester.pumpWidget(AsaaltApp(state: AppState(auth: FakeAuth())));
    await tester.pump();

    expect(find.text('Эхлэх'), findsOneWidget);
    expect(find.text('Нүүр'), findsNothing);
  });

  testWidgets('Already signed in: the app opens on the main screen', (
    tester,
  ) async {
    final state = AppState(auth: FakeAuth(phone: '+97699112233'));
    await tester.pumpWidget(AsaaltApp(state: state));
    await tester.pump();

    expect(find.text('Нүүр'), findsOneWidget);
    expect(state.profile.phone, '+976 9911 2233');
  });

  testWidgets('A wrong code is refused, the right one signs in', (
    tester,
  ) async {
    phoneScreen(tester);
    final auth = FakeAuth();
    await openCodeScreen(tester, auth);
    expect(auth.sentTo, ['+97699112233']);

    await tester.enterText(find.byType(TextField), '000000');
    await settle(tester);
    expect(find.text('Код буруу байна.'), findsOneWidget);
    expect(auth.signedIn, isFalse);

    await tester.enterText(find.byType(TextField), '123456');
    await settle(tester);
    expect(auth.signedIn, isTrue);
    // A new account: the profile step comes next.
    expect(find.text('Таны мэдээлэл'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2)); // pending save
  });

  testWidgets('A number that cannot get a code shows why', (tester) async {
    phoneScreen(tester);
    final auth = FakeAuth();
    await tester.pumpWidget(AsaaltApp(state: AppState(auth: auth)));
    await tester.tap(find.text('Эхлэх'));
    await settle(tester);
    // Terms first: the button stays off until the box is ticked.
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.tap(find.text('Үргэлжлүүлэх'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), '00000000');
    await tester.pump();
    await tester.tap(find.text('Үргэлжлүүлэх'));
    await settle(tester);

    expect(find.text('Утасны дугаар буруу байна.'), findsOneWidget);
    expect(find.text('Баталгаажуулах код'), findsNothing);
  });

  testWidgets('Signing in without typing the code moves on by itself', (
    tester,
  ) async {
    phoneScreen(tester);
    final auth = FakeAuth();
    await openCodeScreen(tester, auth);

    auth.autoSignIn();
    await settle(tester);
    expect(find.text('Таны мэдээлэл'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2)); // pending save
  });

  testWidgets('Signing out goes back to the welcome screen', (tester) async {
    phoneScreen(tester);
    final auth = FakeAuth(phone: '+97699112233');
    await tester.pumpWidget(
      AppScope(
        state: AppState(auth: auth),
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    // The tile is at the bottom of the list: scroll down to it first.
    await tester.drag(find.byType(ListView), const Offset(0, -1000));
    await tester.pump();
    expect(find.text('+976 9911 2233'), findsOneWidget);

    await tester.tap(find.text('Гарах'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Гарах'));
    await settle(tester);

    expect(auth.signedIn, isFalse);
    expect(find.text('Эхлэх'), findsOneWidget);
  });

  testWidgets('New account: profile, then PIN, then link a car', (
    tester,
  ) async {
    phoneScreen(tester);
    final pins = MemoryPinStore();
    final state = AppState(
      auth: FakeAuth(phone: '+97699112233'),
      store: MemoryStore(),
      pins: pins,
    );
    await tester.pumpWidget(AsaaltApp(state: state));
    await settle(tester);

    // Profile: the sample name is gone and a name is required.
    expect(find.text('Таны мэдээлэл'), findsOneWidget);
    await tester.tap(find.text('Хадгалах'));
    await tester.pump();
    expect(find.text('Овог, нэрээ оруулна уу'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Овог'), 'Бат');
    await tester.enterText(find.widgetWithText(TextField, 'Нэр'), 'Дорж');
    await tester.tap(find.text('Хадгалах'));
    await settle(tester);
    expect(state.profile.fullName, 'Дорж Бат');

    // PIN, typed twice, saved on the phone.
    expect(find.text('Шинэ ПИН код'), findsOneWidget);
    Future<void> type(String pin) async {
      for (final d in pin.split('')) {
        await tester.tap(find.text(d).last);
        await tester.pump();
      }
      await settle(tester);
    }

    await type('1234');
    expect(find.text('ПИН кодоо давтана уу'), findsOneWidget);
    await type('1234');
    expect(await pins.check('1234'), isTrue);

    // No car yet: only the link screen.
    expect(find.text('Машинаа холбох'), findsOneWidget);
    expect(find.text('Урилгын код'), findsOneWidget);
    state.dispose();
  });
}
