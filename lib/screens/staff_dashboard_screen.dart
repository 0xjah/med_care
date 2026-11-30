import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models.dart';
import '../widgets.dart';
import 'profile_screen.dart' show signOut;

/// Clinic staff: every booking for the chosen day, live, with check-in and cancel.
class StaffDashboardScreen extends StatefulWidget {
  const StaffDashboardScreen({super.key});

  @override
  State<StaffDashboardScreen> createState() => _StaffDashboardScreenState();
}

class _StaffDashboardScreenState extends State<StaffDashboardScreen> {
  String? _doctorId;
  DateTime? _day;

  // Keep one stream per selected day so StreamBuilder does not resubscribe on every rebuild.
  Stream<List<Appointment>>? _stream;
  DateTime? _streamDay;
  Stream<List<Appointment>> _bookingsOn(AppState state, DateTime day) {
    if (_stream == null || _streamDay != day) {
      _streamDay = day;
      _stream = state.appointmentsOn(day);
    }
    return _stream!;
  }

  Future<void> _act(Future<String?> Function() call, String success) async {
    final error = await call();
    if (!mounted) return;
    if (error == null) HapticFeedback.mediumImpact();
    showMessage(context, error ?? success, error: error != null);
  }

  void _openActions(Appointment a, Doctor d) {
    final state = context.read<AppState>();
    showCupertinoModalPopup<void>(
      context: context,
      builder: (c) => CupertinoActionSheet(
        title: Text('${a.patientName} · ${hhmm(a.start)}'),
        message: Text('${d.name} · ${a.reason}'),
        actions: [
          if (a.status == AppointmentStatus.booked)
            CupertinoActionSheetAction(
              isDefaultAction: true,
              onPressed: () {
                Navigator.pop(c);
                _act(() => state.checkIn(a), '${a.patientName} checked in');
              },
              child: const Text('Check In'),
            ),
          if (a.isActive)
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () {
                Navigator.pop(c);
                _act(() => state.cancel(a), 'Booking cancelled, time released');
              },
              child: const Text('Cancel Booking'),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(c),
          child: const Text('Close'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final day = _day ?? DateUtils.dateOnly(state.now);
    final isToday = DateUtils.isSameDay(day, state.now);

    return Scaffold(
      drawer: Drawer(
        child: SafeArea(
          top: false, // the drawer header pads for the status bar itself
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              UserAccountsDrawerHeader(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(color: cs.tertiary),
                currentAccountPicture: const Logomark(size: 64),
                accountName: Text(
                  state.currentUser?.name ?? 'Clinic staff',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                accountEmail: Text(
                  state.currentUser?.email ?? '',
                  style: TextStyle(
                    fontSize: 15,
                    color: Colors.white.withValues(alpha: 0.8),
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(CupertinoIcons.calendar_today),
                title: const Text('Today'),
                onTap: () {
                  setState(() => _day = null);
                  Navigator.pop(context);
                },
              ),
              SwitchListTile.adaptive(
                secondary: Icon(CupertinoIcons.moon, color: cs.primary),
                title: const Text('Dark Mode'),
                value: Theme.of(context).brightness == Brightness.dark,
                onChanged: (v) =>
                    state.setThemeMode(v ? ThemeMode.dark : ThemeMode.light),
              ),
              const Spacer(),
              const Divider(),
              ListTile(
                leading: Icon(
                  CupertinoIcons.square_arrow_right,
                  color: cs.error,
                ),
                title: Text('Sign Out', style: TextStyle(color: cs.error)),
                onTap: () => signOut(context),
              ),
            ],
          ),
        ),
      ),
      body: StreamBuilder<List<Appointment>>(
        stream: _bookingsOn(state, day),
        builder: (context, snap) {
          final all = snap.data ?? const <Appointment>[];
          final list = _doctorId == null
              ? all
              : all.where((a) => a.doctorId == _doctorId).toList();
          // Where the "now" line sits: before the first booking that has not started yet.
          final nowIndex = isToday
              ? list.indexWhere((a) => a.start.isAfter(state.now))
              : -1;
          int count(bool Function(Appointment) f) => all.where(f).length;

          return CustomScrollView(
            slivers: [
              CupertinoSliverNavigationBar(
                largeTitle: Text(isToday ? 'Today' : shortDate(day)),
                transitionBetweenRoutes: false,
                leading: Builder(
                  builder: (c) => IconButton(
                    tooltip: 'Menu',
                    icon: const Icon(CupertinoIcons.line_horizontal_3),
                    onPressed: () => Scaffold.of(c).openDrawer(),
                  ),
                ),
                trailing: IconButton(
                  tooltip: 'Pick a day',
                  icon: const Icon(CupertinoIcons.calendar),
                  onPressed: () async {
                    final picked = await pickDate(
                      context,
                      initial: day,
                      min: DateTime(2026),
                      max: DateTime(2027, 12, 31),
                    );
                    if (picked != null) {
                      setState(() => _day = DateUtils.dateOnly(picked));
                    }
                  },
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Text(
                    longDate(day),
                    style: t.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Group(
                    child: IntrinsicHeight(
                      child: Row(
                        children: [
                          _Stat(
                            '${count((a) => a.status != AppointmentStatus.cancelled)}',
                            'Booked',
                          ),
                          const VerticalDivider(width: 0.5),
                          _Stat(
                            '${count((a) => a.status == AppointmentStatus.checkedIn)}',
                            'Checked in',
                            accent: true,
                          ),
                          const VerticalDivider(width: 0.5),
                          _Stat(
                            '${count((a) => a.status == AppointmentStatus.cancelled)}',
                            'Cancelled',
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Row(
                    children: [
                      for (final d in [null, ...state.doctors])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(d?.lastName ?? 'All doctors'),
                            selected: _doctorId == d?.id,
                            onSelected: (_) =>
                                setState(() => _doctorId = d?.id),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SectionLabel(
                  '${list.length} ${list.length == 1 ? 'booking' : 'bookings'}',
                ),
              ),
              SliverToBoxAdapter(
                child: snap.hasError
                    ? EmptyState(
                        icon: CupertinoIcons.exclamationmark_circle,
                        title: 'Could Not Load Bookings',
                        body: '${snap.error}',
                      )
                    : !snap.hasData
                    ? const Padding(
                        padding: EdgeInsets.all(40),
                        child: CupertinoActivityIndicator(),
                      )
                    : list.isEmpty
                    ? const EmptyState(
                        icon: CupertinoIcons.calendar,
                        title: 'No Bookings',
                        body: 'Nobody has booked this day yet',
                      )
                    : CupertinoListSection.insetGrouped(
                        margin: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                        backgroundColor: Colors.transparent,
                        hasLeading: true,
                        children: [
                          for (final (i, a) in list.indexed) ...[
                            if (i == nowIndex) _NowLine(time: state.now),
                            _BookingTile(
                              appointment: a,
                              doctor: state.doctorById(a.doctorId),
                              onTap: () =>
                                  _openActions(a, state.doctorById(a.doctorId)),
                            ),
                          ],
                          if (nowIndex == -1 && isToday)
                            _NowLine(time: state.now),
                        ],
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _BookingTile extends StatelessWidget {
  const _BookingTile({
    required this.appointment,
    required this.doctor,
    required this.onTap,
  });
  final Appointment appointment;
  final Doctor doctor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final a = appointment;
    final cancelled = a.status == AppointmentStatus.cancelled;
    return CupertinoListTile(
      leading: Text(
        hhmm(a.start),
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: cancelled ? cs.outline : cs.onSurface,
          fontFeatures: tabular,
        ),
      ),
      leadingSize: 50,
      padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 14, 10),
      title: Text(
        a.patientName,
        style: TextStyle(
          color: cancelled ? cs.outline : null,
          decoration: cancelled ? TextDecoration.lineThrough : null,
        ),
      ),
      subtitle: Text('${doctor.lastName} · ${a.reason}'),
      trailing: StatusDot(a.status, staff: true),
      onTap: onTap,
    );
  }
}

/// The current time as a thin tint rule across the timeline, like the Calendar app.
class _NowLine extends StatelessWidget {
  const _NowLine({required this.time});
  final DateTime time;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Now, ${hhmm(time)}',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Row(
          children: [
            Text(
              hhmm(time),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: cs.error,
                fontFeatures: tabular,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: cs.error,
                shape: BoxShape.circle,
              ),
            ),
            Expanded(child: Container(height: 1.5, color: cs.error)),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label, {this.accent = false});
  final String value;
  final String label;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: accent ? cs.primary : cs.onSurface,
                fontFeatures: tabular,
              ),
            ),
            Text(
              label,
              style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
