import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../data/backend.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets.dart';
import 'doctors_screen.dart';

/// Doctor details + day and time-slot picker. Also used to reschedule.
class BookScreen extends StatefulWidget {
  const BookScreen({super.key});

  @override
  State<BookScreen> createState() => _BookScreenState();
}

class _BookScreenState extends State<BookScreen> {
  final _form = GlobalKey<FormState>();
  final _reason = TextEditingController();
  late BookArgs _args;
  DateTime? _day;
  DateTime? _slot;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_day != null) return;
    _args = ModalRoute.of(context)!.settings.arguments as BookArgs;
    final state = context.read<AppState>();
    final existing = _args.existing;
    if (existing != null) {
      _day = DateUtils.dateOnly(existing.start);
      _slot = existing.start;
      _reason.text = existing.reason;
    } else {
      final next = state.nextFreeSlot(_args.doctor.id);
      _day = next == null ? state.bookingDays.first : DateUtils.dateOnly(next);
    }
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_slot == null) {
      return showMessage(context, 'Choose a time first', error: true);
    }
    if (!_form.currentState!.validate()) return;
    final state = context.read<AppState>();
    final slot = _slot!;
    try {
      final existing = _args.existing;
      if (existing != null) {
        await state.reschedule(existing, slot, _reason.text);
        if (!mounted) return;
        HapticFeedback.mediumImpact();
        showMessage(context, 'Moved to ${shortDate(slot)}, ${hhmm(slot)}');
        Navigator.pop(context);
      } else {
        final a = await state.book(_args.doctor, slot, _reason.text);
        if (!mounted) return;
        HapticFeedback.mediumImpact();
        Navigator.pushReplacementNamed(context, Routes.confirmed, arguments: a);
      }
    } on BackendException catch (e) {
      if (!mounted) return;
      showMessage(
        context,
        e is SlotTakenException ? '${e.message}. Pick another time' : e.message,
        error: true,
      );
      if (e is SlotTakenException) setState(() => _slot = null);
    }
  }

  void _pickSlot(DateTime s) {
    HapticFeedback.selectionClick();
    setState(() => _slot = s);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final d = _args.doctor;
    bool free(DateTime s) => state.isSlotFree(d.id, s, ignore: _args.existing);
    final slots = state.slotsFor(_day!);
    final anyFree = slots.any(free);

    Widget grid(List<DateTime> list) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: GridView.count(
        crossAxisCount: 4,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 1.9,
        children: [
          for (final s in list)
            _SlotTile(
              label: hhmm(s),
              free: free(s),
              selected: s == _slot,
              onTap: () => _pickSlot(s),
            ),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(_args.existing == null ? 'Book a Visit' : 'Change Visit'),
      ),
      body: Form(
        key: _form,
        // Not a lazy ListView: every field must be built so Form.validate() checks all of them.
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Group(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Initials(d.initials, size: 60),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(d.name, style: t.headlineSmall),
                                Text(
                                  '${d.specialty} · ${d.yearsOfExperience} years',
                                  style: t.bodyMedium?.copyWith(
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(d.about, style: t.bodyMedium),
                      const SizedBox(height: 12),
                      const Divider(),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Icon(
                            CupertinoIcons.location_solid,
                            size: 18,
                            color: cs.primary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${d.clinic}, Amman',
                              style: t.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              SectionLabel(
                'Day',
                trailing: Text(
                  '${monthLong(_day!)} ${_day!.year}',
                  style: t.bodySmall,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Group(
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 4,
                  ),
                  child: Row(
                    children: [
                      for (final day in state.bookingDays)
                        Expanded(
                          child: _DayCell(
                            day: day,
                            isToday: DateUtils.isSameDay(day, state.now),
                            freeCount: state.slotsFor(day).where(free).length,
                            selected: DateUtils.isSameDay(day, _day),
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() {
                                _day = day;
                                _slot = null;
                              });
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (!anyFree)
                const EmptyState(
                  icon: CupertinoIcons.calendar,
                  title: 'Fully Booked',
                  body: 'Every time on this day is taken. Try another day',
                )
              else ...[
                const SectionLabel('Morning'),
                grid(slots.where((s) => s.hour < 12).toList()),
                const SectionLabel('Afternoon'),
                grid(slots.where((s) => s.hour >= 12).toList()),
              ],
              const SectionLabel('Reason for visit'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextFormField(
                  controller: _reason,
                  decoration: const InputDecoration(
                    hintText: 'For example, a follow-up on blood pressure',
                  ),
                  maxLength: 80,
                  textCapitalization: TextCapitalization.sentences,
                  validator: (v) => (v == null || v.trim().length < 3)
                      ? 'Tell the clinic briefly why you are coming'
                      : null,
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _BookingBar(
        slot: _slot,
        isChange: _args.existing != null,
        onSubmit: _submit,
      ),
    );
  }
}

/// Pinned summary + primary action, always within thumb reach.
class _BookingBar extends StatelessWidget {
  const _BookingBar({
    required this.slot,
    required this.isChange,
    required this.onSubmit,
  });
  final DateTime? slot;
  final bool isChange;
  final Future<void> Function() onSubmit;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = slot;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border(top: BorderSide(color: cs.outlineVariant, width: 0.5)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: s == null
                    ? Text(
                        'Pick a time',
                        style: TextStyle(
                          fontSize: 17,
                          color: cs.onSurfaceVariant,
                        ),
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            shortDate(s),
                            style: TextStyle(
                              fontSize: 13,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                          Text(
                            hhmm(s),
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              fontFeatures: tabular,
                            ),
                          ),
                        ],
                      ),
              ),
              SizedBox(
                width: 170,
                child: LoadingButton(
                  onPressed: s == null ? null : onSubmit,
                  child: Text(isChange ? 'Save Change' : 'Book Visit'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One day in the week strip, like the Calendar app: weekday, the date in a circle, free count.
class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.isToday,
    required this.freeCount,
    required this.selected,
    required this.onTap,
  });
  final DateTime day;
  final bool isToday;
  final int freeCount;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label:
          '${shortDate(day)}, ${freeCount == 0 ? 'fully booked' : '$freeCount free times'}',
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Column(
            children: [
              Text(
                weekdayShort(day),
                style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 4),
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? cs.primary : Colors.transparent,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '${day.day}',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: selected || isToday
                        ? FontWeight.w600
                        : FontWeight.w400,
                    color: selected
                        ? cs.onPrimary
                        : (isToday ? cs.primary : cs.onSurface),
                    fontFeatures: tabular,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                freeCount == 0 ? 'Full' : '$freeCount free',
                style: TextStyle(
                  fontSize: 11,
                  color: freeCount == 0 ? cs.outline : cs.onSurfaceVariant,
                  fontFeatures: tabular,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SlotTile extends StatelessWidget {
  const _SlotTile({
    required this.label,
    required this.free,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool free;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bg = selected ? cs.primary : (free ? cs.surface : Colors.transparent);
    final fg = selected ? cs.onPrimary : (free ? cs.primary : cs.outline);
    return Semantics(
      button: true,
      enabled: free,
      selected: selected,
      label: free ? 'Time $label' : 'Time $label, taken',
      child: ExcludeSemantics(
        child: CupertinoButton(
          padding: EdgeInsets.zero,
          minimumSize: const Size(44, 44),
          color: bg,
          disabledColor: bg,
          borderRadius: BorderRadius.circular(AppTheme.rControl),
          onPressed: free ? onTap : null,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.41,
              color: fg,
              fontFeatures: tabular,
              decoration: free ? null : TextDecoration.lineThrough,
              decorationColor: cs.outline,
            ),
          ),
        ),
      ),
    );
  }
}
