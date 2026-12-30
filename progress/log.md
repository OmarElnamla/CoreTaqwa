# Log

Newest first.

## 2026-12-30
- Videos are no longer uploaded, at the owner's request: YouTube or Google Drive only, because the free server takes 50 MB and the owner needs 2 GB.
- The AI helper became a chat, at the owner's request (FR-72). It replaces the form with links and instructions. The chat with an AI is a third exception to "no chat inside the app".
- Trusted accounts (FR-70) publish without a review, chosen by the owner, and "Admin" or "Trusted" is next to names (FR-71). Removing a course ends the trust. Online since version 1.3.0 (`v1.3.0-test6`), with all migrations up to `20261230220000`. Not tried on a phone.
- Phase 12 at the owner's request: lessons with own MP4 or MP3 files (FR-66), typed questions in entrance exams, any color for intro pages, a filter button, public profiles with an optional email (FR-67) and feedback (FR-68).
- The AI helper had a switch for quizzes. Now it always drafts them and follows the instructions of the creator, tried with the real AI: "no quizzes", "five easy questions" and nothing gave 0, 5 and 3. Questions about "the video" or "the first text" are dropped on the server.
- Security check: the versions 1.0.0 and 1.1.0 for testers were profile builds, which Android marks as debuggable. 1.1.1 is a locked release build. A password change now needs a recent login. The hourly limit of entrance exams could be passed with requests at the same time, fixed in the migration of this phase.

## 2026-12-29
- Phase 11 at the owner's request: the AI drafts quizzes (FR-61), books with pages read (FR-62), recordings to download (FR-63), finish days (FR-64) and intro pages (FR-65). Downloading YouTube videos was refused because YouTube forbids it. Uploads, permissions and the clean-up were run end to end on the local server with temporary users. `pdfx` replaced `pdfrx`, which needs a C compiler.
- Put the app online on the free Supabase plan, at the owner's request: migrations pushed with `db push --remote`, sign-in settings set through the Management API (the free plan refuses custom email texts without an own email service), AI functions deployed, and a daily GitHub Action that keeps the project awake. Checked with a temporary guest: sign-in, course list, Trending and the help assistant work, and the guest was deleted.
- Phase 10 at the owner's request: entrance exams that hide the lessons until passed (FR-58), course statistics with nicknames and progress for the creator and admins (FR-59), and reviews with stars and a short text that can be reported and removed (FR-60). The owner chose entrance exams after a warning about YouTube's policy III.F.3.b. It is written down as a risk in the checklist.
- Added the line about Trending to the privacy policy, as the owner agreed. The policy and terms now also describe reviews, statistics and entrance exams.
- New tables link `courses` and `profiles` in more ways, so the app names the foreign key when it reads a course's creator.
- Phase 9 built from the owner's prompt: the calm blue-green theme, compact rows and a Continue bar on Home, markers on the course page, a calmer quiz, a quiet path in the Profile header, and a Trending row (FR-57) with its own database function that never gives counts away.
- The privacy policy does not yet say that starts are counted per course for Trending. Proposed wording to the owner instead of changing it.
- Creators can give the AI helper instructions (300 characters, without emails, links and long numbers).
- The owner reported that the help assistant did not work. NVIDIA timed out on every request, even a short one. It now uses only Groq, with a second model as a backup, and the server tells the model which language to answer in.
- The app and the privacy policy no longer name the AI company, at the owner's request. The policy still says that an outside company in the United States gets the texts.
- Sections, lessons and quiz questions are held and dragged to change their order. The buttons stay for screen readers. In the editor a lesson stays in its section, in a suggestion of the AI helper it can go to another one.
- Help page built at the owner's request: ready answers, and an AI assistant that answers from a written guide. The owner gave a key from NVIDIA. Its terms allow only internal testing, so it works only on the local server, and the hosted one uses Groq with a small model that has its own free limit.
- Phase 8 built at the owner's request: an AI helper that turns a playlist into a draft course, and a WhatsApp or Telegram link for a course.
- Decided with the owner: the helper only organizes and writes no quizzes, it uses Claude Opus 5.6 with 10 uses per creator in a day, and only registered users see a group link. Group links were out of scope before.
- First server function outside the database (`organize-course`), because the keys must never be in the app.
- Checked with stand-ins for Claude and YouTube, on the emulator and against the real function. The real services still have to be tried, with the owner's keys.
- The owner wanted a free AI and has a key from Groq. Changed from Claude Opus 5.6 to Groq. Its terms allow an app with users from 13. Google's Gemini does not. The helper now takes 50 videos, not 100, because of the free plan.
- Tried with real playlists. The AI made up episode numbers, so the server now checks every number against the YouTube title.
- The privacy policy, the terms and the data safety table now cover both.

## 2026-12-28
- Courses can open and close at a chosen day and time, at the owner's request (FR-41, FR-51). Decided with the owner: the opening time is optional, the number of days stays as a second choice, and learners see a course before it opens but not its lessons. The server decides, not the clock of the phone.
- Phase 7 built at the owner's request: time filter, typed answers, profile pictures, creator ranks and certificates. Six courses of the owner added to the local database.
- Decided with the owner: the creator marks typed answers, creators use a design of the app or their own picture for certificates, and each rank has three levels. Certificates were out of scope before.
- Certificates depend on passed quizzes only, because YouTube forbids rewards for watching videos.
- Pictures are kept in the database, not in Supabase Storage, so they are deleted with the account and follow the same rules.
- Phase 7 checked on an Android 36 emulator, from a new course to a shared certificate.
- Phase 6 built at the owner's request: creator applications, separate quizzes, search, trailers, limited courses, and a new look for the whole app.
- Decided with the owner: an admin approves creators, a limited course closes for everyone and can be opened again, the only filter is Arabic or English, and every screen gets the new look.
- Phase 6 checked on an Android 36 emulator. It found three small problems, all fixed: the keyboard after a search, the question field for screen readers, and the message when a course closes during a quiz.
- The privacy policy, the terms and the data safety table now cover the applications.
- A real Google account signed in, against the local backend.

## 2026-12-27
- The owner asked for Google sign-in, which was out of scope before. Built for Android: a guest keeps the progress, and existing accounts are joined by email. Checked against a local login server with a pretend Google.
- Fixed: deleting an account again after a lost connection, and the Flutter icon on iOS.
- Checked the release build on the emulator with a slow connection to Supabase. No problems found.
- Phase 5 built: account deletion, nightly clean-up of old guests, privacy policy and terms (app and web), the YouTube logo, reports about creators, app icon, release signing, launch guide.
- Decided with the owner: a new support address, a public repository `coretaqwa-legal` for the web pages, old guests deleted after 180 days, no CAPTCHA at launch.
- The accessibility test found that the YouTube logo had no name for screen readers. Fixed.
- Correction: earlier notes said `npx supabase db push` for the hosted project. It needs `--remote`, otherwise it changes the local database.
- Open issues fixed before Phase 5: a limit on quiz attempts, watched time after a video changes, progress lost when closing the app offline, answers lost when leaving a lesson.
- A code review found more, also fixed: a lesson added twice after a failed reload, admin tools missing after an offline start, and Arabic vowel marks counted differently by the app and the database.
- Decided with the owner: at most 30 quiz attempts per user in an hour, and an admin may approve their own course.
- The sample quizzes were checked: two against the videos, SafeArea against the official Flutter documentation.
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
