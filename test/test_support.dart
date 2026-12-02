import 'dart:ui' as ui;

import 'package:flip_calendar/flip_calendar.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// [child] at the top left of the screen, with a reading direction, as an
/// app lays it out.
Widget testHost(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(alignment: Alignment.topLeft, child: child),
);

/// A 2024 wall calendar on [clock]: January to December, with a cover.
/// Disposed when the test ends.
CalendarController wallCalendar({
  required ValueListenable<DateTime> clock,
  DateTime? initialMonth,
  bool startOnCover = false,
  bool animationsEnabled = true,
  MultiMonthAnimationMode multiMonthAnimationMode =
      MultiMonthAnimationMode.sequential,
}) {
  final controller = CalendarController(
    clock: clock,
    initialMonth: initialMonth,
    minDate: DateConstraint.fixed(DateTime(2024, 1, 1)),
    maxDate: DateConstraint.fixed(DateTime(2024, 12, 31)),
    animationsEnabled: animationsEnabled,
    multiMonthAnimationMode: multiMonthAnimationMode,
    hasCover: true,
    startOnCover: startOnCover,
  );
  addTearDown(controller.dispose);
  return controller;
}

/// The page turns of the calendars given [started] and [ended] as their
/// `FlipCalendar.onTurnStart` and `FlipCalendar.onTurnEnd`.
class TurnWatch {
  int inProgress = 0;

  bool get turning => inProgress > 0;

  void started(CalendarTurnStartDetails details) => inProgress++;

  void ended(CalendarTurnEndDetails details) => inProgress--;

  /// Draws frames 10 ms apart until no turn is in progress: how long that
  /// took. Fails after 10 s.
  Future<Duration> timeToEnd(WidgetTester tester) async {
    const step = Duration(milliseconds: 10);
    var elapsed = Duration.zero;
    while (turning) {
      if (elapsed > const Duration(seconds: 10)) fail('The turn did not end');
      await tester.pump(step);
      elapsed += step;
    }
    return elapsed;
  }
}

/// How long [pull] takes to pull the finger: slow enough that letting go is
/// no flick.
const slowly = Duration(milliseconds: 1500);

/// Grips [at], from 20 before it in the pull's direction, where the drag is
/// claimed, and pulls the finger by [by] in ten steps over [slowly], drawing
/// a frame after each. Gives the finger and the time of its last move.
Future<(TestGesture, Duration)> pull(
  WidgetTester tester,
  Offset at,
  Offset by,
) async {
  final claim = Offset.fromDirection(by.direction, 20);
  final gesture = await tester.startGesture(at - claim);
  final step = slowly ~/ 10;
  var time = Duration.zero;
  for (var come = 0; come < 2; come++) {
    time += step;
    await gesture.moveBy(claim / 2, timeStamp: time);
  }
  for (var moved = 0; moved < 10; moved++) {
    time += step;
    await gesture.moveBy(by / 10, timeStamp: time);
    await tester.pump();
  }
  return (gesture, time);
}

/// Pulls as [pull] does, holds the finger still for a second and lets go, so
/// the release is no flick, then lets the turn run to its end.
Future<void> pullAndLetGo(WidgetTester tester, Offset at, Offset by) async {
  final (gesture, time) = await pull(tester, at, by);
  await gesture.up(timeStamp: time + const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

/// The pixels the [RepaintBoundary] keyed [boundary] paints now, as RGBA
/// bytes.
Future<Uint8List> pixelsOf(WidgetTester tester, GlobalKey boundary) async {
  final render =
      boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final bytes = await tester.runAsync(() async {
    final image = await render.toImage();
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      return data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      image.dispose();
    }
  });
  return bytes!;
}

/// How many of [pixels], RGBA bytes, show [color], a pure red, green or
/// blue, lit or shaded: high in its channel and low in the others.
int countLike(Uint8List pixels, Color color) {
  final channels = [color.r, color.g, color.b];
  var count = 0;
  for (var i = 0; i < pixels.length; i += 4) {
    var like = true;
    for (var channel = 0; channel < 3 && like; channel++) {
      final value = pixels[i + channel];
      like = channels[channel] == 1 ? value > 120 : value < 90;
    }
    if (like) count++;
  }
  return count;
}
