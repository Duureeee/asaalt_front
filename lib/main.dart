import 'package:flutter/material.dart';

import 'app_state.dart';
import 'auth/auth_service.dart';
import 'background/alarm_watch.dart';
import 'car_link/car_link.dart';
import 'data/photo_store.dart';
import 'data/pin_store.dart';
import 'data/store.dart';
import 'screens/onboarding/welcome_screen.dart';
import 'screens/link_car_screen.dart';
import 'screens/onboarding/pin_screen.dart';
import 'screens/onboarding/profile_setup_screen.dart';
import 'shell.dart';
import 'theme.dart';

/// Only matters while Firebase isn't set up (no real sign-in): true shows the
/// welcome / phone / PIN screens as a mockup, false opens straight on the
/// main screen. With Firebase the app asks for sign-in whenever nobody is
/// signed in, and remembers the user between launches.
const bool kShowOnboarding = false;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Real sign-in only when the Firebase project is set up.
  final auth = await createAuthService();
  // Real car link only when a broker password was passed at build time;
  // otherwise the app runs on demo data.
  final link = createCarLink();
  link?.connect();
  // The database comes with Firebase: same project as the sign-in.
  final state = AppState(
    link: link,
    auth: auth,
    store: auth == null ? null : FirestoreStore(),
    photos: createPhotoStore(),
    // The app PIN, on this phone only (with sign-in).
    pins: auth == null ? null : SecurePinStore(),
  );
  // Alarm notifications while the app is closed (Android).
  AlarmWatch.attach(state);
  runApp(AsaaltApp(state: state));
}

class AsaaltApp extends StatelessWidget {
  const AsaaltApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final auth = state.auth;
    final askSignIn = auth == null ? kShowOnboarding : !auth.signedIn;
    return AppScope(
      state: state,
      child: MaterialApp(
        title: 'asaaltv2',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: askSignIn ? const WelcomeScreen() : const RootScreen(),
      ),
    );
  }
}

/// The main app shell, shown once onboarding is complete. Signed in, the
/// app only opens once the account's data is loaded and it has a car.
class RootScreen extends StatelessWidget {
  const RootScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    // Signed out (or 5 wrong PINs): back to the start.
    if (s.store != null && s.auth != null && !s.auth!.signedIn) {
      return const WelcomeScreen();
    }
    if (!s.realCarsOnly) return const Shell(); // demo mode
    if (s.cloudError != null && !s.cloudLoading) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(s.cloudError!, style: const TextStyle(color: AppColors.red)),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: s.retryCloud,
                child: const Text('Дахин оролдох'),
              ),
            ],
          ),
        ),
      );
    }
    if (!s.cloudReady || s.cloudLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    // Sign-up / unlock steps, in order.
    if (!s.profileDone) return const ProfileSetupScreen();
    if (s.pinSet == false) return const PinScreen(setup: true);
    if (!s.unlocked) return const PinScreen();
    if (s.vehicles.isEmpty) return const LinkCarScreen(first: true);
    return const Shell();
  }
}
