# Phase 9: manual test checklist

Do this on a real phone, in Arabic and English, in the light and the dark theme, and once with the largest text size of the phone.

## The look
- [ ] Every screen uses the calm blue-green colors. Nothing has a shadow or a gradient
- [ ] The status bar icons are dark on the pale header, and light in the dark theme
- [ ] The star pattern is only on the splash, onboarding and welcome pages
- [ ] Profile shows a thin line with circles and a diamond next to the title. It rises towards the end side, also in Arabic, and disappears when the text is very large

## Home
- [ ] Order: search, Trending, Continue, filters, "All courses", the course list
- [ ] Course rows are compact, with the picture at the start. At the largest text size the picture is above the text
- [ ] Continue opens the course you used last. It is hidden when you started nothing or finished the course
- [ ] Continue is up to date after watching a lesson
- [ ] A search or filter hides Trending, Continue and "All courses"

## Trending
You need at least 2 published courses that 3 different learners with an account started in the last 14 days. Guests and the creator do not count.
- [ ] Trending shows those courses, most learners first, at most 5
- [ ] With only one such course the row is hidden
- [ ] Each card shows the picture with "Video from YouTube", the title, the creator and the lessons, and opens the course
- [ ] Cards grow with large text and nothing is cut off
- [ ] A course of a blocked creator, a closed course and a course that opens later never appear
- [ ] Pull to refresh updates the row
- [ ] Nowhere does the app show how many learners started a course

## Course page, lesson and quiz
- [ ] Each lesson has a circle and each separate quiz a diamond: filled with a check when done, gold for the next, empty for the rest
- [ ] The words "Lesson complete", "Next" and "Quiz" are still in the rows
- [ ] The quiz question sits on a panel with its progress bar. The chosen answer has a colored border
- [ ] The result, typed answers and "waiting for the creator" look right

## Known limits
- The creator editors, admin pages and sign-in pages were not opened on the emulator in this phase. They follow from the theme.
- Trending was checked on the emulator with three temporary accounts, which were then deleted.
