# Phase 3: manual test checklist

Use a real phone if you can. Do it once in Arabic and once in English. The sample quizzes are in [seed.sql](../supabase/seed.sql).

If your local database is older than Phase 3, run `npx supabase migration up`, then add the quizzes as described in [setup.md](setup.md).

## Taking a quiz
Open "The first YouTube video". It has 3 questions and a pass mark of 70%, so all 3 must be right.

- [ ] The quiz is below the video, and scrolling never covers the player
- [ ] "Submit answers" stays disabled until every question has an answer
- [ ] With one wrong answer, the score is 66%, the wrong question is marked, and the correct choice is not shown
- [ ] "Take the quiz again" clears the answers
- [ ] With all answers right, the quiz is passed

## Completing a lesson
- [ ] Quiz passed first: the lesson becomes Complete after watching the video
- [ ] Video watched first: it says "Video watched", and becomes Complete after passing the quiz
- [ ] Failing the quiz again later does not undo Complete
- [ ] A lesson without a quiz, such as "Expanded", shows no quiz and completes by watching
- [ ] The course page and My Learning show the new status

## Problems
- [ ] In airplane mode, submitting shows the offline message and keeps the answers. Submitting works after reconnecting
- [ ] Closing and reopening the app still shows "You have passed this quiz"

## Look
- [ ] The Arabic quiz ("اللاما والسياج") reads right to left, also when the app is in English, and the other way round
- [ ] Dark theme and large system text are readable

## Known issues and limits

- **Not run on a phone or emulator.** The Android 36 emulator image is no longer installed on the development PC. Checked instead: automated tests in both languages, page images in Arabic, English, dark theme and 200% text size, and the app's data code against a local Supabase.
- Hosted Supabase is untested. It needs `npx supabase db push` before the Phase 3 app works with it.
- Answers that were not submitted are lost when leaving the lesson.
- Retries are unlimited, so a patient learner can find the answers by trying. This is by design (FR-24, FR-25).
- If a creator changes a quiz while a learner has it open, submitting shows a general error until the lesson is reopened. This cannot happen before Phase 4, so handle it there.
