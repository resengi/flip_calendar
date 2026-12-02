import 'package:flip_calendar/flip_calendar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CalendarTurnStartDetails', () {
    final details = CalendarTurnStartDetails(
      from: DateTime(2024, 6),
      to: DateTime(2024, 7),
      cause: PageTurnCause.drag,
    );

    test('equals details with the same fields, with the same hash', () {
      final same = CalendarTurnStartDetails(
        from: DateTime(2024, 6),
        to: DateTime(2024, 7),
        cause: PageTurnCause.drag,
      );

      expect(details, equals(same));
      expect(details.hashCode, same.hashCode);
    });

    test('differs from details that differ in any field', () {
      for (final other in [
        CalendarTurnStartDetails(
          from: null,
          to: DateTime(2024, 7),
          cause: PageTurnCause.drag,
        ),
        CalendarTurnStartDetails(
          from: DateTime(2024, 6),
          to: DateTime(2024, 5),
          cause: PageTurnCause.drag,
        ),
        CalendarTurnStartDetails(
          from: DateTime(2024, 6),
          to: DateTime(2024, 7),
          cause: PageTurnCause.controller,
        ),
      ]) {
        expect(details, isNot(equals(other)));
      }
    });

    test('names its fields', () {
      expect(
        details.toString(),
        'CalendarTurnStartDetails(from: ${DateTime(2024, 6)}, '
        'to: ${DateTime(2024, 7)}, cause: drag)',
      );
    });
  });

  group('CalendarTurnEndDetails', () {
    final details = CalendarTurnEndDetails(
      month: DateTime(2024, 7),
      completed: true,
    );

    test('equals details with the same fields, with the same hash', () {
      final same = CalendarTurnEndDetails(
        month: DateTime(2024, 7),
        completed: true,
      );

      expect(details, equals(same));
      expect(details.hashCode, same.hashCode);
    });

    test('differs from details that differ in any field', () {
      for (final other in [
        const CalendarTurnEndDetails(month: null, completed: true),
        CalendarTurnEndDetails(month: DateTime(2024, 7), completed: false),
      ]) {
        expect(details, isNot(equals(other)));
      }
    });

    test('names its fields', () {
      expect(
        details.toString(),
        'CalendarTurnEndDetails(month: ${DateTime(2024, 7)}, completed: true)',
      );
    });
  });
}
