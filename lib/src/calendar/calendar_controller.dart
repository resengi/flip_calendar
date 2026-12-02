import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../animation/multi_month_animation_mode.dart';
import '../utils/date_constraint.dart';
import '../utils/date_utils.dart';

/// Holds everything a calendar's navigation depends on: the month the
/// calendars are on, today, the allowed range, the animation settings and
/// whether a navigation is in progress.
///
/// An accepted navigation chooses a destination with an allowed day at
/// acceptance. Sequential animations can display disabled intermediate months.
/// A request made while a navigation is in progress is ignored. Listeners are
/// notified when [currentMonth], the bounds, the animation settings or
/// [isNavigating] change, and, with a clock, when the day of [today] changes.
/// A change made
/// while Flutter builds, lays out or paints a frame is announced after that
/// frame. The app's first build runs before any frame, so a change made
/// during it is announced at once.
///
/// Calls that notify listeners need Flutter's binding, which an app has once
/// `runApp` (or `WidgetsFlutterBinding.ensureInitialized()`) has run; in a
/// plain `test()`, call `TestWidgetsFlutterBinding.ensureInitialized()`
/// first.
///
/// Any number of calendars can use one controller, and a calendar can switch
/// controllers.
///
/// A controller can have a cover before its months, as a wall calendar does
/// ([hasCover]).
///
/// ```dart
/// final controller = CalendarController();
/// controller.addListener(() {
///   debugPrint('${controller.currentMonth} ${controller.isNavigating}');
/// });
///
/// controller.nextMonth();
/// // While a calendar plays that navigation, another request is ignored, so
/// // wait for it to end first.
/// await controller.whenAtRest();
/// controller.goToMonth(DateTime(2024, 12, 1));
/// ```
class CalendarController extends ChangeNotifier {
  /// Creates a controller.
  ///
  /// [initialMonth] defaults to today's month.
  ///
  /// [clock] is the host's clock: [today] is the calendar day of its value,
  /// and listeners are notified when that day changes. The clock is fixed for
  /// the controller's life and must outlive it; to change what drives the
  /// calendar, change the clock's value rather than the clock. Without a
  /// clock, [today] is read from the device clock when needed, and a calendar
  /// shows a new day only when something rebuilds it.
  ///
  /// [hasCover] gives the controller a cover, and [startOnCover] starts it on
  /// the cover, with no [initialMonth].
  ///
  /// Throws an [ArgumentError] if [minDate] resolves after [maxDate] today, if
  /// a bound resolves outside the dates [DateTime] supports, if the starting
  /// month has no allowed day or cannot form a complete grid, or if
  /// [startOnCover] is given without [hasCover] or with an [initialMonth];
  /// and a [RangeError] if [maxAnimatedMonthJump] is negative.
  CalendarController({
    DateTime? initialMonth,
    ValueListenable<DateTime>? clock,
    DateConstraint? minDate,
    DateConstraint? maxDate,
    bool animationsEnabled = true,
    int maxAnimatedMonthJump = 6,
    MultiMonthAnimationMode multiMonthAnimationMode =
        MultiMonthAnimationMode.sequential,
    bool hasCover = false,
    bool startOnCover = false,
  }) : this._(
         initialMonth,
         clock,
         _todayFrom(clock),
         minDate,
         maxDate,
         animationsEnabled,
         maxAnimatedMonthJump,
         multiMonthAnimationMode,
         hasCover,
         _checkStartOnCover(startOnCover, hasCover, initialMonth),
       );

  /// The public constructor's work, with today read once, as [today].
  CalendarController._(
    DateTime? initialMonth,
    ValueListenable<DateTime>? clock,
    DateTime today,
    DateConstraint? minDate,
    DateConstraint? maxDate,
    bool animationsEnabled,
    int maxAnimatedMonthJump,
    MultiMonthAnimationMode multiMonthAnimationMode,
    this.hasCover,
    bool startOnCover,
  ) : _clock = clock,
      _clockDay = clock == null ? null : today,
      _minDate = minDate,
      _maxDate = maxDate,
      _animationsEnabled = animationsEnabled,
      _maxAnimatedMonthJump = RangeError.checkNotNegative(
        maxAnimatedMonthJump,
        'maxAnimatedMonthJump',
      ),
      _multiMonthAnimationMode = multiMonthAnimationMode,
      _month = _startingPosition(
        initialMonth,
        today,
        minDate,
        maxDate,
        onCover: startOnCover,
      ) {
    clock?.addListener(_onClockTick);
  }

  final ValueListenable<DateTime>? _clock;
  DateTime? _clockDay;

  /// The month the controller is on, or null on its cover.
  DateTime? _month;
  DateConstraint? _minDate;
  DateConstraint? _maxDate;
  bool _animationsEnabled;
  int _maxAnimatedMonthJump;
  MultiMonthAnimationMode _multiMonthAnimationMode;
  final Set<ControlledCalendar> _calendars = {};
  final Set<ControlledCalendar> _owing = {};
  List<DateTime?> _pages = const [];
  Completer<void>? _atRest;
  Completer<void>? _shown;
  bool _notificationScheduled = false;
  bool _disposed = false;

  /// The month the controller is on, as the first local day of that month.
  ///
  /// An accepted request sets it at once, so it can be read right after
  /// the call. A swipe sets it only once it has landed; until then it is
  /// the month the swipe started from.
  ///
  /// On the cover ([isOnCover]), it is the month the cover opens onto, the
  /// first allowed month ([hasCover]).
  DateTime get currentMonth =>
      _month ?? calendarMonthFromIndex(_firstMonthIndex(today));

  /// Whether the controller has a cover, as a wall calendar does, which its
  /// calendars show while it is on it ([isOnCover]). Fixed for the
  /// controller's life.
  ///
  /// The cover comes just before the first allowed month (the month of
  /// [minDate] today, or with no lower bound the first month a calendar can
  /// show), or before the month the controller is on if the bounds have left
  /// it behind. [goToCover], and [previousMonth] from a month with no allowed
  /// month before it, turn to the cover while a month is allowed.
  final bool hasCover;

  /// Whether the controller is on its cover ([hasCover]). Only a navigation
  /// changes it.
  bool get isOnCover => _month == null;

  /// Today's date: the calendar day of the clock's value, or of the device
  /// clock when there is no clock, as a local `DateTime(year, month, day)`.
  DateTime get today => _todayFrom(_clock);

  /// The earliest allowed date, or null if there is no lower bound.
  ///
  /// Set with [setBounds].
  DateConstraint? get minDate => _minDate;

  /// The latest allowed date, or null if there is no upper bound.
  ///
  /// Set with [setBounds].
  DateConstraint? get maxDate => _maxDate;

  /// Replaces both bounds. A null bound leaves that side open.
  ///
  /// Throws an [ArgumentError] if [minDate] resolves after [maxDate] today,
  /// or if a bound resolves outside the dates [DateTime] supports. Notifies
  /// listeners only if a bound changed by value. The controller stays where
  /// it is, even on a month that no longer has an allowed day.
  void setBounds(DateConstraint? minDate, DateConstraint? maxDate) {
    _resolveNotCrossed(minDate, maxDate, today);
    if (minDate == _minDate && maxDate == _maxDate) return;
    _minDate = minDate;
    _maxDate = maxDate;
    _notify();
  }

  /// Whether navigations animate.
  ///
  /// Notifies listeners when it changes. A change during a navigation applies
  /// from the next one.
  bool get animationsEnabled => _animationsEnabled;

  set animationsEnabled(bool value) {
    if (value == _animationsEnabled) return;
    _animationsEnabled = value;
    _notify();
  }

  /// The largest distance, in months, that
  /// [MultiMonthAnimationMode.sequential] animates; a longer navigation
  /// changes the month without animating.
  ///
  /// Throws a [RangeError] if set to a negative value. Notifies listeners when
  /// it changes. A change during a navigation applies from the next one.
  int get maxAnimatedMonthJump => _maxAnimatedMonthJump;

  set maxAnimatedMonthJump(int value) {
    RangeError.checkNotNegative(value, 'maxAnimatedMonthJump');
    if (value == _maxAnimatedMonthJump) return;
    _maxAnimatedMonthJump = value;
    _notify();
  }

  /// How a navigation across several months animates.
  ///
  /// Notifies listeners when it changes. A change during a navigation applies
  /// from the next one.
  MultiMonthAnimationMode get multiMonthAnimationMode =>
      _multiMonthAnimationMode;

  set multiMonthAnimationMode(MultiMonthAnimationMode value) {
    if (value == _multiMonthAnimationMode) return;
    _multiMonthAnimationMode = value;
    _notify();
  }

  /// Whether a navigation is in progress.
  ///
  /// Turns on when a navigation is accepted while a calendar uses this
  /// controller, and when a swipe begins. Turns off once every calendar that
  /// owes the navigation has shown the result or stopped using the
  /// controller: the calendars using the controller when it was accepted, or,
  /// for a swipe, the swiped calendar and, once the swipe lands, the others
  /// using the controller then. Requests made meanwhile are ignored.
  bool get isNavigating => _owing.isNotEmpty;

  /// Whether [date]'s day lies within the bounds, both ends included.
  bool isDateAllowed(DateTime date) {
    final (:min, :max) = _resolvedBounds(today);
    return isDateSelectable(date, minDate: min, maxDate: max);
  }

  /// Whether [month] supports a complete grid and has an allowed day.
  bool canGoTo(DateTime month) {
    final (:min, :max) = _resolvedBounds(today);
    return _hasAllowedDay(month, min, max);
  }

  /// The month of [minDate] today, or null if there is no lower bound.
  ///
  /// When the bounds have crossed (as today moved), no month is allowed,
  /// whatever this returns. Throws an [ArgumentError] if the bound month's
  /// first local date is outside the dates DateTime supports.
  DateTime? get firstAllowedMonth {
    final min = _minDate?.resolve(today);
    return min == null ? null : normalizeMonth(min);
  }

  /// The month of [maxDate] today, or null if there is no upper bound.
  ///
  /// When the bounds have crossed (as today moved), no month is allowed,
  /// whatever this returns. Throws an [ArgumentError] if the bound month's
  /// first local date is outside the dates DateTime supports.
  DateTime? get lastAllowedMonth {
    final max = _maxDate?.resolve(today);
    return max == null ? null : normalizeMonth(max);
  }

  /// The months a navigation to [month] would show, in order, ending with the
  /// month it would land on; empty if nothing would move, including while
  /// [isNavigating].
  ///
  /// The list starts with [currentMonth] when the navigation animates, or
  /// from the cover with the first month shown. It answers as if the calendar
  /// is on screen: a calendar that is not on screen when the request is made
  /// shows only the last month.
  ///
  /// The answer is exact for a request made before anything else changes. A
  /// setting, the bounds, today, or a swipe that starts or lands in between
  /// can change the pages the request shows, so a host that loads these
  /// months should request the month right after asking.
  List<DateTime> monthsOnWayTo(DateTime month) {
    return _pagesTo(calendarMonthIndex(month), today).nonNulls.toList();
  }

  /// Completes when no navigation is in progress: at once if none is,
  /// otherwise when [isNavigating] turns off.
  ///
  /// Also completes when the controller is disposed, so code that resumes
  /// after it should check that its widget is still mounted before using the
  /// controller.
  Future<void> whenAtRest() {
    if (_disposed || !isNavigating) return Future<void>.value();
    return (_atRest ??= Completer<void>()).future;
  }

  /// Completes once a calendar using this controller is on screen: painted,
  /// with its animations running.
  ///
  /// Waits for a calendar to start using the controller if none does. Also
  /// completes when the controller is disposed, so code that resumes after it
  /// should check that its widget is still mounted before using the
  /// controller.
  ///
  /// To flip a calendar that may be hidden, wait for this before asking
  /// [monthsOnWayTo] and navigating:
  ///
  /// ```dart
  /// await controller.whenShown();
  /// final pages = controller.monthsOnWayTo(september);
  /// await loadMonths(pages);
  /// controller.goToMonth(september);
  /// await controller.whenAtRest();
  /// ```
  Future<void> whenShown() {
    if (_disposed) return Future<void>.value();
    final shown = _shown ??= Completer<void>();
    for (final calendar in _calendars) {
      calendar.checkOnScreen();
    }
    return shown.future;
  }

  /// Navigates to [month].
  ///
  /// Ignored while [isNavigating]. If [month] has no allowed day or cannot
  /// form a complete grid, lands on the supported allowed month nearest
  /// [month] among the allowed months in the
  /// direction of [month] from [currentMonth]; if there is none, or it lands
  /// on [currentMonth], nothing happens. An accepted navigation sets
  /// [currentMonth] at once and notifies listeners.
  /// From the cover, a request for any allowed month opens the cover and
  /// turns to it.
  void goToMonth(DateTime month) =>
      _accept(_pagesTo(calendarMonthIndex(month), today));

  /// Navigates to the next month, as [goToMonth] does. From the cover, opens
  /// it onto [currentMonth].
  void nextMonth() {
    final today = this.today;
    _accept(_pagesTo(_currentIndex(today) + 1, today));
  }

  /// Navigates to the previous month, as [goToMonth] does. With a cover, from
  /// a month with no allowed month before it, turns back to the cover as
  /// [goToCover] does.
  void previousMonth() {
    final today = this.today;
    final pages = _pagesTo(_currentIndex(today) - 1, today);
    _accept(pages.isEmpty && hasCover ? _pagesToCover(today) : pages);
  }

  /// Turns back to the cover, closing the calendar, through the months on the
  /// way as [goToMonth] does, the cover counting as one turn.
  ///
  /// Ignored while [isNavigating], on the cover, or while no month is
  /// allowed. An accepted request sets [isOnCover] at once and notifies
  /// listeners. Throws a [StateError] for a controller without [hasCover].
  void goToCover() {
    if (!hasCover) {
      throw StateError(
        'This CalendarController has no cover: create it with hasCover: true.',
      );
    }
    _accept(_pagesToCover(today));
  }

  /// Navigates to [today]'s month, as [goToMonth] does. Today is read once,
  /// for the target and the bounds alike.
  void goToToday() {
    final today = this.today;
    _accept(_pagesTo(calendarMonthIndex(today), today));
  }

  /// Navigates to [month], from 1 to 12, of [year], as [goToMonth] does.
  ///
  /// Throws a [RangeError] if [month] is outside 1 to 12, or if that month is
  /// outside the dates [DateTime] supports.
  void goToYearMonth(int year, int month) {
    RangeError.checkValueInInterval(month, 1, 12, 'month');
    final DateTime target;
    try {
      target = localDateFromCivilFields(
        year: BigInt.from(year),
        month: month,
        day: BigInt.one,
      );
    } on ArgumentError {
      throw RangeError.value(
        year,
        'year',
        'Outside the dates DateTime supports',
      );
    }
    goToMonth(target);
  }

  /// Adds [calendar], which is not joined, to the calendars using this
  /// controller. While a [whenShown] caller waits, the calendar is asked to
  /// check whether it is on screen.
  @internal
  void calendarJoined(ControlledCalendar calendar) {
    _calendars.add(calendar);
    if (_shown != null) calendar.checkOnScreen();
  }

  /// Removes [calendar], a joined calendar, from the calendars using this
  /// controller. It no longer owes any navigation; if it was the last
  /// calendar the navigation waited for, the navigation ends.
  /// After disposal, leaving has no effect.
  @internal
  void calendarLeft(ControlledCalendar calendar) {
    _calendars.remove(calendar);
    if (_owing.remove(calendar) && _owing.isEmpty) {
      _settle();
      _notify();
    }
  }

  /// A swipe toward [month], the month next to [currentMonth] in the swipe's
  /// direction, or toward the cover when [month] is null, began on
  /// [calendar]. Called only while not [isNavigating].
  ///
  /// Records as [calendarPages] the pages a request for [month] would show
  /// now, by the rule of [monthsOnWayTo], or [goToCover]'s: empty if nothing
  /// would move, otherwise ending with where the swipe lands. Settings
  /// changed during the swipe don't change them. Then [calendar] owes the
  /// swipe, and listeners are notified.
  @internal
  void calendarSwipeStarted(ControlledCalendar calendar, DateTime? month) {
    final today = this.today;
    _pages = month == null
        ? _pagesToCover(today)
        : _pagesTo(calendarMonthIndex(month), today);
    _owing.add(calendar);
    _notify();
  }

  /// [calendar], which owes the navigation in progress, has shown its result.
  ///
  /// [landed] is true for a swipe that reached its position: the controller
  /// moves to the last recorded page, and the other joined calendars owe the
  /// navigation and show the recorded pages. Ignored after disposal.
  @internal
  void calendarDone(ControlledCalendar calendar, {bool landed = false}) {
    if (_disposed) return;
    _owing.remove(calendar);
    if (landed) {
      _owing.addAll(_calendars.where((joined) => joined != calendar));
      _month = _pages.last;
    }
    final settled = _owing.isEmpty;
    if (settled) _settle();
    if (settled || landed) _notify();
  }

  /// A joined calendar asked by [ControlledCalendar.checkOnScreen] is on
  /// screen. Completes every [whenShown] caller; ignored when nobody is
  /// waiting.
  @internal
  void calendarOnScreen() {
    final shown = _shown;
    if (shown == null) return;
    _shown = null;
    shown.complete();
  }

  /// The pages of the navigation in progress, by the rule of
  /// [monthsOnWayTo], recorded when a navigation is accepted or a swipe
  /// starts; empty at rest. Null is the cover, first or last.
  @internal
  List<DateTime?> get calendarPages => _pages;

  /// The month index of the month the cover comes before ([hasCover]).
  @internal
  int get calendarFirstMonthIndex => _coverIndex(today) + 1;

  /// Whether a swipe may land on [position]: a month with an allowed day
  /// ([canGoTo]), or, when null, the cover while a month is allowed.
  @internal
  bool calendarAllows(DateTime? position) {
    final (:min, :max) = _resolvedBounds(today);
    return position == null
        ? hasCover && _anyMonthAllowed(min, max)
        : _hasAllowedDay(position, min, max);
  }

  @override
  void dispose() {
    assert(ChangeNotifier.debugAssertNotDisposed(this));
    _disposed = true;
    _clock?.removeListener(_onClockTick);
    _calendars.clear();
    _owing.clear();
    _settle();
    _shown?.complete();
    _shown = null;
    super.dispose();
  }

  void _settle() {
    _pages = const [];
    _atRest?.complete();
    _atRest = null;
  }

  void _onClockTick() {
    final day = _todayFrom(_clock);
    if (day == _clockDay) return;
    _clockDay = day;
    _notify();
  }

  /// Notifies listeners, or, during Flutter's build, layout and paint step,
  /// once after the frame for every change made in it.
  void _notify() {
    assert(ChangeNotifier.debugAssertNotDisposed(this));
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase != SchedulerPhase.persistentCallbacks) {
      notifyListeners();
      return;
    }
    if (_notificationScheduled) return;
    _notificationScheduled = true;
    scheduler.addPostFrameCallback((_) {
      _notificationScheduled = false;
      if (!_disposed) notifyListeners();
    }, debugLabel: 'CalendarController.notify');
  }

  /// Accepts a navigation that shows [pages], unless they are empty.
  void _accept(List<DateTime?> pages) {
    if (pages.isEmpty) return;
    _month = pages.last;
    if (_calendars.isNotEmpty) {
      _owing.addAll(_calendars);
      _pages = pages;
    }
    _notify();
  }

  /// The month index of [minDate]'s month, or of the first month a calendar
  /// can show, the bounds resolved against [today].
  int _firstMonthIndex(DateTime today) {
    final min = _minDate?.resolve(today);
    return min == null
        ? firstCalendarMonthIndex
        : calendarMonthIndex(
            min,
          ).clamp(firstCalendarMonthIndex, lastCalendarMonthIndex);
  }

  /// The month index the cover takes, the bounds resolved against [today].
  int _coverIndex(DateTime today) {
    final first = _firstMonthIndex(today);
    final month = _month;
    final opensOnto = month == null
        ? first
        : math.min(first, calendarMonthIndex(month));
    return opensOnto - 1;
  }

  int _currentIndex(DateTime today) {
    final month = _month;
    return month == null ? _coverIndex(today) : calendarMonthIndex(month);
  }

  /// The pages of a navigation request for [month]'s month index
  /// ([monthsOnWayTo], with the cover), the bounds resolved against [today].
  List<DateTime?> _pagesTo(int month, DateTime today) {
    if (isNavigating) return [];
    final (:min, :max) = _resolvedBounds(today);
    final current = _currentIndex(today);
    final landing = _landingMonth(month, min, max, current);
    return landing == null
        ? []
        : _pagesBetween(
            current,
            calendarMonthIndex(landing),
            fromCover: isOnCover,
          );
  }

  /// The pages of [goToCover], the bounds resolved against [today].
  List<DateTime?> _pagesToCover(DateTime today) {
    final month = _month;
    final (:min, :max) = _resolvedBounds(today);
    if (isNavigating ||
        !hasCover ||
        month == null ||
        !_anyMonthAllowed(min, max)) {
      return [];
    }
    return _pagesBetween(
      calendarMonthIndex(month),
      _coverIndex(today),
      toCover: true,
    );
  }

  ({DateTime? min, DateTime? max}) _resolvedBounds(DateTime today) {
    return (min: _minDate?.resolve(today), max: _maxDate?.resolve(today));
  }

  /// The month a request for [target]'s month index lands on from the
  /// position at month index [current], or null if nothing would move.
  DateTime? _landingMonth(
    int target,
    DateTime? min,
    DateTime? max,
    int current,
  ) {
    final (:first, :last) = _allowedMonthRange(min, max);
    if (first > last) return null;
    final nearest = math.max(first, math.min(target, last));
    if (nearest == current ||
        (nearest - current).sign != (target - current).sign) {
      return null;
    }
    return calendarMonthFromIndex(nearest);
  }

  /// The pages shown on the way from the month index [from] to the month
  /// index [to], two different positions: null for the cover, at [from] if
  /// [fromCover] or at [to] if [toCover]. The cover counts as one turn.
  List<DateTime?> _pagesBetween(
    int from,
    int to, {
    bool fromCover = false,
    bool toCover = false,
  }) {
    DateTime? at(int index) {
      if ((fromCover && index == from) || (toCover && index == to)) {
        return null;
      }
      return calendarMonthFromIndex(index);
    }

    if (!_animationsEnabled) return [at(to)];
    switch (_multiMonthAnimationMode) {
      case MultiMonthAnimationMode.directJump:
        return [at(from), at(to)];
      case MultiMonthAnimationMode.sequential:
        final distance = to - from;
        if (distance.abs() > _maxAnimatedMonthJump) return [at(to)];
        return [
          for (var step = 0; step <= distance.abs(); step++)
            at(from + step * distance.sign),
        ];
    }
  }

  static DateTime _todayFrom(ValueListenable<DateTime>? clock) {
    return normalizeDate(clock?.value ?? DateTime.now());
  }

  /// [startOnCover], checked against [hasCover] and [initialMonth].
  static bool _checkStartOnCover(
    bool startOnCover,
    bool hasCover,
    DateTime? initialMonth,
  ) {
    if (!startOnCover) return false;
    if (!hasCover) {
      throw ArgumentError.value(
        startOnCover,
        'startOnCover',
        'Needs a controller with hasCover',
      );
    }
    if (initialMonth != null) {
      throw ArgumentError.value(
        initialMonth,
        'initialMonth',
        'Must be null for a controller that starts on its cover',
      );
    }
    return true;
  }

  /// Where a controller starts: on its cover, null, if [onCover], otherwise
  /// on [initialMonth]'s month or today's, checked as the constructor says.
  static DateTime? _startingPosition(
    DateTime? initialMonth,
    DateTime today,
    DateConstraint? minDate,
    DateConstraint? maxDate, {
    required bool onCover,
  }) {
    final (:min, :max) = _resolveNotCrossed(minDate, maxDate, today);
    if (onCover) return null;
    final requested = initialMonth ?? today;
    if (!isSupportedCalendarMonthIndex(calendarMonthIndex(requested))) {
      throw ArgumentError.value(
        requested,
        'initialMonth',
        'Cannot form a complete grid within the dates DateTime supports',
      );
    }
    final month = normalizeMonth(requested);
    if (!_hasAllowedDay(month, min, max)) {
      throw ArgumentError.value(month, 'initialMonth', 'Has no allowed day');
    }
    return month;
  }

  /// [minDate] and [maxDate] resolved against [today]. Throws an
  /// [ArgumentError] if they are crossed.
  static ({DateTime? min, DateTime? max}) _resolveNotCrossed(
    DateConstraint? minDate,
    DateConstraint? maxDate,
    DateTime today,
  ) {
    final min = minDate?.resolve(today);
    final max = maxDate?.resolve(today);
    if (_isCrossed(min, max)) {
      throw ArgumentError.value(minDate, 'minDate', 'Is after maxDate');
    }
    return (min: min, max: max);
  }

  static bool _isCrossed(DateTime? min, DateTime? max) {
    return min != null && max != null && min.isAfter(max);
  }

  static bool _anyMonthAllowed(DateTime? min, DateTime? max) {
    final (:first, :last) = _allowedMonthRange(min, max);
    return first <= last;
  }

  static ({int first, int last}) _allowedMonthRange(
    DateTime? min,
    DateTime? max,
  ) {
    if (_isCrossed(min, max)) return (first: 1, last: 0);
    return (
      first: math.max(
        firstCalendarMonthIndex,
        min == null ? firstCalendarMonthIndex : calendarMonthIndex(min),
      ),
      last: math.min(
        lastCalendarMonthIndex,
        max == null ? lastCalendarMonthIndex : calendarMonthIndex(max),
      ),
    );
  }

  static bool _hasAllowedDay(DateTime month, DateTime? min, DateTime? max) {
    final (:first, :last) = _allowedMonthRange(min, max);
    final index = calendarMonthIndex(month);
    return index >= first && index <= last;
  }
}

/// A calendar driven by a [CalendarController], as the controller sees it.
@internal
abstract interface class ControlledCalendar {
  /// Reports [CalendarController.calendarOnScreen] after the first frame in
  /// which this calendar is on screen.
  void checkOnScreen();
}
