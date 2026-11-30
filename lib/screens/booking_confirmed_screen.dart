import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../main.dart';
import '../models.dart';
import '../widgets.dart';
import 'home_shell.dart';

class BookingConfirmedScreen extends StatelessWidget {
  const BookingConfirmedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final a = ModalRoute.of(context)!.settings.arguments as Appointment;
    final state = context.read<AppState>();
    final doctor = state.doctorById(a.doctorId);
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 32, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(
                CupertinoIcons.checkmark_circle_fill,
                size: 64,
                color: cs.primary,
              ),
              const SizedBox(height: 16),
              Text(
                "You're Booked",
                style: t.headlineMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                '${relativeDay(a.start, state.now)} at ${doctor.clinic}. You can change or cancel it from Appointments',
                style: t.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 28),
              AppointmentPass(appointment: a, doctor: doctor),
              const Spacer(),
              LoadingButton(
                onPressed: () async => Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const HomeShell(initialTab: 1),
                  ),
                  (_) => false,
                ),
                child: const Text('View Appointments'),
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: () => Navigator.pushNamedAndRemoveUntil(
                  context,
                  Routes.home,
                  (_) => false,
                ),
                child: const Text('Back to Doctors'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
