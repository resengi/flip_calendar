/// @docImport '../calendar/flip_calendar.dart';
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:page_turn_animation/page_turn_animation.dart';

/// Style configuration for [FlipCalendar].
///
/// Every field has a default. [copyWith] replaces fields supplied with a
/// non-null value. Omitted arguments and null keep the existing field,
/// including [weekdayTextStyle].
///
/// Each field whose doc states a rule is checked when a calendar builds with
/// this style: a value that breaks its rule makes the build throw an
/// [ArgumentError] that names the field.
class CalendarStyle {
  // -- Factories --

  /// Light theme (identical to default constructor).
  factory CalendarStyle.light() => const CalendarStyle();

  /// Dark theme.
  factory CalendarStyle.dark() => const CalendarStyle(
    calendarBackground: Color(0xFF212121),
    gridLineColor: Color(0xFF424242),
    weekdayHeaderBackground: Color(0xFF303030),
    weekdayHeaderTextColor: Color(0xFFFFFFFF),
    todayBorderColor: Color(0xFF64B5F6),
    selectedDayBackground: Color(0x3364B5F6),
    disabledDateBackground: Color(0x33757575),
  );

  const CalendarStyle({
    // Background
    this.calendarBackground = const Color(0xFFFFFFFF),
    // Padding
    this.padding = EdgeInsets.zero,
    // Border radius
    this.borderRadius = BorderRadius.zero,
    // Grid
    this.gridLineColor = const Color(0xFFE0E0E0),
    this.gridLineWidth = 1.0,
    // Weekday header
    this.weekdayHeaderBackground = const Color(0xFFF5F5F5),
    this.weekdayHeaderTextColor = const Color(0xDD000000),
    this.weekdayHeaderHeight = 40.0,
    this.weekdayTextStyle,
    this.weekdayNames = defaultWeekdayNames,
    // Day cells
    // Today indicator
    this.todayBorderColor = const Color(0xFF2196F3),
    this.todayBorderWidth = 2.0,
    this.todayBorderRadius = const BorderRadius.all(Radius.circular(4)),
    this.todayMargin = const EdgeInsets.all(2),
    // Selection
    this.selectedDayBackground = const Color(0x1A2196F3),
    // Disabled dates
    this.disabledDateBackground = const Color(0x1A9E9E9E),
    // Animation
    this.animationDuration = const Duration(milliseconds: 650),
    this.animationCurve = Curves.decelerate,
    this.pageTurnStyle = const PageTurnStyle(),
    // Gestures
    this.pageTurnDrag = defaultPageTurnDrag,
    this.restrictedNextTurn = 0.15,
    this.restrictedPreviousTurn = 0.03,
  });

  // -- Background --

  /// Background color of each page, painted behind the weekday header and the
  /// grid, inside [borderRadius]'s clip.
  final Color calendarBackground;

  // -- Padding --

  /// Padding inside the calendar background, around the grid content. It is
  /// part of the page, and turns with it. Every side must be finite and not
  /// negative.
  final EdgeInsets padding;

  // -- Border Radius --

  /// Border radius for the corners of each month's page, applied as a clip,
  /// so a turning page has the same corners. Every radius must be finite and
  /// not negative.
  final BorderRadius borderRadius;

  // -- Grid --

  /// Color of the grid lines and the weekday header's lines.
  final Color gridLineColor;

  /// Width of the grid lines and the weekday header's lines; 0 draws no
  /// line. Must be finite and not negative.
  final double gridLineWidth;

  // -- Weekday Header --

  /// Background color of the weekday header row.
  final Color weekdayHeaderBackground;

  /// Text color for weekday names (used in default text style).
  final Color weekdayHeaderTextColor;

  /// Height of the weekday header row, limited by the available content
  /// height. Must be finite and not negative.
  final double weekdayHeaderHeight;

  /// Custom text style for weekday names. If null, uses a default style.
  final TextStyle? weekdayTextStyle;

  /// Weekday names starting from Sunday. Must contain exactly 7 strings.
  /// Automatically rotated based on [FlipCalendar.firstDayOfWeek].
  final List<String> weekdayNames;

  // -- Today Indicator --

  /// Border color for today's cell.
  final Color todayBorderColor;

  /// Border width for today's cell; 0 draws no border. Must be finite and not
  /// negative.
  final double todayBorderWidth;

  /// Border radius for today's cell. Every radius must be finite and not
  /// negative.
  final BorderRadius todayBorderRadius;

  /// Margin around today's cell content. Every side must be finite and not
  /// negative.
  final EdgeInsets todayMargin;

  // -- Selection --

  /// Background color for the selected day's cell. A selected day that is
  /// disabled gets [disabledDateBackground] instead.
  final Color selectedDayBackground;

  // -- Disabled Dates --

  /// Background color for disabled date cells.
  final Color disabledDateBackground;

  // -- Animation --

  /// How long a page turn that runs on its own takes. A navigation reads it
  /// when it starts and divides it equally among its turns, rounded down to
  /// microseconds; a swipe reads it when it starts, and a page let go
  /// part-way takes its share of it. With the controller's animations off, or
  /// where less motion is asked for (`MediaQuery.disableAnimations`), turns
  /// end at once. Must not be negative.
  final Duration animationDuration;

  /// Easing curve for the part of a page turn that runs by itself: each turn
  /// of a navigation, and a swipe's turn once let go, from where the release
  /// leaves the page. While a swipe is dragged, the drag sets the turn
  /// ([pageTurnDrag]).
  final Curve animationCurve;

  /// Style for the page-turn effect: a [PageTurnStyle], which
  /// `page_turn_animation` documents and checks as the calendar builds.
  final PageTurnStyle pageTurnStyle;

  // -- Gestures --

  /// How a swipe turns the page: a [PageTurnDrag], whose settings
  /// `page_turn_animation` documents and checks as the calendar builds. A
  /// swipe toward the bound edge goes to the next month, and one away from
  /// it to the previous.
  ///
  /// Defaults to [defaultPageTurnDrag]. To change some settings, start from
  /// it, as in `CalendarStyle.defaultPageTurnDrag.copyWith(freeEdgeGrip: 0.3)`:
  /// a [PageTurnDrag] made from scratch leans the page further.
  final PageTurnDrag pageTurnDrag;

  /// How far a swipe toward a next month that cannot land, one outside the
  /// bounds, turns the page before it stops, as a share of the turn; the page
  /// turns back on release. With 0 the calendar does not take such a swipe:
  /// the page stays flat, the drag is left to the widgets around the
  /// calendar, and `FlipCalendar.onNavigationRestricted` is not called. Must
  /// be at least 0 and less than 1.
  final double restrictedNextTurn;

  /// How far a swipe toward a previous month that cannot land turns the page
  /// before it stops, as [restrictedNextTurn] does toward the next month.
  /// One month at a time, that turn brings the earlier page in from past the
  /// bound edge. Must be at least 0 and less than 1.
  final double restrictedPreviousTurn;

  // -- Defaults --

  /// The default [pageTurnDrag]: `page_turn_animation`'s, with a held page
  /// leaning at most 30° toward a pull at a slant.
  static const PageTurnDrag defaultPageTurnDrag = PageTurnDrag(
    maxLeanAngle: 30,
  );

  /// Default weekday names starting from Sunday.
  static const List<String> defaultWeekdayNames = [
    'Sun',
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
  ];

  // -- copyWith --

  CalendarStyle copyWith({
    Color? calendarBackground,
    EdgeInsets? padding,
    BorderRadius? borderRadius,
    Color? gridLineColor,
    double? gridLineWidth,
    Color? weekdayHeaderBackground,
    Color? weekdayHeaderTextColor,
    double? weekdayHeaderHeight,
    TextStyle? weekdayTextStyle,
    List<String>? weekdayNames,
    Color? todayBorderColor,
    double? todayBorderWidth,
    BorderRadius? todayBorderRadius,
    EdgeInsets? todayMargin,
    Color? selectedDayBackground,
    Color? disabledDateBackground,
    Duration? animationDuration,
    Curve? animationCurve,
    PageTurnStyle? pageTurnStyle,
    PageTurnDrag? pageTurnDrag,
    double? restrictedNextTurn,
    double? restrictedPreviousTurn,
  }) {
    return CalendarStyle(
      calendarBackground: calendarBackground ?? this.calendarBackground,
      padding: padding ?? this.padding,
      borderRadius: borderRadius ?? this.borderRadius,
      gridLineColor: gridLineColor ?? this.gridLineColor,
      gridLineWidth: gridLineWidth ?? this.gridLineWidth,
      weekdayHeaderBackground:
          weekdayHeaderBackground ?? this.weekdayHeaderBackground,
      weekdayHeaderTextColor:
          weekdayHeaderTextColor ?? this.weekdayHeaderTextColor,
      weekdayHeaderHeight: weekdayHeaderHeight ?? this.weekdayHeaderHeight,
      weekdayTextStyle: weekdayTextStyle ?? this.weekdayTextStyle,
      weekdayNames: weekdayNames ?? this.weekdayNames,
      todayBorderColor: todayBorderColor ?? this.todayBorderColor,
      todayBorderWidth: todayBorderWidth ?? this.todayBorderWidth,
      todayBorderRadius: todayBorderRadius ?? this.todayBorderRadius,
      todayMargin: todayMargin ?? this.todayMargin,
      selectedDayBackground:
          selectedDayBackground ?? this.selectedDayBackground,
      disabledDateBackground:
          disabledDateBackground ?? this.disabledDateBackground,
      animationDuration: animationDuration ?? this.animationDuration,
      animationCurve: animationCurve ?? this.animationCurve,
      pageTurnStyle: pageTurnStyle ?? this.pageTurnStyle,
      pageTurnDrag: pageTurnDrag ?? this.pageTurnDrag,
      restrictedNextTurn: restrictedNextTurn ?? this.restrictedNextTurn,
      restrictedPreviousTurn:
          restrictedPreviousTurn ?? this.restrictedPreviousTurn,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! CalendarStyle) return false;

    return other.calendarBackground == calendarBackground &&
        other.padding == padding &&
        other.borderRadius == borderRadius &&
        other.gridLineColor == gridLineColor &&
        other.gridLineWidth == gridLineWidth &&
        other.weekdayHeaderBackground == weekdayHeaderBackground &&
        other.weekdayHeaderTextColor == weekdayHeaderTextColor &&
        other.weekdayHeaderHeight == weekdayHeaderHeight &&
        other.weekdayTextStyle == weekdayTextStyle &&
        listEquals(other.weekdayNames, weekdayNames) &&
        other.todayBorderColor == todayBorderColor &&
        other.todayBorderWidth == todayBorderWidth &&
        other.todayBorderRadius == todayBorderRadius &&
        other.todayMargin == todayMargin &&
        other.selectedDayBackground == selectedDayBackground &&
        other.disabledDateBackground == disabledDateBackground &&
        other.animationDuration == animationDuration &&
        other.animationCurve == animationCurve &&
        other.pageTurnStyle == pageTurnStyle &&
        other.pageTurnDrag == pageTurnDrag &&
        other.restrictedNextTurn == restrictedNextTurn &&
        other.restrictedPreviousTurn == restrictedPreviousTurn;
  }

  @override
  int get hashCode => Object.hashAll([
    calendarBackground,
    padding,
    borderRadius,
    gridLineColor,
    gridLineWidth,
    weekdayHeaderBackground,
    weekdayHeaderTextColor,
    weekdayHeaderHeight,
    weekdayTextStyle,
    Object.hashAll(weekdayNames),
    todayBorderColor,
    todayBorderWidth,
    todayBorderRadius,
    todayMargin,
    selectedDayBackground,
    disabledDateBackground,
    animationDuration,
    animationCurve,
    pageTurnStyle,
    pageTurnDrag,
    restrictedNextTurn,
    restrictedPreviousTurn,
  ]);
}
