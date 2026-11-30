import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'models.dart';
import 'theme.dart';

// ---------- date formatting (English short dates, no intl dependency) ----------
const _wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _wdLong = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const _mon = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
const _monLong = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String weekdayShort(DateTime d) => _wd[d.weekday - 1];
String monthShort(DateTime d) => _mon[d.month - 1];
String monthLong(DateTime d) => _monLong[d.month - 1];
String hhmm(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
String shortDate(DateTime d) => '${weekdayShort(d)} ${d.day} ${monthShort(d)}';
String longDate(DateTime d) =>
    '${_wdLong[d.weekday - 1]}, ${d.day} ${_monLong[d.month - 1]} ${d.year}';

/// "Today", "Tomorrow", "In 3 days", "In 2 weeks".
String relativeDay(DateTime day, DateTime now) {
  final d = DateUtils.dateOnly(day).difference(DateUtils.dateOnly(now)).inDays;
  if (d == 0) return 'Today';
  if (d == 1) return 'Tomorrow';
  if (d < 14) return 'In $d days';
  return 'In ${d ~/ 7} weeks';
}

/// "Today 14:30", "Tomorrow 09:00" or "Tue 1 Dec 10:30".
String friendlySlot(DateTime slot, DateTime now) {
  final days = DateUtils.dateOnly(
    slot,
  ).difference(DateUtils.dateOnly(now)).inDays;
  final day = days == 0
      ? 'Today'
      : days == 1
      ? 'Tomorrow'
      : shortDate(slot);
  return '$day ${hhmm(slot)}';
}

const tabular = [FontFeature.tabularFigures()];

// ---------- feedback ----------
void showMessage(
  BuildContext context,
  String text, {
  bool error = false,
  SnackBarAction? action,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              error
                  ? CupertinoIcons.exclamationmark_circle
                  : CupertinoIcons.checkmark_circle_fill,
              size: 20,
              color: error ? const Color(0xFFFF6961) : AppTheme.brandDark,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(text)),
          ],
        ),
        action: action,
        duration: const Duration(seconds: 4),
      ),
    );
}

/// iOS wheel date picker in a bottom sheet with Cancel and Done.
Future<DateTime?> pickDate(
  BuildContext context, {
  required DateTime initial,
  required DateTime min,
  required DateTime max,
}) {
  var value = initial;
  return showCupertinoModalPopup<DateTime>(
    context: context,
    builder: (c) => Container(
      height: 300,
      color: CupertinoColors.systemBackground.resolveFrom(c),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                CupertinoButton(
                  child: const Text('Cancel'),
                  onPressed: () => Navigator.pop(c),
                ),
                CupertinoButton(
                  child: const Text(
                    'Done',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  onPressed: () => Navigator.pop(c, value),
                ),
              ],
            ),
            Expanded(
              child: CupertinoDatePicker(
                mode: CupertinoDatePickerMode.date,
                initialDateTime: initial,
                minimumDate: min,
                maximumDate: max,
                onDateTimeChanged: (d) => value = d,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// ---------- buttons ----------
enum ButtonKind { filled, tinted, plain }

/// iOS-style button (dims on press). For async work it shows a spinner and
/// ignores taps until [onPressed] finishes, so nothing is submitted twice.
class LoadingButton extends StatefulWidget {
  const LoadingButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.kind = ButtonKind.filled,
    this.color,
  });
  final Future<void> Function()? onPressed;
  final Widget child;
  final ButtonKind kind;

  /// Overrides the text colour (for example red for destructive plain buttons).
  final Color? color;

  @override
  State<LoadingButton> createState() => _LoadingButtonState();
}

class _LoadingButtonState extends State<LoadingButton> {
  bool _busy = false;

  Future<void> _run() async {
    setState(() => _busy = true);
    try {
      await widget.onPressed!();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final enabled = widget.onPressed != null;
    final (bg, fg) = switch (widget.kind) {
      ButtonKind.filled => (
        enabled ? cs.primary : cs.surfaceContainerHighest,
        enabled ? cs.onPrimary : cs.outline,
      ),
      ButtonKind.tinted => (cs.primaryContainer, widget.color ?? cs.primary),
      ButtonKind.plain => (Colors.transparent, widget.color ?? cs.primary),
    };
    return Semantics(
      button: true,
      enabled: enabled,
      liveRegion: _busy,
      label: _busy ? 'Working' : null,
      child: CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        minimumSize: const Size(44, 50),
        color: bg,
        disabledColor: bg,
        borderRadius: BorderRadius.circular(AppTheme.rControl),
        onPressed: !enabled ? null : (_busy ? () {} : _run),
        child: SizedBox(
          width: double.infinity,
          child: Center(
            heightFactor:
                1, // don't grow to fill tall parents like a bottom bar
            child: _busy
                ? CupertinoActivityIndicator(color: fg)
                : DefaultTextStyle.merge(
                    // keep the theme's system font
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.41,
                      color: fg,
                    ),
                    textAlign: TextAlign.center,
                    child: IconTheme(
                      data: IconThemeData(color: fg, size: 20),
                      child: widget.child,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

// ---------- brand ----------
/// The Med-Care mark: a cross inside an unfinished clock ring ("care, on time"),
/// on an app-icon squircle in the brand green.
class Logomark extends StatelessWidget {
  const Logomark({super.key, this.size = 72});
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Med-Care',
    image: true,
    child: CustomPaint(size: Size.square(size), painter: _LogomarkPainter()),
  );
}

class _LogomarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final rect = Offset.zero & size;
    // iOS app-icon corner ratio.
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(s * 0.2237));
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF14A37B), AppTheme.brand],
        ).createShader(rect),
    );
    final white = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final c = rect.center;
    // Clock ring, open just right of 12 o'clock like a progress ring.
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: s * 0.30),
      -math.pi / 2 + 0.6,
      2 * math.pi - 0.95,
      false,
      white..strokeWidth = s * 0.075,
    );
    // Cross.
    final arm = s * 0.13;
    white.strokeWidth = s * 0.085;
    canvas.drawLine(Offset(c.dx - arm, c.dy), Offset(c.dx + arm, c.dy), white);
    canvas.drawLine(Offset(c.dx, c.dy - arm), Offset(c.dx, c.dy + arm), white);
  }

  @override
  bool shouldRepaint(_LogomarkPainter old) => false;
}

class Wordmark extends StatelessWidget {
  const Wordmark({super.key});
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Logomark(size: 28),
      const SizedBox(width: 8),
      Text('Med-Care', style: Theme.of(context).textTheme.titleMedium),
    ],
  );
}

// ---------- small pieces ----------
/// Round monogram like iOS Contacts, tinted with the brand.
class Initials extends StatelessWidget {
  const Initials(this.text, {super.key, this.size = 44});
  final String text;
  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: cs.primaryContainer,
        shape: BoxShape.circle,
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: size * 0.38,
          fontWeight: FontWeight.w600,
          color: cs.primary,
        ),
      ),
    );
  }
}

class StatusDot extends StatelessWidget {
  const StatusDot(this.status, {super.key, this.staff = false});
  final AppointmentStatus status;

  /// Staff see "Booked"/"Checked in"; patients see "Confirmed".
  final bool staff;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (label, color) = switch (status) {
      AppointmentStatus.booked =>
        staff ? ('Booked', const Color(0xFFFF9F0A)) : ('Confirmed', cs.primary),
      AppointmentStatus.checkedIn => ('Checked in', cs.primary),
      AppointmentStatus.completed => ('Completed', cs.outline),
      AppointmentStatus.cancelled => ('Cancelled', cs.error),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 15,
            letterSpacing: -0.24,
            color: cs.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// Grouped-list section header, as in iOS Settings.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text.toUpperCase(),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// A rounded group container (iOS inset grouped cell background).
class Group extends StatelessWidget {
  const Group({super.key, required this.child, this.padding = EdgeInsets.zero});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(AppTheme.rControl),
    ),
    child: child,
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.body,
    this.action,
  });
  final IconData icon;
  final String title;
  final String? body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Column(
        children: [
          Icon(icon, size: 44, color: cs.outline),
          const SizedBox(height: 12),
          Text(
            title,
            style: Theme.of(context).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          if (body != null) ...[
            const SizedBox(height: 6),
            Text(
              body!,
              style: TextStyle(fontSize: 15, color: cs.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
          ],
          if (action != null) ...[const SizedBox(height: 8), action!],
        ],
      ),
    );
  }
}

// ---------- the appointment pass: Med-Care's signature ----------
/// A booked visit as an Apple Wallet-style pass: brand header, the time as the
/// primary field, secondary fields below, and a perforated stub with the booking number.
class AppointmentPass extends StatelessWidget {
  const AppointmentPass({
    super.key,
    required this.appointment,
    required this.doctor,
  });
  final Appointment appointment;
  final Doctor doctor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    const on = Colors.white;
    final soft = on.withValues(alpha: 0.72);
    final a = appointment;
    final bg = theme.scaffoldBackgroundColor;

    Widget field(
      String label,
      String value, {
      CrossAxisAlignment align = CrossAxisAlignment.start,
    }) => Column(
      crossAxisAlignment: align,
      children: [
        Text(label, style: TextStyle(fontSize: 12, color: soft)),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.41,
            color: on,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );

    return Semantics(
      label:
          'Appointment pass ${a.id}: ${doctor.name}, ${longDate(a.start)} at ${hhmm(a.start)}',
      child: ExcludeSemantics(
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.lerp(cs.tertiary, Colors.white, 0.10)!,
                cs.tertiary,
              ],
            ),
            boxShadow: theme.brightness == Brightness.dark
                ? null
                : [
                    BoxShadow(
                      color: AppTheme.brand.withValues(alpha: 0.22),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
                child: Row(
                  children: [
                    const Logomark(size: 26),
                    const SizedBox(width: 8),
                    const Text(
                      'Med-Care',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: on,
                      ),
                    ),
                    const Spacer(),
                    field(
                      'Date',
                      '${a.start.day} ${monthShort(a.start)}',
                      align: CrossAxisAlignment.end,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Time', style: TextStyle(fontSize: 12, color: soft)),
                    Text(
                      hhmm(a.start),
                      style: const TextStyle(
                        fontSize: 48,
                        fontWeight: FontWeight.w700,
                        height: 1.05,
                        letterSpacing: -0.5,
                        color: on,
                        fontFeatures: tabular,
                      ),
                    ),
                    Text(
                      longDate(a.start),
                      style: TextStyle(fontSize: 15, color: soft),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: field('Doctor', doctor.name)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: field(
                        'Clinic',
                        doctor.clinic,
                        align: CrossAxisAlignment.end,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 20,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    Positioned(left: -10, child: _Notch(bg)),
                    Positioned(right: -10, child: _Notch(bg)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: CustomPaint(
                        size: const Size(double.infinity, 1),
                        painter: _DashPainter(on.withValues(alpha: 0.35)),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(child: field('Patient', a.patientName)),
                    field('Booking', a.id, align: CrossAxisAlignment.end),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Notch extends StatelessWidget {
  const _Notch(this.color);
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    width: 20,
    height: 20,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    for (double x = 0; x < size.width; x += 7) {
      canvas.drawLine(Offset(x, 0), Offset(x + 3, 0), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}
