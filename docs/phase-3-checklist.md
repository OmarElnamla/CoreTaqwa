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
- [ ] Leaving the lesson and coming back keeps the chosen answers
- [ ] In airplane mode, submitting shows the offline message and keeps the answers. Submitting works after reconnecting
- [ ] Closing and reopening the app still shows "You have passed this quiz"

## Look
- [ ] The Arabic quiz ("اللاما والسياج") reads right to left, also when the app is in English, and the other way round
- [ ] Dark theme and large system text are readable

## Known issues and limits

- Run on an Android 36 emulator in English on 2026-12-27: watching the video, a failed and a passed quiz, submitting offline and again online, and completing the lesson. In Arabic with the dark theme: leaving and reopening a quiz, and closing the app while watching offline. A real phone and iOS are untested.
- Hosted Supabase is untested. It needs `npx supabase db push --remote` before the Phase 3 app works with it.
- Answers that were not submitted are kept until the app is closed.
- A patient learner can find the answers by trying. This is by design (FR-24, FR-25). 30 attempts per hour is the limit.
- If a creator changes a quiz while a learner has it open, submitting says so and loads the new questions.
