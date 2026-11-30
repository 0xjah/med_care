import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../main.dart';
import '../models.dart';
import '../widgets.dart';
import 'doctors_screen.dart';

class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({super.key});

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  bool _showPast = false;

  Future<void> _confirmCancel(Appointment a, Doctor doctor) async {
    final ok = await showCupertinoDialog<bool>(
      context: context,
      builder: (c) => CupertinoAlertDialog(
        title: const Text('Cancel This Visit?'),
        content: Text(
          '${doctor.name}, ${shortDate(a.start)} at ${hhmm(a.start)}. The time goes back to other patients.',
        ),
        actions: [
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Keep Visit'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Cancel Visit'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final state = context.read<AppState>();
    final error = await state.cancel(a);
    if (!mounted) return;
    if (error != null) return showMessage(context, error, error: true);
    HapticFeedback.mediumImpact();
    showMessage(
      context,
      'Visit cancelled',
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () async {
          final undoError = await state.restore(a);
          if (undoError != null && mounted) {
            showMessage(context, undoError, error: true);
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;
    final upcoming = state.myUpcoming;
    final past = state.myPast;
    const margin = EdgeInsets.fromLTRB(16, 0, 16, 16);

    return CustomScrollView(
      slivers: [
        const CupertinoSliverNavigationBar(
          largeTitle: Text('Appointments'),
          transitionBetweenRoutes: false,
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
            child: CupertinoSlidingSegmentedControl<bool>(
              groupValue: _showPast,
              onValueChanged: (v) => setState(() => _showPast = v ?? false),
              children: {
                false: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text('Upcoming (${upcoming.length})'),
                ),
                true: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text('Past (${past.length})'),
                ),
              },
            ),
          ),
        ),
        if (!_showPast && upcoming.isEmpty)
          const SliverToBoxAdapter(
            child: EmptyState(
              icon: CupertinoIcons.calendar_badge_plus,
              title: 'No Upcoming Visits',
              body: 'Book one from the Doctors tab and it shows up here',
            ),
          ),
        if (_showPast && past.isEmpty)
          const SliverToBoxAdapter(
            child: EmptyState(
              icon: CupertinoIcons.clock,
              title: 'No Past Visits',
            ),
          ),
        if (!_showPast)
          SliverList.list(
            children: [
              for (final a in upcoming)
                CupertinoListSection.insetGrouped(
                  margin: margin,
                  backgroundColor: Colors.transparent,
                  hasLeading: true,
                  children: [
                    CupertinoListTile(
                      leading: _DateBadge(a.start),
                      leadingSize: 44,
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        16,
                        12,
                        14,
                        12,
                      ),
                      title: Text(state.doctorById(a.doctorId).name),
                      subtitle: Text(
                        '${hhmm(a.start)} · ${state.doctorById(a.doctorId).specialty}',
                      ),
                      additionalInfo: Text(
                        relativeDay(a.start, state.now),
                        style: TextStyle(color: cs.primary),
                      ),
                    ),
                    CupertinoListTile(
                      leading: Icon(CupertinoIcons.calendar, color: cs.primary),
                      title: Text(
                        'Change Time',
                        style: TextStyle(color: cs.primary),
                      ),
                      onTap: () => Navigator.pushNamed(
                        context,
                        Routes.book,
                        arguments: BookArgs(
                          state.doctorById(a.doctorId),
                          existing: a,
                        ),
                      ),
                    ),
                    CupertinoListTile(
                      leading: Icon(
                        CupertinoIcons.xmark_circle,
                        color: cs.error,
                      ),
                      title: Text(
                        'Cancel Visit',
                        style: TextStyle(color: cs.error),
                      ),
                      onTap: () =>
                          _confirmCancel(a, state.doctorById(a.doctorId)),
                    ),
                  ],
                ),
            ],
          )
        else if (past.isNotEmpty)
          SliverToBoxAdapter(
            child: CupertinoListSection.insetGrouped(
              margin: margin,
              backgroundColor: Colors.transparent,
              hasLeading: true,
              children: [
                for (final a in past)
                  CupertinoListTile(
                    leading: Initials(
                      state.doctorById(a.doctorId).initials,
                      size: 36,
                    ),
                    leadingSize: 36,
                    title: Text(state.doctorById(a.doctorId).name),
                    subtitle: Text(
                      '${a.start.day} ${monthShort(a.start)} ${a.start.year} · ${state.doctorById(a.doctorId).specialty}',
                    ),
                    trailing: StatusDot(a.status),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A tiny calendar-page badge: weekday over the day number.
class _DateBadge extends StatelessWidget {
  const _DateBadge(this.date);
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: cs.primaryContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            weekdayShort(date).toUpperCase(),
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: cs.primary,
            ),
          ),
          Text(
            '${date.day}',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              height: 1.1,
              color: cs.primary,
              fontFeatures: tabular,
            ),
          ),
        ],
      ),
    );
  }
}
