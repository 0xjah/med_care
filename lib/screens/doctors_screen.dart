import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../main.dart';
import '../models.dart';
import '../widgets.dart';

class DoctorsScreen extends StatefulWidget {
  const DoctorsScreen({super.key, required this.onOpenAppointments});
  final VoidCallback onOpenAppointments;

  @override
  State<DoctorsScreen> createState() => _DoctorsScreenState();
}

class _DoctorsScreenState extends State<DoctorsScreen> {
  final _search = TextEditingController();
  String _query = '';
  String? _specialty;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _clear() => setState(() {
    _search.clear();
    _query = '';
    _specialty = null;
  });

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;
    final results = state.searchDoctors(_query, _specialty);
    final upcoming = state.myUpcoming;
    final filtered = _query.isNotEmpty || _specialty != null;

    return CustomScrollView(
      slivers: [
        const CupertinoSliverNavigationBar(
          largeTitle: Text('Doctors'),
          transitionBetweenRoutes: false,
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: CupertinoSearchTextField(
              controller: _search,
              placeholder: 'Search doctors or specialties',
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Row(
              children: [
                for (final s in [null, ...state.specialties])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(s ?? 'All'),
                      selected: _specialty == s,
                      onSelected: (_) => setState(() => _specialty = s),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (upcoming.isNotEmpty && !filtered) ...[
          const SliverToBoxAdapter(child: SectionLabel('Your next visit')),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _NextVisit(
                appointment: upcoming.first,
                doctor: state.doctorById(upcoming.first.doctorId),
                now: state.now,
                onTap: widget.onOpenAppointments,
              ),
            ),
          ),
        ],
        SliverToBoxAdapter(
          child: SectionLabel(
            filtered
                ? '${results.length} ${results.length == 1 ? 'result' : 'results'}'
                : 'Available this week',
          ),
        ),
        SliverToBoxAdapter(
          child: !state.doctorsLoaded
              ? const Padding(
                  padding: EdgeInsets.all(40),
                  child: CupertinoActivityIndicator(),
                )
              : results.isEmpty
              ? EmptyState(
                  icon: CupertinoIcons.search,
                  title: state.doctors.isEmpty
                      ? 'No doctors yet'
                      : 'No Results',
                  body: state.doctors.isEmpty
                      ? 'The clinic has not added its doctors yet'
                      : 'Try a specialty such as Cardiology or Pediatrics',
                  action: filtered
                      ? TextButton(
                          onPressed: _clear,
                          child: const Text('Clear Search'),
                        )
                      : null,
                )
              : CupertinoListSection.insetGrouped(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                  backgroundColor: Colors.transparent,
                  hasLeading: true,
                  children: [
                    for (final d in results)
                      _DoctorTile(
                        doctor: d,
                        nextFree: state.nextFreeSlot(d.id),
                        now: state.now,
                        tint: cs.primary,
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

/// A compact pass for the next visit; tapping opens Appointments.
class _NextVisit extends StatelessWidget {
  const _NextVisit({
    required this.appointment,
    required this.doctor,
    required this.now,
    required this.onTap,
  });
  final Appointment appointment;
  final Doctor doctor;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const on = Colors.white;
    final soft = on.withValues(alpha: 0.75);
    return Semantics(
      button: true,
      label:
          'Next visit: ${doctor.name}, ${shortDate(appointment.start)} at ${hhmm(appointment.start)}',
      child: ExcludeSemantics(
        child: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.lerp(cs.tertiary, Colors.white, 0.10)!,
                  cs.tertiary,
                ],
              ),
            ),
            child: Row(
              children: [
                const Logomark(size: 36),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        doctor.name,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: on,
                        ),
                      ),
                      Text(
                        '${relativeDay(appointment.start, now)} · ${doctor.clinic}',
                        style: TextStyle(fontSize: 15, color: soft),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Text(
                  hhmm(appointment.start),
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: on,
                    fontFeatures: tabular,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DoctorTile extends StatelessWidget {
  const _DoctorTile({
    required this.doctor,
    required this.nextFree,
    required this.now,
    required this.tint,
  });
  final Doctor doctor;
  final DateTime? nextFree;
  final DateTime now;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final free = nextFree;
    final isToday = free != null && DateUtils.isSameDay(free, now);
    return CupertinoListTile(
      leading: Initials(doctor.initials),
      leadingSize: 44,
      leadingToTitle: 12,
      padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 14, 10),
      title: Text(doctor.name),
      subtitle: Text(doctor.specialty),
      // Next free time stacked over its day keeps the row narrow, so names fit.
      additionalInfo: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            free == null ? 'Full' : hhmm(free),
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: isToday ? tint : null,
              fontFeatures: tabular,
            ),
          ),
          if (free != null)
            Text(
              isToday ? 'Today' : relativeDay(free, now),
              style: const TextStyle(fontSize: 13),
            ),
        ],
      ),
      trailing: const CupertinoListTileChevron(),
      onTap: () => Navigator.pushNamed(
        context,
        Routes.book,
        arguments: BookArgs(doctor),
      ),
    );
  }
}

/// Arguments for the booking screen. [existing] is set when rescheduling.
class BookArgs {
  const BookArgs(this.doctor, {this.existing});
  final Doctor doctor;
  final Appointment? existing;
}
