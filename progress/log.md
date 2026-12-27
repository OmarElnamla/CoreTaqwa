# Log

Newest first.

## 2026-12-27
- Phase 4 built: course, lesson and quiz editors, submission, review queue, reports, blocking.
- A quiz that changes or is deleted while learners use it is handled.
- Phase 4 checked on the emulator. It found an old bug: after logging in from the Profile tab, that tab could not be opened. Fixed, with a test.
- Phase 3 checked on an Android 36 emulator. Two fixes: the page scrolls to the quiz result, and "Next lesson" is below the quiz.
- The owner approved Phase 4. Q2 is decided: editing a published course sends it back to draft, and it needs approval again.
- Decided with the owner: `review_course` also gets `submitted_at`, so an admin cannot approve a version they did not see.
- Phase 3 built: quiz tables, server grading, sample quizzes, and the quiz under the video with result and retry.
- Decided with the owner: `lesson_progress` gets a `watched_at` column, so a video and its quiz can be finished in any order.
- The Android 36 emulator image is no longer on the PC, so Phase 3 was not run on a device.
- The owner closed Phase 2 and approved Phase 3.
