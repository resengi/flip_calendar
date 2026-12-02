# Flip Calendar

A customizable Flutter month calendar widget with realistic page-turn animations and swipe gesture navigation, powered by [page_turn_animation](https://pub.dev/packages/page_turn_animation).

[![pub package](https://img.shields.io/pub/v/flip_calendar.svg)](https://pub.dev/packages/flip_calendar)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![Publisher](https://img.shields.io/pub/publisher/flip_calendar.svg)](https://pub.dev/publishers/resengi.io)

<table>
  <tr>
    <td><img src="https://raw.githubusercontent.com/resengi/flip_calendar/main/assets/top_edge.webp" width="200" alt="Bound at the top: the previous-month arrow turns the page back, then a swipe up turns it on again"></td>
    <td><img src="https://raw.githubusercontent.com/resengi/flip_calendar/main/assets/bottom_edge.webp" width="200" alt="Bound at the bottom: the previous-month arrow turns the page back, then a swipe down turns it on again"></td>
    <td><img src="https://raw.githubusercontent.com/resengi/flip_calendar/main/assets/left_edge.webp" width="200" alt="Bound at the left: the previous-month arrow turns the page back, then a swipe left turns it on again"></td>
    <td><img src="https://raw.githubusercontent.com/resengi/flip_calendar/main/assets/right_edge.webp" width="200" alt="Bound at the right: the previous-month arrow turns the page back, then a swipe right turns it on again"></td>
  </tr>
  <tr>
    <td align="center">Top</td>
    <td align="center">Bottom</td>
    <td align="center">Left</td>
    <td align="center">Right</td>
  </tr>
</table>

<table>
  <tr>
    <td><img src="https://raw.githubusercontent.com/resengi/flip_calendar/main/assets/swiping.webp" width="200" alt="A page held near its middle leans toward the pull and follows the finger back and forth, then lands on the next month; a swipe past the last allowed month lifts the page a little and turns back"></td>
    <td><img src="https://raw.githubusercontent.com/resengi/flip_calendar/main/assets/cover.webp" width="200" alt="The wall calendar: the cover swiped up over the spine onto January, then the picture above January swiped back down, closing it"></td>
    <td><img src="https://raw.githubusercontent.com/resengi/flip_calendar/main/assets/months.webp" width="200" alt="The wall calendar: January swiped up to February, the next-month arrow to March, then the picture swiped back down to February"></td>
  </tr>
  <tr>
    <td align="center">Swiping</td>
    <td align="center">The cover</td>
    <td align="center">The months</td>
  </tr>
</table>

**[Try the live demo](https://www.resengi.io/flip_calendar/)** to turn the pages yourself, in your browser.

## Features

- Realistic 3D page curl effect when navigating between months, from `page_turn_animation`'s `PageTurnView`
- Swipe gesture navigation with flick detection: a swipe holds the paper where the finger grips it and leans the page toward a pull at a slant; optionally, a swipe gripped near the free edge holds the free edge (`freeEdgeGrip`)
- Every month is a sheet with a back: plain paper, or content of your own
- One month at a time, or an open book where each month faces the back of the month before, like a wall calendar's picture
- A cover before the first month, opened and closed by a swipe or from code
- Callbacks as each page turn starts and ends, with what started it
- Neighbouring months kept built, out of sight, so a turn starts with their content ready
- Screen reader scroll actions turn the months, and less motion is respected
- Fully customizable day cell rendering via builder
- Programmatic navigation with `CalendarController`, with a busy signal and futures to wait on
- Date constraints (min/max): fixed dates, or dates relative to today
- A host clock for "today", so the calendar follows the day while the app is open
- Several calendars on one controller
- Configurable bound edge (top, bottom, left, right)
- Sequential or direct-jump multi-month animation modes
- Built-in light and dark theme presets
- A callback for swipes that cannot navigate, for haptics or other feedback
- Works with any first day of week (Monday, Sunday, etc.)

## Requirements

Flutter 3.41.0 or later.

## Installation

Add the package to your `pubspec.yaml`:

```yaml
dependencies:
  flip_calendar: ^0.3.0
```

Then run:

```bash
flutter pub get
```

`flip_calendar` exports `PageTurnEdge`, `PageTurnLayout`, `PageTurnBackTurn`, `PageTurnStyle`, `PageTurnDrag` and `PageTurnCause` from `page_turn_animation`, so `package:flip_calendar/flip_calendar.dart` is the only import you need.

## Quick Start

```dart
import 'package:flip_calendar/flip_calendar.dart';
import 'package:flutter/widgets.dart';

class MyCalendar extends StatefulWidget {
  const MyCalendar({super.key});

  @override
  State<MyCalendar> createState() => _MyCalendarState();
}

class _MyCalendarState extends State<MyCalendar> {
  final _controller = CalendarController();
  DateTime? _selectedDate;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FlipCalendar(
      controller: _controller,
      selectedDate: _selectedDate,
      onDayTap: (date) => setState(() => _selectedDate = date),
      dayBuilder: (context, data) {
        return Center(
          child: Text(
            data.date.day.toString(),
            style: TextStyle(
              color: data.isCurrentMonth
                  ? const Color(0xFF000000)
                  : const Color(0xFFBDBDBD),
              fontWeight: data.isToday ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        );
      },
    );
  }
}
```

The calendar fills the space it is given, which must be bounded in both directions (see [Sizing](#sizing)).

## Usage Guide

### CalendarController

The `CalendarController` holds everything the calendar's navigation depends on: the month the calendar is on, today, the allowed range, the animation settings, and whether a navigation is in progress. Create it once, pass it to `FlipCalendar`, and dispose it when you are done:

```dart
final controller = CalendarController(
  // initialMonth defaults to today's month, which must have an allowed day.
  minDate: DateConstraint.relative(years: -1),
  maxDate: DateConstraint.today(),
  animationsEnabled: true,
  maxAnimatedMonthJump: 6,
  multiMonthAnimationMode: MultiMonthAnimationMode.sequential,
);

controller.addListener(() {
  debugPrint('${controller.currentMonth} ${controller.isNavigating}');
});

// Programmatic navigation
controller.previousMonth();
controller.nextMonth();
controller.goToMonth(DateTime(2025, 12, 1));
controller.goToToday();
controller.goToYearMonth(2026, 3);
```

**One navigation at a time.** While a calendar plays a navigation, `isNavigating` is true and every other request is ignored: nothing changes and nothing is notified. In the snippet above, with a calendar using the controller, `previousMonth()` starts the navigation and the following requests are ignored while it remains busy. To make several moves, wait for each to end with `whenAtRest()`:

```dart
controller.previousMonth();
await controller.whenAtRest();
controller.goToToday();
await controller.whenAtRest();
```

`whenAtRest()` completes at once when no navigation is in progress. A swipe is a navigation too: `isNavigating` turns on when a drag begins, and a request made during the drag is ignored.

**Where a request lands.** `currentMonth` is the month the controller is on, as the first local day of that month. An accepted request sets it at once, so it can be read right after the call. A swipe sets it only once it has landed; until then it is the month the swipe started from. A request for a month with no allowed day lands on the allowed month nearest the target, among the allowed months in the request's direction; if there is none, or it would land on the current month, nothing happens. With no calendar using the controller, an accepted request still changes the month, and the controller never becomes busy.

**Notifications.** Listeners are notified when `currentMonth`, the bounds, the animation settings or `isNavigating` change, and, with a clock, when the day of `today` changes; setting a value to what it already is notifies nothing. A change made while Flutter builds, lays out or paints a frame is announced after that frame.

**Flutter's binding.** Calls that notify listeners need Flutter's binding, which an app has once `runApp` (or `WidgetsFlutterBinding.ensureInitialized()`) has run. In a plain `test()`, call `TestWidgetsFlutterBinding.ensureInitialized()` first.

**Disposing.** After `dispose()`, `whenAtRest()` and `whenShown()` complete at once, and so do the calls already waiting on them: check that your widget is still mounted before you use the controller after an `await`. A call that notifies listeners after `dispose()` raises `ChangeNotifier`'s debug assertion.

**A cover.** A controller made with `hasCover: true` has a cover before its months, and `startOnCover: true` starts it on the cover. See [A Cover](#a-cover).

### Several Calendars on One Controller

Any number of calendars can use one controller, and a calendar can switch to another controller at any time; it then moves to the new controller's month at once. Every calendar plays each navigation, and `isNavigating` stays on until all of them have shown the result. A calendar that is removed stops counting. When one calendar is swiped to a new month, the others turn to it after the swipe's page turn. Calendars on one controller share its animation settings, but can differ in style, `boundEdge`, `layout` and `gesturesEnabled`.

### Day Builder

A month's page is built while it is shown, while a turn shows it, and while it is within `preloadMonths` (1 by default) of the month shown, out of sight: so the months next to the one shown are built ahead of a turn to them. Its day cells keep their state for as long as it stays built, subject to Flutter's ordinary widget type and key rules; a month that is no longer needed is disposed, and returning to it builds a fresh page. Out of sight, a page's animations are paused and it takes no touches or focus. Dates shared by neighbouring grids are built more than once.

To avoid attaching the same `GlobalKey` on two pages, attach it only to the cell whose `data.isCurrentMonth` is true. This also applies to a key on the selected cell used to anchor a popup: `data.isSelected` alone does not identify one page. Keys must still be unique throughout the widget tree, including across separate calendars.

The turning page is drawn from a picture of it, taken when the turn is first drawn, so later updates to the page do not show on it until the turn ends. A month within `preloadMonths` is pictured with the content it has by then; with `preloadMonths: 0` a month is built only when shown or turned to, and is pictured as it first paints. To include asynchronous data in the turning page, load the months returned by `monthsOnWayTo` before navigating.

A screen reader reads each weekday and day of the month shown on its own.

```dart
return MyDayCell(
  key: data.isCurrentMonth && data.isSelected
      ? selectedCellKey
      : null,
  data: data,
);
```

Here `selectedCellKey` belongs to this calendar. Ordinary Flutter uniqueness requirements also apply to the consumer's other widgets.

The `dayBuilder` callback receives a `CalendarDayData` object with everything you need to render each cell:

```dart
FlipCalendar(
  controller: controller,
  dayBuilder: (context, data) {
    // data.date                the date this cell represents
    // data.isCurrentMonth      false for days of the adjacent months
    // data.isToday             whether this date is the controller's today
    // data.isSelected          whether this date is selectedDate's day
    // data.isFutureDate        whether this date is after today
    // data.isEnabled           whether this date is within the bounds
    // data.row / data.column   the cell's place in the grid (0-based)

    return Center(
      child: Text(
        data.date.day.toString(),
        style: TextStyle(
          color: data.isEnabled ? Colors.black : Colors.grey,
        ),
      ),
    );
  },
)
```

A page shows whole weeks: 4 to 6 rows of 7 days, starting with days of the previous month and ending with days of the next. `onDayTap` is called with the date of any enabled day that is tapped, including days of the adjacent months; disabled days do not respond to taps.

### Date Constraints

The allowed range is set on the controller, when it is created or later with `setBounds`, using `DateConstraint`:

```dart
// Fixed dates
final controller = CalendarController(
  minDate: DateConstraint.fixed(DateTime(2020, 1, 1)),
  maxDate: DateConstraint.fixed(DateTime(2030, 12, 31)),
);

// Up to today
controller.setBounds(null, DateConstraint.today());

// Relative: 2 years back, 1 year ahead
controller.setBounds(
  DateConstraint.relative(years: -2),
  DateConstraint.relative(years: 1),
);

// No bounds
controller.setBounds(null, null);
```

- A constraint holds a rule, not a date. The controller resolves it against its `today` whenever it needs the date, so `today()` and `relative(...)` move with the day.
- `relative` adds years and months first, keeping today's day of the month but capping it at the last day of the resulting month, then adds days: from January 31, `months: 1` gives the last day of February, and `months: 1, days: 1` gives March 1.
- `fixed` keeps only the date's calendar day.
- Both bounds are inclusive. Days outside them are disabled. An accepted navigation chooses a destination with an allowed day at acceptance; a sequential animation can display disabled intermediate months.
- `setBounds` replaces both bounds and notifies only if a bound changed. Constraints compare by their rule: `DateConstraint.today()` equals `DateConstraint.relative()`, but `relative(years: 1)` does not equal `relative(months: 12)`.
- A month that loses its allowed days while it is shown (because the bounds or today changed) stays shown, with its days disabled. The bounds and today never move the controller.
- Bounds that cross later, as today moves, are not an error: no month is allowed, and every request moves nothing, `goToCover()` included.

To ask about the range, use `isDateAllowed(date)`, `canGoTo(month)` (the month supports a complete grid and has an allowed day), `firstAllowedMonth` and `lastAllowedMonth`.

Displayed months run from May -271821 through August 275760. These complete months leave room for every first-day-of-week layout within [Dart's DateTime range](https://api.dart.dev/dart-core/DateTime-class.html). `canGoTo` returns false outside that display range; navigation requests use the same nearest-allowed-month rule. Constraints resolve representable individual days, including days in the partial endpoint months.

`firstAllowedMonth` and `lastAllowedMonth` return the first local date of each explicit bound's month, or null for an open side. When bounds cross, the getters retain the bound months even though no month is allowed. A getter throws if that first local date is outside DateTime's range.

### Today and the Clock

`controller.today` is today's date, which marks `isToday` and `isFutureDate` and resolves the bounds. By default it is read from the device clock when needed, and the calendar shows a new day only when something rebuilds it. To have the calendar follow the day while the app is open, give the controller a clock:

```dart
final clock = ValueNotifier<DateTime>(DateTime.now());
// Update it from your own timer, for example once a minute:
// clock.value = DateTime.now();

final controller = CalendarController(clock: clock);
```

`today` is then the calendar day of the clock's value, and listeners are notified when that day changes; a tick on the same day notifies nothing. The clock is fixed for the controller's life and must outlive it: to change what drives the calendar, change the clock's value rather than the clock. A change of today never moves the month.

### Calendars That Aren't on Screen

A calendar is on screen when it is painted with its animations running. A request that finds a calendar not on screen (on a hidden tab, under another route, or with its animations paused by a `TickerMode`), or with no size, changes its month at once, without a page turn; when it is shown again, it is already on the new month. A page turn whose animations pause partway waits, with `isNavigating` still on, and finishes once they resume.

To have a calendar that may be hidden turn its pages once it is shown, for example after a notification tap switches to its tab, wait for `whenShown()` before asking which months it will show and navigating:

```dart
await controller.whenShown();
final pages = controller.monthsOnWayTo(september);
await loadMonths(pages); // your own data loading
controller.goToMonth(september);
await controller.whenAtRest();
```

- `whenShown()` completes once a calendar using the controller is on screen. If none uses it yet, it waits for one.
- `monthsOnWayTo(month)` lists the months a navigation to `month` would show, in order, ending with the month it would land on. It is empty if nothing would move, including while a navigation is in progress. It answers as if the calendar is on screen; a calendar that is not on screen shows only the last month. The answer is exact for a request made right after asking.

### Choosing the Bound Edge

The `boundEdge` parameter controls which edge the page curls over, and determines whether swipe gestures are vertical or horizontal. A swipe toward the bound edge goes to the next month, and a swipe away from it to the previous month. The first row of clips at the top shows each edge, turned by the previous-month arrow and by a swipe:

```dart
// Top-bound (default): swipe up/down to navigate
FlipCalendar(
  controller: controller,
  boundEdge: PageTurnEdge.top,
  dayBuilder: dayBuilder,
)

// Right-bound: swipe left/right
FlipCalendar(
  controller: controller,
  boundEdge: PageTurnEdge.right,
  dayBuilder: dayBuilder,
)
```

| Edge | Gesture | Next month | Use Case |
|------|---------|------------|----------|
| `top` | Vertical | Swipe up | Top-bound notepad, wall calendar (default) |
| `bottom` | Vertical | Swipe down | Bottom-bound pad |
| `left` | Horizontal | Swipe left | Left-to-right book, standard Western reading |
| `right` | Horizontal | Swipe right | Right-to-left book, manga |

In the [example app](example/lib/main.dart), the switch under the calendar sets its bound edge.

Changing `boundEdge` or `layout` while a page turns ends the turn at once: a swipe without moving, and a navigation on the controller's month.

### Swipes

A swipe is `page_turn_animation`'s drag, set by `CalendarStyle.pageTurnDrag`, a `PageTurnDrag`. The Swiping clip at the top shows a held page leaning toward the pull and following the finger, and a swipe past the last allowed month turning back:

- A swipe goes the way [Choosing the Bound Edge](#choosing-the-bound-edge) describes. A swipe across the axis goes to the next month, where no widget that scrolls that way claims it first. A swipe follows the finger that started it; other fingers go to the widgets around the calendar.
- How the page follows the finger, how far it leans toward a pull at a slant, where it holds the free edge, and whether it turns on or falls back when let go are `PageTurnDrag`'s settings: see [its documentation](https://pub.dev/documentation/page_turn_animation/latest/page_turn_animation/PageTurnDrag-class.html). A swipe that does not turn on falls back, and the month does not change. A cancelled pointer, the calendar collapsing to no size, a change of `boundEdge` or `layout`, or turning `gesturesEnabled` off ends a swipe the same way.
- A swipe turns one month. A swipe toward a month outside the bounds cannot land: it turns the page no further than `restrictedNextTurn` of the turn toward the next month (15% by default) and `restrictedPreviousTurn` toward the previous (3%), and falls back on release, however far or fast it is pulled; `onNavigationRestricted` is called once when it starts. A swipe back to a cover is restricted the same way while no month is allowed. With a restricted turn of 0, the calendar does not take such a swipe at all: it is left to the widgets around the calendar, and `onNavigationRestricted` is not called. To move further than the next month, as from a month the bounds left behind, use the controller.
- A swipe toward a month past the dates a calendar can show is not taken, and does not call `onNavigationRestricted`.
- While a navigation is in progress, the calendar takes no swipe: a drag goes to the widgets around it, such as an enclosing `PageView`. A page gripped as it falls back starts a swipe of its own.
- If the swipe's month becomes forbidden before the swipe lands, the calendar returns to the controller's month.
- Swipes work with animations off: the page follows the finger, and lands or falls back at once when let go.
- A screen reader is offered scroll actions that turn to the next and previous months, where a swipe could land on them.

```dart
FlipCalendar(
  controller: controller,
  style: CalendarStyle(
    // The calendar's drag, holding the free edge within the outer 30% of
    // the page.
    pageTurnDrag: CalendarStyle.defaultPageTurnDrag.copyWith(
      freeEdgeGrip: 0.3,
    ),
  ),
  dayBuilder: dayBuilder,
)
```

The calendar's default drag, `CalendarStyle.defaultPageTurnDrag`, leans a held page at most 30°. Start from it with `copyWith`, as above, to change other settings and keep that lean: a `PageTurnDrag` made from scratch leans the page further.

`onNavigationRestricted` is where feedback for a swipe that cannot land goes, such as a haptic:

```dart
FlipCalendar(
  controller: controller,
  onNavigationRestricted: HapticFeedback.heavyImpact,
  dayBuilder: dayBuilder,
)
```

(`HapticFeedback` comes from `package:flutter/services.dart`.)

### Page Backs

Every month is a sheet of paper, with the month's grid on its front. Its back is plain paper, in `pageTurnStyle.backgroundColor` (white by default), unless `backBuilder` builds one, given the first day of the month:

```dart
FlipCalendar(
  controller: controller,
  backBuilder: (context, month) => Image(
    image: AssetImage('assets/backs/${month.month}.png'),
    fit: BoxFit.fill,
  ),
  dayBuilder: dayBuilder,
)
```

- One month at a time, a month's back is seen while its sheet turns: the month turned away from on a turn to a later month, and the month turned back to on a turn to an earlier one. A navigation that turns several months in one turn (`directJump`) turns them together, showing the back of the last.
- A back is any widget: a picture, notes, or a button. It is a live widget while shown at rest, and pictured as the front is while its sheet turns. `precacheImage` loads an image back ahead of the first turn.
- Return null for a month to keep its back plain.

### The Book Layout

`layout: PageTurnLayout.book()` lays the months out as an open book, or a wall calendar: a turned sheet lies back up across the bound edge, so each month's grid faces the back of the month before. Bound at the top, the back of last month's sheet hangs above this month's grid, as the picture does on a wall calendar; the Months clip at the top shows it:

```dart
FlipCalendar(
  controller: controller,
  boundEdge: PageTurnEdge.top,
  layout: const PageTurnLayout.book(),
  backBuilder: (context, month) => MonthPicture(month),
  dayBuilder: dayBuilder,
)
```

- The bound edge is the spine, through the middle of the calendar, and each side is given half of it.
- A swipe on the month's grid turns it over the spine to the next month; a swipe on the facing back turns back to the month before. The controller turns the months as it does one at a time.
- `PageTurnLayout.book(backTurn: PageTurnBackTurn.turnedOver)` draws a turn back from the controller as the facing page lifted and turned over, as a swipe back turns it; by default it is the forward turn played backward. A calendar's cover is a sheet of its own ([A Cover](#a-cover)): setting the layout's own `cover` throws an `ArgumentError`.
- The layout can change on a live calendar, for instance when the screen is turned: it goes on showing the controller's month, and a turn in progress ends at once.

### A Cover

Like a wall calendar, a calendar can have a cover: one more sheet before its first month. Its front is what the calendar shows while closed, and its back, once the cover is turned, faces the first month in the book layout, as the picture above January does. The cover's state is the controller's, so every calendar on it and a header that listens to it agree; its two sides are the calendar's:

```dart
final controller = CalendarController(
  minDate: DateConstraint.fixed(DateTime(2027, 1, 1)),
  maxDate: DateConstraint.fixed(DateTime(2027, 12, 31)),
  hasCover: true,
  startOnCover: true,
);

FlipCalendar(
  controller: controller,
  layout: const PageTurnLayout.book(),
  cover: CalendarCover(
    front: (context) => const CoverArt(),
    back: (context) => const JanuaryPicture(),
  ),
  backBuilder: (context, month) => MonthPicture(month),
  dayBuilder: dayBuilder,
)
```

- Without `startOnCover`, the controller starts on `initialMonth`, or today's month, which must have an allowed day: for a calendar of a year to come, start on the cover or give `initialMonth`.
- The cover comes just before the first allowed month, the month of `minDate`. Without a lower bound, that is the first month a calendar can show, so give a cover a `minDate`. A month the bounds leave behind, before the first allowed month, stays shown with its days disabled, and the cover then comes just before it.
- `controller.isOnCover` says whether the controller is on its cover, and listeners are notified when it changes. Only a navigation changes it. On the cover, `currentMonth` is the first allowed month, which the cover opens onto.
- A request from the cover opens it and turns to its month: `nextMonth()` to the first allowed month, `goToMonth`, `goToToday` and `goToYearMonth` to theirs. `goToCover()` from any month, and `previousMonth()` or a swipe back from a month with no allowed month before it, turn back to the cover; a swipe forward on the cover opens it. These are navigations like any other: `isNavigating` is on while they play, and `whenAtRest()` waits for them. While no month is allowed, nothing turns to the cover.
- `goToCover()` turns back through each month on the way for `sequential` (the cover counting as one turn, within `maxAnimatedMonthJump`), and in one turn for `directJump`.
- In the book layout the cover's front stands alone, on the side a month's grid takes, with nothing facing it. One month at a time, it fills the calendar, and its back is seen while it turns.
- Without `FlipCalendar.cover`, a controller's cover is plain paper on both sides. A `cover` given to a calendar whose controller has none throws an `ArgumentError`.

The Cover and Months clips at the top are the [example app](example/lib/main.dart)'s wall calendar, for the current year: switch to Wall Calendar at its bottom.

### Knowing When a Page Turns

`onTurnStart` and `onTurnEnd` tell of each page turn: a swipe as the calendar takes it, each turn of an animated navigation, and a screen reader's turn. The start tells where the turn goes `from` and `to` and its `cause` (`PageTurnCause.drag`, `controller` or `screenReader`); the end tells the `month` shown and whether the turn `completed`. A month is its first day, and the cover is null:

```dart
FlipCalendar(
  controller: controller,
  onTurnStart: (details) => debugPrint(
    'Turning from ${details.from} to ${details.to} by ${details.cause.name}',
  ),
  onTurnEnd: (details) {
    if (details.completed) HapticFeedback.selectionClick();
  },
  dayBuilder: dayBuilder,
)
```

- Each turn that starts ends once while the calendar lives, and its end names the month shown once the calendar has followed it. A turn falls back where a swipe is let go short of turning, or toward a month outside the bounds (after `onNavigationRestricted`), and is cut short where the bound edge or layout changes, the calendar takes another controller, or it moves with a `GlobalKey`; its end is then not `completed`, and a turn cut short is told of once the frame is done. A calendar removed while a page turns tells of no end.
- A sequential navigation tells of each of its turns, in order; a navigation that changes the month without a page turn, as with animations off, tells of none. To follow every change of month, listen to the controller.
- A navigation, and a swipe that lands, are reported to the controller once the frame that shows their month is done, so the controller is still busy when their last turn's `onTurnEnd` is called, and a request made there is ignored: wait for `whenAtRest()` first.

### Multi-Month Animation Modes

The controller's `multiMonthAnimationMode` sets how a navigation request turns the pages when animations are enabled. It applies to every request, including one to the next or previous month:

```dart
// Sequential: one page turn per month moved (default)
controller.multiMonthAnimationMode = MultiMonthAnimationMode.sequential;
controller.maxAnimatedMonthJump = 6; // longer moves change without a turn

// Direct jump: one page turn from the current month to the target
controller.multiMonthAnimationMode = MultiMonthAnimationMode.directJump;
```

| Mode | Behavior |
|------|----------|
| `sequential` | One page turn per month moved, if the request moves at most `maxAnimatedMonthJump` months; otherwise the month changes without a page turn. With a `maxAnimatedMonthJump` of 0, even a one-month move changes without a page turn. |
| `directJump` | One page turn from the current month to the target, whatever the distance. Ignores `maxAnimatedMonthJump`. |

A programmatic navigation reads `animationDuration` when it starts and divides it equally among its page turns, rounded down to microseconds. A swipe reads it when the swipe starts, and a page let go part-way takes its share of it. Updating the duration during either operation affects the next operation. Controller animation settings are recorded when a request is accepted or a swipe starts. Where less motion is asked for, by the device's accessibility settings or by the app through `MediaQuery.disableAnimations`, page turns end at once.

### First Day of Week

```dart
// Start weeks on Monday
FlipCalendar(
  controller: controller,
  firstDayOfWeek: DateTime.monday,
  dayBuilder: dayBuilder,
)

// Start weeks on Sunday (default)
FlipCalendar(
  controller: controller,
  firstDayOfWeek: DateTime.sunday,
  dayBuilder: dayBuilder,
)
```

The weekday header row rotates to match.

### Disabling Animation and Gestures

Animations are a controller setting, and gestures a calendar setting:

```dart
// No page turns: every navigation changes the month at once, and a swipe's
// page lands or falls back at once when let go
controller.animationsEnabled = false;

// No swipes; programmatic navigation still works
FlipCalendar(
  controller: controller,
  gesturesEnabled: false,
  dayBuilder: dayBuilder,
)
```

Swipes work whether or not animations are enabled. To have no swipes when animations are off, set `gesturesEnabled` from the same setting.

## Customization

### CalendarStyle

Customize the visual appearance with `CalendarStyle`:

```dart
FlipCalendar(
  controller: controller,
  style: CalendarStyle(
    // Background
    calendarBackground: Colors.white,
    padding: const EdgeInsets.all(8),
    borderRadius: BorderRadius.circular(12),

    // Grid
    gridLineColor: Colors.grey[300]!,
    gridLineWidth: 1.0,

    // Weekday header
    weekdayHeaderBackground: Colors.grey[100]!,
    weekdayHeaderTextColor: Colors.black87,
    weekdayHeaderHeight: 40.0,
    weekdayNames: const ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'],

    // Today indicator
    todayBorderColor: Colors.blue,
    todayBorderWidth: 2.0,

    // Selection
    selectedDayBackground: Colors.blue.withValues(alpha: 0.1),

    // Animation
    animationDuration: const Duration(milliseconds: 650),
    animationCurve: Curves.decelerate,
    pageTurnStyle: const PageTurnStyle(shadowOpacity: 0.8, curlIntensity: 1.2),

    // Gestures
    pageTurnDrag: CalendarStyle.defaultPageTurnDrag.copyWith(
      freeEdgeGrip: 0.3,
    ),
  ),
  dayBuilder: dayBuilder,
)
```

### Theme Presets

```dart
// Light theme (same as the default style)
FlipCalendar(
  controller: controller,
  style: CalendarStyle.light(),
  dayBuilder: dayBuilder,
)

// Dark theme
FlipCalendar(
  controller: controller,
  style: CalendarStyle.dark(),
  dayBuilder: dayBuilder,
)
```

`CalendarStyle.dark()` is the default style with seven dark colours: `calendarBackground`, `gridLineColor`, `weekdayHeaderBackground`, `weekdayHeaderTextColor`, `todayBorderColor`, `selectedDayBackground` and `disabledDateBackground`.

### Using copyWith

`copyWith` replaces fields supplied with a non-null value. Omitted arguments and null keep the existing field, including `weekdayTextStyle`:

```dart
final customStyle = CalendarStyle.dark().copyWith(
  borderRadius: BorderRadius.circular(16),
  animationDuration: const Duration(milliseconds: 800),
  todayBorderColor: Colors.amber,
);
```

Styles compare by value: two styles with equal fields are equal.

### Style Properties

Fields with a rule are checked when a calendar builds with the style; see [Validation](#validation).

#### Background & Layout

| Property | Type | Default | Description |
|----------|------|---------|-------------|
| `calendarBackground` | `Color` | `Color(0xFFFFFFFF)` | Background of each page, behind the weekday header and the grid |
| `padding` | `EdgeInsets` | `EdgeInsets.zero` | Padding inside the background, around the header and the grid. Every side finite and not negative |
| `borderRadius` | `BorderRadius` | `BorderRadius.zero` | Rounds the page's corners by clipping it. Every radius finite and not negative |

#### Grid

| Property | Type | Default | Description |
|----------|------|---------|-------------|
| `gridLineColor` | `Color` | `Color(0xFFE0E0E0)` | Color of the grid lines and the weekday header's lines |
| `gridLineWidth` | `double` | `1.0` | Width of those lines; 0 draws no line. Finite and not negative |

Every day cell has the same size.

#### Weekday Header

| Property | Type | Default | Description |
|----------|------|---------|-------------|
| `weekdayHeaderBackground` | `Color` | `Color(0xFFF5F5F5)` | Background of the header row |
| `weekdayHeaderTextColor` | `Color` | `Color(0xDD000000)` | Text color of the names in the default text style |
| `weekdayHeaderHeight` | `double` | `40.0` | Height of the header row, limited by the available height inside padding. Finite and not negative |
| `weekdayTextStyle` | `TextStyle?` | `null` | Text style of the names. When set, it replaces the whole default style (weight 500, size 14, `weekdayHeaderTextColor`) |
| `weekdayNames` | `List<String>` | `['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']` | Weekday names starting from Sunday, rotated to `firstDayOfWeek`. Exactly 7 names |

#### Today Indicator

| Property | Type | Default | Description |
|----------|------|---------|-------------|
| `todayBorderColor` | `Color` | `Color(0xFF2196F3)` | Border color for today's cell |
| `todayBorderWidth` | `double` | `2.0` | Border width for today's cell; 0 draws no border. Finite and not negative |
| `todayBorderRadius` | `BorderRadius` | `BorderRadius.all(Radius.circular(4))` | Border radius for today's cell. Every radius finite and not negative |
| `todayMargin` | `EdgeInsets` | `EdgeInsets.all(2)` | Margin around today's cell content. Every side finite and not negative |

#### Selection & Disabled

| Property | Type | Default | Description |
|----------|------|---------|-------------|
| `selectedDayBackground` | `Color` | `Color(0x1A2196F3)` | Background for the selected day. A selected day that is disabled gets `disabledDateBackground` instead |
| `disabledDateBackground` | `Color` | `Color(0x1A9E9E9E)` | Background for disabled days |

#### Animation

| Property | Type | Default | Description |
|----------|------|---------|-------------|
| `animationDuration` | `Duration` | `Duration(milliseconds: 650)` | Duration of a page turn. A navigation that turns several pages divides it equally among them, and a page let go part-way takes its share. Not negative |
| `animationCurve` | `Curve` | `Curves.decelerate` | Curve of the part of a page turn that runs by itself: each turn of a navigation, and a swipe's turn after release. While a swipe is dragged, the drag sets the turn (see [Swipes](#swipes)) |
| `pageTurnStyle` | `PageTurnStyle` | `PageTurnStyle()` | Style for the page curl effect: the plain back's colour, the curl and the shadows. Checked by `page_turn_animation` |

#### Gestures

| Property | Type | Default | Description |
|----------|------|---------|-------------|
| `pageTurnDrag` | `PageTurnDrag` | `CalendarStyle.defaultPageTurnDrag`: `PageTurnDrag(maxLeanAngle: 30)` | How a swipe turns the page (see [Swipes](#swipes)). Documented and checked by `page_turn_animation` |
| `restrictedNextTurn` | `double` | `0.15` | How far a swipe toward a next month outside the bounds turns the page before it turns back, as a share of the turn. 0: the swipe is not taken. At least 0 and less than 1 |
| `restrictedPreviousTurn` | `double` | `0.03` | How far a swipe toward a previous month outside the bounds turns the page before it turns back, as a share of the turn. One month at a time, that turn brings the earlier page in from past the bound edge. 0: the swipe is not taken. At least 0 and less than 1 |

## Validation

Invalid values throw in all builds, with an error that names the value:

| Value | Checked | Rule | Error |
|-------|---------|------|-------|
| `initialMonth` | `CalendarController()` | The month supports a complete grid and has an allowed day | `ArgumentError` |
| `minDate`, `maxDate` | `CalendarController()`, `setBounds` | `minDate` is not after `maxDate` today, and both resolve to dates `DateTime` supports | `ArgumentError` |
| `maxAnimatedMonthJump` | `CalendarController()`, setter | Not negative | `RangeError` |
| `goToYearMonth(year, month)` | Call | `month` from 1 to 12, and a month `DateTime` supports | `RangeError` |
| `startOnCover` | `CalendarController()` | With `hasCover`, and no `initialMonth`: the error names `startOnCover` without `hasCover`, and `initialMonth` with one | `ArgumentError` |
| `goToCover()` | Call | A controller with `hasCover` | `StateError` |
| `cover` | `FlipCalendar` build | A controller with `hasCover` | `ArgumentError` |
| `firstDayOfWeek` | `FlipCalendar` build, `MonthGrid.forMonth` | From `DateTime.monday` (1) to `DateTime.sunday` (7) | `RangeError` |
| `preloadMonths` | `FlipCalendar` build | Not negative | `RangeError` |
| `layout` | `FlipCalendar` build | Not the book layout with its own `cover` | `ArgumentError` |
| The style fields with a rule (see [Style Properties](#style-properties)) | `FlipCalendar` build | As listed | `ArgumentError` (`RangeError` for numbers) |
| `pageTurnStyle`, `pageTurnDrag` | `FlipCalendar` build, by `page_turn_animation` | As `page_turn_animation` lists them | `ArgumentError` naming the setting, such as `freeEdgeGrip` |

The calendar checks its inputs every time it builds, so a value that becomes invalid is caught when it changes; a swipe in progress then turns back without moving, and a navigation in progress ends on its month.

A page that cannot be pictured for a page turn, such as one that holds a platform view on iOS or the web, has the failure reported through `FlutterError.reportError`, and the turn runs undrawn.

## Building a Header

The calendar renders the weekday header and the day grid; titles and navigation buttons are yours. Here's a typical pattern, with a header that rebuilds when the controller changes and disables its buttons while a navigation is in progress:

```dart
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  final _controller = CalendarController();
  DateTime? _selectedDate;

  static const _monthNames = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Custom header
        ListenableBuilder(
          listenable: _controller,
          builder: (context, _) {
            final month = _controller.currentMonth;
            final busy = _controller.isNavigating;
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  onPressed: busy ? null : _controller.previousMonth,
                  icon: const Icon(Icons.chevron_left),
                ),
                Text(
                  '${_monthNames[month.month - 1]} ${month.year}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  onPressed: busy ? null : _controller.nextMonth,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            );
          },
        ),

        // Calendar
        Expanded(
          child: FlipCalendar(
            controller: _controller,
            selectedDate: _selectedDate,
            onDayTap: (date) => setState(() => _selectedDate = date),
            dayBuilder: (context, data) {
              return Center(child: Text(data.date.day.toString()));
            },
          ),
        ),
      ],
    );
  }
}
```

An accepted request changes `currentMonth` at once, so the title updates while the pages turn. During a swipe the title keeps the starting month until the swipe lands.

## API Reference

### FlipCalendar

The calendar widget.

```dart
const FlipCalendar({
  required CalendarController controller,
  required Widget Function(BuildContext, CalendarDayData) dayBuilder,
  DateTime? selectedDate,
  void Function(DateTime)? onDayTap,
  VoidCallback? onNavigationRestricted,
  ValueChanged<CalendarTurnStartDetails>? onTurnStart,
  ValueChanged<CalendarTurnEndDetails>? onTurnEnd,
  Widget? Function(BuildContext, DateTime month)? backBuilder,
  CalendarCover? cover,
  CalendarStyle style = const CalendarStyle(),
  int firstDayOfWeek = DateTime.sunday,
  PageTurnEdge boundEdge = PageTurnEdge.top,
  PageTurnLayout layout = const PageTurnLayout.single(),
  bool gesturesEnabled = true,
  int preloadMonths = 1,
  Key? key,
})
```

### CalendarController

Navigation state manager. Extends `ChangeNotifier`.

```dart
CalendarController({
  DateTime? initialMonth,
  ValueListenable<DateTime>? clock,
  DateConstraint? minDate,
  DateConstraint? maxDate,
  bool animationsEnabled = true,
  int maxAnimatedMonthJump = 6,
  MultiMonthAnimationMode multiMonthAnimationMode =
      MultiMonthAnimationMode.sequential,
  bool hasCover = false,
  bool startOnCover = false,
})
```

| Property/Method | Description |
|----------------|-------------|
| `currentMonth` | The month the controller is on, as its first local day; an accepted request sets it at once, and a swipe sets it only once it has landed |
| `today` | Today's date, from the clock or the device clock |
| `minDate` / `maxDate` | The bounds; set with `setBounds` |
| `setBounds(min, max)` | Replaces both bounds |
| `animationsEnabled` | Whether navigations animate |
| `maxAnimatedMonthJump` | The longest move `sequential` mode animates |
| `multiMonthAnimationMode` | How a navigation turns its pages |
| `isNavigating` | Whether a navigation is in progress; requests are ignored while it is |
| `isDateAllowed(date)` | Whether the day lies within the bounds |
| `canGoTo(month)` | Whether the month has an allowed day |
| `firstAllowedMonth` / `lastAllowedMonth` | The months of the bounds today, or null for an open side |
| `monthsOnWayTo(month)` | The months a navigation to `month` would show |
| `whenAtRest()` | Completes when no navigation is in progress |
| `whenShown()` | Completes once a calendar using the controller is on screen |
| `nextMonth()` / `previousMonth()` | Navigate one month |
| `goToMonth(DateTime)` | Navigate to a month |
| `goToToday()` | Navigate to today's month |
| `goToYearMonth(int, int)` | Navigate to a month of a year |
| `hasCover` / `isOnCover` | Whether there is a cover before the months, and whether the controller is on it |
| `goToCover()` | Turn back to the cover |

### CalendarCover

The two sides of a calendar's cover: `front`, shown while closed, and `back`, facing the first month once opened in the book layout. See [A Cover](#a-cover).

### CalendarTurnStartDetails and CalendarTurnEndDetails

What `onTurnStart` and `onTurnEnd` are told: the months a turn goes `from` and `to` and its `cause`, and the `month` shown once it ends and whether it `completed`; null is the cover. See [Knowing When a Page Turns](#knowing-when-a-page-turns).

### CalendarDayData

Data object passed to the day builder. Compares by value.

| Property | Type | Description |
|----------|------|-------------|
| `date` | `DateTime` | The date this cell represents |
| `isCurrentMonth` | `bool` | Whether the date is in the page's month |
| `isToday` | `bool` | Whether the date is the controller's today |
| `isSelected` | `bool` | Whether the date is `selectedDate`'s day |
| `isFutureDate` | `bool` | Whether the date is after today |
| `isEnabled` | `bool` | Whether the date is within the bounds |
| `row` | `int` | Row index in the grid (0-based) |
| `column` | `int` | Column index in the grid (0-based) |

### DateConstraint

A date boundary: a rule that the controller resolves against its today.

| Factory | Description |
|---------|-------------|
| `DateConstraint.fixed(DateTime)` | A fixed day |
| `DateConstraint.today()` | Today; equal to `DateConstraint.relative()` |
| `DateConstraint.relative({years, months, days})` | An offset from today, with month ends capped |

`resolve(today)` returns the date a constraint stands for on a given day.

### MultiMonthAnimationMode

| Value | Description |
|-------|-------------|
| `sequential` | One page turn per month moved, up to `maxAnimatedMonthJump` months |
| `directJump` | One page turn from the current month to the target |

### CalendarStyle

Configuration class for visual styling. See [Customization](#customization) for all properties.

### MonthGrid

Utility class for computing the grid layout of a month. Useful for building custom overlays or layouts on top of the calendar.

```dart
final grid = MonthGrid.forMonth(
  DateTime(2025, 6, 1),
  firstDayOfWeek: DateTime.monday,
);

debugPrint('${grid.rows}');         // 4, 5 or 6
debugPrint('${grid.start}');        // First date shown in the grid
debugPrint('${grid.dateAt(0, 0)}'); // Date at row 0, column 0
debugPrint('${grid.totalCells}');   // rows * 7
```

`dateAt` throws a `RangeError` for a row outside 0 to `rows` − 1 or a column outside 0 to 6.

## Best Practices

### Controller Lifecycle

Always dispose the controller when the parent widget is disposed:

```dart
@override
void dispose() {
  _controller.dispose();
  super.dispose();
}
```

A clock you pass to the controller must outlive it: dispose the clock after the controller.

### Performance Tips

- Use `CalendarStyle.pageTurnStyle` to lower `segments` (e.g., 50–80) on lower-end devices
- A sequential navigation turns one page per month; for long moves, `directJump` turns one page instead. Beyond `maxAnimatedMonthJump`, `sequential` turns no page at all
- `preloadMonths` keeps the months next to the one shown built; with costly day cells, `preloadMonths: 0` builds the month shown alone, at the cost of pictures that show only what a month has as it first paints
- At rest, the calendar schedules no frames: it redraws when its inputs, its controller or its clock change

### Sizing

The calendar fills the space it is given, which must be bounded in both directions: inside a scrollable, give it a size along the scroll axis. Wrap it in a `SizedBox` or use `Expanded` to control its size:

```dart
SizedBox(
  height: 400,
  child: FlipCalendar(
    controller: controller,
    dayBuilder: (context, data) => Center(
      child: Text(data.date.day.toString()),
    ),
  ),
)
```

## License

MIT License — see [LICENSE](LICENSE) for details.

## Contributing

Contributions are welcome! Please feel free to submit issues and pull requests on [GitHub](https://github.com/resengi/flip_calendar).
