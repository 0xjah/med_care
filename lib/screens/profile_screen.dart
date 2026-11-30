import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../main.dart';
import '../models.dart';
import '../widgets.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _edit(BuildContext context) async {
    // Edit profile pops with true when it saved (return data from a screen).
    final saved = await Navigator.pushNamed(context, Routes.editProfile);
    if (saved == true && context.mounted) showMessage(context, 'Profile saved');
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final user = state.currentUser;
    if (user == null) {
      return const SizedBox.shrink(); // signed out, route is being replaced
    }
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    String orDash(String v) => v.isEmpty ? 'Not set' : v;
    final visits = state.myPast
        .where((a) => a.status == AppointmentStatus.completed)
        .length;
    const margin = EdgeInsets.fromLTRB(16, 0, 16, 0);

    return CustomScrollView(
      slivers: [
        CupertinoSliverNavigationBar(
          largeTitle: const Text('Profile'),
          transitionBetweenRoutes: false,
          trailing: CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: () => _edit(context),
            child: const Text('Edit'),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Column(
              children: [
                Initials(user.initials, size: 88),
                const SizedBox(height: 12),
                Text(
                  user.name,
                  style: t.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                Text(
                  user.email,
                  style: t.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 4),
                Text(
                  '$visits completed ${visits == 1 ? 'visit' : 'visits'}',
                  style: t.bodySmall,
                ),
              ],
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SectionLabel('Personal details')),
        SliverToBoxAdapter(
          child: CupertinoListSection.insetGrouped(
            margin: margin,
            backgroundColor: Colors.transparent,
            hasLeading: true,
            children: [
              _row(context, CupertinoIcons.phone, 'Phone', orDash(user.phone)),
              _row(
                context,
                CupertinoIcons.gift,
                'Date of Birth',
                orDash(user.dateOfBirth),
              ),
              _row(
                context,
                CupertinoIcons.drop,
                'Blood Type',
                orDash(user.bloodType),
              ),
            ],
          ),
        ),
        const SliverToBoxAdapter(child: SectionLabel('Appearance')),
        SliverToBoxAdapter(
          child: Padding(
            padding: margin,
            child: CupertinoSlidingSegmentedControl<ThemeMode>(
              groupValue: state.themeMode,
              onValueChanged: (m) => state.setThemeMode(m ?? ThemeMode.system),
              children: const {
                ThemeMode.light: Padding(
                  padding: EdgeInsets.symmetric(vertical: 6),
                  child: Text('Light'),
                ),
                ThemeMode.dark: Padding(
                  padding: EdgeInsets.symmetric(vertical: 6),
                  child: Text('Dark'),
                ),
                ThemeMode.system: Padding(
                  padding: EdgeInsets.symmetric(vertical: 6),
                  child: Text('Automatic'),
                ),
              },
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: CupertinoListSection.insetGrouped(
            margin: const EdgeInsets.fromLTRB(16, 32, 16, 32),
            backgroundColor: Colors.transparent,
            children: [
              CupertinoListTile(
                title: Center(
                  child: Text('Sign Out', style: TextStyle(color: cs.error)),
                ),
                onTap: () => signOut(context),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _row(
    BuildContext context,
    IconData icon,
    String label,
    String value,
  ) => CupertinoListTile(
    leading: _IconTile(icon),
    title: Text(label),
    additionalInfo: Text(value, style: const TextStyle(fontFeatures: tabular)),
  );
}

/// Settings-style icon: white symbol on a small brand-green rounded square.
class _IconTile extends StatelessWidget {
  const _IconTile(this.icon);
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: 29,
    height: 29,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.primary,
      borderRadius: BorderRadius.circular(7),
    ),
    child: Icon(icon, size: 18, color: Theme.of(context).colorScheme.onPrimary),
  );
}

Future<void> signOut(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final nav = Navigator.of(context);
  await context.read<AppState>().signOut();
  nav.pushNamedAndRemoveUntil(
    Routes.root,
    (_) => false,
  ); // AuthGate shows sign in
  messenger.showSnackBar(const SnackBar(content: Text('You are signed out')));
}
