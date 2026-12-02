/// @docImport 'calendar_controller.dart';
/// @docImport 'flip_calendar.dart';
library;

import 'package:flutter/foundation.dart';
import 'package:page_turn_animation/page_turn_animation.dart';

/// A page turn that has started on a calendar ([FlipCalendar.onTurnStart]).
///
/// A month is given as its first day; null is the cover
/// ([CalendarController.hasCover]).
@immutable
class CalendarTurnStartDetails {
  /// Creates the details of a turn from [from] to [to], started by [cause].
  const CalendarTurnStartDetails({
    required this.from,
    required this.to,
    required this.cause,
  });

  /// The month the turn starts from, or null for the cover.
  final DateTime? from;

  /// The month the turn turns to, or null for the cover. For a swipe toward a
  /// month outside the bounds, that month: such a turn does not land.
  final DateTime? to;

  /// What started the turn: a swipe ([PageTurnCause.drag]), a navigation of
  /// the controller ([PageTurnCause.controller]), or a screen reader's
  /// scroll action ([PageTurnCause.screenReader]).
  final PageTurnCause cause;

  @override
  bool operator ==(Object other) =>
      other is CalendarTurnStartDetails &&
      other.from == from &&
      other.to == to &&
      other.cause == cause;

  @override
  int get hashCode => Object.hash(from, to, cause);

  @override
  String toString() =>
      'CalendarTurnStartDetails(from: $from, to: $to, cause: ${cause.name})';
}

/// A page turn that has ended on a calendar ([FlipCalendar.onTurnEnd]).
@immutable
class CalendarTurnEndDetails {
  /// Creates the details of a turn that ended with [month] shown, having
  /// [completed] or not.
  const CalendarTurnEndDetails({required this.month, required this.completed});

  /// The month shown once the turn has ended, or null for the cover.
  final DateTime? month;

  /// Whether the turn landed where it turned to. False where it fell back,
  /// as a swipe let go short of turning does, and where it was cut short.
  final bool completed;

  @override
  bool operator ==(Object other) =>
      other is CalendarTurnEndDetails &&
      other.month == month &&
      other.completed == completed;

  @override
  int get hashCode => Object.hash(month, completed);

  @override
  String toString() =>
      'CalendarTurnEndDetails(month: $month, completed: $completed)';
}
