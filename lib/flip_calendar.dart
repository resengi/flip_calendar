/// A customizable month calendar widget with page-turn animations
/// and swipe gesture navigation.
///
/// [PageTurnEdge], [PageTurnLayout] (with [PageTurnBackTurn]),
/// [PageTurnStyle], [PageTurnDrag] and [PageTurnCause], which
/// [FlipCalendar.boundEdge], [FlipCalendar.layout],
/// [CalendarStyle.pageTurnStyle], [CalendarStyle.pageTurnDrag] and
/// [CalendarTurnStartDetails.cause] take, come from `page_turn_animation` and
/// are exported here, so this import is the only one needed:
///
/// ```dart
/// import 'package:flip_calendar/flip_calendar.dart';
/// ```
///
/// @docImport 'package:page_turn_animation/page_turn_animation.dart';
/// @docImport 'src/calendar/calendar_turn_details.dart';
/// @docImport 'src/calendar/flip_calendar.dart';
/// @docImport 'src/style/calendar_style.dart';
library;

// The page_turn_animation types this package's API takes
export 'package:page_turn_animation/page_turn_animation.dart'
    show
        PageTurnBackTurn,
        PageTurnCause,
        PageTurnDrag,
        PageTurnEdge,
        PageTurnLayout,
        PageTurnStyle;

// Animation
export 'src/animation/multi_month_animation_mode.dart';
export 'src/calendar/calendar_controller.dart' hide ControlledCalendar;
export 'src/calendar/calendar_cover.dart';
export 'src/calendar/calendar_day_data.dart';
export 'src/calendar/calendar_turn_details.dart';
// Core
export 'src/calendar/flip_calendar.dart';
// Style
export 'src/style/calendar_style.dart';
// Utils
export 'src/utils/date_constraint.dart';
export 'src/utils/month_grid.dart';
