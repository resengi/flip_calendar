import 'dart:async';
import 'dart:math' as math;

import 'package:flip_calendar/flip_calendar.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

void main() => runApp(const FlipCalendarExample());

// ---------------------------------------------------------------------------
// App root
// ---------------------------------------------------------------------------

class FlipCalendarExample extends StatelessWidget {
  const FlipCalendarExample({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flip Calendar Example',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.light,
        scaffoldBackgroundColor: ExampleColors.background,
      ),
      home: const CalendarExamplePage(),
    );
  }
}

// ---------------------------------------------------------------------------
// Colors
// ---------------------------------------------------------------------------

/// The radius of a calendar page's corners.
const _pageCorner = Radius.circular(16);

abstract final class ExampleColors {
  // Backgrounds
  static const background = Color(0xFFF5EFE0); // Warm sand
  static const cardBackground = Color(0xFFFFFDF7); // Cream white
  static const cardShadow = Color(0xFF5C4D40); // Warm dark brown
  static const calendarBackground = Color(0xFFFAECC7); // Warm ivory-yellow
  static const headerBackground = Color(0xFFEDCB92); // Parchment
  static const gridLines = Color(0xFFC4B5A3); // Light tan

  // Text
  static const textPrimary = Color(0xFF2B2320); // Warm ink
  static const textSecondary = Color(0xFF8C7B6B); // Warm taupe
  static const textDisabled = Color(0xFFBBAA99);

  // Accent / today
  static const accent = Color(0xFFC85C51); // Rich muted red
  static const selectedDay = Color(0x33C85C51);

  // Event dot colors
  static const eventRed = Color(0xFFC85C51);
  static const eventRose = Color(0xFFE8A594);
  static const eventGreen = Color(0xFF6A9E6A);
  static const eventAmber = Color(0xFFC9A84E);
  static const eventBlue = Color(0xFF6B9BD2);
  static const eventPurple = Color(0xFF9B8EC4);
  static const eventTeal = Color(0xFF5FADA0);
}

// ---------------------------------------------------------------------------
// Sample event data
// ---------------------------------------------------------------------------

class SampleEvent {
  const SampleEvent(this.title, this.color);
  final String title;
  final Color color;
}

/// Returns some hard-coded events by day of the month, shown on those days of
/// every month so the calendar isn't completely empty.
Map<int, List<SampleEvent>> _buildSampleEvents() {
  return {
    3: [
      const SampleEvent('Team standup', ExampleColors.eventBlue),
      const SampleEvent('Dentist', ExampleColors.eventAmber),
    ],
    7: [const SampleEvent('Sprint review', ExampleColors.eventPurple)],
    10: [
      const SampleEvent('Grocery run', ExampleColors.eventGreen),
      const SampleEvent('Call Mom', ExampleColors.eventBlue),
      const SampleEvent('Gym', ExampleColors.eventRed),
    ],
    15: [
      const SampleEvent('Launch day 🚀', ExampleColors.eventPurple),
      const SampleEvent('Team dinner', ExampleColors.eventRose),
    ],
    21: [const SampleEvent('1:1 w/ manager', ExampleColors.eventTeal)],
    25: [
      const SampleEvent('Haircut', ExampleColors.eventGreen),
      const SampleEvent('Date night', ExampleColors.eventRed),
    ],
  };
}

// ---------------------------------------------------------------------------
// Main page
// ---------------------------------------------------------------------------

/// Which calendar the example shows.
enum _View {
  /// A month calendar, one month at a time, up to today's month.
  calendar('Calendar'),

  /// A wall calendar for this year, January to December: an open book bound
  /// at the top, with a cover, and a picture above each month.
  wall('Wall Calendar');

  const _View(this.label);

  final String label;
}

class CalendarExamplePage extends StatefulWidget {
  const CalendarExamplePage({super.key});

  @override
  State<CalendarExamplePage> createState() => _CalendarExamplePageState();
}

class _CalendarExamplePageState extends State<CalendarExamplePage> {
  /// The calendar's today, updated every minute, so the calendar moves to the
  /// next day while the app is open.
  final _clock = ValueNotifier<DateTime>(DateTime.now());
  late final Timer _clockTimer;
  late final CalendarController _controller;

  /// The wall calendar's controller: this year, January to December, with a
  /// cover it starts on.
  late final CalendarController _wallController;

  /// The year the wall calendar is for.
  late final int _wallYear;

  _View _view = _View.calendar;

  /// The calendar's bound edge, chosen under it. The wall calendar is always
  /// bound at the top.
  PageTurnEdge _edge = PageTurnEdge.top;
  DateTime? _selectedDate;
  bool _isNavigating = false;

  final _sampleEvents = _buildSampleEvents();

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _clock.value = DateTime.now(),
    );
    _controller = CalendarController(
      clock: _clock,
      maxDate: DateConstraint.today(),
    );
    _wallYear = _clock.value.year;
    _wallController = CalendarController(
      clock: _clock,
      minDate: DateConstraint.fixed(DateTime(_wallYear)),
      maxDate: DateConstraint.fixed(DateTime(_wallYear, 12, 31)),
      hasCover: true,
      startOnCover: true,
    );
    _controller.addListener(_onCalendarChanged);
    _wallController.addListener(_onCalendarChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_onCalendarChanged);
    _wallController.removeListener(_onCalendarChanged);
    _controller.dispose();
    _wallController.dispose();
    // The clock must outlive the controller.
    _clockTimer.cancel();
    _clock.dispose();
    super.dispose();
  }

  /// The controller of the calendar shown.
  CalendarController get _active =>
      _view == _View.wall ? _wallController : _controller;

  void _onCalendarChanged() {
    final navigating = _active.isNavigating;
    if (navigating != _isNavigating) {
      setState(() => _isNavigating = navigating);
    }
  }

  void _onDayTapped(DateTime date) {
    setState(() => _selectedDate = date);
    final current = _active.currentMonth;
    if (date.year != current.year || date.month != current.month) {
      _active.goToMonth(date);
    }
  }

  // -- Build ---------------------------------------------------------------

  /// The calendar's style, which the wall calendar shares.
  static const _calendarStyle = CalendarStyle(
    padding: EdgeInsets.all(20),
    calendarBackground: ExampleColors.calendarBackground,
    weekdayHeaderBackground: ExampleColors.headerBackground,
    weekdayHeaderTextColor: ExampleColors.textSecondary,
    animationDuration: Duration(milliseconds: 700),
    todayBorderColor: ExampleColors.accent,
    todayBorderWidth: 1.5,
    todayBorderRadius: BorderRadius.all(Radius.circular(6)),
    todayMargin: EdgeInsets.all(2),
    selectedDayBackground: ExampleColors.selectedDay,
    gridLineColor: ExampleColors.gridLines,
    gridLineWidth: 0.5,
    disabledDateBackground: Color(0x0D8C7B6B),
    weekdayTextStyle: TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: ExampleColors.textSecondary,
    ),
    borderRadius: BorderRadius.all(_pageCorner),
    pageTurnStyle: PageTurnStyle(
      shadowOpacity: 0.5,
      curlIntensity: 1.0,
      shadowColor: ExampleColors.cardShadow,
    ),
    // A swipe gripped within the outer 30% of the page holds its free edge,
    // which catches up with the finger. A held page leans toward a pull at a
    // slant, at most 30 degrees: the calendar's default, given here because a
    // PageTurnDrag made from scratch would lean up to 90.
    pageTurnDrag: PageTurnDrag(freeEdgeGrip: 0.3, maxLeanAngle: 30),
  );

  /// The wall calendar's pages are bound at the top, along a spine across
  /// the middle, where they meet: only their corners away from it are
  /// rounded. A month lies below the spine, and a picture above it.
  static const _wallMonthCorners = BorderRadius.vertical(bottom: _pageCorner);
  static const _wallPictureCorners = BorderRadius.vertical(top: _pageCorner);

  static final _wallStyle = _calendarStyle.copyWith(
    borderRadius: _wallMonthCorners,
  );

  Widget _dayCell(BuildContext context, CalendarDayData dayData) {
    // Only show events for the currently displayed month
    final events = dayData.isCurrentMonth
        ? _sampleEvents[dayData.date.day]
        : null;

    return _DayCell(data: dayData, events: events);
  }

  Widget _buildCalendar() {
    switch (_view) {
      case _View.calendar:
        return FlipCalendar(
          key: const ValueKey(_View.calendar),
          controller: _controller,
          selectedDate: _selectedDate,
          onDayTap: _onDayTapped,
          // A swipe past today's month, the last allowed, cannot land: a
          // haptic says so.
          onNavigationRestricted: HapticFeedback.mediumImpact,
          boundEdge: _edge,
          style: _calendarStyle,
          dayBuilder: _dayCell,
        );
      case _View.wall:
        return FlipCalendar(
          key: const ValueKey(_View.wall),
          controller: _wallController,
          selectedDate: _selectedDate,
          onDayTap: _onDayTapped,
          // A swipe past December cannot land; a swipe back on January
          // closes the calendar.
          onNavigationRestricted: HapticFeedback.mediumImpact,
          // Each month faces the back of the sheet before it, across the
          // bound edge: bound at the top, a picture hangs above each month.
          layout: const PageTurnLayout.book(),
          cover: CalendarCover(
            front: (_) =>
                _WallCover(year: _wallYear, borderRadius: _wallMonthCorners),
            // The back of the cover hangs above January.
            back: (_) => const _MonthPicture(
              month: DateTime.january,
              borderRadius: _wallPictureCorners,
            ),
          ),
          // The back of each month's sheet hangs above the next month.
          backBuilder: (_, month) => _MonthPicture(
            month: month.month % 12 + 1,
            borderRadius: _wallPictureCorners,
          ),
          style: _wallStyle,
          dayBuilder: _dayCell,
        );
    }
  }

  static const _edgeLabels = {
    PageTurnEdge.top: 'Top',
    PageTurnEdge.bottom: 'Bottom',
    PageTurnEdge.left: 'Left',
    PageTurnEdge.right: 'Right',
  };

  @override
  Widget build(BuildContext context) {
    final active = _active;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Column(
            children: [
              _CalendarHeader(
                currentMonth: active.currentMonth,
                onCover: active.isOnCover,
                enabled: !_isNavigating,
                onPrevious: active.isOnCover ? null : active.previousMonth,
                onNext: active.nextMonth,
              ),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: ExampleColors.cardBackground,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: ExampleColors.cardShadow.withValues(alpha: 0.15),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: _buildCalendar(),
                ),
              ),
              const SizedBox(height: 12),
              if (_view == _View.calendar) ...[
                const Text(
                  'Bound edge: swipe toward it for the next month',
                  style: TextStyle(
                    fontSize: 12,
                    color: ExampleColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                _Segments<PageTurnEdge>(
                  values: PageTurnEdge.values,
                  label: (edge) => _edgeLabels[edge]!,
                  value: _edge,
                  onChanged: (edge) => setState(() => _edge = edge),
                ),
                const SizedBox(height: 8),
              ],
              _Segments<_View>(
                values: _View.values,
                label: (view) => view.label,
                value: _view,
                onChanged: (view) => setState(() {
                  _view = view;
                  _isNavigating = _active.isNavigating;
                }),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Calendar header
// ---------------------------------------------------------------------------

class _CalendarHeader extends StatelessWidget {
  const _CalendarHeader({
    required this.currentMonth,
    required this.enabled,
    required this.onPrevious,
    required this.onNext,
    this.onCover = false,
  });

  final DateTime currentMonth;

  /// Whether the calendar shows its cover: the title is the year alone.
  final bool onCover;
  final bool enabled;
  final VoidCallback? onPrevious;
  final VoidCallback onNext;

  static const _months = [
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

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final fontSize = (constraints.maxWidth * 0.06).clamp(24.0, 36.0);

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Opacity(
            opacity: enabled ? 1.0 : 0.5,
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: enabled ? onPrevious : null,
                  color: ExampleColors.textPrimary,
                  iconSize: fontSize * 0.8,
                ),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (!onCover) ...[
                        Text(
                          _months[currentMonth.month - 1],
                          style: TextStyle(
                            fontSize: fontSize,
                            fontWeight: FontWeight.w700,
                            color: ExampleColors.textPrimary,
                            letterSpacing: -0.5,
                          ),
                        ),
                        SizedBox(width: fontSize * 0.5),
                      ],
                      Text(
                        '${currentMonth.year}',
                        style: TextStyle(
                          fontSize: fontSize,
                          fontWeight: FontWeight.w300,
                          color: ExampleColors.textSecondary,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: enabled ? onNext : null,
                  color: ExampleColors.textPrimary,
                  iconSize: fontSize * 0.8,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Segmented switch
// ---------------------------------------------------------------------------

/// Chooses one of [values]: a segment of a card for each, the one chosen
/// filled with the weekday header's parchment.
class _Segments<T> extends StatelessWidget {
  const _Segments({
    required this.values,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final List<T> values;
  final String Function(T value) label;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: ExampleColors.cardBackground,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: ExampleColors.cardShadow.withValues(alpha: 0.08),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          for (final option in values)
            Expanded(
              child: Semantics(
                button: true,
                selected: option == value,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(option),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 400),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: option == value
                          ? ExampleColors.headerBackground
                          : const Color(0x00000000),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      label(option),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: option == value
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: option == value
                            ? ExampleColors.textPrimary
                            : ExampleColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Wall calendar cover and pictures
// ---------------------------------------------------------------------------

/// The wall calendar's cover: a page like a month's, with the year.
class _WallCover extends StatelessWidget {
  const _WallCover({required this.year, required this.borderRadius});

  final int year;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    return _Page(
      borderRadius: borderRadius,
      child: Container(
        decoration: BoxDecoration(
          color: ExampleColors.headerBackground,
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.center,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$year',
                  style: const TextStyle(
                    fontSize: 56,
                    fontWeight: FontWeight.w700,
                    color: ExampleColors.textPrimary,
                    letterSpacing: -1,
                  ),
                ),
                const Text(
                  'WALL CALENDAR',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: ExampleColors.textSecondary,
                    letterSpacing: 3,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final color in const [
                      ExampleColors.eventRed,
                      ExampleColors.eventAmber,
                      ExampleColors.eventGreen,
                      ExampleColors.eventTeal,
                      ExampleColors.eventBlue,
                      ExampleColors.eventPurple,
                    ])
                      Container(
                        width: 8,
                        height: 8,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The picture that hangs above [month], from 1 to 12: a landscape for its
/// season, drawn in the example's colors, with the month's name.
class _MonthPicture extends StatelessWidget {
  const _MonthPicture({required this.month, required this.borderRadius});

  final int month;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    return _Page(
      borderRadius: borderRadius,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(painter: _Landscape(month)),
            Positioned(
              left: 12,
              top: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: ExampleColors.cardBackground.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _CalendarHeader._months[month - 1],
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: ExampleColors.textPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A page of the calendar's paper, as a month's: the calendar background,
/// rounded by [borderRadius], and its padding.
class _Page extends StatelessWidget {
  const _Page({required this.borderRadius, required this.child});

  final BorderRadius borderRadius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: ExampleColors.calendarBackground,
        borderRadius: borderRadius,
      ),
      padding: const EdgeInsets.all(20),
      child: child,
    );
  }
}

/// A sky, a sun and two hills, in the colors of [month]'s season.
class _Landscape extends CustomPainter {
  const _Landscape(this.month);

  final int month;

  @override
  void paint(Canvas canvas, Size size) {
    final (sky, sun, farHill, nearHill) = switch (month) {
      12 || 1 || 2 => (
        const Color(0xFFDCE4E6),
        ExampleColors.eventRose,
        const Color(0xFFF4F0E6),
        const Color(0xFFE4DDD0),
      ),
      3 || 4 || 5 => (
        const Color(0xFFE3EDD9),
        ExampleColors.eventAmber,
        const Color(0xFFA9C79A),
        ExampleColors.eventGreen,
      ),
      6 || 7 || 8 => (
        const Color(0xFFF6E2B0),
        ExampleColors.accent,
        const Color(0xFF9FC08E),
        const Color(0xFF6F9A6A),
      ),
      _ => (
        const Color(0xFFF2DCC2),
        ExampleColors.eventRed,
        ExampleColors.eventAmber,
        const Color(0xFFB27A55),
      ),
    };
    final w = size.width;
    final h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = sky);
    canvas.drawCircle(
      Offset(w * 0.74, h * 0.34),
      size.shortestSide * 0.15,
      Paint()..color = sun,
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, h * 0.66)
        ..quadraticBezierTo(w * 0.3, h * 0.42, w * 0.6, h * 0.62)
        ..quadraticBezierTo(w * 0.82, h * 0.74, w, h * 0.56)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close(),
      Paint()..color = farHill,
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, h * 0.86)
        ..quadraticBezierTo(w * 0.45, h * 0.64, w, h * 0.84)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close(),
      Paint()..color = nearHill,
    );
  }

  @override
  bool shouldRepaint(_Landscape oldDelegate) => oldDelegate.month != month;
}

// ---------------------------------------------------------------------------
// Day cell
// ---------------------------------------------------------------------------

class _DayCell extends StatelessWidget {
  const _DayCell({required this.data, this.events});

  final CalendarDayData data;
  final List<SampleEvent>? events;

  @override
  Widget build(BuildContext context) {
    final events = this.events;
    return Container(
      padding: const EdgeInsets.all(3),
      child: Opacity(
        opacity: data.isCurrentMonth ? 1.0 : 0.3,
        // The day number at the top and the event dots at the bottom, placed
        // apart so that a short cell, as in the wall calendar's half-page
        // months, draws them closer instead of overflowing.
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Day number
            Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: 2, top: 1),
                child: Text(
                  '${data.date.day}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: data.isToday
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: !data.isEnabled
                        ? ExampleColors.textDisabled
                        : data.isToday
                        ? ExampleColors.accent
                        : ExampleColors.textPrimary,
                  ),
                ),
              ),
            ),

            // Event dots: up to four, as many as the cell is wide enough for
            if (events != null && events.isNotEmpty)
              Positioned(
                left: 2,
                right: 0,
                bottom: 2,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final fit = (constraints.maxWidth / _dotSpan).floor();
                    return Row(
                      children: [
                        for (final event in events.take(math.min(4, fit)))
                          Padding(
                            padding: const EdgeInsets.only(right: 2),
                            child: Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: event.color,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// The width each event dot takes, with the space after it.
  static const double _dotSpan = 8;
}
