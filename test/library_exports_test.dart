import 'package:flip_calendar/flip_calendar.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The page_turn_animation types the API takes come with flip_calendar's own
/// import: this file imports nothing from page_turn_animation.
void main() {
  testWidgets('flip_calendar alone gives the bound edge, layout, page-turn '
      'style and drag its API takes', (tester) async {
    final clock = ValueNotifier(DateTime(2024, 6, 12));
    final controller = CalendarController(clock: clock);
    addTearDown(() {
      controller.dispose();
      clock.dispose();
    });

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SizedBox(
          width: 300,
          height: 400,
          child: FlipCalendar(
            controller: controller,
            boundEdge: PageTurnEdge.left,
            layout: const PageTurnLayout.book(
              backTurn: PageTurnBackTurn.turnedOver,
            ),
            style: const CalendarStyle(
              pageTurnStyle: PageTurnStyle(curlIntensity: 2),
              pageTurnDrag: PageTurnDrag(freeEdgeGrip: 0.3),
            ),
            dayBuilder: (_, data) => Text('${data.date.day}'),
          ),
        ),
      ),
    );

    final calendar = tester.widget<FlipCalendar>(find.byType(FlipCalendar));
    expect(calendar.boundEdge, PageTurnEdge.left);
    expect(calendar.style.pageTurnStyle.curlIntensity, 2);
    expect(calendar.style.pageTurnDrag.freeEdgeGrip, 0.3);
    // The cause a turn callback is told of.
    expect(
      const CalendarTurnStartDetails(
        from: null,
        to: null,
        cause: PageTurnCause.drag,
      ).cause,
      PageTurnCause.drag,
    );
    expect(
      calendar.layout,
      const PageTurnLayout.book(backTurn: PageTurnBackTurn.turnedOver),
    );
  });
}
