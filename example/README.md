# Flip Calendar Example

A demo app showcasing the `flip_calendar` package. It presents a fully
interactive month calendar with page-turn animations, swipe gesture navigation,
and sample event data.

## Running the Example

The example uses Flutter's Material widgets from the `material_ui` package,
which needs Flutter 3.47 or later; the `flip_calendar` package itself needs
only Flutter's widgets. Make sure you are in the example directory, then run:

```bash
flutter pub get
flutter run
```

You may need to run `flutter create .` if it is your first time launching the example.

## What It Demonstrates

- **Swipe gesture navigation**: a swipe toward the next month holds the page
  where you grip it, so the paper under your finger follows it and leans
  toward a pull at a slant; a flick changes the month quickly
- **Holding the free edge**: with `PageTurnDrag(freeEdgeGrip: 0.3)`, a swipe
  gripped within the outer 30% of the page holds its free edge, which catches
  up with your finger
- **Leaning the page**: `PageTurnDrag(maxLeanAngle: 30)` leans a held page
  toward a pull at a slant by at most 30 degrees, the calendar's default.
  It is given with `freeEdgeGrip`, because a `PageTurnDrag` made from scratch
  would lean up to 90
- **All four bound edges**: the switch under the calendar sets the edge its
  pages turn over (`boundEdge`), top, bottom, left or right; a swipe toward
  it turns to the next month, and one away from it to the previous
- **Blocked swipes**: a swipe past today's month lifts the page a little and
  turns it back, and `onNavigationRestricted` gives a haptic
- **Programmatic navigation** via `CalendarController` (prev/next buttons)
- **A wall calendar**: the switch at the bottom shows the same calendar as a
  wall calendar for this year, January to December, in the book layout:
  bound at the top, a picture hangs above each month, and the calendar starts
  closed on its cover (`hasCover`, `startOnCover`, `FlipCalendar.cover`).
  Swipe the cover up, or tap ›, to open it; ‹ on January, or a swipe back on
  it, closes it again
- **Custom day cell rendering** using `dayBuilder` with event indicator dots
- **Date constraints** using `DateConstraint.today()` on the controller to
  disable future dates
- **A host clock**: the controller reads a clock the app updates every minute,
  so today follows the day while the app is open
- **Navigation state awareness**: the header's buttons are disabled while a
  navigation is in progress, via `CalendarController.isNavigating`
- **Custom styling** via `CalendarStyle`, `PageTurnStyle` and `PageTurnDrag`
  (colors, grid lines, border radius, shadow, curl intensity, the drag)

## How It Works

The example is a single `main.dart`, with no dependencies beyond
`flip_calendar` and `material_ui`:

1. **CalendarController**: holds the month, today (from the app's clock) and
   the upper bound, and notifies listeners when the month, the day or the
   navigation state changes.
2. **CalendarHeader**: a responsive month/year display with chevron navigation.
3. **DayCell**: a custom day builder that shows the day number and up to four
   colored event dots. Days of the adjacent months are faded, disabled dates
   use a muted text color, and today is highlighted with the accent color.
4. **Segments**: the switches at the bottom, for the calendar's bound edge
   and between the calendar and the wall calendar.
5. **WallCover** and **MonthPicture**: the wall calendar's cover, with the
   year, and the picture above each month, a landscape for its season drawn
   in the example's colors. The wall calendar shares the calendar's style and
   day cells; only its pages' corners along the spine are square, so the
   picture and the month meet there.

Sample events are hard-coded on a handful of days of every month so the
calendar has visual content without needing a data layer.
