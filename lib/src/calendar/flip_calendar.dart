import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:page_turn_animation/page_turn_animation.dart';

import '../style/calendar_style.dart';
import '../utils/date_utils.dart';
import 'calendar_controller.dart';
import 'calendar_cover.dart';
import 'calendar_day_data.dart';
import 'calendar_grid.dart';
import 'calendar_turn_details.dart';

/// A month calendar that turns its pages like a wall calendar.
///
/// The [controller] holds the month shown, the allowed range, today and the
/// animation settings. The calendar draws what the controller holds, plays
/// its navigations, and reports swipes to it. Day cells are built by
/// [dayBuilder].
///
/// Each month is a sheet of paper in a [PageTurnView]: its front is the
/// month's grid, and its back is plain paper or what [backBuilder] builds. A
/// controller with a cover puts one more sheet before the months ([cover]).
///
/// The calendar fills the space it is given, which must be bounded in both
/// directions: inside a scrollable, give it a size along the scroll axis.
///
/// ```dart
/// final controller = CalendarController();
///
/// FlipCalendar(
///   controller: controller,
///   selectedDate: _selectedDate,
///   onDayTap: (date) => setState(() => _selectedDate = date),
///   dayBuilder: (context, data) {
///     return Center(
///       child: Text(
///         data.date.day.toString(),
///         style: TextStyle(
///           color: data.isEnabled
///               ? const Color(0xFF000000)
///               : const Color(0xFF9E9E9E),
///         ),
///       ),
///     );
///   },
/// )
/// ```
class FlipCalendar extends StatefulWidget {
  const FlipCalendar({
    required this.controller,
    required this.dayBuilder,
    this.selectedDate,
    this.onDayTap,
    this.onNavigationRestricted,
    this.onTurnStart,
    this.onTurnEnd,
    this.backBuilder,
    this.cover,
    this.style = const CalendarStyle(),
    this.firstDayOfWeek = DateTime.sunday,
    this.boundEdge = PageTurnEdge.top,
    this.layout = const PageTurnLayout.single(),
    this.gesturesEnabled = true,
    this.preloadMonths = 1,
    super.key,
  });

  /// Controller for managing the displayed month.
  ///
  /// Several calendars can share one controller. Replacing it moves the
  /// calendar to the new controller's month at once, and any navigation it
  /// was playing for the old controller ends.
  final CalendarController controller;

  /// Builder for each day cell. Receives [CalendarDayData] with all
  /// information needed to render the cell.
  ///
  /// A month's page is built while it is shown or turning, and while it is
  /// within [preloadMonths] of the month shown, out of sight. Its day cells
  /// keep their state while it stays built, subject to Flutter's ordinary
  /// widget type and key rules. As neighbouring months are built together,
  /// dates their grids share are built more than once.
  ///
  /// To avoid attaching the same `GlobalKey` on two pages, attach it only to
  /// the cell whose `data.isCurrentMonth` is true. This also applies to a key
  /// on the selected cell used to anchor a popup: `data.isSelected` alone
  /// does not identify one page. Keys must still be unique throughout the
  /// widget tree, including across separate calendars.
  ///
  /// A turning page is drawn from a picture taken when the turn is first
  /// drawn, so later updates to it show once the turn ends. To include
  /// asynchronous data in the turning page, load the months returned by
  /// `monthsOnWayTo` before navigating.
  final Widget Function(BuildContext context, CalendarDayData data) dayBuilder;

  /// The currently selected date (matching cell gets `isSelected: true`).
  final DateTime? selectedDate;

  /// Called when an enabled day cell is tapped.
  final void Function(DateTime date)? onDayTap;

  /// Called once when a swipe starts toward a position it cannot land on: a
  /// month outside the date bounds, or the cover while no month is allowed.
  /// A hook for feedback such as a haptic. Such a swipe turns the page no
  /// further than [CalendarStyle.restrictedNextTurn] or
  /// [CalendarStyle.restrictedPreviousTurn], and falls back. A swipe whose
  /// restricted turn is 0 is not taken, and does not call this; neither does
  /// a navigation request.
  final VoidCallback? onNavigationRestricted;

  /// Called when a page starts to turn: as the calendar takes a swipe, for
  /// each turn of an animated navigation, and for a screen reader's turn
  /// ([CalendarTurnStartDetails.cause]). Each turn that starts ends once
  /// while the calendar lives ([onTurnEnd]).
  ///
  /// A navigation that changes the month without a page turn, as with
  /// animations off, calls neither; listen to the controller for every change
  /// of month.
  final ValueChanged<CalendarTurnStartDetails>? onTurnStart;

  /// Called when a page turn ends: landed, fallen back, or cut short
  /// ([CalendarTurnEndDetails.completed]), as when the bound edge or the
  /// layout changes mid-turn, or the calendar takes another controller or
  /// moves with a `GlobalKey`. A turn cut short is told of once the frame is
  /// done. A calendar removed while a page turns tells of no end.
  ///
  /// It comes before the start of a navigation's next turn. A navigation, and
  /// a swipe that lands, are reported to the controller once the frame that
  /// shows their month is done, so [CalendarController.isNavigating] is still
  /// on when their last turn ends and a request made here is ignored; wait
  /// for [CalendarController.whenAtRest] first. A swipe that falls back is
  /// reported before this is called.
  final ValueChanged<CalendarTurnEndDetails>? onTurnEnd;

  /// Builds the back of a month's sheet, given the first day of the month,
  /// or gives null for plain paper in the [PageTurnStyle.backgroundColor] of
  /// the style's [CalendarStyle.pageTurnStyle]. Without it, every back is
  /// plain paper.
  ///
  /// A month's back is seen while its sheet turns. In the book layout
  /// ([PageTurnLayout.book]) a turned sheet lies back up, facing the next
  /// month's grid, as the picture above a wall calendar's grid does.
  ///
  /// Backs are built with the fronts, for the months shown, turning or
  /// preloaded, so a builder that throws replaces the calendar with Flutter's
  /// error widget, even at rest. An image back is an `Image` with
  /// `fit: BoxFit.fill`; `precacheImage` loads it ahead of the first turn.
  final Widget? Function(BuildContext context, DateTime month)? backBuilder;

  /// The two sides of the cover of a controller with one
  /// ([CalendarController.hasCover]), shown while the controller is on it.
  /// Without it, the cover is plain paper. Given to a calendar whose
  /// controller has no cover, it throws an [ArgumentError] at build.
  final CalendarCover? cover;

  /// Style configuration for the calendar.
  final CalendarStyle style;

  /// First day of the week: [DateTime.monday] (1) through [DateTime.sunday]
  /// (7). Checked at build; any other value throws a [RangeError].
  final int firstDayOfWeek;

  /// Edge where calendar pages are bound: the edge they turn over, which
  /// sets the swipe's direction. In the book layout it is the spine, through
  /// the middle of the calendar. A turn in progress when it changes is cut
  /// short ([onTurnEnd]): a swipe falls back, and a navigation ends on the
  /// controller's month.
  final PageTurnEdge boundEdge;

  /// How the months are laid out: one at a time, the default, or as an open
  /// book ([PageTurnLayout.book]), where each month's grid faces the back of
  /// the month before ([backBuilder]) across [boundEdge], and each is given
  /// half of the calendar. A turn in progress when it changes is cut short,
  /// as for [boundEdge].
  ///
  /// A calendar's cover is its own sheet ([cover]): a book layout with
  /// `cover` set throws an [ArgumentError] at build.
  final PageTurnLayout layout;

  /// Whether the reader can turn the pages: by a swipe, and by a screen
  /// reader's scroll actions. Turning it off makes a page a finger holds fall
  /// back.
  ///
  /// Swipes navigate whether or not the controller's animations are enabled:
  /// with animations off, the page follows the finger and a completed swipe
  /// lands at once when let go. To have no swipes when animations are off,
  /// set this from the same setting.
  final bool gesturesEnabled;

  /// How many months on each side of the one shown are kept built, out of
  /// sight, so that a turn to them starts with their content ready; in the
  /// book layout, how many facing pairs. Out of sight, their animations are
  /// paused and they take no touches or focus. With 0, a month is built only
  /// when shown or turned to. Must not be negative.
  final int preloadMonths;

  @override
  State<FlipCalendar> createState() => _FlipCalendarState();
}

/// How the view's sheets map to months: one per month from the month index
/// `first` to the last supported month, after a cover at sheet 0 if `cover`.
typedef _Sheets = ({bool cover, int first});

extension on _Sheets {
  int get _firstMonthSheet => cover ? 1 : 0;

  int get count => lastCalendarMonthIndex - first + 1 + _firstMonthSheet;

  bool isCover(int sheet) => cover && sheet == 0;

  /// Whether [position], a month or the cover when null, has a sheet.
  bool has(DateTime? position) =>
      position == null ? cover : calendarMonthIndex(position) >= first;

  /// The sheet of [position], a month or the cover when null ([has]).
  int sheetOf(DateTime? position) {
    assert(has(position), 'These sheets have no sheet for $position.');
    return position == null
        ? 0
        : calendarMonthIndex(position) - first + _firstMonthSheet;
  }

  /// The month of [sheet], or null for the cover and for a position past the
  /// supported months, such as the book layout's last.
  DateTime? monthOf(int sheet) {
    if (isCover(sheet)) return null;
    final index = first + sheet - _firstMonthSheet;
    return index <= lastCalendarMonthIndex
        ? calendarMonthFromIndex(index)
        : null;
  }
}

/// A navigation the calendar is playing: the positions still to turn to
/// (months, or the cover when null), the duration of each turn, and the
/// probe's paint count when it was accepted.
class _Navigation {
  _Navigation({
    required this.remaining,
    required this.duration,
    required this.paintsBefore,
  });

  final List<DateTime?> remaining;
  final Duration duration;
  final int paintsBefore;
}

/// A swipe: a reader's turn, by a drag or a screen reader, from its start
/// until it is reported.
class _Swipe {
  _Swipe({
    required this.sheet,
    required this.position,
    required this.forward,
    required this.restricted,
    required this.duration,
    this.blocked = false,
  });

  /// The sheet the swipe turns to, and its month, or null for the cover.
  final int sheet;
  final DateTime? position;

  /// Whether the swipe goes to a later month.
  final bool forward;

  /// Whether the swipe's position was not allowed when it started: it turns
  /// no further than the style's restricted turn, so it falls back.
  final bool restricted;

  final Duration duration;

  /// Whether the swipe started while the controller was busy, so it was not
  /// registered: it is held flat, falls back, and is not reported.
  final bool blocked;
}

/// Which of the calendar's operations the view's turn in progress belongs to.
enum _TurnOf { navigation, swipe }

class _FlipCalendarState extends State<FlipCalendar>
    implements ControlledCalendar {
  /// Turns the view's sheets. Replaced, with the view, where the view cannot
  /// jump to a position ([_resetView]).
  late PageTurnController _pages;

  /// Sheet controllers replaced with their views, disposed after the build
  /// that drops those views.
  final _retired = <PageTurnController>[];

  /// The key of the view. Only the turns of the view with this key are
  /// followed.
  int _viewGeneration = 0;

  /// How the view's sheets map to months: set when the view is made.
  late _Sheets _sheets;

  /// The sheet the view shows at rest, or the one its turn started from.
  late int _shownSheet;

  /// The controller's position as this calendar last followed it.
  DateTime? _controllerAt;

  /// The navigation being played, from acceptance until it ends.
  _Navigation? _navigation;

  /// The swipe in progress, from its start until it is reported.
  _Swipe? _swipe;

  /// What the view's turn in progress belongs to; null with no turn.
  _TurnOf? _turnOf;

  /// Whether the view has a turn that has started and not yet ended.
  bool _viewTurning = false;

  /// Whether [FlipCalendar.onTurnStart] has been told of a turn whose end
  /// [FlipCalendar.onTurnEnd] has not.
  bool _turnTold = false;

  /// Incremented whenever the calendar drops what it was doing. A post-frame
  /// callback for a navigation or a report acts only if it is unchanged.
  int _generation = 0;

  /// Incremented by the probe on every paint made while the calendar's
  /// animations run.
  int _paintCount = 0;

  bool _onScreenCheckPending = false;

  ValueListenable<TickerModeData>? _tickerMode;

  CalendarController get _controller => widget.controller;

  bool get _tickerEnabled => _tickerMode!.value.enabled;

  _Sheets get _liveSheets {
    final controller = _controller;
    return controller.hasCover
        ? (cover: true, first: controller.calendarFirstMonthIndex)
        : (cover: false, first: firstCalendarMonthIndex);
  }

  DateTime? get _controllerPosition =>
      _controller.isOnCover ? null : _controller.currentMonth;

  bool get _atRest => _navigation == null && _swipe == null && !_viewTurning;

  @override
  void initState() {
    super.initState();
    _updateTickerModeNotifier();
    _sheets = _liveSheets;
    _shownSheet = _sheets.sheetOf(_controllerPosition);
    _pages = PageTurnController(initialPage: _shownSheet);
    _join();
  }

  @override
  void activate() {
    super.activate();
    _updateTickerModeNotifier();
    _join();
  }

  @override
  void deactivate() {
    _leave(widget.controller);
    super.deactivate();
  }

  @override
  void didUpdateWidget(FlipCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      _leave(oldWidget.controller);
      _join();
    }
  }

  @override
  void dispose() {
    _tickerMode?.removeListener(_onTickerModeChanged);
    _pages.dispose();
    for (final retired in _retired) {
      retired.dispose();
    }
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Joining, leaving and the controller listener
  // ---------------------------------------------------------------------------

  /// Joins the widget's controller, showing its position at once.
  void _join() {
    final controller = _controller;
    final at = _controllerPosition;
    _showInNewView(at);
    _controllerAt = at;
    controller.addListener(_onControllerChanged);
    controller.calendarJoined(this);
  }

  void _leave(CalendarController controller) {
    controller.removeListener(_onControllerChanged);
    controller.calendarLeft(this);
    _onScreenCheckPending = false;
    _drop();
  }

  /// Drops the navigation or swipe in progress, without reporting, and
  /// cancels the post-frame callbacks scheduled for them.
  void _drop() {
    _generation++;
    _navigation = null;
    _swipe = null;
    _turnOf = null;
  }

  /// Starts playing a navigation when the controller's position has changed.
  /// Every notification redraws, and the build re-maps the sheets at rest.
  void _onControllerChanged() {
    final at = _controllerPosition;
    final moved = !_samePosition(at, _controllerAt);
    _controllerAt = at;
    if (moved && _swipe == null && _navigation == null) _startNavigation();
    setState(() {});
  }

  static bool _samePosition(DateTime? a, DateTime? b) =>
      a == null || b == null ? a == b : isSameMonth(a, b);

  // ---------------------------------------------------------------------------
  // Showing a position at once
  // ---------------------------------------------------------------------------

  /// Shows [position], a month or the cover when null, at once, with no turn.
  ///
  /// The view jumps to it, keeping the months it has built, in a microtask:
  /// once the code that changed the controller has returned, which can be a
  /// build, and before the next frame. A view that cannot jump, as its sheets
  /// no longer map to the controller's months, a turn must be cut short, or
  /// it is not built, is replaced.
  void _showAtOnce(DateTime? position) {
    if (_viewTurning || _sheets != _liveSheets || !_pages.isAttached) {
      _resetView(position);
      return;
    }
    final sheet = _sheets.sheetOf(position);
    if (sheet == _shownSheet) return;
    _shownSheet = sheet;
    final pages = _pages;
    scheduleMicrotask(() {
      if (mounted &&
          identical(pages, _pages) &&
          pages.isAttached &&
          !_viewTurning &&
          pages.page != _shownSheet) {
        pages.jumpToPage(_shownSheet);
      }
    });
  }

  /// Shows [position] at once in a new view unless the view shows it at
  /// rest, for the calendar's steps that run in a build, where the view
  /// cannot be told to jump: joining a controller, and a build that throws.
  void _showInNewView(DateTime? position) {
    if (_viewTurning ||
        _sheets != _liveSheets ||
        _sheets.sheetOf(position) != _shownSheet) {
      _resetView(position);
    }
  }

  /// Shows [position] at once in a new view, under a new sheet controller,
  /// with the sheets mapped for the controller now. The old view goes with
  /// its pages, and with any turn in progress, which the calendar tells of
  /// as cut short, on [position], once the frame is done.
  void _resetView(DateTime? position) {
    _retired.add(_pages);
    _sheets = _liveSheets;
    _shownSheet = _sheets.sheetOf(position);
    _pages = PageTurnController(initialPage: _shownSheet);
    _viewGeneration++;
    _viewTurning = false;
    _turnOf = null;
    _endToldTurn();
  }

  // ---------------------------------------------------------------------------
  // Playing a navigation
  // ---------------------------------------------------------------------------

  /// Plays the navigation the controller has accepted. The caller, the
  /// controller listener, redraws.
  void _startNavigation() {
    _drop();
    final pages = _controller.calendarPages;
    if (pages.length < 2 || !pages.every(_sheets.has) || !_hasSize) {
      _endAtOnce();
      return;
    }
    final navigation = _navigation = _Navigation(
      remaining: pages.sublist(1),
      duration: widget.style.animationDuration ~/ (pages.length - 1),
      paintsBefore: _paintCount,
    );
    _requestProbePaint();
    // The first turn starts once the view has been built with the
    // navigation's duration, and the probe has shown whether the calendar is
    // on screen.
    final generation = _generation;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (_generation != generation) return;
      if (_paintCount > navigation.paintsBefore) {
        _turnOn();
      } else {
        // Not on screen: the position changes without a page turn.
        _navigation = null;
        _report();
        _showAtOnce(_controllerPosition);
        setState(() {});
      }
    });
  }

  bool get _hasSize {
    final box = context.findRenderObject();
    return box is RenderBox && box.hasSize && !box.size.isEmpty;
  }

  void _turnOn() {
    final remaining = _navigation!.remaining;
    if (remaining.isEmpty) {
      _navigation = null;
      _reportAfterFrame();
      setState(() {});
      return;
    }
    if (!_pages.isAttached) {
      _endAtOnce();
      return;
    }
    final sheet = _sheets.sheetOf(remaining.removeAt(0));
    assert(sheet != _shownSheet, 'A navigation turns to the page it shows.');
    unawaited(_pages.animateToPage(sheet));
  }

  /// Ends the navigation in progress, or a landing no longer allowed, on the
  /// controller's position, shown at once, and reports after the frame.
  void _endAtOnce() {
    _navigation = null;
    _reportAfterFrame();
    _showAtOnce(_controllerPosition);
    setState(() {});
  }

  // ---------------------------------------------------------------------------
  // The view's turns
  // ---------------------------------------------------------------------------

  void _onTurnStart(PageTurnStartDetails details) {
    _viewTurning = true;
    var restricted = false;
    switch (details.cause) {
      case PageTurnCause.controller:
        _turnOf = _navigation == null ? null : _TurnOf.navigation;
      case PageTurnCause.drag:
      case PageTurnCause.screenReader:
        restricted = _startSwipe(details);
    }
    _turnTold = true;
    widget.onTurnStart?.call(
      CalendarTurnStartDetails(
        from: _sheets.monthOf(details.from),
        to: _sheets.monthOf(details.to),
        cause: details.cause,
      ),
    );
    // Last, once the swipe is registered: a request the host makes from this
    // callback is ignored, as every request is while a swipe is in progress.
    if (restricted) widget.onNavigationRestricted?.call();
  }

  /// Registers the reader's turn from [details] with the controller, as a
  /// swipe to the position next to the one shown, and gives whether it is
  /// restricted.
  bool _startSwipe(PageTurnStartDetails details) {
    final controller = _controller;
    final position = _sheets.monthOf(details.to);
    final forward = details.to > details.from;
    _turnOf = _TurnOf.swipe;
    if (controller.isNavigating || _navigation != null) {
      // A drag is claimed only while the controller is free, but a re-grip
      // of a page that falls back starts after that fall-back is reported:
      // a request that the controller's listeners or onTurnEnd make in
      // between makes the controller busy first.
      setState(() {
        _swipe = _Swipe(
          sheet: details.to,
          position: position,
          forward: forward,
          restricted: true,
          duration: Duration.zero,
          blocked: true,
        );
      });
      return false;
    }
    // Read before the swipe is registered: listeners of that notification
    // may change them, and the swipe keeps what it started with.
    final duration = controller.animationsEnabled
        ? widget.style.animationDuration
        : Duration.zero;
    final restricted = !controller.calendarAllows(position);
    controller.calendarSwipeStarted(this, position);
    setState(() {
      _swipe = _Swipe(
        sheet: details.to,
        position: position,
        forward: forward,
        restricted: restricted,
        duration: duration,
      );
    });
    return restricted;
  }

  /// Follows the end of the view's turn, then tells [FlipCalendar.onTurnEnd]
  /// of it, with the position shown once the calendar has followed it.
  void _onTurnEnd(PageTurnEndDetails details) {
    _viewTurning = false;
    final told = _turnTold;
    _turnTold = false;
    final turnOf = _turnOf;
    _turnOf = null;
    switch (turnOf) {
      case null:
        break;
      case _TurnOf.navigation:
        if (details.completed) {
          _shownSheet = details.page;
          _turnOn();
        } else {
          // Dropped by the view: its edge or layout changed, or its build
          // threw.
          _endAtOnce();
        }
      case _TurnOf.swipe:
        final swipe = _swipe!;
        if (details.completed) {
          _shownSheet = swipe.sheet;
          _reportLandingAfterFrame(swipe);
        } else {
          _swipe = null;
          // Reported at once, so a drag that grips the page as it falls back
          // starts a swipe of its own. A blocked swipe owes nothing.
          if (!swipe.blocked) _report();
        }
        setState(() {});
    }
    if (told) {
      widget.onTurnEnd?.call(
        CalendarTurnEndDetails(
          month: _sheets.monthOf(_shownSheet),
          completed: details.completed,
        ),
      );
    }
  }

  /// Tells [FlipCalendar.onTurnEnd], once the frame is done, of a turn told
  /// of whose view goes before it ends: as cut short, on the position shown.
  void _endToldTurn() {
    if (!_turnTold) return;
    _turnTold = false;
    final onTurnEnd = widget.onTurnEnd;
    if (onTurnEnd == null) return;
    final details = CalendarTurnEndDetails(
      month: _sheets.monthOf(_shownSheet),
      completed: false,
    );
    SchedulerBinding.instance.addPostFrameCallback((_) => onTurnEnd(details));
  }

  /// How far the reader may turn toward [sheet] ([PageTurnView.maxTurnTo]). A
  /// swipe that started restricted stays restricted, and one whose position
  /// stops being allowed becomes so.
  double _maxTurnTo(int sheet) {
    final swipe = _swipe;
    if (swipe != null) {
      if (sheet != swipe.sheet || swipe.blocked) return 0;
      return swipe.restricted || !_controller.calendarAllows(swipe.position)
          ? _restrictedTurn(forward: swipe.forward)
          : 1;
    }
    if (_navigation != null || _controller.isNavigating) return 0;
    final month = _sheets.monthOf(sheet);
    if (month == null && !_sheets.isCover(sheet)) return 0;
    return _controller.calendarAllows(month)
        ? 1
        : _restrictedTurn(forward: sheet > _shownSheet);
  }

  double _restrictedTurn({required bool forward}) => forward
      ? widget.style.restrictedNextTurn
      : widget.style.restrictedPreviousTurn;

  /// The duration of the view's turns that run on their own. While the
  /// calendar's animations are paused, a page let go lands or falls back at
  /// once.
  Duration get _duration {
    if (_navigation case final navigation?) return navigation.duration;
    if (!_tickerEnabled) return Duration.zero;
    if (_swipe case final swipe?) return swipe.duration;
    return _controller.animationsEnabled
        ? widget.style.animationDuration
        : Duration.zero;
  }

  // ---------------------------------------------------------------------------
  // Reporting
  // ---------------------------------------------------------------------------

  void _report() => _controller.calendarDone(this);

  /// Reports after the next frame, unless the calendar drops what it was
  /// doing first.
  void _reportAfterFrame() {
    final generation = _generation;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        if (_generation == generation) _report();
      })
      ..scheduleFrame();
  }

  /// Reports after the next frame that [swipe] has landed, unless the
  /// calendar drops what it was doing first. A swipe whose position is no
  /// longer allowed by then shows the controller's position again, and
  /// reports that it did not move.
  void _reportLandingAfterFrame(_Swipe swipe) {
    final generation = _generation;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        if (_generation != generation) return;
        _swipe = null;
        if (_controller.calendarAllows(swipe.position)) {
          _controllerAt = swipe.position;
          _controller.calendarDone(this, landed: true);
        } else {
          _endAtOnce();
        }
      })
      ..scheduleFrame();
  }

  /// Ends a navigation or swipe in progress as the calendar's build throws,
  /// and reports it: the view goes with the build, and a new one shows the
  /// controller's position once the calendar builds again. A report already
  /// scheduled still comes.
  void _abandonForError() {
    final swipe = _swipe;
    if (_navigation != null || (swipe != null && !swipe.blocked)) {
      _drop();
      _report();
    }
    _swipe = null;
    _turnOf = null;
    _showInNewView(_controllerPosition);
  }

  // ---------------------------------------------------------------------------
  // On screen
  // ---------------------------------------------------------------------------

  @override
  void checkOnScreen() {
    _onScreenCheckPending = true;
    _requestProbePaint();
  }

  /// Counts a paint made while the calendar's animations run: such a paint is
  /// on screen. A paint made while they are paused counts for nothing, now or
  /// after they resume. A counted paint answers a pending on-screen check
  /// after the frame.
  void _onProbePaint() {
    if (!_tickerEnabled) return;
    _paintCount++;
    if (!_onScreenCheckPending) return;
    _onScreenCheckPending = false;
    final controller = _controller;
    SchedulerBinding.instance.addPostFrameCallback(
      (_) => controller.calendarOnScreen(),
    );
  }

  /// Asks the probe to paint. Nothing is asked when the build has no probe
  /// (a first build, or a failed one); such a calendar is not on screen.
  void _requestProbePaint() {
    final renderObject = context.findRenderObject();
    if (renderObject is _RenderOnScreenProbe) renderObject.markNeedsPaint();
  }

  void _updateTickerModeNotifier() {
    final notifier = TickerMode.getValuesNotifier(context);
    if (notifier == _tickerMode) return;
    _tickerMode?.removeListener(_onTickerModeChanged);
    notifier.addListener(_onTickerModeChanged);
    _tickerMode = notifier;
  }

  /// Once animations resume, a pending on-screen check needs a paint that
  /// counts. Either way, the view's duration follows.
  void _onTickerModeChanged() {
    if (_onScreenCheckPending && _tickerEnabled) {
      _requestProbePaint();
    }
    setState(() {});
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final inputError = _inputError();
    if (inputError != null) {
      _abandonForError();
      throw inputError;
    }
    // The cover's place moves with the bounds and today: the view follows
    // once at rest.
    if (_atRest && _sheets != _liveSheets) _resetView(_controllerPosition);
    if (_retired.isNotEmpty) {
      final retired = [..._retired];
      _retired.clear();
      SchedulerBinding.instance.addPostFrameCallback((_) {
        for (final pages in retired) {
          pages.dispose();
        }
      });
    }
    final controller = _controller;
    final today = controller.today;
    final resolvedMinDate = controller.minDate?.resolve(today);
    final resolvedMaxDate = controller.maxDate?.resolve(today);
    final style = widget.style;
    final sheets = _sheets;
    final backBuilder = widget.backBuilder;
    final cover = widget.cover;
    final coverBack = cover?.back;
    final view = _viewGeneration;

    return _OnScreenProbe(
      onPaint: _onProbePaint,
      child: PageTurnView.sheets(
        key: ValueKey<int>(_viewGeneration),
        controller: _pages,
        sheetCount: sheets.count,
        frontBuilder: (context, sheet) {
          if (sheets.isCover(sheet)) return cover?.front(context);
          // The view reads a page's text as one item; a screen reader reads
          // each weekday and day of a month on its own.
          return Semantics(
            explicitChildNodes: true,
            child: CalendarGrid(
              month: sheets.monthOf(sheet)!,
              today: today,
              selectedDate: widget.selectedDate,
              resolvedMinDate: resolvedMinDate,
              resolvedMaxDate: resolvedMaxDate,
              firstDayOfWeek: widget.firstDayOfWeek,
              style: style,
              dayBuilder: widget.dayBuilder,
              onDayTap: widget.onDayTap,
            ),
          );
        },
        backBuilder: backBuilder == null && coverBack == null
            ? null
            : (context, sheet) => sheets.isCover(sheet)
                  ? coverBack?.call(context)
                  : backBuilder?.call(context, sheets.monthOf(sheet)!),
        onTurnStart: (details) {
          if (view == _viewGeneration) _onTurnStart(details);
        },
        onTurnEnd: (details) {
          if (view == _viewGeneration) _onTurnEnd(details);
        },
        edge: widget.boundEdge,
        layout: widget.layout,
        drag: widget.gesturesEnabled ? style.pageTurnDrag : null,
        maxTurnTo: _maxTurnTo,
        preloadPages: widget.preloadMonths,
        duration: _duration,
        curve: style.animationCurve,
        style: style.pageTurnStyle,
      ),
    );
  }

  /// The error for the first input that breaks its rule, or null. The view
  /// checks the page-turn style and drag itself.
  ArgumentError? _inputError() {
    final firstDayOfWeek = widget.firstDayOfWeek;
    if (!(firstDayOfWeek >= DateTime.monday &&
        firstDayOfWeek <= DateTime.sunday)) {
      return RangeError.range(
        firstDayOfWeek,
        DateTime.monday,
        DateTime.sunday,
        'firstDayOfWeek',
      );
    }
    if (widget.preloadMonths < 0) {
      return RangeError.range(widget.preloadMonths, 0, null, 'preloadMonths');
    }
    if (widget.cover != null && !widget.controller.hasCover) {
      return ArgumentError.value(
        widget.cover,
        'cover',
        'Needs a controller with hasCover',
      );
    }
    final layout = widget.layout;
    if (PageTurnBackTurn.values.any(
      (backTurn) =>
          layout == PageTurnLayout.book(cover: true, backTurn: backTurn),
    )) {
      return ArgumentError.value(
        layout,
        'layout',
        "Must not set the book's cover: a calendar's cover is its own sheet",
      );
    }
    final style = widget.style;
    if (style.weekdayNames.length != 7) {
      return ArgumentError.value(
        style.weekdayNames,
        'style.weekdayNames',
        'Must contain exactly 7 names',
      );
    }
    final restrictedTurnError =
        _restrictedTurnError(
          style.restrictedNextTurn,
          'style.restrictedNextTurn',
        ) ??
        _restrictedTurnError(
          style.restrictedPreviousTurn,
          'style.restrictedPreviousTurn',
        );
    if (restrictedTurnError != null) return restrictedTurnError;
    if (!(style.animationDuration >= Duration.zero)) {
      return ArgumentError.value(
        style.animationDuration,
        'style.animationDuration',
        'Must not be negative',
      );
    }
    return _notNegativeFiniteError(
          style.gridLineWidth,
          'style.gridLineWidth',
        ) ??
        _notNegativeFiniteError(
          style.weekdayHeaderHeight,
          'style.weekdayHeaderHeight',
        ) ??
        _notNegativeFiniteError(
          style.todayBorderWidth,
          'style.todayBorderWidth',
        ) ??
        _insetsError(style.padding, 'style.padding') ??
        _insetsError(style.todayMargin, 'style.todayMargin') ??
        _radiusError(style.borderRadius, 'style.borderRadius') ??
        _radiusError(style.todayBorderRadius, 'style.todayBorderRadius');
  }
}

/// A [RangeError] naming [name] unless [value] is at least 0 and finite.
RangeError? _notNegativeFiniteError(double value, String name) {
  if (!(value >= 0)) return RangeError.range(value, 0, null, name);
  if (value.isFinite) return null;
  return RangeError.value(value, name, 'Must be finite');
}

/// A [RangeError] naming [name] unless [value], a turn that cannot land, is
/// at least 0 and less than 1.
RangeError? _restrictedTurnError(double value, String name) {
  if (value >= 0 && value < 1) return null;
  return RangeError.value(value, name, 'Must be at least 0 and less than 1');
}

/// An [ArgumentError] naming [name] unless [insets] are finite, not negative.
ArgumentError? _insetsError(EdgeInsets insets, String name) {
  final sides = [insets.left, insets.top, insets.right, insets.bottom];
  if (sides.every((side) => side >= 0 && side.isFinite)) return null;
  return ArgumentError.value(insets, name, 'Must be finite and not negative');
}

/// An [ArgumentError] naming [name] unless [borderRadius]'s radii are finite,
/// not negative.
ArgumentError? _radiusError(BorderRadius borderRadius, String name) {
  final axes = [
    for (final corner in [
      borderRadius.topLeft,
      borderRadius.topRight,
      borderRadius.bottomLeft,
      borderRadius.bottomRight,
    ]) ...[corner.x, corner.y],
  ];
  if (axes.every((axis) => axis >= 0 && axis.isFinite)) return null;
  return ArgumentError.value(
    borderRadius,
    name,
    'Must be finite and not negative',
  );
}

/// Calls [onPaint] each time it paints, so the calendar knows it was drawn.
class _OnScreenProbe extends SingleChildRenderObjectWidget {
  const _OnScreenProbe({required this.onPaint, super.child});

  final VoidCallback onPaint;

  @override
  _RenderOnScreenProbe createRenderObject(BuildContext context) {
    return _RenderOnScreenProbe(onPaint);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderOnScreenProbe renderObject,
  ) {
    renderObject.onPaint = onPaint;
  }
}

class _RenderOnScreenProbe extends RenderProxyBox {
  _RenderOnScreenProbe(this.onPaint);

  VoidCallback onPaint;

  @override
  void paint(PaintingContext context, Offset offset) {
    onPaint();
    super.paint(context, offset);
  }
}
