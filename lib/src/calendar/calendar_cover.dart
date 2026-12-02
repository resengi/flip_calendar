/// @docImport 'package:page_turn_animation/page_turn_animation.dart';
/// @docImport 'calendar_controller.dart';
/// @docImport 'flip_calendar.dart';
library;

import 'package:flutter/widgets.dart';

/// The two sides of a calendar's cover ([FlipCalendar.cover]), for a
/// controller with one ([CalendarController.hasCover]).
///
/// ```dart
/// FlipCalendar(
///   controller: controller, // CalendarController(hasCover: true, ...)
///   layout: const PageTurnLayout.book(),
///   cover: CalendarCover(
///     front: (context) => const CoverArt(),
///     back: (context) => const JanuaryPicture(),
///   ),
///   dayBuilder: dayBuilder,
/// )
/// ```
@immutable
class CalendarCover {
  /// Creates the sides of a calendar's cover.
  const CalendarCover({required this.front, this.back});

  /// Builds the front of the cover: what the calendar shows while closed. In
  /// the book layout ([PageTurnLayout.book]) it stands alone, on the side a
  /// month's grid takes.
  final WidgetBuilder front;

  /// Builds the back of the cover, or null for plain paper in the style's
  /// page-turn background colour. It is seen while the cover turns; in the
  /// book layout, a turned cover lies back up facing the first month's grid.
  final WidgetBuilder? back;
}
