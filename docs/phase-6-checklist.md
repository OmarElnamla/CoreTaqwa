# Phase 6: manual test checklist

Do this on a real phone, once in Arabic and once in English. You need two accounts: a creator, and an admin ([setup.md](setup.md), step 7).

## Creator application
- [ ] A new account that opens Create is asked for a nickname, then for an application
- [ ] After sending it, Create says that an admin will read it
- [ ] The admin finds it in Profile, Creator applications, with the real name and the link
- [ ] Refusing needs a reason. The applicant sees the reason and can apply again
- [ ] After accepting, the applicant can create a course

## Separate quiz
- [ ] In a course, "Add quiz" makes a quiz without a video, and the questions come next
- [ ] A course with a quiz that has no questions cannot be submitted
- [ ] A learner sees one question at a time, a progress bar, and a result page with the answers
- [ ] Passing marks the quiz as complete in the course

## Search
- [ ] A word with a spelling mistake still finds the course
- [ ] Arabic is found with or without hamza and vowel marks
- [ ] The filters All, العربية and English work alone and with a search
- [ ] Coming back from a course, the keyboard stays closed

## Trailer
- [ ] A course with a trailer plays it at the top of its page, with the YouTube logo
- [ ] Watching the trailer does not change the progress
- [ ] Opening a lesson stops the trailer

## Limited course
- [ ] After approval, Home and the course page say when it closes
- [ ] After that time it is gone from Home, and My Learning says it is closed
- [ ] The creator can open it again, for some days, until a chosen time or without a limit

## Opening and closing at a day and time (added on 2026-12-28)
- [ ] "Edit details" offers "Open at a chosen time", and for closing "After some days" or "At a chosen time"
- [ ] Before the opening the course is on Home with "Opens ...", the trailer plays, and the lessons are locked
- [ ] At the opening time the open course page shows the lessons by itself
- [ ] A course whose closing time has passed cannot be submitted, and the form asks for a time in the future

## New look
- [ ] Every screen is readable in light and dark, and with the largest system text

## Checked so far

Opening and closing at a day and time, on 2026-12-28, on an Android 36 emulator with the local Supabase:
- In English and light: both times chosen in the form, submitted, reviewed and approved.
- In Arabic and dark, in another time zone: the locked course on Home and its page, the lessons appearing by themselves at the opening time, and a closed course opened again until a chosen time with 200% text.
- Only by automated tests: a closing time that has passed, a closing time before the opening, and My Learning before the opening.

On 2026-12-28, on an Android 36 emulator with the local Supabase:
- In English and light: onboarding, Home, a search with two typos, the trailer page, a separate quiz failed and then passed, and an application sent.
- In Arabic and dark: the application accepted, a limited course with a trailer and a separate quiz reviewed and approved, closed, and opened again.
- The time was made to run out by changing the closing date in the database, not by waiting 7 days. The course left Home, the server refused answers, and My Learning showed it as closed.
- 200% text on Home, My Learning, a course page and a quiz, in Arabic and dark.
- Fixed on the way: the keyboard opened again after a course, a screen reader read a whole card as the question field, and a course that closed during a quiz showed a confusing message.

Checked only by automated tests: refusing an application, applying again, opening a course again without a limit, the language filter, and that the trailer stops when a lesson opens.

## Known issues
- Not tested on a real phone or an iPhone.
- The filter looks at the language of the course, which the creator chooses.
- After choosing a nickname from Create, the app shows Profile. Tap Create again to go on.
- An application proves nothing by itself. The admin decides whether the person is real.
- Accounts that made courses before Phase 6 also need an approved application, or must be an admin.
