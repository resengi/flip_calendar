## 0.4.0

> Note: This release has breaking changes.

 - **BREAKING** **FEAT**: build the calendar on page_turn_animation 1.0's ([#5](https://github.com/resengi/flip_calendar/issues/5)). ([e63c602d](https://github.com/resengi/flip_calendar/commit/e63c602d1eea74608bd6a0e658fcf67700fe1a29))

    The calendar is a PageTurnView.sheets, one sheet per month: the view
    turns the pages, takes the swipe and draws the page backs. The package
    uses Flutter's widgets library alone.
    
    
    and the swipe's settings. CalendarStyle.defaultPageTurnDrag leans a held
    page at most 30 degrees; adjust it with copyWith.
    - FlipCalendar.layout: one month at a time, or an open book in which
    each month faces the back of the month before.
    - FlipCalendar.backBuilder: a widget on the back of each month's sheet.
    - A cover before the months: CalendarController.hasCover, startOnCover,
    isOnCover and goToCover(), and FlipCalendar.cover, a CalendarCover.
    - FlipCalendar.onTurnStart and onTurnEnd, with PageTurnCause.
    - FlipCalendar.preloadMonths, screen reader scroll actions, and turns
    that end at once where less motion is asked for.
    
    Breaking changes from 0.3.0:
    - page_turn_animation ^1.0.0. Its PageTurnEdge and PageTurnStyle, which
    flip_calendar exports, changed: PageTurnEdge.shadowGradientBegin and
    shadowGradientEnd are removed, and a PageTurnStyle setting out of range
    throws in release builds too.
    - CalendarStyle.flickDistanceThreshold and flickMaxDuration are replaced
    by PageTurnDrag.flickSpeed, in page lengths a second; its default, 0.1,
    is the speed the former defaults gave.
    - CalendarStyle.dragBoxFraction, dragProgressThreshold and dragCurve are
    replaced by PageTurnDrag's settings of the same names and defaults.
    - CalendarStyle.nearEdgeMaxSpeedUp is replaced by
    PageTurnDrag.maxSpeedUp.
    - A drag setting out of range throws page_turn_animation's
    ArgumentError, which names the bare setting, such as freeEdgeGrip, not
    style.<setting>.
    - FlipCalendar.pageBack, an ImageProvider, is replaced by backBuilder:
    an image back is (context, month) => Image(image: provider, fit:
    BoxFit.fill).
    - CalendarStyle.restrictedNextTurn and restrictedPreviousTurn must be
    less than 1, a turn that cannot land.
    - New defaults: a held page leans toward a pull at a slant, at most 30
    degrees, and the month on each side of the one shown is built ahead, out
    of sight (preloadMonths: 1), so dayBuilder is called for it too. For
    0.3.0's behaviour, use preloadMonths: 0 and a drag with maxLeanAngle: 0.
    - A swipe turns one month. A swipe from a month outside the bounds
    toward another outside them is restricted, rather than landing on the
    nearest allowed month.
    - A drag across the binding direction turns to the next month, where no
    widget around the calendar claims it first.
    - A swipe is not taken while a navigation is in progress, when a drag
    goes to the widgets around the calendar, toward a month past the dates a
    calendar can show, or toward a forbidden month whose restricted turn is
    0; such a swipe does not call onNavigationRestricted.
    - With animations off, a swipe's page follows the finger and lands at
    once.
    - A change of boundEdge or layout during a navigation ends it at once on
    its month.


## 0.3.0

> Note: This release has breaking changes.

 - **BREAKING** **FEAT**: Updating animation due to underlying package update ([#4](https://github.com/resengi/flip_calendar/issues/4)). ([2ddee62f](https://github.com/resengi/flip_calendar/commit/2ddee62ff272672e0e5b96dbd36020c40bb77ab7))

## 0.2.0

> Note: This release has breaking changes.

 - **BREAKING** **FEAT**: centralize calendar state and stabilize page turns ([#3](https://github.com/resengi/flip_calendar/issues/3)). ([03be944e](https://github.com/resengi/flip_calendar/commit/03be944edc86c4ecac1a347b96c922100f2cc8ad))

## 0.1.2

 - **FIX**: updating gesture driving of calendar flipping ([#2](https://github.com/resengi/flip_calendar/issues/2)). ([22cfbeb1](https://github.com/resengi/flip_calendar/commit/22cfbeb1f37bf2274132f98d35114b0724ee2e59))
 - **FEAT**: Initial open sourcing of flip calendar package ([#1](https://github.com/resengi/flip_calendar/issues/1)). ([ff57fc54](https://github.com/resengi/flip_calendar/commit/ff57fc546f7a2bafd55fc9a297f44399c68fe25d))

## 0.1.1

 - **FEAT**: Initial open sourcing of flip calendar package ([#1](https://github.com/resengi/flip_calendar/issues/1)). ([ff57fc54](https://github.com/resengi/flip_calendar/commit/ff57fc546f7a2bafd55fc9a297f44399c68fe25d))

## 0.1.0

- Initial release of `flip_calendar` — a month calendar widget with realistic page-turn animations powered by `page_turn_animation`.
- Swipe gesture navigation with flick detection, configurable thresholds, and support for all four bound edges (top, bottom, left, right).
- `CalendarController` for programmatic navigation with `isAnimating` state for coordinating external UI.
- Flexible date constraints via `DateConstraint` — supports fixed, relative, and dynamic (e.g., today) boundaries for both navigation and selection.
- Fully customizable day cell rendering through `dayBuilder` with `CalendarDayData` providing per-cell state (today, selected, enabled, current month, etc.).
- `CalendarStyle` with built-in light and dark presets, `copyWith` support, and fine-grained control over grid, header, animation, and gesture behavior.
