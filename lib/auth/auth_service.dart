import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../firebase_options.dart';

// Who is using the app. Sign-in is by phone number and a 6-digit SMS code.
//
// The screens only know [AuthService]; only [FirebaseAuthService] knows about
// Firebase, the same way only MqttCarLink knows about MQTT.

/// A sign-in problem, with a message ready to show the user.
class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Tells its listeners whenever someone signs in or out.
abstract class AuthService extends ChangeNotifier {
  /// Stable id of the signed-in user, or null when nobody is signed in.
  String? get uid;

  /// Their phone number as `+97699112233`.
  String? get phone;

  bool get signedIn => uid != null;

  /// Texts a 6-digit code to [phone] (`+97699112233`). Call it again to
  /// resend. On Android the phone may read the SMS by itself and sign in
  /// without [confirmCode]; watch [signedIn] for that.
  Future<void> sendCode(String phone);

  /// Signs in with the code from the SMS.
  Future<void> confirmCode(String code);

  Future<void> signOut();
}

/// Firebase sign-in when the project is set up for this platform. Otherwise
/// null and the app runs without sign-in, like createCarLink() without a
/// broker password.
Future<AuthService?> createAuthService() async {
  // `--dart-define=DEMO=true`: sample data only, no sign-in or database.
  // Handy for screenshots and showing the app without an account.
  if (const bool.fromEnvironment('DEMO')) return null;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } on UnsupportedError catch (e) {
    debugPrint('[auth] no sign-in: ${e.message}');
    return null;
  }
  // The saved session loads in the background on the web. Wait for it so the
  // first screen is the right one.
  await FirebaseAuth.instance.authStateChanges().first.timeout(
    const Duration(seconds: 5),
    onTimeout: () => null,
  );
  return FirebaseAuthService();
}

class FirebaseAuthService extends AuthService {
  FirebaseAuthService() {
    _changes = _auth.authStateChanges().listen((_) => notifyListeners());
  }

  final _auth = FirebaseAuth.instance;
  late final StreamSubscription<User?> _changes;

  /// The number the last code went to, and what Firebase needs to check that
  /// code or to send it again.
  String? _codePhone;
  String? _verificationId;
  int? _resendToken;
  ConfirmationResult? _webCode;

  @override
  String? get uid => _auth.currentUser?.uid;

  @override
  String? get phone => _auth.currentUser?.phoneNumber;

  @override
  Future<void> sendCode(String phone) async {
    final resend = phone == _codePhone ? _resendToken : null;
    _codePhone = phone;
    try {
      if (kIsWeb) {
        // The browser shows a "not a robot" check, then sends the SMS.
        _webCode = await _auth.signInWithPhoneNumber(phone);
        return;
      }
      // On phones the answer comes through the callbacks, not the Future.
      final sent = Completer<void>();
      void done([Object? error]) {
        if (sent.isCompleted) return;
        error == null ? sent.complete() : sent.completeError(error);
      }

      await _auth.verifyPhoneNumber(
        phoneNumber: phone,
        timeout: const Duration(seconds: 60),
        forceResendingToken: resend,
        verificationCompleted: (credential) async {
          // Android read the SMS by itself: no code to type.
          try {
            await _auth.signInWithCredential(credential);
            done();
          } on FirebaseAuthException catch (e) {
            done(_failure(e));
          }
        },
        verificationFailed: (e) => done(_failure(e)),
        codeSent: (id, token) {
          _verificationId = id;
          _resendToken = token;
          done();
        },
        codeAutoRetrievalTimeout: (id) => _verificationId = id,
      );
      await sent.future.timeout(
        const Duration(minutes: 2),
        onTimeout: () =>
            throw const AuthFailure('Код илгээж чадсангүй. Дахин оролдоно уу.'),
      );
    } on FirebaseAuthException catch (e) {
      throw _failure(e);
    }
  }

  @override
  Future<void> confirmCode(String code) async {
    try {
      if (kIsWeb) {
        final sent = _webCode;
        if (sent == null) throw const AuthFailure(_noCode);
        await sent.confirm(code);
        return;
      }
      final id = _verificationId;
      if (id == null) throw const AuthFailure(_noCode);
      await _auth.signInWithCredential(
        PhoneAuthProvider.credential(verificationId: id, smsCode: code),
      );
    } on FirebaseAuthException catch (e) {
      throw _failure(e);
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  void dispose() {
    _changes.cancel();
    super.dispose();
  }

  static const _noCode = 'Эхлээд код авна уу.';

  /// Firebase error codes in the user's words. Unknown ones keep their code
  /// so a set-up mistake (for example a missing app fingerprint) can be found.
  static AuthFailure _failure(FirebaseAuthException e) {
    debugPrint('[auth] ${e.code}: ${e.message}');
    return AuthFailure(switch (e.code) {
      'invalid-phone-number' => 'Утасны дугаар буруу байна.',
      'invalid-verification-code' => 'Код буруу байна.',
      'session-expired' ||
      'code-expired' => 'Кодын хугацаа дууссан. Дахин илгээнэ үү.',
      'too-many-requests' || 'quota-exceeded' =>
        'Хэт олон удаа оролдлоо. Түр хүлээгээд дахин оролдоно уу.',
      'network-request-failed' => 'Интернэт холболтоо шалгана уу.',
      _ => 'Алдаа гарлаа. Дахин оролдоно уу. (${e.code})',
    });
  }
}
