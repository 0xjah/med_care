import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app_state.dart';
import 'data/backend.dart';
import 'data/demo_backend.dart';
import 'data/firebase_backend.dart';
import 'firebase_options.dart';
import 'screens/booking_confirmed_screen.dart';
import 'screens/book_screen.dart';
import 'screens/edit_profile_screen.dart';
import 'screens/home_shell.dart';
import 'screens/sign_in_screen.dart';
import 'screens/sign_up_screen.dart';
import 'screens/staff_dashboard_screen.dart';
import 'theme.dart';
import 'widgets.dart';

/// `flutter run --dart-define=DEMO=true` runs offline on sample data.
const _demo = bool.fromEnvironment('DEMO');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final Backend backend;
  if (_demo) {
    backend = DemoBackend();
  } else {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    backend = FirebaseBackend();
  }
  runApp(
    ChangeNotifierProvider(
      create: (_) => AppState(backend),
      child: const MedCareApp(),
    ),
  );
}

class Routes {
  static const root = '/';
  static const signUp = '/sign-up';
  static const home = '/home';
  static const book = '/book';
  static const confirmed = '/confirmed';
  static const editProfile = '/edit-profile';
  static const staff = '/staff';
}

class MedCareApp extends StatelessWidget {
  const MedCareApp({super.key});

  @override
  Widget build(BuildContext context) {
    final mode = context.select((AppState s) => s.themeMode);
    return MaterialApp(
      title: 'Med-Care',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: mode,
      initialRoute: Routes.root,
      routes: {
        Routes.root: (_) => const AuthGate(),
        Routes.signUp: (_) => const SignUpScreen(),
        Routes.home: (_) => const HomeShell(),
        Routes.book: (_) => const BookScreen(),
        Routes.confirmed: (_) => const BookingConfirmedScreen(),
        Routes.editProfile: (_) => const EditProfileScreen(),
        Routes.staff: (_) => const StaffDashboardScreen(),
      },
    );
  }
}

/// Shows the right first screen for the auth state, and switches on its own
/// when the user signs in or out (sessions survive app restarts).
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final user = state.currentUser;
    if (!state.authResolved) {
      return const Scaffold(body: Center(child: Logomark()));
    }
    if (user == null) return const SignInScreen();
    return user.isStaff ? const StaffDashboardScreen() : const HomeShell();
  }
}
