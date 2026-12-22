# What fills a day in the streak calendar

Issue #317. S38 says "done days filled" without saying what counts as done. Choices made while building it:

- **A day is filled when at least one lesson was finished.** The app stores lessons per day, not whether that day's goal was met, and the goal can change later.
- **With a goal of 2 or 3 lessons, a filled day may not have counted for the streak.** The streak number above the calendar stays the source for that.
- **Snowflakes go back 14 frozen days**, which is how many the streak keeps.
- **Arrows only, no swipe**, because Profile is a scrolling list.
- **At the largest text sizes the weeks scroll sideways**, because seven columns of that text are wider than the screen. The numbers keep growing instead of stopping at a smaller size.

What would change it: storing the days the goal was met, and filling only those.
