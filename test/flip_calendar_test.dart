import 'dart:typed_data';

import 'package:flip_calendar/flip_calendar.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';

import 'error_matchers.dart';
import 'test_support.dart';

void main() {
  group('FlipCalendar widget', () {
    late ValueNotifier<DateTime> clock;
    late List<CalendarController> controllers;
    late CalendarController controller;
    late TurnWatch turns;

    CalendarController createController({
      DateTime? initialMonth,
      DateConstraint? minDate,
      DateConstraint? maxDate,
      bool animationsEnabled = false,
      bool hasCover = false,
      bool startOnCover = false,
    }) {
      final created = CalendarController(
        initialMonth: startOnCover
            ? null
            : initialMonth ?? DateTime(2024, 6, 1),
        clock: clock,
        minDate: minDate,
        maxDate: maxDate,
        animationsEnabled: animationsEnabled,
        hasCover: hasCover,
        startOnCover: startOnCover,
      );
      controllers.add(created);
      return created;
    }

    setUp(() {
      turns = TurnWatch();
      clock = ValueNotifier(DateTime(2024, 6, 12));
      controllers = [];
      controller = createController();
    });

    tearDown(() {
      // A test that fails with an exception pending leaves its calendars
      // mounted until the next test resets the tree, and they leave their
      // controllers then: those controllers must still work.
      if (find.byType(FlipCalendar).evaluate().isNotEmpty) return;
      for (final created in controllers) {
        created.dispose();
      }
      clock.dispose();
    });

    Widget dayCell(BuildContext context, CalendarDayData data) {
      return Center(
        child: Text(
          data.date.day.toString(),
          key: data.isCurrentMonth
              ? Key('${data.date.month}-${data.date.day}')
              : null,
        ),
      );
    }

    FlipCalendar calendar({
      CalendarController? calendarController,
      CalendarStyle style = const CalendarStyle(),
      DateTime? selectedDate,
      void Function(DateTime)? onDayTap,
      VoidCallback? onNavigationRestricted,
      ValueChanged<CalendarTurnStartDetails>? onTurnStart,
      ValueChanged<CalendarTurnEndDetails>? onTurnEnd,
      Widget? Function(BuildContext, DateTime month)? backBuilder,
      CalendarCover? cover,
      int firstDayOfWeek = DateTime.sunday,
      PageTurnEdge boundEdge = PageTurnEdge.top,
      PageTurnLayout layout = const PageTurnLayout.single(),
      bool gesturesEnabled = true,
      int preloadMonths = 1,
      Widget Function(BuildContext, CalendarDayData)? dayBuilder,
    }) {
      return FlipCalendar(
        controller: calendarController ?? controller,
        dayBuilder: dayBuilder ?? dayCell,
        selectedDate: selectedDate,
        onDayTap: onDayTap,
        onNavigationRestricted: onNavigationRestricted,
        onTurnStart: (details) {
          turns.started(details);
          onTurnStart?.call(details);
        },
        onTurnEnd: (details) {
          turns.ended(details);
          onTurnEnd?.call(details);
        },
        backBuilder: backBuilder,
        cover: cover,
        style: style,
        firstDayOfWeek: firstDayOfWeek,
        boundEdge: boundEdge,
        layout: layout,
        gesturesEnabled: gesturesEnabled,
        preloadMonths: preloadMonths,
      );
    }

    Widget app(Widget child) => testHost(child);

    /// The weekday names the header shows, left to right.
    List<String?> headerNames(WidgetTester tester) {
      return tester
          .widgetList<Text>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is Text &&
                  CalendarStyle.defaultWeekdayNames.contains(widget.data),
            ),
          )
          .map((text) => text.data)
          .toList();
    }

    Widget page(Widget child) {
      return SizedBox(width: 300, height: 400, child: child);
    }

    /// The key of a [RepaintBoundary] around a calendar whose pixels a test
    /// reads.
    final screen = GlobalKey();

    const mayColor = Color(0xFFFF0000);
    const juneColor = Color(0xFF00FF00);
    const julyColor = Color(0xFF0000FF);

    /// A box filled with [month]'s colour, May, June or July, or clear.
    Widget colorOf(int month) => ColoredBox(
      color: switch (month) {
        5 => mayColor,
        6 => juneColor,
        7 => julyColor,
        _ => const Color(0x00000000),
      },
      child: const SizedBox.expand(),
    );

    /// A day cell filled with its month's colour ([colorOf]); the days a grid
    /// shows of the months around it are left clear.
    Widget monthColor(BuildContext context, CalendarDayData data) =>
        colorOf(data.isCurrentMonth ? data.date.month : 0);

    /// The screen, in the [RepaintBoundary] keyed [screen], [at] into the
    /// navigation that [navigate] starts on [animated], which then returns to
    /// June.
    Future<Uint8List> screenDuring(
      WidgetTester tester,
      CalendarController animated,
      VoidCallback navigate, {
      Duration at = const Duration(milliseconds: 300),
    }) async {
      navigate();
      await tester.pump();
      await tester.pump();
      await tester.pump(at);
      final pixels = await pixelsOf(tester, screen);
      await tester.pumpAndSettle();
      animated.goToMonth(DateTime(2024, 6, 1));
      await tester.pumpAndSettle();
      return pixels;
    }

    testWidgets('a disposed controller ignores a pending landed report', (
      tester,
    ) async {
      await tester.pumpWidget(app(page(calendar())));
      await tester.drag(find.byType(FlipCalendar), const Offset(0, -200));
      expect(controller.isNavigating, isTrue);

      controllers.remove(controller);
      controller.dispose();

      // The calendar remains attached while its scheduled report runs.
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(controller.isNavigating, isFalse);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets("the grid shows June's first and last day", (tester) async {
      await tester.pumpWidget(app(page(calendar())));

      expect(find.byKey(const Key('6-1')), findsOneWidget);
      expect(find.byKey(const Key('6-30')), findsOneWidget);
    });

    testWidgets('the header names start from each first day of the week', (
      tester,
    ) async {
      const namesFrom = {
        DateTime.monday: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
        DateTime.tuesday: ['Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun', 'Mon'],
        DateTime.wednesday: ['Wed', 'Thu', 'Fri', 'Sat', 'Sun', 'Mon', 'Tue'],
        DateTime.thursday: ['Thu', 'Fri', 'Sat', 'Sun', 'Mon', 'Tue', 'Wed'],
        DateTime.friday: ['Fri', 'Sat', 'Sun', 'Mon', 'Tue', 'Wed', 'Thu'],
        DateTime.saturday: ['Sat', 'Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri'],
        DateTime.sunday: ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'],
      };

      for (final MapEntry(key: firstDay, value: names) in namesFrom.entries) {
        await tester.pumpWidget(app(page(calendar(firstDayOfWeek: firstDay))));

        expect(headerNames(tester), equals(names), reason: 'day $firstDay');
      }
    });

    testWidgets('uses custom weekday names', (tester) async {
      await tester.pumpWidget(
        app(
          page(
            calendar(
              style: const CalendarStyle(
                weekdayNames: ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa'],
              ),
            ),
          ),
        ),
      );

      expect(find.text('Su'), findsOneWidget);
      expect(find.text('Mo'), findsOneWidget);
    });

    testWidgets('calls onDayTap when day is tapped', (tester) async {
      DateTime? tapped;

      await tester.pumpWidget(
        app(page(calendar(onDayTap: (date) => tapped = date))),
      );

      await tester.tap(find.byKey(const Key('6-15')));

      expect(tapped, equals(DateTime(2024, 6, 15)));
    });

    testWidgets('a tap on a disabled day does not call onDayTap', (
      tester,
    ) async {
      DateTime? tapped;

      await tester.pumpWidget(
        app(
          page(
            calendar(
              calendarController: createController(
                maxDate: DateConstraint.today(),
              ),
              onDayTap: (date) => tapped = date,
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('6-20')));

      expect(tapped, isNull);
    });

    testWidgets("a tap on another month's day calls onDayTap with its date", (
      tester,
    ) async {
      DateTime? tapped;

      await tester.pumpWidget(
        app(page(calendar(onDayTap: (date) => tapped = date))),
      );

      // June's page starts on May 26; June has no 31st.
      await tester.tap(find.text('31'));

      expect(tapped, equals(DateTime(2024, 5, 31)));
    });

    testWidgets('marks only the selected date isSelected', (tester) async {
      final selected = <DateTime>{};

      await tester.pumpWidget(
        app(
          page(
            calendar(
              selectedDate: DateTime(2024, 6, 15),
              dayBuilder: (context, data) {
                if (data.isSelected) selected.add(data.date);
                return Center(child: Text(data.date.day.toString()));
              },
            ),
          ),
        ),
      );

      expect(selected, equals({DateTime(2024, 6, 15)}));
    });

    testWidgets('marks only the clock\'s day isToday', (tester) async {
      final todays = <DateTime>{};

      await tester.pumpWidget(
        app(
          page(
            calendar(
              dayBuilder: (context, data) {
                if (data.isToday) todays.add(data.date);
                return Center(child: Text(data.date.day.toString()));
              },
            ),
          ),
        ),
      );

      expect(todays, equals({DateTime(2024, 6, 12)}));
    });

    testWidgets("marks only the days after the clock's day isFutureDate", (
      tester,
    ) async {
      final shown = <DateTime>{};
      final future = <DateTime>{};

      await tester.pumpWidget(
        app(
          page(
            calendar(
              // June's page alone, without its neighbours.
              preloadMonths: 0,
              dayBuilder: (context, data) {
                shown.add(data.date);
                if (data.isFutureDate) future.add(data.date);
                return Center(child: Text(data.date.day.toString()));
              },
            ),
          ),
        ),
      );

      // The page shows May 26 to July 6; the clock's day is June 12.
      expect(future, hasLength(24));
      expect(
        future,
        equals(
          shown.where((date) => date.isAfter(DateTime(2024, 6, 12))).toSet(),
        ),
      );
    });

    testWidgets('gives each day its row and column on the page', (
      tester,
    ) async {
      final places = <DateTime, (int, int)>{};

      await tester.pumpWidget(
        app(
          page(
            calendar(
              dayBuilder: (context, data) {
                places[data.date] = (data.row, data.column);
                return Center(child: Text(data.date.day.toString()));
              },
            ),
          ),
        ),
      );

      // Sunday first: the page's six rows run from May 26 to July 6.
      expect(places[DateTime(2024, 5, 26)], equals((0, 0)));
      expect(places[DateTime(2024, 6, 1)], equals((0, 6)));
      expect(places[DateTime(2024, 6, 2)], equals((1, 0)));
      expect(places[DateTime(2024, 6, 12)], equals((2, 3)));
      expect(places[DateTime(2024, 7, 6)], equals((5, 6)));
    });

    testWidgets('disables dates outside maxDate bound', (tester) async {
      final isEnabledByDay = <int, bool>{};

      await tester.pumpWidget(
        app(
          page(
            calendar(
              calendarController: createController(
                maxDate: DateConstraint.today(),
              ),
              dayBuilder: (context, data) {
                if (data.isCurrentMonth) {
                  isEnabledByDay[data.date.day] = data.isEnabled;
                }
                return Center(child: Text(data.date.day.toString()));
              },
            ),
          ),
        ),
      );

      expect(isEnabledByDay[13], isFalse);
      expect(isEnabledByDay[12], isTrue);
    });

    testWidgets('disables dates before the minDate bound', (tester) async {
      final isEnabledByDay = <int, bool>{};

      await tester.pumpWidget(
        app(
          page(
            calendar(
              calendarController: createController(
                minDate: DateConstraint.fixed(DateTime(2024, 6, 10)),
              ),
              dayBuilder: (context, data) {
                if (data.isCurrentMonth) {
                  isEnabledByDay[data.date.day] = data.isEnabled;
                }
                return Center(child: Text(data.date.day.toString()));
              },
            ),
          ),
        ),
      );

      expect(isEnabledByDay[9], isFalse);
      expect(isEnabledByDay[10], isTrue);
    });

    testWidgets('updates when controller changes month', (tester) async {
      await tester.pumpWidget(app(page(calendar())));

      expect(find.byKey(const Key('6-15')), findsOneWidget);

      controller.goToMonth(DateTime(2024, 7, 1));
      await tester.pump();

      expect(find.byKey(const Key('7-31')), findsOneWidget);
      expect(controller.isNavigating, isFalse);
    });

    testWidgets('applies weekdayHeaderHeight to the header', (tester) async {
      await tester.pumpWidget(
        app(
          page(calendar(style: const CalendarStyle(weekdayHeaderHeight: 60))),
        ),
      );

      // The names are centred in the header, at the top of the page.
      expect(
        tester.getCenter(find.text('Sun')).dy -
            tester.getTopLeft(find.byType(FlipCalendar)).dy,
        equals(30),
      );
    });

    group('cell layout', () {
      /// The tap target of the day cell of June [day].
      Finder cell(int day) {
        return find
            .ancestor(
              of: find.byKey(Key('6-$day')),
              matching: find.byType(GestureDetector),
            )
            .first;
      }

      testWidgets('every day cell has the same size', (tester) async {
        await tester.pumpWidget(app(page(calendar())));

        // June 4 is inside the grid, June 8 in the last column, June 30 in
        // the last row.
        final size = tester.getSize(cell(4));
        expect(tester.getSize(cell(8)), equals(size));
        expect(tester.getSize(cell(30)), equals(size));
      });

      testWidgets("the header's names line up with the day columns", (
        tester,
      ) async {
        await tester.pumpWidget(app(page(calendar())));

        // June 2024 starts on a Saturday: June 2 is a Sunday, June 8 a
        // Saturday.
        expect(
          tester.getCenter(find.text('Sun')).dx,
          equals(tester.getCenter(cell(2)).dx),
        );
        expect(
          tester.getCenter(find.text('Sat')).dx,
          equals(tester.getCenter(cell(8)).dx),
        );
      });
    });

    group('cell styling', () {
      /// The box decorations above the content of June [day]'s cell.
      List<BoxDecoration> decorationsAbove(WidgetTester tester, int day) {
        return tester
            .widgetList<DecoratedBox>(
              find.ancestor(
                of: find.byKey(Key('6-$day')),
                matching: find.byType(DecoratedBox),
              ),
            )
            .map((box) => box.decoration)
            .whereType<BoxDecoration>()
            .toList();
      }

      testWidgets(
        'outlines only today and colours only the disabled and selected days',
        (tester) async {
          const style = CalendarStyle();
          final todayOutline = Border.all(
            color: style.todayBorderColor,
            width: style.todayBorderWidth,
          );

          await tester.pumpWidget(
            app(
              page(
                calendar(
                  calendarController: createController(
                    maxDate: DateConstraint.today(),
                  ),
                  selectedDate: DateTime(2024, 6, 10),
                ),
              ),
            ),
          );

          // Today is June 12, days after it are disabled, June 10 is
          // selected.
          for (var day = 1; day <= 30; day++) {
            final decorations = decorationsAbove(tester, day);
            expect(
              decorations.map((decoration) => decoration.border),
              day == 12
                  ? contains(todayOutline)
                  : isNot(contains(todayOutline)),
              reason: 'June $day',
            );
            expect(
              decorations.map((decoration) => decoration.color),
              day > 12
                  ? contains(style.disabledDateBackground)
                  : isNot(contains(style.disabledDateBackground)),
              reason: 'June $day',
            );
            expect(
              decorations.map((decoration) => decoration.color),
              day == 10
                  ? contains(style.selectedDayBackground)
                  : isNot(contains(style.selectedDayBackground)),
              reason: 'June $day',
            );
          }
        },
      );

      testWidgets('a selected day that is disabled has the disabled colour', (
        tester,
      ) async {
        const style = CalendarStyle();

        await tester.pumpWidget(
          app(
            page(
              calendar(
                calendarController: createController(
                  maxDate: DateConstraint.today(),
                ),
                selectedDate: DateTime(2024, 6, 20),
              ),
            ),
          ),
        );

        final colors = decorationsAbove(
          tester,
          20,
        ).map((decoration) => decoration.color);
        expect(colors, contains(style.disabledDateBackground));
        expect(colors, isNot(contains(style.selectedDayBackground)));
      });

      testWidgets("only today's cell has todayMargin around its content", (
        tester,
      ) async {
        await tester.pumpWidget(
          app(
            page(
              calendar(
                style: const CalendarStyle(
                  todayMargin: EdgeInsets.all(5),
                  todayBorderWidth: 0,
                  gridLineWidth: 0,
                ),
                dayBuilder: (context, data) =>
                    SizedBox.expand(key: ValueKey(data.date)),
              ),
            ),
          ),
        );

        Rect content(int day) {
          return tester.getRect(find.byKey(ValueKey(DateTime(2024, 6, day))));
        }

        Rect cell(int day) {
          return tester.getRect(
            find
                .ancestor(
                  of: find.byKey(ValueKey(DateTime(2024, 6, day))),
                  matching: find.byType(GestureDetector),
                )
                .first,
          );
        }

        // Today is June 12.
        expect(content(12), rectMoreOrLessEquals(cell(12).deflate(5)));
        expect(content(13), rectMoreOrLessEquals(cell(13)));
      });

      testWidgets("only today's cell has todayBorderRadius", (tester) async {
        const radius = BorderRadius.all(Radius.circular(7));

        await tester.pumpWidget(
          app(
            page(
              calendar(style: const CalendarStyle(todayBorderRadius: radius)),
            ),
          ),
        );

        // Today is June 12.
        expect(
          decorationsAbove(
            tester,
            12,
          ).map((decoration) => decoration.borderRadius),
          contains(radius),
        );
        expect(
          decorationsAbove(
            tester,
            13,
          ).map((decoration) => decoration.borderRadius),
          isNot(contains(radius)),
        );
      });

      /// Matches a render object that paints something in [color].
      ///
      /// A Paint holds its colour at lower precision than a Color, so the
      /// colours are compared as 32-bit values.
      PaintPattern paintsIn(Color color) {
        return paints..something(
          (method, arguments) => arguments.any(
            (argument) =>
                argument is Paint &&
                argument.color.toARGB32() == color.toARGB32(),
          ),
        );
      }

      // Flutter draws a side of width 0 as a hairline, so these widths must
      // draw no side at all.
      const lineColor = Color(0xFFFF0000);

      testWidgets('a grid line width of 0 draws no grid or header line', (
        tester,
      ) async {
        await tester.pumpWidget(
          app(
            page(
              calendar(style: const CalendarStyle(gridLineColor: lineColor)),
            ),
          ),
        );
        expect(
          tester.renderObject(find.byType(FlipCalendar)),
          paintsIn(lineColor),
        );

        await tester.pumpWidget(
          app(
            page(
              calendar(
                style: const CalendarStyle(
                  gridLineColor: lineColor,
                  gridLineWidth: 0,
                ),
              ),
            ),
          ),
        );
        expect(
          tester.renderObject(find.byType(FlipCalendar)),
          isNot(paintsIn(lineColor)),
        );
      });

      testWidgets('a today border width of 0 draws no outline', (tester) async {
        await tester.pumpWidget(
          app(
            page(
              calendar(style: const CalendarStyle(todayBorderColor: lineColor)),
            ),
          ),
        );
        expect(
          tester.renderObject(find.byType(FlipCalendar)),
          paintsIn(lineColor),
        );

        await tester.pumpWidget(
          app(
            page(
              calendar(
                style: const CalendarStyle(
                  todayBorderColor: lineColor,
                  todayBorderWidth: 0,
                ),
              ),
            ),
          ),
        );
        expect(
          tester.renderObject(find.byType(FlipCalendar)),
          isNot(paintsIn(lineColor)),
        );
      });
    });

    group('page style', () {
      const pageRect = Rect.fromLTWH(0, 0, 300, 400);

      testWidgets('calendarBackground fills the page', (tester) async {
        const background = Color(0xFF123456);

        await tester.pumpWidget(
          app(
            page(
              calendar(
                style: const CalendarStyle(calendarBackground: background),
              ),
            ),
          ),
        );

        expect(
          tester.renderObject(find.byType(FlipCalendar)),
          paints..rect(rect: pageRect, color: background),
        );
      });

      testWidgets('borderRadius clips the page', (tester) async {
        const radius = BorderRadius.all(Radius.circular(12));

        await tester.pumpWidget(
          app(page(calendar(style: const CalendarStyle(borderRadius: radius)))),
        );

        expect(
          tester.renderObject(find.byType(FlipCalendar)),
          paints..clipRRect(rrect: radius.toRRect(pageRect)),
        );
      });

      testWidgets('padding insets the header and the day cells', (
        tester,
      ) async {
        await tester.pumpWidget(
          app(
            page(
              calendar(
                style: const CalendarStyle(
                  padding: EdgeInsets.fromLTRB(10, 20, 30, 40),
                  gridLineWidth: 0,
                ),
                dayBuilder: (context, data) =>
                    SizedBox.expand(key: ValueKey(data.date)),
              ),
            ),
          ),
        );

        // With no grid lines, the cells fill the padded page below the 40 px
        // header: May 26 is the first cell, July 6 the last.
        expect(
          tester.getTopLeft(find.byKey(ValueKey(DateTime(2024, 5, 26)))),
          offsetMoreOrLessEquals(const Offset(10, 20 + 40)),
        );
        expect(
          tester.getBottomRight(find.byKey(ValueKey(DateTime(2024, 7, 6)))),
          offsetMoreOrLessEquals(const Offset(300 - 30, 400 - 40)),
        );
      });

      testWidgets('weekdayHeaderBackground fills the header', (tester) async {
        const background = Color(0xFF654321);

        await tester.pumpWidget(
          app(
            page(
              calendar(
                style: const CalendarStyle(
                  weekdayHeaderBackground: background,
                  gridLineWidth: 0,
                ),
              ),
            ),
          ),
        );

        // With no lines, the header's background is the page's top 40 px.
        // A Paint holds its colour at lower precision than a Color, so the
        // colours are compared as 32-bit values.
        expect(
          tester.renderObject(find.byType(FlipCalendar)),
          paints..something(
            (method, arguments) =>
                method == #drawRect &&
                arguments[0] == const Rect.fromLTWH(0, 0, 300, 40) &&
                (arguments[1] as Paint).color.toARGB32() ==
                    background.toARGB32(),
          ),
        );
      });

      testWidgets('weekdayTextStyle styles the weekday names', (tester) async {
        const textStyle = TextStyle(fontSize: 11, color: Color(0xFF00FF00));

        await tester.pumpWidget(
          app(
            page(
              calendar(style: const CalendarStyle(weekdayTextStyle: textStyle)),
            ),
          ),
        );

        final shown = tester
            .renderObject<RenderParagraph>(find.text('Sun'))
            .text
            .style!;
        expect(shown.fontSize, equals(11));
        expect(shown.color, equals(const Color(0xFF00FF00)));
      });

      testWidgets(
        'without weekdayTextStyle, the names are in weekdayHeaderTextColor',
        (tester) async {
          const textColor = Color(0xFF00FF00);

          await tester.pumpWidget(
            app(
              page(
                calendar(
                  style: const CalendarStyle(weekdayHeaderTextColor: textColor),
                ),
              ),
            ),
          );

          expect(
            tester
                .renderObject<RenderParagraph>(find.text('Sun'))
                .text
                .style!
                .color,
            equals(textColor),
          );
        },
      );
    });

    group('first day of week', () {
      testWidgets('Monday first rotates the header and starts on a Monday', (
        tester,
      ) async {
        DateTime? firstCell;

        await tester.pumpWidget(
          app(
            page(
              calendar(
                firstDayOfWeek: DateTime.monday,
                dayBuilder: (context, data) {
                  if (data.row == 0 && data.column == 0) firstCell = data.date;
                  return Center(child: Text(data.date.day.toString()));
                },
              ),
            ),
          ),
        );

        expect(
          headerNames(tester),
          equals(['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']),
        );
        expect(firstCell, equals(DateTime(2024, 5, 27)));
      });
    });

    group('swipes with animations off', () {
      for (final (edge, towardEdge) in [
        (PageTurnEdge.left, const Offset(-200, 0)),
        (PageTurnEdge.right, const Offset(200, 0)),
        (PageTurnEdge.bottom, const Offset(0, 200)),
      ]) {
        testWidgets('bound at the ${edge.name} edge, a swipe toward it turns '
            'to the next month, and one away from it to the previous', (
          tester,
        ) async {
          await tester.pumpWidget(app(page(calendar(boundEdge: edge))));

          await tester.fling(find.byType(FlipCalendar), towardEdge, 1000);
          await tester.pumpAndSettle();
          expect(controller.currentMonth, equals(DateTime(2024, 7, 1)));

          await tester.fling(find.byType(FlipCalendar), -towardEdge, 1000);
          await tester.pumpAndSettle();
          expect(controller.currentMonth, equals(DateTime(2024, 6, 1)));
        });
      }

      testWidgets('a fling up turns to the next month', (tester) async {
        await tester.pumpWidget(app(page(calendar())));

        await tester.fling(
          find.byType(FlipCalendar),
          const Offset(0, -200),
          1000,
        );
        await tester.pumpAndSettle();

        expect(controller.currentMonth, equals(DateTime(2024, 7, 1)));
        expect(find.byKey(const Key('7-1')), findsOneWidget);
      });

      testWidgets('a fling down turns to the previous month', (tester) async {
        await tester.pumpWidget(app(page(calendar())));

        await tester.fling(
          find.byType(FlipCalendar),
          const Offset(0, 200),
          1000,
        );
        await tester.pumpAndSettle();

        expect(controller.currentMonth, equals(DateTime(2024, 5, 1)));
        expect(find.byKey(const Key('5-1')), findsOneWidget);
      });

      testWidgets('a drag below the threshold stays on the month', (
        tester,
      ) async {
        await tester.pumpWidget(app(page(calendar())));

        // The first 20 px cross the drag threshold: gripped 180 px from the
        // hinge, the drag's 40 px are short of 0.3 of that way, 54 px.
        await tester.drag(find.byType(FlipCalendar), const Offset(0, -60));
        await tester.pumpAndSettle();

        expect(controller.currentMonth, equals(DateTime(2024, 6, 1)));
      });

      testWidgets('a fling toward a forbidden month stays and signals once', (
        tester,
      ) async {
        var restricted = 0;
        final bounded = createController(
          maxDate: DateConstraint.fixed(DateTime(2024, 6, 30)),
        );

        await tester.pumpWidget(
          app(
            page(
              calendar(
                calendarController: bounded,
                onNavigationRestricted: () => restricted++,
              ),
            ),
          ),
        );

        await tester.fling(
          find.byType(FlipCalendar),
          const Offset(0, -200),
          1000,
        );
        await tester.pumpAndSettle();

        expect(bounded.currentMonth, equals(DateTime(2024, 6, 1)));
        expect(restricted, 1);
      });

      testWidgets('a request made from onNavigationRestricted is ignored', (
        tester,
      ) async {
        final bounded = createController(
          maxDate: DateConstraint.fixed(DateTime(2024, 6, 30)),
        );
        var busyWhenRestricted = false;

        await tester.pumpWidget(
          app(
            page(
              calendar(
                calendarController: bounded,
                onNavigationRestricted: () {
                  busyWhenRestricted = bounded.isNavigating;
                  bounded.goToMonth(DateTime(2024, 5, 1));
                },
              ),
            ),
          ),
        );

        await tester.fling(
          find.byType(FlipCalendar),
          const Offset(0, -200),
          1000,
        );
        await tester.pumpAndSettle();

        expect(busyWhenRestricted, isTrue);
        expect(bounded.currentMonth, equals(DateTime(2024, 6, 1)));
        expect(bounded.isNavigating, isFalse);
      });

      testWidgets('with gestures off, a fling does not move the calendar', (
        tester,
      ) async {
        await tester.pumpWidget(app(page(calendar(gesturesEnabled: false))));

        await tester.fling(
          find.byType(FlipCalendar),
          const Offset(0, -200),
          1000,
        );
        await tester.pumpAndSettle();

        expect(controller.currentMonth, equals(DateTime(2024, 6, 1)));
        expect(controller.isNavigating, isFalse);
      });

      testWidgets('a request made while a drag is held is ignored', (
        tester,
      ) async {
        await tester.pumpWidget(app(page(calendar())));

        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(FlipCalendar)),
        );
        // 20 px cross the drag threshold, then 30 px: short of 0.3 of the way
        // from the grip, 180 px from the hinge, so the swipe does not move.
        await gesture.moveBy(const Offset(0, -20));
        await gesture.moveBy(const Offset(0, -30));
        controller.goToMonth(DateTime(2024, 9, 1));
        await gesture.up();
        await tester.pumpAndSettle();

        expect(controller.currentMonth, equals(DateTime(2024, 6, 1)));
        expect(controller.isNavigating, isFalse);
        expect(find.byKey(const Key('6-1')), findsOneWidget);
      });

      testWidgets('is navigating while a drag is held', (tester) async {
        await tester.pumpWidget(app(page(calendar())));

        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(FlipCalendar)),
        );
        await gesture.moveBy(const Offset(0, -20));
        await gesture.moveBy(const Offset(0, -50));

        expect(controller.isNavigating, isTrue);

        await gesture.up();
        await tester.pump();

        expect(controller.isNavigating, isFalse);
      });

      testWidgets('a restricted swipe falls back even if its month becomes '
          'allowed during the drag', (tester) async {
        final bounded = createController(
          maxDate: DateConstraint.fixed(DateTime(2024, 6, 30)),
        );
        final ends = <CalendarTurnEndDetails>[];

        // A low threshold, so a release completes any turn it may.
        await tester.pumpWidget(
          app(
            page(
              calendar(
                calendarController: bounded,
                onTurnEnd: ends.add,
                style: const CalendarStyle(
                  pageTurnDrag: PageTurnDrag(dragProgressThreshold: 0.01),
                ),
              ),
            ),
          ),
        );

        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(FlipCalendar)),
        );
        for (var move = 0; move < 3; move++) {
          await gesture.moveBy(const Offset(0, -20));
          await tester.pump();
        }
        bounded.setBounds(null, null);
        await tester.pump();
        await gesture.moveBy(const Offset(0, -100));
        await tester.pump();
        await gesture.up();
        await tester.pumpAndSettle();

        expect(
          ends,
          equals([
            CalendarTurnEndDetails(
              month: DateTime(2024, 6, 1),
              completed: false,
            ),
          ]),
        );
        expect(bounded.currentMonth, equals(DateTime(2024, 6, 1)));
        expect(bounded.isNavigating, isFalse);
      });

      testWidgets('a swipe whose month becomes forbidden during the drag '
          'falls back', (tester) async {
        final ends = <CalendarTurnEndDetails>[];
        await tester.pumpWidget(app(page(calendar(onTurnEnd: ends.add))));

        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(FlipCalendar)),
        );
        await gesture.moveBy(const Offset(0, -50));
        await gesture.moveBy(const Offset(0, -50));
        await tester.pump();
        controller.setBounds(null, DateConstraint.fixed(DateTime(2024, 6, 30)));
        await tester.pump();
        await gesture.moveBy(const Offset(0, -100));
        await tester.pump();
        await gesture.up();
        await tester.pumpAndSettle();

        expect(
          ends,
          equals([
            CalendarTurnEndDetails(
              month: DateTime(2024, 6, 1),
              completed: false,
            ),
          ]),
        );
        expect(controller.currentMonth, equals(DateTime(2024, 6, 1)));
        expect(controller.isNavigating, isFalse);
      });

      testWidgets('a swipe whose month becomes forbidden before it lands '
          'snaps back', (tester) async {
        await tester.pumpWidget(app(page(calendar())));

        await tester.fling(
          find.byType(FlipCalendar),
          const Offset(0, -200),
          1000,
        );
        // Released: July is shown, and the report comes after the next frame.
        controller.setBounds(null, DateConstraint.fixed(DateTime(2024, 6, 30)));
        await tester.pumpAndSettle();

        expect(controller.currentMonth, equals(DateTime(2024, 6, 1)));
        expect(controller.isNavigating, isFalse);
        expect(find.byKey(const Key('6-15')), findsOneWidget);
      });

      testWidgets('a drag that begins after a request, before the rebuild, '
          'is ignored', (tester) async {
        var restricted = 0;

        await tester.pumpWidget(
          app(page(calendar(onNavigationRestricted: () => restricted++))),
        );

        controller.goToMonth(DateTime(2024, 7, 1));
        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(FlipCalendar)),
        );
        await gesture.moveBy(const Offset(0, -50));
        await gesture.moveBy(const Offset(0, -150));
        await gesture.up();
        await tester.pumpAndSettle();

        expect(controller.currentMonth, equals(DateTime(2024, 7, 1)));
        expect(controller.isNavigating, isFalse);
        expect(restricted, 0);
      });
    });

    group('swipes out of a forbidden month', () {
      testWidgets('a fling toward an allowed month next to it lands there, '
          'reporting no restriction', (tester) async {
        var restricted = 0;
        final december = createController(initialMonth: DateTime(2024, 12, 1));

        await tester.pumpWidget(
          app(
            page(
              calendar(
                calendarController: december,
                onNavigationRestricted: () => restricted++,
              ),
            ),
          ),
        );
        december.setBounds(null, DateConstraint.fixed(DateTime(2024, 11, 30)));

        await tester.fling(
          find.byType(FlipCalendar),
          const Offset(0, 200),
          1000,
        );
        await tester.pumpAndSettle();

        expect(december.currentMonth, equals(DateTime(2024, 11, 1)));
        expect(find.byKey(const Key('11-1')), findsOneWidget);
        expect(restricted, 0);
      });

      testWidgets('a fling toward a forbidden month next to it stays and '
          'signals once, though allowed months lie beyond it', (tester) async {
        var restricted = 0;
        final december = createController(initialMonth: DateTime(2024, 12, 1));

        await tester.pumpWidget(
          app(
            page(
              calendar(
                calendarController: december,
                onNavigationRestricted: () => restricted++,
              ),
            ),
          ),
        );
        december.setBounds(null, DateConstraint.fixed(DateTime(2024, 9, 30)));

        await tester.fling(
          find.byType(FlipCalendar),
          const Offset(0, 200),
          1000,
        );
        await tester.pumpAndSettle();

        // A swipe turns one month; the controller goes further.
        expect(december.currentMonth, equals(DateTime(2024, 12, 1)));
        expect(december.isNavigating, isFalse);
        expect(restricted, 1);

        december.previousMonth();
        await tester.pumpAndSettle();
        expect(december.currentMonth, equals(DateTime(2024, 9, 1)));
      });

      testWidgets('a fling away from the allowed range stays and signals '
          'once', (tester) async {
        var restricted = 0;
        final december = createController(initialMonth: DateTime(2024, 12, 1));

        await tester.pumpWidget(
          app(
            page(
              calendar(
                calendarController: december,
                onNavigationRestricted: () => restricted++,
              ),
            ),
          ),
        );
        december.setBounds(null, DateConstraint.fixed(DateTime(2024, 9, 30)));

        await tester.fling(
          find.byType(FlipCalendar),
          const Offset(0, -200),
          1000,
        );
        await tester.pumpAndSettle();

        expect(december.currentMonth, equals(DateTime(2024, 12, 1)));
        expect(restricted, 1);
      });
    });

    testWidgets('a request past a bound stays, reporting no restriction', (
      tester,
    ) async {
      var restricted = 0;
      final bounded = createController(
        maxDate: DateConstraint.fixed(DateTime(2024, 6, 30)),
      );

      await tester.pumpWidget(
        app(
          page(
            calendar(
              calendarController: bounded,
              onNavigationRestricted: () => restricted++,
            ),
          ),
        ),
      );

      bounded.nextMonth();
      await tester.pumpAndSettle();

      expect(bounded.currentMonth, equals(DateTime(2024, 6, 1)));
      expect(restricted, 0);
    });

    group('animated swipes', () {
      testWidgets('a fling up turns the page to the next month', (
        tester,
      ) async {
        final animated = createController(animationsEnabled: true);

        await tester.pumpWidget(
          app(page(calendar(calendarController: animated))),
        );

        await tester.fling(
          find.byType(FlipCalendar),
          const Offset(0, -200),
          1000,
        );
        await tester.pump();
        await tester.pump();

        expect(turns.turning, isTrue);

        await tester.pumpAndSettle();

        expect(animated.currentMonth, equals(DateTime(2024, 7, 1)));
        expect(animated.isNavigating, isFalse);
      });

      testWidgets('turning animations off as the swipe starts leaves the '
          'swipe animated', (tester) async {
        final animated = createController(animationsEnabled: true);
        animated.addListener(() {
          if (animated.isNavigating) animated.animationsEnabled = false;
        });

        await tester.pumpWidget(
          app(page(calendar(calendarController: animated))),
        );

        await tester.fling(
          find.byType(FlipCalendar),
          const Offset(0, -200),
          1000,
        );
        await tester.pump();
        await tester.pump();

        expect(turns.turning, isTrue);

        await tester.pumpAndSettle();

        expect(animated.currentMonth, equals(DateTime(2024, 7, 1)));
        expect(animated.isNavigating, isFalse);
      });

      testWidgets('a swipe let go part-way turns on in its share of the '
          "style's animationDuration", (tester) async {
        final animated = createController(animationsEnabled: true);

        /// How long a swipe let go half-way takes to land, with [duration].
        Future<Duration> landingTime(Duration duration) async {
          final ends = <CalendarTurnEndDetails>[];
          await tester.pumpWidget(
            app(
              page(
                calendar(
                  calendarController: animated,
                  onTurnEnd: ends.add,
                  style: CalendarStyle(animationDuration: duration),
                ),
              ),
            ),
          );
          final (gesture, time) = await pull(
            tester,
            const Offset(150, 300),
            const Offset(0, -150),
          );
          await gesture.up(timeStamp: time + const Duration(seconds: 1));
          final landing = await turns.timeToEnd(tester);
          expect(ends.single.month, DateTime(2024, 7, 1));
          await tester.pumpAndSettle();
          animated.goToMonth(DateTime(2024, 6, 1));
          await tester.pumpAndSettle();
          return landing;
        }

        final short = await landingTime(const Duration(milliseconds: 500));
        final long = await landingTime(const Duration(milliseconds: 1000));
        expect(short, greaterThan(Duration.zero));
        expect(long.inMilliseconds, closeTo(2 * short.inMilliseconds, 20));
      });

      testWidgets('a swipe whose page is gripped as it falls back is a new '
          'swipe', (tester) async {
        final animated = createController(
          animationsEnabled: true,
          maxDate: DateConstraint.fixed(DateTime(2024, 6, 30)),
        );
        var restricted = 0;
        await tester.pumpWidget(
          app(
            page(
              calendar(
                calendarController: animated,
                onNavigationRestricted: () => restricted++,
              ),
            ),
          ),
        );

        await tester.drag(find.byType(FlipCalendar), const Offset(0, -100));
        await tester.pump();
        // Falling back: the swipe is still in progress.
        expect(turns.turning, isTrue);
        expect(animated.isNavigating, isTrue);

        await tester.drag(find.byType(FlipCalendar), const Offset(0, -100));
        await tester.pumpAndSettle();

        expect(restricted, 2);
        expect(animated.currentMonth, equals(DateTime(2024, 6, 1)));
        expect(animated.isNavigating, isFalse);
      });

      testWidgets('a page gripped as it falls back, after a request has made '
          'the controller busy, falls back unreported, and the request '
          'plays', (tester) async {
        final bounded = createController(
          animationsEnabled: true,
          maxDate: DateConstraint.fixed(DateTime(2024, 6, 30)),
        );
        var restricted = 0;
        await tester.pumpWidget(
          app(
            page(
              calendar(
                calendarController: bounded,
                onNavigationRestricted: () => restricted++,
                onTurnEnd: (details) {
                  if (!details.completed) {
                    bounded.goToMonth(DateTime(2024, 5, 1));
                  }
                },
              ),
            ),
          ),
        );

        // A restricted swipe, falling back when the page is gripped again.
        await tester.drag(find.byType(FlipCalendar), const Offset(0, -100));
        await tester.pump();
        await tester.drag(find.byType(FlipCalendar), const Offset(0, -100));
        bool? mayShownAtRest;
        bounded.whenAtRest().then(
          (_) => mayShownAtRest = find
              .byKey(const Key('5-1'))
              .evaluate()
              .isNotEmpty,
        );
        await tester.pumpAndSettle();

        expect(restricted, 1);
        // The gripped page owes the controller nothing: it is busy until the
        // request has shown its month.
        expect(mayShownAtRest, isTrue);
        expect(bounded.currentMonth, equals(DateTime(2024, 5, 1)));
        expect(bounded.isNavigating, isFalse);
      });

      testWidgets('a drag below the threshold snaps back', (tester) async {
        final animated = createController(animationsEnabled: true);

        await tester.pumpWidget(
          app(page(calendar(calendarController: animated))),
        );

        // The first 20 px cross the drag threshold: gripped 180 px from the
        // hinge, the drag's 40 px are short of 0.3 of that way, 54 px.
        await tester.drag(find.byType(FlipCalendar), const Offset(0, -60));
        await tester.pumpAndSettle();

        expect(animated.currentMonth, equals(DateTime(2024, 6, 1)));
        expect(animated.isNavigating, isFalse);
      });

      testWidgets('a fling toward a forbidden month stays and signals once', (
        tester,
      ) async {
        var restricted = 0;
        final animated = createController(
          maxDate: DateConstraint.fixed(DateTime(2024, 6, 30)),
          animationsEnabled: true,
        );

        await tester.pumpWidget(
          app(
            page(
              calendar(
                calendarController: animated,
                onNavigationRestricted: () => restricted++,
              ),
            ),
          ),
        );

        await tester.fling(
          find.byType(FlipCalendar),
          const Offset(0, -200),
          1000,
        );
        await tester.pumpAndSettle();

        expect(animated.currentMonth, equals(DateTime(2024, 6, 1)));
        expect(animated.isNavigating, isFalse);
        expect(restricted, 1);
      });

      testWidgets('a slow drag past the threshold turns the page', (
        tester,
      ) async {
        final animated = createController(animationsEnabled: true);

        await tester.pumpWidget(
          app(page(calendar(calendarController: animated))),
        );

        // About 33 px/s, too slow for a flick, so the distance decides: past
        // the touch slop the drag travels about 180 px from a grip about
        // 180 px from the hinge, past 0.3 of that way.
        await tester.timedDrag(
          find.byType(FlipCalendar),
          const Offset(0, -200),
          const Duration(seconds: 6),
        );
        await tester.pumpAndSettle();

        expect(animated.currentMonth, equals(DateTime(2024, 7, 1)));
      });

      testWidgets('a second fling during the page turn is ignored', (
        tester,
      ) async {
        final animated = createController(animationsEnabled: true);

        await tester.pumpWidget(
          app(page(calendar(calendarController: animated))),
        );

        await tester.fling(
          find.byType(FlipCalendar),
          const Offset(0, -200),
          1000,
        );
        await tester.pump();
        await tester.pump();

        expect(turns.turning, isTrue);

        await tester.fling(
          find.byType(FlipCalendar),
          const Offset(0, -200),
          1000,
        );
        await tester.pumpAndSettle();

        expect(animated.currentMonth, equals(DateTime(2024, 7, 1)));
        expect(animated.isNavigating, isFalse);
      });

      testWidgets('a drag on the calendar during a page turn goes to the '
          'widgets around it', (tester) async {
        final animated = createController(animationsEnabled: true);
        final pages = PageController();
        addTearDown(pages.dispose);

        await tester.pumpWidget(
          app(
            PageView(
              controller: pages,
              children: [
                calendar(
                  calendarController: animated,
                  boundEdge: PageTurnEdge.left,
                ),
                const SizedBox(),
              ],
            ),
          ),
        );

        animated.goToMonth(DateTime(2024, 7, 1));
        await tester.pump();
        await tester.pump();

        expect(turns.turning, isTrue);

        await tester.fling(
          find.byType(FlipCalendar),
          const Offset(-400, 0),
          1000,
        );
        await tester.pumpAndSettle();

        // The calendar takes no drag while it turns its page: the page view
        // around it does.
        expect(pages.page, equals(1));
        expect(animated.currentMonth, equals(DateTime(2024, 7, 1)));
        expect(animated.isNavigating, isFalse);
      });

      testWidgets('a drag that turns the page all the way lands', (
        tester,
      ) async {
        final animated = createController(animationsEnabled: true);

        await tester.pumpWidget(
          app(page(calendar(calendarController: animated))),
        );

        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(FlipCalendar)),
        );
        await gesture.moveBy(const Offset(0, -20));
        await tester.pump();
        // 640 px of travel from a grip about 180 px from the hinge, past where
        // the turn ends.
        for (var move = 0; move < 8; move++) {
          await gesture.moveBy(const Offset(0, -80));
          await tester.pump();
        }
        expect(turns.turning, isTrue);
        await gesture.up();
        await tester.pumpAndSettle();

        expect(animated.currentMonth, equals(DateTime(2024, 7, 1)));
        expect(animated.isNavigating, isFalse);
      });
    });

    group('controllers', () {
      testWidgets('a new controller shows its month and plays only its '
          'navigations', (tester) async {
        final september = createController(initialMonth: DateTime(2024, 9, 1));

        await tester.pumpWidget(app(page(calendar())));
        await tester.pumpWidget(
          app(page(calendar(calendarController: september))),
        );

        expect(find.byKey(const Key('9-1')), findsOneWidget);

        controller.goToMonth(DateTime(2024, 7, 1));

        expect(controller.isNavigating, isFalse);

        await tester.pump();

        expect(find.byKey(const Key('9-1')), findsOneWidget);

        september.goToMonth(DateTime(2024, 10, 1));

        expect(september.isNavigating, isTrue);

        await tester.pump();

        expect(september.isNavigating, isFalse);
        expect(find.byKey(const Key('10-1')), findsOneWidget);
      });

      testWidgets("a navigation's turn scheduled before the controller is "
          'replaced does nothing', (tester) async {
        final first = createController(animationsEnabled: true);
        final second = createController(animationsEnabled: true);
        var secondNotified = 0;
        second.addListener(() => secondNotified++);
        await tester.pumpWidget(app(page(calendar(calendarController: first))));

        // The first turn is scheduled for the frame that replaces the
        // controller.
        first.goToMonth(DateTime(2024, 7, 1));
        await tester.pumpWidget(
          app(page(calendar(calendarController: second))),
        );
        await tester.pumpAndSettle();

        expect(secondNotified, 0);
        expect(turns.turning, isFalse);
        expect(find.byKey(const Key('6-1')), findsOneWidget);
      });

      testWidgets('a report scheduled before the controller is replaced is '
          'dropped', (tester) async {
        final second = createController();
        var secondNotified = 0;
        second.addListener(() => secondNotified++);
        await tester.pumpWidget(app(page(calendar())));

        // With animations off the navigation reports after the next frame:
        // the frame that replaces the controller.
        controller.goToMonth(DateTime(2024, 7, 1));
        await tester.pumpWidget(
          app(page(calendar(calendarController: second))),
        );
        await tester.pumpAndSettle();

        expect(secondNotified, 0);
        expect(second.isNavigating, isFalse);
      });

      testWidgets('a controller replaced mid-flip is left at rest', (
        tester,
      ) async {
        final first = createController(animationsEnabled: true);
        final second = createController(animationsEnabled: true);

        await tester.pumpWidget(app(page(calendar(calendarController: first))));
        first.goToMonth(DateTime(2024, 8, 1));
        await tester.pump();
        await tester.pump();
        expect(turns.turning, isTrue);
        expect(first.isNavigating, isTrue);

        await tester.pumpWidget(
          app(page(calendar(calendarController: second))),
        );

        expect(first.isNavigating, isFalse);
      });

      testWidgets('a swipe in progress on a calendar moved with a GlobalKey '
          'ends where it started', (tester) async {
        final ends = <CalendarTurnEndDetails>[];
        final keyedPage = KeyedSubtree(
          key: GlobalKey(),
          child: page(calendar(onTurnEnd: ends.add)),
        );
        await tester.pumpWidget(app(Column(children: [keyedPage])));

        // Far enough to land if let go: the controller is still on June.
        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(FlipCalendar)),
        );
        await gesture.moveBy(const Offset(0, -20));
        await gesture.moveBy(const Offset(0, -120));
        await tester.pump();
        expect(turns.turning, isTrue);

        await tester.pumpWidget(app(Row(children: [keyedPage])));
        await gesture.up();
        await tester.pumpAndSettle();

        expect(
          ends,
          equals([
            CalendarTurnEndDetails(
              month: DateTime(2024, 6, 1),
              completed: false,
            ),
          ]),
        );
        expect(controller.currentMonth, DateTime(2024, 6, 1));
        expect(controller.isNavigating, isFalse);
        expect(find.byKey(const Key('6-1')), findsOneWidget);
        expect(find.byKey(const Key('7-1')), findsNothing);
      });

      testWidgets('a calendar moved with a GlobalKey mid-flip rests and keeps '
          'following its controller', (tester) async {
        final animated = createController(animationsEnabled: true);
        final keyedPage = KeyedSubtree(
          key: GlobalKey(),
          child: page(calendar(calendarController: animated)),
        );

        await tester.pumpWidget(app(Column(children: [keyedPage])));
        animated.goToMonth(DateTime(2024, 8, 1));
        await tester.pump();
        await tester.pump();

        expect(turns.turning, isTrue);

        await tester.pumpWidget(app(Row(children: [keyedPage])));
        await tester.pumpAndSettle();

        expect(animated.isNavigating, isFalse);
        expect(find.byKey(const Key('8-1')), findsOneWidget);

        animated.goToMonth(DateTime(2024, 9, 1));
        await tester.pump();
        await tester.pump();

        expect(turns.turning, isTrue);

        await tester.pumpAndSettle();

        expect(find.byKey(const Key('9-1')), findsOneWidget);
      });
    });

    group('two calendars on one controller', () {
      Widget twoCalendars(CalendarController shared) {
        return app(
          Row(
            children: [
              page(calendar(calendarController: shared)),
              page(calendar(calendarController: shared)),
            ],
          ),
        );
      }

      testWidgets('with animations off, both calendars show the month after '
          'one frame, at rest', (tester) async {
        await tester.pumpWidget(twoCalendars(controller));

        controller.goToMonth(DateTime(2024, 7, 1));

        expect(controller.isNavigating, isTrue);

        await tester.pump();

        expect(controller.isNavigating, isFalse);
        expect(find.byKey(const Key('7-1')), findsNWidgets(2));
      });

      testWidgets('a swipe on one calendar is followed by the other', (
        tester,
      ) async {
        await tester.pumpWidget(twoCalendars(controller));

        await tester.fling(
          find.byType(FlipCalendar).first,
          const Offset(0, -200),
          1000,
        );
        await tester.pump();

        expect(find.byKey(const Key('7-1')), findsOneWidget);
        // The other calendar owes the month the swipe landed on.
        expect(controller.isNavigating, isTrue);

        await tester.pump();

        expect(find.byKey(const Key('7-1')), findsNWidgets(2));
        expect(controller.isNavigating, isFalse);
      });

      testWidgets('an animated navigation ends once the slower calendar has '
          'turned its page', (tester) async {
        final animated = createController(animationsEnabled: true);
        Widget turning(Duration duration) {
          return page(
            calendar(
              calendarController: animated,
              style: CalendarStyle(animationDuration: duration),
            ),
          );
        }

        await tester.pumpWidget(
          app(
            Row(
              children: [
                turning(const Duration(milliseconds: 100)),
                turning(const Duration(seconds: 1)),
              ],
            ),
          ),
        );

        animated.goToMonth(DateTime(2024, 7, 1));
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(turns.turning, isTrue);
        expect(animated.isNavigating, isTrue);

        await tester.pumpAndSettle();

        expect(animated.isNavigating, isFalse);
      });

      testWidgets('an animated navigation turns both pages', (tester) async {
        final animated = createController(animationsEnabled: true);

        await tester.pumpWidget(twoCalendars(animated));

        animated.goToMonth(DateTime(2024, 7, 1));
        await tester.pump();
        await tester.pump();

        expect(turns.inProgress, 2);

        await tester.pumpAndSettle();

        expect(animated.isNavigating, isFalse);
      });
    });

    group('calendars not on screen', () {
      /// Two tabs, the second a calendar on [calendarController]; [index] is
      /// the tab shown.
      Widget tabs({
        required int index,
        required CalendarController calendarController,
      }) {
        return app(
          IndexedStack(
            index: index,
            children: [
              const SizedBox(),
              page(calendar(calendarController: calendarController)),
            ],
          ),
        );
      }

      testWidgets('a hidden calendar changes month without a page turn, '
          'request after request', (tester) async {
        final animated = createController(animationsEnabled: true);

        await tester.pumpWidget(tabs(index: 0, calendarController: animated));

        for (final month in [DateTime(2024, 10, 1), DateTime(2024, 12, 1)]) {
          animated.goToMonth(month);
          await tester.pump();

          expect(animated.isNavigating, isFalse, reason: '$month');

          await tester.pump();

          expect(turns.turning, isFalse, reason: '$month');
          expect(
            find.byKey(Key('${month.month}-1'), skipOffstage: false),
            findsOneWidget,
            reason: '$month',
          );
        }
      });

      testWidgets('whenShown lets a hidden calendar turn its pages once '
          'shown', (tester) async {
        final july = createController(
          initialMonth: DateTime(2024, 7, 1),
          animationsEnabled: true,
        );
        var shown = false;
        var atRest = false;

        await tester.pumpWidget(tabs(index: 0, calendarController: july));

        july.whenShown().then((_) => shown = true);
        await tester.pump();

        expect(shown, isFalse);

        await tester.pumpWidget(tabs(index: 1, calendarController: july));

        expect(shown, isTrue);
        expect(
          july.monthsOnWayTo(DateTime(2024, 9, 1)),
          equals([
            DateTime(2024, 7, 1),
            DateTime(2024, 8, 1),
            DateTime(2024, 9, 1),
          ]),
        );

        july.goToMonth(DateTime(2024, 9, 1));
        july.whenAtRest().then((_) => atRest = true);
        await tester.pump();
        await tester.pump();

        expect(turns.turning, isTrue);

        await tester.pumpAndSettle();

        expect(atRest, isTrue);
        expect(find.byKey(const Key('9-1')), findsOneWidget);
      });

      testWidgets('whenShown called before any calendar is built completes '
          "after the calendar's first frame", (tester) async {
        var shown = false;
        controller.whenShown().then((_) => shown = true);

        await tester.pumpWidget(app(page(calendar())));

        expect(shown, isTrue);
      });

      testWidgets('whenShown completes after one frame for a calendar on '
          'screen', (tester) async {
        var shown = false;

        await tester.pumpWidget(app(page(calendar())));

        controller.whenShown().then((_) => shown = true);
        await tester.pump();

        expect(shown, isTrue);
      });

      testWidgets('a calendar with paused animations changes month without a '
          'page turn', (tester) async {
        final animated = createController(animationsEnabled: true);

        await tester.pumpWidget(
          app(
            TickerMode(
              enabled: false,
              child: page(calendar(calendarController: animated)),
            ),
          ),
        );

        animated.goToMonth(DateTime(2024, 7, 1));
        await tester.pump();

        expect(animated.isNavigating, isFalse);

        await tester.pump();

        expect(find.byKey(const Key('7-1')), findsOneWidget);
      });

      testWidgets('a calendar with paused animations takes one navigation at '
          'a time, as one on screen does', (tester) async {
        final seen = <(DateTime, bool)>[];
        await tester.pumpWidget(
          app(TickerMode(enabled: false, child: page(calendar()))),
        );
        controller.addListener(
          () => seen.add((controller.currentMonth, controller.isNavigating)),
        );

        controller.nextMonth();
        controller.nextMonth();
        await tester.pumpAndSettle();

        expect(seen, [
          (DateTime(2024, 7, 1), true),
          (DateTime(2024, 7, 1), false),
        ]);
        expect(find.byKey(const Key('7-1')), findsOneWidget);
      });

      testWidgets('a swipe on a calendar with paused animations lands without '
          'a page turn', (tester) async {
        final animated = createController(animationsEnabled: true);
        await tester.pumpWidget(
          app(
            TickerMode(
              enabled: false,
              child: page(calendar(calendarController: animated)),
            ),
          ),
        );

        await tester.fling(
          find.byType(FlipCalendar),
          const Offset(0, -200),
          1000,
        );
        await tester.pump();
        expect(turns.turning, isFalse);
        await tester.pumpAndSettle();

        expect(animated.currentMonth, equals(DateTime(2024, 7, 1)));
        expect(animated.isNavigating, isFalse);
        expect(find.byKey(const Key('7-1')), findsOneWidget);
      });

      testWidgets('whenShown completes once paused animations resume', (
        tester,
      ) async {
        final animated = createController(animationsEnabled: true);
        // The same widget in both builds, so the ticker mode is all that
        // changes.
        final calendarPage = page(calendar(calendarController: animated));
        var shown = false;

        await tester.pumpWidget(
          app(TickerMode(enabled: false, child: calendarPage)),
        );

        animated.whenShown().then((_) => shown = true);
        await tester.pump();
        await tester.pump();

        expect(shown, isFalse);

        await tester.pumpWidget(
          app(TickerMode(enabled: true, child: calendarPage)),
        );
        await tester.pump();

        expect(shown, isTrue);
      });

      testWidgets('a turn whose animations pause stops where it is, stays '
          'busy, and finishes once they resume', (tester) async {
        final animated = createController(animationsEnabled: true);
        // The same widget in every build, so the ticker mode is all that
        // changes.
        final calendarPage = page(calendar(calendarController: animated));

        await tester.pumpWidget(
          app(TickerMode(enabled: true, child: calendarPage)),
        );

        animated.nextMonth();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(turns.turning, isTrue);

        await tester.pumpWidget(
          app(TickerMode(enabled: false, child: calendarPage)),
        );
        await tester.pump(const Duration(seconds: 5));

        expect(turns.turning, isTrue);
        expect(animated.isNavigating, isTrue);

        await tester.pumpWidget(
          app(TickerMode(enabled: true, child: calendarPage)),
        );
        await tester.pumpAndSettle();

        expect(animated.isNavigating, isFalse);
        expect(find.byKey(const Key('7-1')), findsOneWidget);
      });

      testWidgets('whenShown does not count a paint made while animations '
          'were paused', (tester) async {
        final animated = createController(animationsEnabled: true);
        final calendarPage = page(calendar(calendarController: animated));
        var shown = false;

        Widget host({required bool running, required bool offstage}) {
          return app(
            TickerMode(
              enabled: running,
              child: Offstage(offstage: offstage, child: calendarPage),
            ),
          );
        }

        await tester.pumpWidget(host(running: false, offstage: false));
        animated.whenShown().then((_) => shown = true);
        await tester.pump();
        await tester.pump();
        expect(shown, isFalse);

        // Animations resume as the calendar goes offstage.
        await tester.pumpWidget(host(running: true, offstage: true));
        await tester.pump();
        expect(shown, isFalse);

        await tester.pumpWidget(host(running: true, offstage: false));
        await tester.pump();
        expect(shown, isTrue);
      });

      testWidgets('a calendar that leaves its controller drops its on-screen '
          'check', (tester) async {
        final first = _CountingController(
          initialMonth: DateTime(2024, 6, 1),
          clock: clock,
        );
        final second = _CountingController(
          initialMonth: DateTime(2024, 6, 1),
          clock: clock,
        );
        controllers.addAll([first, second]);
        Widget host(CalendarController shared, {required bool offstage}) {
          return app(
            Offstage(
              offstage: offstage,
              child: page(calendar(calendarController: shared)),
            ),
          );
        }

        await tester.pumpWidget(host(first, offstage: true));
        first.whenShown();
        await tester.pump();
        await tester.pumpWidget(host(second, offstage: true));
        await tester.pumpWidget(host(second, offstage: false));
        await tester.pump();

        expect(first.onScreenReports, 0);
        expect(second.onScreenReports, 0);
      });

      testWidgets('a calendar moved under paused animations changes month '
          'without a page turn', (tester) async {
        final animated = createController(animationsEnabled: true);
        final key = GlobalKey();
        Widget host({required bool paused}) {
          final calendarPage = KeyedSubtree(
            key: key,
            child: page(calendar(calendarController: animated)),
          );
          return app(
            Row(
              children: [
                TickerMode(
                  enabled: true,
                  child: paused ? const SizedBox() : calendarPage,
                ),
                TickerMode(
                  enabled: false,
                  child: paused ? calendarPage : const SizedBox(),
                ),
              ],
            ),
          );
        }

        await tester.pumpWidget(host(paused: false));
        await tester.pumpWidget(host(paused: true));

        animated.goToMonth(DateTime(2024, 7, 1));
        await tester.pump();
        await tester.pump();

        expect(turns.turning, isFalse);
        expect(find.byKey(const Key('7-1')), findsOneWidget);
        expect(animated.isNavigating, isFalse);
      });

      testWidgets('a calendar answers an on-screen check once', (tester) async {
        final counting = _CountingController(
          initialMonth: DateTime(2024, 6, 1),
          clock: clock,
        );
        controllers.add(counting);
        await tester.pumpWidget(
          app(page(calendar(calendarController: counting))),
        );

        counting.whenShown();
        await tester.pump();
        expect(counting.onScreenReports, 1);

        // A page turn paints the calendar in every frame.
        counting.nextMonth();
        await tester.pumpAndSettle();
        expect(counting.onScreenReports, 1);
      });
    });

    group('navigations', () {
      testWidgets('a sequential navigation turns to each month on the way', (
        tester,
      ) async {
        final animated = createController(animationsEnabled: true);

        await tester.pumpWidget(
          app(page(calendar(calendarController: animated))),
        );

        animated.goToMonth(DateTime(2024, 8, 1));
        await tester.pump();
        await tester.pump();

        expect(turns.turning, isTrue);
        expect(find.byKey(const Key('7-1')), findsOneWidget);
        expect(find.byKey(const Key('8-1')), findsNothing);

        await tester.pumpAndSettle();

        expect(find.byKey(const Key('8-1')), findsOneWidget);
      });

      testWidgets('a sequential navigation shares the duration among its '
          'turns', (tester) async {
        final animated = createController(animationsEnabled: true);

        await tester.pumpWidget(
          app(
            page(
              calendar(
                calendarController: animated,
                style: const CalendarStyle(
                  animationDuration: Duration(milliseconds: 600),
                ),
              ),
            ),
          ),
        );

        animated.goToMonth(DateTime(2024, 8, 1));
        await tester.pump();
        await tester.pump();
        // Two turns of 300 ms each: at 290 ms the first still turns...
        await tester.pump(const Duration(milliseconds: 290));
        await tester.pump();

        expect(find.byKey(const Key('8-1')), findsNothing);

        // ...and by 450 ms it has ended, and the second, which starts as the
        // first ends, turns over the August page.
        await tester.pump(const Duration(milliseconds: 160));
        await tester.pump();

        expect(find.byKey(const Key('8-1')), findsOneWidget);

        await tester.pumpAndSettle();

        expect(animated.isNavigating, isFalse);
      });

      testWidgets('a sequential navigation divides the duration equally among '
          'its turns, finer than a millisecond', (tester) async {
        final animated = createController(animationsEnabled: true);
        final ends = <CalendarTurnEndDetails>[];

        await tester.pumpWidget(
          app(
            page(
              calendar(
                calendarController: animated,
                onTurnEnd: ends.add,
                style: const CalendarStyle(
                  animationDuration: Duration(milliseconds: 3),
                ),
              ),
            ),
          ),
        );

        animated.goToMonth(DateTime(2024, 8, 1));
        await tester.pump();
        await tester.pump();
        // Two turns of 1.5 ms each, not of a whole millisecond: the first
        // has not ended by 1.2 ms, and has by 1.6 ms.
        await tester.pump(const Duration(microseconds: 1200));
        expect(ends, isEmpty);
        await tester.pump(const Duration(microseconds: 400));
        expect(ends, hasLength(1));

        await tester.pumpAndSettle();

        expect(ends, hasLength(2));
        expect(animated.isNavigating, isFalse);
      });

      testWidgets('a direct jump turns one page', (tester) async {
        final animated = createController(animationsEnabled: true);
        animated.multiMonthAnimationMode = MultiMonthAnimationMode.directJump;
        // Keys with the year: June 2024 and June 2025 share the file's keys.
        Widget dayWithYear(BuildContext context, CalendarDayData data) {
          final date = data.date;
          return Text(
            '${date.day}',
            key: data.isCurrentMonth
                ? Key('${date.year}-${date.month}-${date.day}')
                : null,
          );
        }

        await tester.pumpWidget(
          app(
            page(
              calendar(calendarController: animated, dayBuilder: dayWithYear),
            ),
          ),
        );

        animated.goToMonth(DateTime(2025, 6, 1));
        await tester.pump();
        await tester.pump();

        expect(turns.turning, isTrue);
        expect(find.byKey(const Key('2025-6-1')), findsOneWidget);
        expect(find.byKey(const Key('2024-7-1')), findsNothing);

        await tester.pumpAndSettle();

        expect(find.byKey(const Key('2025-6-1')), findsOneWidget);
        expect(animated.isNavigating, isFalse);
      });

      testWidgets('a forward turn turns over the month shown, and a backward '
          'turn brings the previous month back over it', (tester) async {
        final animated = createController(animationsEnabled: true);
        // Each month's back in its colour: the back seen is that of the sheet
        // that turns, the sheet on top.
        await tester.pumpWidget(
          app(
            RepaintBoundary(
              key: screen,
              child: page(
                calendar(
                  calendarController: animated,
                  backBuilder: (context, month) => colorOf(month.month),
                ),
              ),
            ),
          ),
        );

        // About half-way, the turning sheet shows its back.
        const backShown = Duration(milliseconds: 200);
        final forward = await screenDuring(
          tester,
          animated,
          animated.nextMonth,
          at: backShown,
        );
        expect(countLike(forward, juneColor), greaterThan(0));
        expect(countLike(forward, julyColor), 0);
        expect(countLike(forward, mayColor), 0);

        final backward = await screenDuring(
          tester,
          animated,
          animated.previousMonth,
          at: backShown,
        );
        expect(countLike(backward, mayColor), greaterThan(0));
        expect(countLike(backward, juneColor), 0);
        expect(countLike(backward, julyColor), 0);
      });

      testWidgets('a sequential navigation turns each page in its share of '
          "the style's duration, and a navigation of one turn in all of it", (
        tester,
      ) async {
        final animated = createController(animationsEnabled: true);
        final ends = <CalendarTurnEndDetails>[];
        await tester.pumpWidget(
          app(
            page(
              calendar(
                calendarController: animated,
                onTurnEnd: ends.add,
                style: const CalendarStyle(
                  animationDuration: Duration(milliseconds: 600),
                ),
              ),
            ),
          ),
        );

        animated.goToMonth(DateTime(2024, 9, 1));
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 190));
        expect(ends, isEmpty);
        await tester.pump(const Duration(milliseconds: 20));
        expect(ends, hasLength(1));
        await tester.pumpAndSettle();
        expect(ends, hasLength(3));

        animated.nextMonth();
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 590));
        expect(ends, hasLength(3));
        await tester.pump(const Duration(milliseconds: 20));
        expect(ends, hasLength(4));
      });

      testWidgets('with animations off or paused, a page let go part-way '
          'lands at once', (tester) async {
        final paused = ValueNotifier(false);
        addTearDown(paused.dispose);
        final ends = <CalendarTurnEndDetails>[];
        await tester.pumpWidget(
          app(
            ValueListenableBuilder<bool>(
              valueListenable: paused,
              builder: (context, isPaused, child) =>
                  TickerMode(enabled: !isPaused, child: child!),
              child: page(calendar(onTurnEnd: ends.add)),
            ),
          ),
        );

        /// Pulls the page half-way and lets it go, slowly: the turns that
        /// have ended by the next frame.
        Future<List<CalendarTurnEndDetails>> endedOnRelease() async {
          ends.clear();
          final (gesture, time) = await pull(
            tester,
            const Offset(150, 300),
            const Offset(0, -150),
          );
          await gesture.up(timeStamp: time + const Duration(seconds: 1));
          await tester.pump();
          final ended = [...ends];
          await tester.pumpAndSettle();
          controller.goToMonth(DateTime(2024, 6, 1));
          await tester.pumpAndSettle();
          return ended;
        }

        final landed = [
          CalendarTurnEndDetails(month: DateTime(2024, 7, 1), completed: true),
        ];
        expect(await endedOnRelease(), landed);

        controller.animationsEnabled = true;
        expect(await endedOnRelease(), isEmpty);

        paused.value = true;
        await tester.pump();
        expect(await endedOnRelease(), landed);
      });

      testWidgets('where less motion is asked for, an animated navigation '
          'ends at once', (tester) async {
        final animated = createController(animationsEnabled: true);
        await tester.pumpWidget(
          app(
            Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context).copyWith(disableAnimations: true),
                child: page(calendar(calendarController: animated)),
              ),
            ),
          ),
        );

        animated.goToMonth(DateTime(2024, 9, 1));
        await tester.pump();
        await tester.pump();
        await tester.pump();

        expect(animated.isNavigating, isFalse);
        expect(find.byKey(const Key('9-1')), findsOneWidget);
      });

      testWidgets('a navigation with a zero duration ends on its month, at '
          'rest', (tester) async {
        final animated = createController(animationsEnabled: true);

        await tester.pumpWidget(
          app(
            page(
              calendar(
                calendarController: animated,
                style: const CalendarStyle(animationDuration: Duration.zero),
              ),
            ),
          ),
        );

        animated.goToMonth(DateTime(2024, 9, 1));
        await tester.pumpAndSettle();

        expect(animated.isNavigating, isFalse);
        expect(find.byKey(const Key('9-1')), findsOneWidget);
      });

      testWidgets('a calendar removed mid-flip ends the navigation', (
        tester,
      ) async {
        final animated = createController(animationsEnabled: true);
        var atRest = false;

        await tester.pumpWidget(
          app(page(calendar(calendarController: animated))),
        );

        animated.goToMonth(DateTime(2024, 8, 1));
        animated.whenAtRest().then((_) => atRest = true);
        await tester.pump();
        await tester.pump();

        await tester.pumpWidget(app(const SizedBox()));

        expect(animated.isNavigating, isFalse);
        expect(atRest, isTrue);
      });

      testWidgets('a page with no size changes month without a page turn', (
        tester,
      ) async {
        final animated = createController(animationsEnabled: true);

        await tester.pumpWidget(
          app(
            SizedBox.shrink(
              child: calendar(
                calendarController: animated,
                style: const CalendarStyle(
                  weekdayHeaderHeight: 0,
                  gridLineWidth: 0,
                ),
              ),
            ),
          ),
        );

        animated.goToMonth(DateTime(2024, 7, 1));
        // With no size there is nothing to turn: July is drawn in the next
        // frame, and reported after it.
        expect(animated.isNavigating, isTrue);
        await tester.pump();

        expect(turns.turning, isFalse);
        expect(animated.isNavigating, isFalse);
        expect(find.byKey(const Key('7-1')), findsOneWidget);
      });

      testWidgets('a navigation reports after the frame that shows its month', (
        tester,
      ) async {
        final animated = createController(animationsEnabled: true);
        await tester.pumpWidget(
          app(page(calendar(calendarController: animated))),
        );
        bool? mayShownAtRest;

        // The backward turn finishes with May as the live shown page.
        animated.previousMonth();
        animated.whenAtRest().then(
          (_) => mayShownAtRest = find
              .byKey(const Key('5-1'))
              .evaluate()
              .isNotEmpty,
        );
        await tester.pumpAndSettle();

        expect(mayShownAtRest, isTrue);
      });

      testWidgets('a navigation requested in a build outside any frame ends '
          'on its month, at rest', (tester) async {
        final request = ValueNotifier(false);
        addTearDown(request.dispose);
        await tester.pumpWidget(
          app(
            Column(
              children: [
                page(calendar()),
                ValueListenableBuilder<bool>(
                  valueListenable: request,
                  builder: (context, requested, child) {
                    if (requested) controller.nextMonth();
                    return const SizedBox();
                  },
                ),
              ],
            ),
          ),
        );

        // Flutter runs an app's first build outside any frame, where the
        // controller notifies at once; buildScope builds the same way here.
        request.value = true;
        tester.binding.buildOwner!.buildScope(tester.binding.rootElement!);
        // The calendar's redraw inside that build fails Flutter's debug check;
        // the view, which shows the month once the build is done, is not
        // changed inside it.
        expect(
          tester.takeException(),
          isA<FlutterError>()
              .having(
                (error) => error.message,
                'message',
                startsWith(
                  'setState() or markNeedsBuild() called during build.',
                ),
              )
              .having(
                (error) => error.toString(),
                'description',
                contains('This FlipCalendar widget cannot be marked'),
              ),
        );
        await tester.pumpAndSettle();

        expect(controller.currentMonth, equals(DateTime(2024, 7, 1)));
        expect(controller.isNavigating, isFalse);
        expect(find.byKey(const Key('7-1')), findsOneWidget);
      });

      testWidgets('an animated navigation requested in a build outside any '
          'frame ends on its month, at rest', (tester) async {
        final animated = createController(animationsEnabled: true);
        final request = ValueNotifier(false);
        addTearDown(request.dispose);
        await tester.pumpWidget(
          app(
            Column(
              children: [
                page(calendar(calendarController: animated)),
                ValueListenableBuilder<bool>(
                  valueListenable: request,
                  builder: (context, requested, child) {
                    if (requested) animated.nextMonth();
                    return const SizedBox();
                  },
                ),
              ],
            ),
          ),
        );

        // As in the test above: the redraw fails, and the turn starts once a
        // frame shows the calendar on screen.
        request.value = true;
        tester.binding.buildOwner!.buildScope(tester.binding.rootElement!);
        expect(tester.takeException(), isA<FlutterError>());
        expect(turns.turning, isFalse);
        await tester.pump();

        expect(turns.turning, isTrue);
        await tester.pumpAndSettle();
        expect(animated.currentMonth, equals(DateTime(2024, 7, 1)));
        expect(animated.isNavigating, isFalse);
        expect(find.byKey(const Key('7-1')), findsOneWidget);
      });

      testWidgets("a keyboard-inset change after a page turn doesn't rebuild "
          'the calendar', (tester) async {
        final animated = createController(animationsEnabled: true);
        final inset = ValueNotifier(0.0);
        addTearDown(inset.dispose);
        var day15Builds = 0;
        // The same widget in every build: only the inset changes around it.
        final calendarPage = page(
          calendar(
            calendarController: animated,
            dayBuilder: (context, data) {
              if (data.date.day == 15) day15Builds++;
              return dayCell(context, data);
            },
          ),
        );
        await tester.pumpWidget(
          app(
            ValueListenableBuilder<double>(
              valueListenable: inset,
              builder: (context, bottom, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(viewInsets: EdgeInsets.only(bottom: bottom)),
                child: child!,
              ),
              child: calendarPage,
            ),
          ),
        );
        animated.nextMonth();
        await tester.pumpAndSettle();
        day15Builds = 0;

        inset.value = 100;
        await tester.pump();

        expect(day15Builds, 0);
      });
    });

    group('notifications that don\'t change the month', () {
      testWidgets('a bounds change redraws the days', (tester) async {
        final isEnabledByDay = <int, bool>{};

        await tester.pumpWidget(
          app(
            page(
              calendar(
                dayBuilder: (context, data) {
                  if (data.isCurrentMonth) {
                    isEnabledByDay[data.date.day] = data.isEnabled;
                  }
                  return Center(child: Text(data.date.day.toString()));
                },
              ),
            ),
          ),
        );

        expect(isEnabledByDay[11], isTrue);

        controller.setBounds(null, DateConstraint.fixed(DateTime(2024, 6, 10)));
        await tester.pump();

        expect(isEnabledByDay[10], isTrue);
        expect(isEnabledByDay[11], isFalse);
      });

      testWidgets('a new day redraws today', (tester) async {
        final todays = <DateTime>{};

        await tester.pumpWidget(
          app(
            page(
              calendar(
                dayBuilder: (context, data) {
                  if (data.isToday) todays.add(data.date);
                  return Center(child: Text(data.date.day.toString()));
                },
              ),
            ),
          ),
        );
        todays.clear();

        clock.value = DateTime(2024, 6, 13, 0, 1);
        await tester.pump();

        expect(todays, equals({DateTime(2024, 6, 13)}));
        expect(controller.currentMonth, equals(DateTime(2024, 6, 1)));
      });

      testWidgets('a notification during a navigation doesn\'t restart it', (
        tester,
      ) async {
        final animated = createController(animationsEnabled: true);

        await tester.pumpWidget(
          app(
            page(
              calendar(
                calendarController: animated,
                style: const CalendarStyle(
                  animationDuration: Duration(milliseconds: 600),
                ),
              ),
            ),
          ),
        );

        animated.goToMonth(DateTime(2024, 8, 1));
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        animated.setBounds(null, DateConstraint.fixed(DateTime(2025, 1, 1)));
        // 450 ms into two turns of 300 ms: the first has ended, and the second
        // turns over the August page.
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump();

        expect(find.byKey(const Key('8-1')), findsOneWidget);

        await tester.pumpAndSettle();

        expect(animated.isNavigating, isFalse);
        expect(find.byKey(const Key('8-1')), findsOneWidget);
      });

      testWidgets('a notification after a swipe\'s release keeps the swipe', (
        tester,
      ) async {
        await tester.pumpWidget(app(page(calendar())));

        await tester.fling(
          find.byType(FlipCalendar),
          const Offset(0, -200),
          1000,
        );
        clock.value = DateTime(2024, 6, 13);
        await tester.pumpAndSettle();

        expect(controller.currentMonth, equals(DateTime(2024, 7, 1)));
        expect(find.byKey(const Key('7-1')), findsOneWidget);
        expect(controller.isNavigating, isFalse);
      });
    });

    group('a drag whose gesture source goes away', () {
      testWidgets('snaps back when gestures are turned off', (tester) async {
        await tester.pumpWidget(app(page(calendar())));

        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(FlipCalendar)),
        );
        await gesture.moveBy(const Offset(0, -20));
        await gesture.moveBy(const Offset(0, -50));

        await tester.pumpWidget(app(page(calendar(gesturesEnabled: false))));
        await tester.pumpAndSettle();

        expect(controller.currentMonth, equals(DateTime(2024, 6, 1)));
        expect(controller.isNavigating, isFalse);

        await gesture.up();
      });

      testWidgets('snaps back when the inputs become invalid, and the next '
          'navigation runs', (tester) async {
        await tester.pumpWidget(app(page(calendar())));

        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(FlipCalendar)),
        );
        await gesture.moveBy(const Offset(0, -50));
        await gesture.moveBy(const Offset(0, -150));
        await tester.pump();
        expect(controller.isNavigating, isTrue);

        await tester.pumpWidget(app(page(calendar(firstDayOfWeek: 8))));
        expect(tester.takeException(), isA<RangeError>());
        await tester.pumpWidget(app(page(calendar())));
        await tester.pump();
        expect(controller.isNavigating, isFalse);

        controller.nextMonth();
        await tester.pumpAndSettle();
        expect(controller.currentMonth, equals(DateTime(2024, 7, 1)));

        await gesture.up();
      });

      testWidgets('snaps back when its pointer is cancelled', (tester) async {
        await tester.pumpWidget(app(page(calendar())));

        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(FlipCalendar)),
        );
        // The second move crosses the touch slop: gripped 170 px from the
        // hinge, the eight after it travel 120 px, past 0.3 of that way.
        for (var i = 0; i < 10; i++) {
          await gesture.moveBy(const Offset(0, -15));
        }
        await gesture.cancel();
        await tester.pumpAndSettle();

        expect(controller.currentMonth, equals(DateTime(2024, 6, 1)));
        expect(controller.isNavigating, isFalse);
      });

      testWidgets('snaps back when the calendar collapses to no height, and '
          'ignores the rest of the drag', (tester) async {
        await tester.pumpWidget(app(page(calendar())));

        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(FlipCalendar)),
        );
        await gesture.moveBy(const Offset(0, -15));
        await gesture.moveBy(const Offset(0, -15));
        await gesture.moveBy(const Offset(0, -15));
        expect(controller.isNavigating, isTrue);

        await tester.pumpWidget(
          app(SizedBox(width: 300, height: 0, child: calendar())),
        );
        await tester.pumpAndSettle();
        expect(controller.isNavigating, isFalse);

        await tester.pumpWidget(app(page(calendar())));
        for (var i = 0; i < 10; i++) {
          await gesture.moveBy(const Offset(0, -15));
        }
        await gesture.up();
        await tester.pumpAndSettle();

        expect(controller.currentMonth, equals(DateTime(2024, 6, 1)));
        expect(controller.isNavigating, isFalse);
      });

      testWidgets('snaps back when the bound edge changes axis', (
        tester,
      ) async {
        await tester.pumpWidget(app(page(calendar())));

        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(FlipCalendar)),
        );
        await gesture.moveBy(const Offset(0, -20));
        await gesture.moveBy(const Offset(0, -50));

        await tester.pumpWidget(
          app(page(calendar(boundEdge: PageTurnEdge.left))),
        );
        await tester.pumpAndSettle();

        expect(controller.currentMonth, equals(DateTime(2024, 6, 1)));
        expect(controller.isNavigating, isFalse);

        await gesture.up();
      });

      testWidgets('snaps back when the bound edge changes along the same '
          'axis, and ignores the rest of the drag', (tester) async {
        await tester.pumpWidget(app(page(calendar())));

        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(FlipCalendar)),
        );
        await gesture.moveBy(const Offset(0, -20));
        await gesture.moveBy(const Offset(0, -50));

        await tester.pumpWidget(
          app(page(calendar(boundEdge: PageTurnEdge.bottom))),
        );
        await tester.pumpAndSettle();
        expect(controller.isNavigating, isFalse);

        // Down is next for the bottom edge.
        for (var i = 0; i < 10; i++) {
          await gesture.moveBy(const Offset(0, 15));
        }
        await gesture.up();
        await tester.pumpAndSettle();

        expect(controller.currentMonth, equals(DateTime(2024, 6, 1)));
        expect(controller.isNavigating, isFalse);
      });

      group('with the page held up', () {
        /// Starts a swipe toward the next month on the calendar in the tree
        /// and holds its page lifted from a grip about 180 px from the hinge.
        Future<TestGesture> holdLifted(WidgetTester tester) async {
          final gesture = await tester.startGesture(
            tester.getCenter(find.byType(FlipCalendar)),
          );
          await gesture.moveBy(const Offset(0, -20));
          await tester.pump();
          await gesture.moveBy(const Offset(0, -40));
          await tester.pump();
          await tester.pump();
          await gesture.moveBy(const Offset(0, -10));
          await tester.pump();
          expect(turns.turning, isTrue);
          return gesture;
        }

        /// Releases [gesture] and checks the swipe ended without moving
        /// [calendarController] off June.
        Future<void> endsInJune(
          WidgetTester tester,
          TestGesture gesture,
          CalendarController calendarController,
        ) async {
          expect(tester.takeException(), isNull);
          await gesture.up();
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(calendarController.currentMonth, equals(DateTime(2024, 6, 1)));
          expect(calendarController.isNavigating, isFalse);
        }

        testWidgets('ends without moving when the calendar takes another '
            'controller', (tester) async {
          final animated = createController(animationsEnabled: true);
          final other = createController(animationsEnabled: true);
          await tester.pumpWidget(
            app(page(calendar(calendarController: animated))),
          );
          final gesture = await holdLifted(tester);

          await tester.pumpWidget(
            app(page(calendar(calendarController: other))),
          );

          await endsInJune(tester, gesture, animated);
          expect(other.currentMonth, equals(DateTime(2024, 6, 1)));
          expect(other.isNavigating, isFalse);
          expect(find.byKey(const Key('6-15')), findsOneWidget);
        });

        testWidgets('ends without moving when the calendar moves to another '
            'place by its GlobalKey', (tester) async {
          final animated = createController(animationsEnabled: true);
          final key = GlobalKey();
          Widget layout({required bool first}) {
            final held = page(
              KeyedSubtree(
                key: key,
                child: calendar(calendarController: animated),
              ),
            );
            final empty = page(const SizedBox());
            return app(Row(children: first ? [held, empty] : [empty, held]));
          }

          await tester.pumpWidget(layout(first: true));
          final gesture = await holdLifted(tester);

          await tester.pumpWidget(layout(first: false));

          await endsInJune(tester, gesture, animated);
          expect(find.byKey(const Key('6-15')), findsOneWidget);
        });

        testWidgets('ends without moving when the calendar moves deeper by '
            'its GlobalKey', (tester) async {
          final animated = createController(animationsEnabled: true);
          final key = GlobalKey();
          Widget held() => KeyedSubtree(
            key: key,
            child: calendar(calendarController: animated),
          );

          await tester.pumpWidget(app(page(held())));
          final gesture = await holdLifted(tester);

          await tester.pumpWidget(
            app(
              page(
                Padding(
                  padding: const EdgeInsets.all(1),
                  child: Center(child: held()),
                ),
              ),
            ),
          );

          await endsInJune(tester, gesture, animated);
          expect(find.byKey(const Key('6-15')), findsOneWidget);
        });

        testWidgets('ends without moving when the calendar is removed', (
          tester,
        ) async {
          final animated = createController(animationsEnabled: true);
          await tester.pumpWidget(
            app(page(calendar(calendarController: animated))),
          );
          final gesture = await holdLifted(tester);

          await tester.pumpWidget(app(page(const SizedBox())));

          await endsInJune(tester, gesture, animated);
          expect(find.byType(FlipCalendar), findsNothing);
        });

        testWidgets('turns back when the bound edge changes', (tester) async {
          final animated = createController(animationsEnabled: true);
          await tester.pumpWidget(
            app(page(calendar(calendarController: animated))),
          );
          final gesture = await holdLifted(tester);

          await tester.pumpWidget(
            app(
              page(
                calendar(
                  calendarController: animated,
                  boundEdge: PageTurnEdge.bottom,
                ),
              ),
            ),
          );

          await endsInJune(tester, gesture, animated);
          expect(find.byKey(const Key('6-15')), findsOneWidget);
        });
      });
    });

    group('the page turn', () {
      testWidgets("a plain page back is the page-turn style's background "
          'colour', (tester) async {
        final animated = createController(animationsEnabled: true);
        await tester.pumpWidget(
          app(
            RepaintBoundary(
              key: screen,
              child: page(
                calendar(
                  calendarController: animated,
                  style: const CalendarStyle(
                    pageTurnStyle: PageTurnStyle(backgroundColor: juneColor),
                  ),
                ),
              ),
            ),
          ),
        );

        // About half-way, the turning sheet shows its back.
        final pixels = await screenDuring(
          tester,
          animated,
          animated.nextMonth,
          at: const Duration(milliseconds: 200),
        );
        expect(countLike(pixels, juneColor), greaterThan(0));
      });

      testWidgets('by default, a page pulled at a slant leans no further '
          "than 30°, where page_turn_animation's own drag leans it further", (
        tester,
      ) async {
        /// The screen while a pull at a slant holds the page, with [style].
        Future<Uint8List> heldWith(CalendarStyle style) async {
          await tester.pumpWidget(
            app(
              RepaintBoundary(
                key: screen,
                child: page(calendar(style: style, dayBuilder: monthColor)),
              ),
            ),
          );
          final (gesture, time) = await pull(
            tester,
            const Offset(60, 300),
            const Offset(150, -150),
          );
          final pixels = await pixelsOf(tester, screen);
          await gesture.up(timeStamp: time + const Duration(seconds: 1));
          await tester.pumpAndSettle();
          controller.goToMonth(DateTime(2024, 6, 1));
          await tester.pumpAndSettle();
          return pixels;
        }

        final byDefault = await heldWith(const CalendarStyle());
        expect(
          byDefault,
          equals(
            await heldWith(
              const CalendarStyle(pageTurnDrag: PageTurnDrag(maxLeanAngle: 30)),
            ),
          ),
        );
        expect(
          byDefault,
          isNot(
            equals(
              await heldWith(const CalendarStyle(pageTurnDrag: PageTurnDrag())),
            ),
          ),
        );
      });

      testWidgets("a page gripped within the drag's free-edge grip is held by "
          'its free edge, which gains on the finger', (tester) async {
        /// The month a slow pull lands on, with [freeEdgeGrip].
        Future<DateTime> pulledWith(double freeEdgeGrip) async {
          await tester.pumpWidget(
            app(
              page(
                calendar(
                  style: CalendarStyle(
                    pageTurnDrag: CalendarStyle.defaultPageTurnDrag.copyWith(
                      freeEdgeGrip: freeEdgeGrip,
                    ),
                  ),
                ),
              ),
            ),
          );
          // Gripped 60 px in from the free edge, the bottom, and pulled up
          // 75 px: short of 0.3 of the way to the hinge for the paper under
          // the finger, past it for the free edge gaining on the finger.
          await pullAndLetGo(
            tester,
            const Offset(150, 340),
            const Offset(0, -75),
          );
          final month = controller.currentMonth;
          controller.goToMonth(DateTime(2024, 6, 1));
          await tester.pumpAndSettle();
          return month;
        }

        expect(await pulledWith(0), DateTime(2024, 6, 1));
        expect(await pulledWith(0.3), DateTime(2024, 7, 1));
      });

      testWidgets("a navigation's turn runs on the style's curve", (
        tester,
      ) async {
        final animated = createController(animationsEnabled: true);

        /// How much of the screen shows June half-way through a turn to
        /// July on [curve].
        Future<int> juneHalfWay(Curve curve) async {
          await tester.pumpWidget(
            app(
              RepaintBoundary(
                key: screen,
                child: page(
                  calendar(
                    calendarController: animated,
                    dayBuilder: monthColor,
                    style: CalendarStyle(animationCurve: curve),
                  ),
                ),
              ),
            ),
          );
          final pixels = await screenDuring(
            tester,
            animated,
            animated.nextMonth,
          );
          return countLike(pixels, juneColor);
        }

        await tester.pumpWidget(
          app(
            RepaintBoundary(
              key: screen,
              child: page(calendar(dayBuilder: monthColor)),
            ),
          ),
        );
        final atRest = countLike(await pixelsOf(tester, screen), juneColor);

        // One curve holds the page flat until the last tenth of the turn;
        // the other turns it steadily.
        expect(
          await juneHalfWay(const Interval(0.9, 1)),
          greaterThan(atRest * 0.9),
        );
        expect(await juneHalfWay(Curves.linear), lessThan(atRest * 0.1));
      });
    });

    /// A month's back: a colored box keyed by its month.
    Widget monthBack(BuildContext context, DateTime month) {
      return ColoredBox(
        key: Key('back-${month.month}'),
        color: const Color(0xFF336699),
        child: const SizedBox.expand(),
      );
    }

    group('the page back', () {
      testWidgets('backBuilder builds the back of the month whose sheet '
          'turns: the month turned from going forward, the month turned to '
          'going back', (tester) async {
        final animated = createController(animationsEnabled: true);
        await tester.pumpWidget(
          app(
            page(
              calendar(calendarController: animated, backBuilder: monthBack),
            ),
          ),
        );
        expect(find.byKey(const Key('back-6')), findsNothing);

        animated.nextMonth();
        await tester.pump();
        await tester.pump();
        expect(turns.turning, isTrue);
        expect(find.byKey(const Key('back-6')), findsOneWidget);
        expect(find.byKey(const Key('back-7')), findsNothing);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('back-6')), findsNothing);

        animated.previousMonth();
        await tester.pump();
        await tester.pump();
        expect(turns.turning, isTrue);
        expect(find.byKey(const Key('back-6')), findsOneWidget);
        expect(find.byKey(const Key('back-7')), findsNothing);
        await tester.pumpAndSettle();
        expect(animated.currentMonth, equals(DateTime(2024, 6, 1)));
      });

      testWidgets('a month whose backBuilder gives null has a plain back', (
        tester,
      ) async {
        final animated = createController(animationsEnabled: true);
        await tester.pumpWidget(
          app(
            page(
              calendar(
                calendarController: animated,
                backBuilder: (context, month) =>
                    month.month == 6 ? null : monthBack(context, month),
              ),
            ),
          ),
        );

        animated.nextMonth();
        await tester.pump();
        await tester.pump();
        expect(turns.turning, isTrue);
        expect(find.byKey(const Key('back-6')), findsNothing);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(animated.currentMonth, equals(DateTime(2024, 7, 1)));
      });
    });

    group('the book layout', () {
      testWidgets('each month faces the back of the month before, across '
          'the bound edge', (tester) async {
        await tester.pumpWidget(
          app(
            page(
              calendar(
                layout: const PageTurnLayout.book(),
                backBuilder: monthBack,
              ),
            ),
          ),
        );

        final whole = tester.getRect(find.byType(FlipCalendar));
        // Bound at the top, the spine runs across the middle: the back above
        // it, the month below.
        expect(
          tester.getRect(find.byKey(const Key('back-5'))),
          Rect.fromLTWH(whole.left, whole.top, whole.width, whole.height / 2),
        );
        expect(
          tester.getCenter(find.byKey(const Key('6-15'))).dy,
          greaterThan(whole.center.dy),
        );
      });

      testWidgets('a swipe on the month turns it over the spine to the next '
          'month, which then faces its back', (tester) async {
        await tester.pumpWidget(
          app(
            page(
              calendar(
                layout: const PageTurnLayout.book(),
                backBuilder: monthBack,
              ),
            ),
          ),
        );

        final whole = tester.getRect(find.byType(FlipCalendar));
        await tester.flingFrom(
          Offset(whole.center.dx, whole.top + whole.height * 0.75),
          const Offset(0, -150),
          1000,
        );
        await tester.pumpAndSettle();

        expect(controller.currentMonth, equals(DateTime(2024, 7, 1)));
        expect(controller.isNavigating, isFalse);
        expect(find.byKey(const Key('7-1')), findsOneWidget);
        expect(find.byKey(const Key('back-6')), findsOneWidget);
      });

      testWidgets('a swipe on the facing back turns back to the month before', (
        tester,
      ) async {
        await tester.pumpWidget(
          app(
            page(
              calendar(
                layout: const PageTurnLayout.book(),
                backBuilder: monthBack,
              ),
            ),
          ),
        );

        final whole = tester.getRect(find.byType(FlipCalendar));
        await tester.flingFrom(
          Offset(whole.center.dx, whole.top + whole.height * 0.25),
          const Offset(0, 150),
          1000,
        );
        await tester.pumpAndSettle();

        expect(controller.currentMonth, equals(DateTime(2024, 5, 1)));
        expect(find.byKey(const Key('5-1')), findsOneWidget);
        expect(find.byKey(const Key('back-4')), findsOneWidget);
      });

      testWidgets('the controller turns the months of a book', (tester) async {
        final animated = createController(animationsEnabled: true);
        await tester.pumpWidget(
          app(
            page(
              calendar(
                calendarController: animated,
                layout: const PageTurnLayout.book(),
                backBuilder: monthBack,
              ),
            ),
          ),
        );

        animated.goToMonth(DateTime(2024, 8, 1));
        await tester.pump();
        await tester.pump();
        expect(turns.turning, isTrue);
        await tester.pumpAndSettle();

        expect(animated.isNavigating, isFalse);
        expect(find.byKey(const Key('8-1')), findsOneWidget);
        expect(find.byKey(const Key('back-7')), findsOneWidget);
      });
    });

    group('preloaded months', () {
      testWidgets('the months next to the one shown are kept built, out of '
          'sight', (tester) async {
        await tester.pumpWidget(app(page(calendar())));

        expect(find.byKey(const Key('5-1'), skipOffstage: false), findsOne);
        expect(find.byKey(const Key('7-1'), skipOffstage: false), findsOne);
        expect(find.byKey(const Key('5-1')), findsNothing);
        expect(find.byKey(const Key('7-1')), findsNothing);
        expect(find.byKey(const Key('8-1'), skipOffstage: false), findsNothing);
      });

      testWidgets('preloadMonths sets how many months on each side are kept '
          'built', (tester) async {
        await tester.pumpWidget(app(page(calendar(preloadMonths: 0))));

        expect(find.byKey(const Key('5-1'), skipOffstage: false), findsNothing);
        expect(find.byKey(const Key('7-1'), skipOffstage: false), findsNothing);

        await tester.pumpWidget(app(page(calendar(preloadMonths: 2))));

        expect(find.byKey(const Key('4-1'), skipOffstage: false), findsOne);
        expect(find.byKey(const Key('8-1'), skipOffstage: false), findsOne);
      });

      testWidgets("a preloaded month's state survives a turn to it", (
        tester,
      ) async {
        final animated = createController(animationsEnabled: true);
        await tester.pumpWidget(
          app(page(calendar(calendarController: animated))),
        );
        final july = tester.element(
          find.byKey(const Key('7-1'), skipOffstage: false),
        );

        animated.nextMonth();
        await tester.pumpAndSettle();

        expect(tester.element(find.byKey(const Key('7-1'))), same(july));
      });
    });

    group('restricted swipes', () {
      testWidgets('a restricted swipe at its largest restricted turn falls '
          'back, however hard it is flung', (tester) async {
        final bounded = createController(
          maxDate: DateConstraint.fixed(DateTime(2024, 6, 30)),
          animationsEnabled: true,
        );
        final ends = <CalendarTurnEndDetails>[];
        var restricted = 0;
        await tester.pumpWidget(
          app(
            page(
              calendar(
                calendarController: bounded,
                style: const CalendarStyle(restrictedNextTurn: 0.99),
                onNavigationRestricted: () => restricted++,
                onTurnEnd: ends.add,
              ),
            ),
          ),
        );

        await tester.fling(
          find.byType(FlipCalendar),
          const Offset(0, -380),
          5000,
        );
        await tester.pumpAndSettle();

        expect(restricted, 1);
        expect(
          ends,
          equals([
            CalendarTurnEndDetails(
              month: DateTime(2024, 6, 1),
              completed: false,
            ),
          ]),
        );
        expect(bounded.currentMonth, equals(DateTime(2024, 6, 1)));
        expect(bounded.isNavigating, isFalse);
      });

      testWidgets("each direction's restricted swipe takes its own restricted "
          'turn', (tester) async {
        final june = createController(
          minDate: DateConstraint.fixed(DateTime(2024, 6, 1)),
          maxDate: DateConstraint.fixed(DateTime(2024, 6, 30)),
        );
        var restricted = 0;

        /// Swipes forward, then back, with these restricted turns: whether
        /// each was taken.
        Future<(bool, bool)> swipesTaken({
          required double next,
          required double previous,
        }) async {
          await tester.pumpWidget(
            app(
              page(
                calendar(
                  calendarController: june,
                  style: CalendarStyle(
                    restrictedNextTurn: next,
                    restrictedPreviousTurn: previous,
                  ),
                  onNavigationRestricted: () => restricted++,
                ),
              ),
            ),
          );
          final before = restricted;
          await tester.fling(
            find.byType(FlipCalendar),
            const Offset(0, -200),
            1000,
          );
          await tester.pumpAndSettle();
          final forward = restricted > before;
          await tester.fling(
            find.byType(FlipCalendar),
            const Offset(0, 200),
            1000,
          );
          await tester.pumpAndSettle();
          return (forward, restricted > before + (forward ? 1 : 0));
        }

        expect(await swipesTaken(next: 0.5, previous: 0), (true, false));
        expect(await swipesTaken(next: 0, previous: 0.5), (false, true));
      });

      testWidgets('a restricted swipe turns the page no further than its '
          'restricted turn', (tester) async {
        final bounded = createController(
          maxDate: DateConstraint.fixed(DateTime(2024, 6, 30)),
        );

        /// The screen while a pull up by [by] holds the page toward the
        /// forbidden July, with a restricted turn of [share].
        Future<Uint8List> heldAt(double share, double by) async {
          await tester.pumpWidget(
            app(
              RepaintBoundary(
                key: screen,
                child: page(
                  calendar(
                    calendarController: bounded,
                    dayBuilder: monthColor,
                    style: CalendarStyle(restrictedNextTurn: share),
                  ),
                ),
              ),
            ),
          );
          final (gesture, time) = await pull(
            tester,
            const Offset(150, 360),
            Offset(0, -by),
          );
          final pixels = await pixelsOf(tester, screen);
          await gesture.up(timeStamp: time + const Duration(seconds: 1));
          await tester.pumpAndSettle();
          return pixels;
        }

        final short = await heldAt(0.1, 250);
        expect(await heldAt(0.1, 320), equals(short));
        expect(await heldAt(0.4, 250), isNot(equals(short)));
      });

      testWidgets('a swipe toward a forbidden month whose restricted turn is '
          '0 is not taken', (tester) async {
        var restricted = 0;
        final bounded = createController(
          maxDate: DateConstraint.fixed(DateTime(2024, 6, 30)),
        );
        await tester.pumpWidget(
          app(
            page(
              calendar(
                calendarController: bounded,
                style: const CalendarStyle(restrictedNextTurn: 0),
                onNavigationRestricted: () => restricted++,
              ),
            ),
          ),
        );

        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(FlipCalendar)),
        );
        await gesture.moveBy(const Offset(0, -20));
        await gesture.moveBy(const Offset(0, -100));
        await tester.pump();

        expect(bounded.isNavigating, isFalse);
        expect(turns.turning, isFalse);

        await gesture.up();
        await tester.pumpAndSettle();
        expect(restricted, 0);
        expect(bounded.currentMonth, equals(DateTime(2024, 6, 1)));
      });

      testWidgets('a fling toward a forbidden previous month stays and '
          'signals once', (tester) async {
        var restricted = 0;
        final bounded = createController(
          minDate: DateConstraint.fixed(DateTime(2024, 6, 1)),
          animationsEnabled: true,
        );
        await tester.pumpWidget(
          app(
            page(
              calendar(
                calendarController: bounded,
                onNavigationRestricted: () => restricted++,
              ),
            ),
          ),
        );

        await tester.fling(
          find.byType(FlipCalendar),
          const Offset(0, 200),
          1000,
        );
        await tester.pumpAndSettle();

        expect(restricted, 1);
        expect(bounded.currentMonth, equals(DateTime(2024, 6, 1)));
        expect(bounded.isNavigating, isFalse);
      });
    });

    group('screen readers', () {
      FinderBase<SemanticsNode> offering(SemanticsAction action) => find
          .semantics
          .byPredicate((node) => node.getSemanticsData().hasAction(action));

      testWidgets("a screen reader's scroll actions turn to the next and "
          'previous months', (tester) async {
        await tester.pumpWidget(app(page(calendar())));

        // Bound at the top, the next month is up.
        tester.semantics.scrollUp(
          scrollable: offering(SemanticsAction.scrollUp),
        );
        await tester.pumpAndSettle();
        expect(controller.currentMonth, equals(DateTime(2024, 7, 1)));
        expect(controller.isNavigating, isFalse);

        tester.semantics.scrollDown(
          scrollable: offering(SemanticsAction.scrollDown),
        );
        await tester.pumpAndSettle();
        expect(controller.currentMonth, equals(DateTime(2024, 6, 1)));
        expect(controller.isNavigating, isFalse);
      });

      testWidgets('a screen reader reads each weekday and day on its own', (
        tester,
      ) async {
        await tester.pumpWidget(
          app(
            page(
              calendar(
                dayBuilder: (context, data) => Semantics(
                  label: 'day ${data.date.month}-${data.date.day}',
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        );

        expect(find.bySemanticsLabel('Mon'), findsOneWidget);
        expect(find.bySemanticsLabel('day 6-15'), findsOneWidget);
        expect(find.bySemanticsLabel('day 6-16'), findsOneWidget);
      });

      testWidgets('a screen reader is offered no scroll action toward a '
          'forbidden month, however far its restricted turn goes', (
        tester,
      ) async {
        final bounded = createController(
          maxDate: DateConstraint.fixed(DateTime(2024, 6, 30)),
        );
        await tester.pumpWidget(
          app(
            page(
              calendar(
                calendarController: bounded,
                style: const CalendarStyle(restrictedNextTurn: 0.99),
              ),
            ),
          ),
        );

        expect(offering(SemanticsAction.scrollUp), findsNothing);
        expect(offering(SemanticsAction.scrollDown), findsOne);
      });

      testWidgets('a screen reader is offered no scroll action toward a '
          'forbidden month, or with gestures off', (tester) async {
        final bounded = createController(
          maxDate: DateConstraint.fixed(DateTime(2024, 6, 30)),
        );
        await tester.pumpWidget(
          app(page(calendar(calendarController: bounded))),
        );

        expect(offering(SemanticsAction.scrollUp), findsNothing);
        expect(offering(SemanticsAction.scrollDown), findsOne);

        await tester.pumpWidget(
          app(
            page(calendar(calendarController: bounded, gesturesEnabled: false)),
          ),
        );
        expect(offering(SemanticsAction.scrollDown), findsNothing);
      });
    });

    group('the cover', () {
      CalendarCover testCover() => CalendarCover(
        front: (context) => const ColoredBox(
          key: Key('cover-front'),
          color: Color(0xFF884422),
          child: SizedBox.expand(),
        ),
        back: (context) => const ColoredBox(
          key: Key('cover-back'),
          color: Color(0xFF224488),
          child: SizedBox.expand(),
        ),
      );

      testWidgets("a calendar on its cover shows the cover's front, and a "
          'request opens it onto its month', (tester) async {
        final wall = wallCalendar(clock: clock, startOnCover: true);
        await tester.pumpWidget(
          app(page(calendar(calendarController: wall, cover: testCover()))),
        );

        expect(find.byKey(const Key('cover-front')), findsOneWidget);
        expect(find.byKey(const Key('1-1')), findsNothing);

        wall.nextMonth();
        await tester.pump();
        await tester.pump();
        expect(turns.turning, isTrue);
        // One sheet at a time, the cover's back is seen as it turns.
        expect(find.byKey(const Key('cover-back')), findsOneWidget);
        await tester.pumpAndSettle();

        expect(wall.isOnCover, isFalse);
        expect(wall.isNavigating, isFalse);
        expect(find.byKey(const Key('1-1')), findsOneWidget);
        expect(find.byKey(const Key('cover-front')), findsNothing);
      });

      testWidgets('in the book layout the cover stands alone, and once opened '
          'its back faces the first month', (tester) async {
        final wall = wallCalendar(clock: clock, startOnCover: true);
        await tester.pumpWidget(
          app(
            page(
              calendar(
                calendarController: wall,
                cover: testCover(),
                layout: const PageTurnLayout.book(),
              ),
            ),
          ),
        );
        final whole = tester.getRect(find.byType(FlipCalendar));
        final upper = Rect.fromLTWH(
          whole.left,
          whole.top,
          whole.width,
          whole.height / 2,
        );
        final lower = upper.translate(0, whole.height / 2);

        // Bound at the top: the cover on the lower half, nothing above it.
        expect(tester.getRect(find.byKey(const Key('cover-front'))), lower);
        expect(find.byKey(const Key('cover-back')), findsNothing);

        wall.nextMonth();
        await tester.pumpAndSettle();

        expect(tester.getRect(find.byKey(const Key('cover-back'))), upper);
        expect(
          lower.contains(tester.getCenter(find.byKey(const Key('1-15')))),
          isTrue,
        );
      });

      testWidgets('a swipe on the cover opens it, and a swipe back on the '
          'first month closes it', (tester) async {
        final wall = wallCalendar(clock: clock, startOnCover: true);
        await tester.pumpWidget(
          app(page(calendar(calendarController: wall, cover: testCover()))),
        );

        await tester.fling(
          find.byType(FlipCalendar),
          const Offset(0, -200),
          1000,
        );
        await tester.pumpAndSettle();
        expect(wall.isOnCover, isFalse);
        expect(wall.currentMonth, equals(DateTime(2024, 1, 1)));
        expect(find.byKey(const Key('1-1')), findsOneWidget);

        await tester.fling(
          find.byType(FlipCalendar),
          const Offset(0, 200),
          1000,
        );
        await tester.pumpAndSettle();
        expect(wall.isOnCover, isTrue);
        expect(wall.isNavigating, isFalse);
        expect(find.byKey(const Key('cover-front')), findsOneWidget);
      });

      testWidgets('goToCover turns back through each month to the cover, and '
          'previousMonth on the first month closes it', (tester) async {
        final wall = wallCalendar(
          clock: clock,
          initialMonth: DateTime(2024, 3, 1),
        );
        final starts = <CalendarTurnStartDetails>[];
        await tester.pumpWidget(
          app(
            page(
              calendar(
                calendarController: wall,
                cover: testCover(),
                onTurnStart: starts.add,
              ),
            ),
          ),
        );

        wall.goToCover();
        expect(wall.isOnCover, isTrue);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('cover-front')), findsOneWidget);
        expect(
          [for (final start in starts) (start.from, start.to)],
          equals([
            (DateTime(2024, 3), DateTime(2024, 2)),
            (DateTime(2024, 2), DateTime(2024, 1)),
            (DateTime(2024, 1), null),
          ]),
        );

        wall.nextMonth();
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('1-1')), findsOneWidget);
        wall.previousMonth();
        await tester.pumpAndSettle();
        expect(wall.isOnCover, isTrue);
        expect(find.byKey(const Key('cover-front')), findsOneWidget);
      });

      testWidgets('a month the bounds leave behind stays shown, and a request '
          'turns on from it to the first allowed month', (tester) async {
        final wall = wallCalendar(
          clock: clock,
          initialMonth: DateTime(2024, 3, 1),
        );
        final starts = <CalendarTurnStartDetails>[];
        await tester.pumpWidget(
          app(
            page(
              calendar(
                calendarController: wall,
                cover: testCover(),
                onTurnStart: starts.add,
              ),
            ),
          ),
        );

        wall.setBounds(
          DateConstraint.fixed(DateTime(2024, 4, 1)),
          DateConstraint.fixed(DateTime(2024, 12, 31)),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('3-1')), findsOneWidget);
        expect(find.byKey(const Key('cover-front')), findsNothing);

        wall.nextMonth();
        await tester.pumpAndSettle();
        expect([
          for (final start in starts) (start.from, start.to),
        ], equals([(DateTime(2024, 3), DateTime(2024, 4))]));
        expect(find.byKey(const Key('4-1')), findsOneWidget);
        expect(wall.isNavigating, isFalse);
      });

      testWidgets('from a month the bounds leave behind, previousMonth closes '
          'the cover just before it, which opens onto the first allowed '
          'month', (tester) async {
        final wall = wallCalendar(
          clock: clock,
          initialMonth: DateTime(2024, 3, 1),
        );
        final starts = <CalendarTurnStartDetails>[];
        await tester.pumpWidget(
          app(
            page(
              calendar(
                calendarController: wall,
                cover: testCover(),
                onTurnStart: starts.add,
              ),
            ),
          ),
        );
        wall.setBounds(
          DateConstraint.fixed(DateTime(2024, 4, 1)),
          DateConstraint.fixed(DateTime(2024, 12, 31)),
        );
        await tester.pumpAndSettle();

        wall.previousMonth();
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('cover-front')), findsOneWidget);

        wall.nextMonth();
        await tester.pumpAndSettle();
        expect([
          for (final start in starts) (start.from, start.to),
        ], equals([(DateTime(2024, 3), null), (null, DateTime(2024, 4))]));
        expect(find.byKey(const Key('4-1')), findsOneWidget);
      });

      testWidgets('a cover whose place the bounds move opens onto the new '
          'first allowed month', (tester) async {
        final wall = wallCalendar(clock: clock, startOnCover: true);
        await tester.pumpWidget(
          app(page(calendar(calendarController: wall, cover: testCover()))),
        );

        wall.setBounds(
          DateConstraint.fixed(DateTime(2024, 3, 1)),
          DateConstraint.fixed(DateTime(2024, 12, 31)),
        );
        await tester.pump();
        await tester.fling(
          find.byType(FlipCalendar),
          const Offset(0, -200),
          1000,
        );
        await tester.pumpAndSettle();

        expect(wall.isOnCover, isFalse);
        expect(wall.currentMonth, DateTime(2024, 3, 1));
        expect(find.byKey(const Key('3-1')), findsOneWidget);
      });

      testWidgets('while no month is allowed, a swipe toward the cover is '
          'restricted', (tester) async {
        final clock = ValueNotifier(DateTime(2024, 1, 31));
        addTearDown(clock.dispose);
        final wall = CalendarController(
          clock: clock,
          initialMonth: DateTime(2024, 1, 1),
          minDate: DateConstraint.today(),
          maxDate: DateConstraint.fixed(DateTime(2024, 1, 31)),
          hasCover: true,
        );
        addTearDown(wall.dispose);
        final ends = <CalendarTurnEndDetails>[];
        var restricted = 0;
        await tester.pumpWidget(
          app(
            page(
              calendar(
                calendarController: wall,
                cover: testCover(),
                onNavigationRestricted: () => restricted++,
                onTurnEnd: ends.add,
              ),
            ),
          ),
        );
        // The lower bound passes the upper one.
        clock.value = DateTime(2024, 2, 1);
        await tester.pump();

        await tester.fling(
          find.byType(FlipCalendar),
          const Offset(0, 200),
          1000,
        );
        await tester.pumpAndSettle();

        expect(restricted, equals(1));
        expect(
          ends,
          equals([
            CalendarTurnEndDetails(
              month: DateTime(2024, 1, 1),
              completed: false,
            ),
          ]),
        );
        expect(wall.isOnCover, isFalse);
        expect(wall.isNavigating, isFalse);
      });

      testWidgets("without FlipCalendar.cover, a controller's cover is plain "
          'paper', (tester) async {
        final wall = wallCalendar(clock: clock, startOnCover: true);
        await tester.pumpWidget(app(page(calendar(calendarController: wall))));

        expect(tester.takeException(), isNull);
        expect(find.text('Sun'), findsNothing);
        expect(find.byKey(const Key('1-1')), findsNothing);
      });

      testWidgets('a cover given to a calendar whose controller has none '
          'throws', (tester) async {
        final cover = testCover();
        await tester.pumpWidget(app(page(calendar(cover: cover))));

        expect(
          tester.takeException(),
          argumentErrorWith('cover', 'Needs a controller with hasCover', cover),
        );
      });
    });

    group('turn callbacks', () {
      testWidgets('a swipe tells of its start and its end', (tester) async {
        final told = <Object>[];
        await tester.pumpWidget(
          app(page(calendar(onTurnStart: told.add, onTurnEnd: told.add))),
        );

        await tester.fling(
          find.byType(FlipCalendar),
          const Offset(0, -200),
          1000,
        );
        await tester.pumpAndSettle();

        expect(
          told,
          equals([
            CalendarTurnStartDetails(
              from: DateTime(2024, 6, 1),
              to: DateTime(2024, 7, 1),
              cause: PageTurnCause.drag,
            ),
            CalendarTurnEndDetails(
              month: DateTime(2024, 7, 1),
              completed: true,
            ),
          ]),
        );
      });

      testWidgets('a restricted swipe tells of its start, then of the '
          'restriction, then of its fall back', (tester) async {
        final told = <Object>[];
        final bounded = createController(
          maxDate: DateConstraint.fixed(DateTime(2024, 6, 30)),
          animationsEnabled: true,
        );
        await tester.pumpWidget(
          app(
            page(
              calendar(
                calendarController: bounded,
                onTurnStart: told.add,
                onTurnEnd: told.add,
                onNavigationRestricted: () => told.add('restricted'),
              ),
            ),
          ),
        );

        await tester.fling(
          find.byType(FlipCalendar),
          const Offset(0, -200),
          1000,
        );
        await tester.pumpAndSettle();

        expect(
          told,
          equals([
            CalendarTurnStartDetails(
              from: DateTime(2024, 6, 1),
              to: DateTime(2024, 7, 1),
              cause: PageTurnCause.drag,
            ),
            'restricted',
            CalendarTurnEndDetails(
              month: DateTime(2024, 6, 1),
              completed: false,
            ),
          ]),
        );
      });

      testWidgets('each turn of an animated navigation tells of its start and '
          'end, in order', (tester) async {
        final told = <Object>[];
        final animated = createController(animationsEnabled: true);
        await tester.pumpWidget(
          app(
            page(
              calendar(
                calendarController: animated,
                onTurnStart: told.add,
                onTurnEnd: told.add,
              ),
            ),
          ),
        );

        animated.goToMonth(DateTime(2024, 8, 1));
        await tester.pumpAndSettle();

        expect(
          told,
          equals([
            CalendarTurnStartDetails(
              from: DateTime(2024, 6, 1),
              to: DateTime(2024, 7, 1),
              cause: PageTurnCause.controller,
            ),
            CalendarTurnEndDetails(
              month: DateTime(2024, 7, 1),
              completed: true,
            ),
            CalendarTurnStartDetails(
              from: DateTime(2024, 7, 1),
              to: DateTime(2024, 8, 1),
              cause: PageTurnCause.controller,
            ),
            CalendarTurnEndDetails(
              month: DateTime(2024, 8, 1),
              completed: true,
            ),
          ]),
        );
      });

      testWidgets('a navigation without a page turn tells of none', (
        tester,
      ) async {
        final told = <Object>[];
        await tester.pumpWidget(
          app(page(calendar(onTurnStart: told.add, onTurnEnd: told.add))),
        );

        controller.goToMonth(DateTime(2024, 8, 1));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('8-1')), findsOneWidget);
        expect(told, isEmpty);
      });

      testWidgets('a turn cut short by a change of bound edge tells of its end '
          'as not completed, on the month then shown', (tester) async {
        final told = <Object>[];
        final animated = createController(animationsEnabled: true);
        Widget host(PageTurnEdge edge) => app(
          page(
            calendar(
              calendarController: animated,
              boundEdge: edge,
              onTurnStart: told.add,
              onTurnEnd: told.add,
            ),
          ),
        );
        await tester.pumpWidget(host(PageTurnEdge.top));

        animated.nextMonth();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpWidget(host(PageTurnEdge.left));
        await tester.pumpAndSettle();

        expect(
          told,
          equals([
            CalendarTurnStartDetails(
              from: DateTime(2024, 6, 1),
              to: DateTime(2024, 7, 1),
              cause: PageTurnCause.controller,
            ),
            CalendarTurnEndDetails(
              month: DateTime(2024, 7, 1),
              completed: false,
            ),
          ]),
        );
        expect(find.byKey(const Key('7-1')), findsOneWidget);
        expect(animated.isNavigating, isFalse);
      });

      for (final month in [DateTime(2024, 6, 1), DateTime(2024, 8, 1)]) {
        testWidgets('a turn cut short by a new controller on month '
            '${month.month} tells of its end once the frame is done, and '
            'shows that month', (tester) async {
          final told = <Object>[];
          final phases = <SchedulerPhase>[];
          final animated = createController(animationsEnabled: true);
          final other = createController(
            initialMonth: month,
            animationsEnabled: true,
          );
          Widget host(CalendarController calendarController) => app(
            page(
              calendar(
                calendarController: calendarController,
                onTurnStart: told.add,
                onTurnEnd: (details) {
                  told.add(details);
                  phases.add(SchedulerBinding.instance.schedulerPhase);
                },
              ),
            ),
          );
          await tester.pumpWidget(host(animated));

          // June turns to July; the new controller is on June, the month the
          // turn started from, or on August.
          animated.nextMonth();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(told, hasLength(1));
          await tester.pumpWidget(host(other));

          expect(
            told.last,
            CalendarTurnEndDetails(month: month, completed: false),
          );
          expect(phases, [SchedulerPhase.postFrameCallbacks]);
          await tester.pumpAndSettle();
          expect(told, hasLength(2));
          expect(find.byKey(Key('${month.month}-1')), findsOneWidget);
          expect(find.byKey(const Key('7-1')), findsNothing);
          expect(other.currentMonth, month);
          expect(other.isNavigating, isFalse);
        });
      }

      testWidgets('a turn cut short by a change of layout tells of its end as '
          'not completed, on the month then shown', (tester) async {
        final told = <Object>[];
        final animated = createController(animationsEnabled: true);
        Widget host(PageTurnLayout layout) => app(
          page(
            calendar(
              calendarController: animated,
              layout: layout,
              onTurnStart: told.add,
              onTurnEnd: told.add,
            ),
          ),
        );
        await tester.pumpWidget(host(const PageTurnLayout.single()));

        animated.nextMonth();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpWidget(host(const PageTurnLayout.book()));
        await tester.pumpAndSettle();

        expect(
          told.last,
          CalendarTurnEndDetails(month: DateTime(2024, 7, 1), completed: false),
        );
        expect(told, hasLength(2));
        expect(find.byKey(const Key('7-1')), findsOneWidget);
        expect(animated.isNavigating, isFalse);
      });

      testWidgets('a calendar removed while a page turns tells of no end', (
        tester,
      ) async {
        final told = <Object>[];
        final animated = createController(animationsEnabled: true);
        await tester.pumpWidget(
          app(
            page(
              calendar(
                calendarController: animated,
                onTurnStart: told.add,
                onTurnEnd: told.add,
              ),
            ),
          ),
        );

        animated.nextMonth();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(told, hasLength(1));
        await tester.pumpWidget(app(const SizedBox()));
        await tester.pumpAndSettle();

        expect(told, hasLength(1));
        expect(animated.isNavigating, isFalse);
      });

      testWidgets("a screen reader's turn tells of its cause", (tester) async {
        final told = <CalendarTurnStartDetails>[];
        await tester.pumpWidget(app(page(calendar(onTurnStart: told.add))));

        tester.semantics.scrollUp(
          scrollable: find.semantics.byPredicate(
            (node) =>
                node.getSemanticsData().hasAction(SemanticsAction.scrollUp),
          ),
        );
        await tester.pumpAndSettle();

        expect(told.single.cause, PageTurnCause.screenReader);
        expect(told.single.to, DateTime(2024, 7, 1));
      });

      testWidgets('turns from and to the cover tell of it as null', (
        tester,
      ) async {
        final told = <Object>[];
        final wall = createController(
          minDate: DateConstraint.fixed(DateTime(2024, 1, 1)),
          animationsEnabled: true,
          hasCover: true,
          startOnCover: true,
        );
        await tester.pumpWidget(
          app(
            page(
              calendar(
                calendarController: wall,
                onTurnStart: told.add,
                onTurnEnd: told.add,
              ),
            ),
          ),
        );

        wall.nextMonth();
        await tester.pumpAndSettle();
        wall.goToCover();
        await tester.pumpAndSettle();

        expect(
          told,
          equals([
            CalendarTurnStartDetails(
              from: null,
              to: DateTime(2024, 1, 1),
              cause: PageTurnCause.controller,
            ),
            CalendarTurnEndDetails(
              month: DateTime(2024, 1, 1),
              completed: true,
            ),
            CalendarTurnStartDetails(
              from: DateTime(2024, 1, 1),
              to: null,
              cause: PageTurnCause.controller,
            ),
            const CalendarTurnEndDetails(month: null, completed: true),
          ]),
        );
      });
    });

    group('validation', () {
      /// Builds a calendar with these inputs and returns the error it throws.
      Future<Object?> buildError(
        WidgetTester tester, {
        CalendarStyle style = const CalendarStyle(),
        int firstDayOfWeek = DateTime.sunday,
      }) async {
        await tester.pumpWidget(
          app(page(calendar(style: style, firstDayOfWeek: firstDayOfWeek))),
        );
        return tester.takeException();
      }

      testWidgets('rejects a firstDayOfWeek outside 1 to 7', (tester) async {
        expect(
          await buildError(tester, firstDayOfWeek: 8),
          rangeErrorWith('firstDayOfWeek', 8, start: 1, end: 7),
        );
      });

      testWidgets('rejects a style value that becomes invalid after the '
          'calendar was built', (tester) async {
        expect(await buildError(tester), isNull);

        expect(
          await buildError(
            tester,
            style: const CalendarStyle(gridLineWidth: -1),
          ),
          rangeErrorWith('style.gridLineWidth', -1.0, start: 0),
        );
      });

      testWidgets('rejects weekdayNames that are not 7 long', (tester) async {
        expect(
          await buildError(
            tester,
            style: const CalendarStyle(weekdayNames: ['a']),
          ),
          argumentErrorWith(
            'style.weekdayNames',
            'Must contain exactly 7 names',
            ['a'],
          ),
        );
      });

      for (final value in [-0.1, 1.0, 1.1, double.nan]) {
        testWidgets('rejects a restrictedNextTurn of $value', (tester) async {
          expect(
            await buildError(
              tester,
              style: CalendarStyle(restrictedNextTurn: value),
            ),
            rangeErrorWith(
              'style.restrictedNextTurn',
              value,
              message: 'Must be at least 0 and less than 1',
            ),
          );
        });
      }

      testWidgets('accepts a restrictedNextTurn from 0 to just below 1', (
        tester,
      ) async {
        for (final value in [0.0, 0.99]) {
          expect(
            await buildError(
              tester,
              style: CalendarStyle(restrictedNextTurn: value),
            ),
            isNull,
          );
        }
      });

      for (final value in [-0.1, 1.0, 1.1, double.nan]) {
        testWidgets('rejects a restrictedPreviousTurn of $value', (
          tester,
        ) async {
          expect(
            await buildError(
              tester,
              style: CalendarStyle(restrictedPreviousTurn: value),
            ),
            rangeErrorWith(
              'style.restrictedPreviousTurn',
              value,
              message: 'Must be at least 0 and less than 1',
            ),
          );
        });
      }

      testWidgets('accepts a restrictedPreviousTurn from 0 to just below 1', (
        tester,
      ) async {
        for (final value in [0.0, 0.99]) {
          expect(
            await buildError(
              tester,
              style: CalendarStyle(restrictedPreviousTurn: value),
            ),
            isNull,
          );
        }
      });

      testWidgets('rejects weekdayNames longer than 7', (tester) async {
        const names = ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h'];
        expect(
          await buildError(
            tester,
            style: const CalendarStyle(weekdayNames: names),
          ),
          argumentErrorWith(
            'style.weekdayNames',
            'Must contain exactly 7 names',
            names,
          ),
        );
      });

      testWidgets('rejects a negative animationDuration', (tester) async {
        expect(
          await buildError(
            tester,
            style: const CalendarStyle(
              animationDuration: Duration(milliseconds: -1),
            ),
          ),
          argumentErrorWith(
            'style.animationDuration',
            'Must not be negative',
            const Duration(milliseconds: -1),
          ),
        );
      });

      testWidgets('rejects a negative gridLineWidth', (tester) async {
        expect(
          await buildError(
            tester,
            style: const CalendarStyle(gridLineWidth: -1.0),
          ),
          rangeErrorWith('style.gridLineWidth', -1.0, start: 0),
        );
      });

      testWidgets('rejects a negative weekdayHeaderHeight', (tester) async {
        expect(
          await buildError(
            tester,
            style: const CalendarStyle(weekdayHeaderHeight: -1.0),
          ),
          rangeErrorWith('style.weekdayHeaderHeight', -1.0, start: 0),
        );
      });

      testWidgets('rejects a negative todayBorderWidth', (tester) async {
        expect(
          await buildError(
            tester,
            style: const CalendarStyle(todayBorderWidth: -1.0),
          ),
          rangeErrorWith('style.todayBorderWidth', -1.0, start: 0),
        );
      });

      testWidgets('rejects a NaN gridLineWidth', (tester) async {
        expect(
          await buildError(
            tester,
            style: const CalendarStyle(gridLineWidth: double.nan),
          ),
          rangeErrorWith('style.gridLineWidth', isNaN, start: 0),
        );
      });

      testWidgets('rejects a padding with a negative side', (tester) async {
        for (final padding in const [
          EdgeInsets.only(left: -1),
          EdgeInsets.only(top: -1),
          EdgeInsets.only(right: -1),
          EdgeInsets.only(bottom: -1),
        ]) {
          expect(
            await buildError(tester, style: CalendarStyle(padding: padding)),
            argumentErrorWith(
              'style.padding',
              'Must be finite and not negative',
              padding,
            ),
          );
        }
      });

      testWidgets('rejects a todayMargin with an infinite side', (
        tester,
      ) async {
        expect(
          await buildError(
            tester,
            style: const CalendarStyle(
              todayMargin: EdgeInsets.only(bottom: double.infinity),
            ),
          ),
          argumentErrorWith(
            'style.todayMargin',
            'Must be finite and not negative',
            const EdgeInsets.only(bottom: double.infinity),
          ),
        );
      });

      testWidgets('rejects a borderRadius with a negative radius', (
        tester,
      ) async {
        const negative = Radius.circular(-1);
        for (final borderRadius in const [
          BorderRadius.only(topLeft: negative),
          BorderRadius.only(topRight: negative),
          BorderRadius.only(bottomLeft: negative),
          BorderRadius.only(bottomRight: negative),
          BorderRadius.only(topLeft: Radius.elliptical(0, -1)),
        ]) {
          expect(
            await buildError(
              tester,
              style: CalendarStyle(borderRadius: borderRadius),
            ),
            argumentErrorWith(
              'style.borderRadius',
              'Must be finite and not negative',
              borderRadius,
            ),
          );
        }
      });

      testWidgets('rejects a todayBorderRadius with an infinite radius', (
        tester,
      ) async {
        for (final todayBorderRadius in const [
          BorderRadius.only(topLeft: Radius.elliptical(double.infinity, 0)),
          BorderRadius.only(topLeft: Radius.elliptical(0, double.infinity)),
        ]) {
          expect(
            await buildError(
              tester,
              style: CalendarStyle(todayBorderRadius: todayBorderRadius),
            ),
            argumentErrorWith(
              'style.todayBorderRadius',
              'Must be finite and not negative',
              todayBorderRadius,
            ),
          );
        }
      });

      Matcher mustBeFinite(String name) {
        return rangeErrorWith(name, double.infinity, message: 'Must be finite');
      }

      testWidgets('rejects an infinite gridLineWidth', (tester) async {
        expect(
          await buildError(
            tester,
            style: const CalendarStyle(gridLineWidth: double.infinity),
          ),
          mustBeFinite('style.gridLineWidth'),
        );
      });

      testWidgets('rejects an infinite weekdayHeaderHeight', (tester) async {
        expect(
          await buildError(
            tester,
            style: const CalendarStyle(weekdayHeaderHeight: double.infinity),
          ),
          mustBeFinite('style.weekdayHeaderHeight'),
        );
      });

      testWidgets('rejects an infinite todayBorderWidth', (tester) async {
        expect(
          await buildError(
            tester,
            style: const CalendarStyle(todayBorderWidth: double.infinity),
          ),
          mustBeFinite('style.todayBorderWidth'),
        );
      });

      testWidgets("rejects the book layout's cover", (tester) async {
        for (final backTurn in PageTurnBackTurn.values) {
          final layout = PageTurnLayout.book(cover: true, backTurn: backTurn);
          await tester.pumpWidget(app(page(calendar(layout: layout))));

          expect(
            tester.takeException(),
            argumentErrorWith(
              'layout',
              "Must not set the book's cover: a calendar's cover is its own "
                  'sheet',
              layout,
            ),
          );
        }
      });

      testWidgets('rejects a negative preloadMonths', (tester) async {
        await tester.pumpWidget(app(page(calendar(preloadMonths: -1))));

        expect(
          tester.takeException(),
          rangeErrorWith('preloadMonths', -1, start: 0),
        );
      });

      testWidgets('rejects a pageTurnDrag setting out of its range, naming '
          'it', (tester) async {
        expect(
          await buildError(
            tester,
            style: const CalendarStyle(
              pageTurnDrag: PageTurnDrag(freeEdgeGrip: 1.5),
            ),
          ),
          isA<ArgumentError>().having(
            (error) => error.name,
            'name',
            'freeEdgeGrip',
          ),
        );
      });

      testWidgets('an invalid pageTurnDrag does not strand a navigation', (
        tester,
      ) async {
        final animated = createController(animationsEnabled: true);
        const invalid = CalendarStyle(
          pageTurnDrag: PageTurnDrag(maxSpeedUp: 0.5),
        );

        await tester.pumpWidget(
          app(page(calendar(calendarController: animated, style: invalid))),
        );
        expect(tester.takeException(), isA<ArgumentError>());

        animated.goToMonth(DateTime(2024, 7, 1));
        // The view, whose build throws, cannot turn: once the calendar has
        // been drawn, it shows the month at once, and reports after a frame.
        await tester.pump();
        expect(tester.takeException(), isA<ArgumentError>());
        await tester.pump();
        expect(tester.takeException(), isA<ArgumentError>());
        expect(animated.isNavigating, isFalse);

        await tester.pumpWidget(
          app(page(calendar(calendarController: animated))),
        );
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('7-1')), findsOneWidget);
      });

      testWidgets('an invalid input does not strand a navigation', (
        tester,
      ) async {
        final animated = createController(animationsEnabled: true);

        await tester.pumpWidget(
          app(page(calendar(calendarController: animated, firstDayOfWeek: 8))),
        );

        expect(tester.takeException(), isA<RangeError>());

        animated.goToMonth(DateTime(2024, 7, 1));
        await tester.pump();

        expect(tester.takeException(), isA<RangeError>());
        expect(animated.isNavigating, isFalse);

        await tester.pump();

        expect(tester.takeException(), isA<RangeError>());
        expect(animated.isNavigating, isFalse);
      });
    });
  });
}

/// Counts the on-screen reports its calendars make.
class _CountingController extends CalendarController {
  _CountingController({super.initialMonth, super.clock});

  int onScreenReports = 0;

  @override
  void calendarOnScreen() {
    onScreenReports++;
    super.calendarOnScreen();
  }
}
