import 'package:flip_calendar/flip_calendar.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_support.dart';

/// Widget tests for a swipe on FlipCalendar during a programmatic
/// navigation.
void main() {
  // -------------------------------------------------------------------------
  // Helpers
  // -------------------------------------------------------------------------

  final june2024 = DateTime(2024, 6, 1);

  const testStyle = CalendarStyle(
    animationDuration: Duration(milliseconds: 200),
  );

  late ValueNotifier<DateTime> clock;
  late CalendarController controller;
  late int restricted;

  setUp(() {
    clock = ValueNotifier(DateTime(2024, 6, 12));
    controller = CalendarController(initialMonth: june2024, clock: clock);
    restricted = 0;
  });

  tearDown(() {
    // A test that fails with an exception pending leaves its calendar mounted
    // until the next test resets the tree, and it leaves the controller then:
    // the controller must still work.
    if (find.byType(FlipCalendar).evaluate().isNotEmpty) return;
    controller.dispose();
    clock.dispose();
  });

  Widget buildCalendar() {
    return testHost(
      SizedBox(
        width: 300,
        height: 400,
        child: FlipCalendar(
          controller: controller,
          style: testStyle,
          onNavigationRestricted: () => restricted++,
          dayBuilder: (context, data) {
            return Center(child: Text(data.date.day.toString()));
          },
        ),
      ),
    );
  }

  group('Programmatic navigation blocks gestures', () {
    testWidgets(
      'a fling during a programmatic page turn leaves the destination '
      'unchanged',
      (tester) async {
        await tester.pumpWidget(buildCalendar());
        await tester.pumpAndSettle();

        controller.goToMonth(DateTime(2024, 7, 1));

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        await tester.fling(
          find.byType(FlipCalendar),
          const Offset(0, -200),
          1000,
        );

        await tester.pumpAndSettle();

        expect(
          controller.currentMonth,
          equals(DateTime(2024, 7, 1)),
          reason: 'A fling during a programmatic page turn is ignored.',
        );
        // The calendar ignores the fling: it starts no swipe, so it reports no
        // restriction either (a swipe started while busy would be restricted).
        expect(restricted, 0);
      },
    );
  });
}
