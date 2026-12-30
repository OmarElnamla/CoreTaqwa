# Bilingual learning app

A Coursera-like mobile app. Creators build courses from YouTube links; learners watch lessons and take a quiz under each video. Arabic and English.

## Status

- Phase 0 (design): approved.
- Phase 1 (foundation): done.
- Phase 2 (courses and video): done. Known limits are in `docs/phase-2-checklist.md`.
- Lessons are never locked (Q1), except behind an entrance exam (FR-58) or a quiz that the creator made a condition for going on (FR-76), both asked for by the owner, and the player is `youtube_player` (Q3).
- Phase 3 (quizzes): built. Open points are in `docs/phase-3-checklist.md`.
- Phase 4 (creator tools and moderation): built. Open points are in `docs/phase-4-checklist.md`. Editing a published course sends it back to draft (Q2).
- Phase 5 (launch): built. What the owner must do is in `docs/launch.md`, open points are in `docs/phase-5-checklist.md`.
- Phase 6 (creator applications, separate quizzes, search, trailers, limited courses, new look): built. Open points are in `docs/phase-6-checklist.md`.
- Phase 7 (time filter, typed answers, profile pictures, ranks, certificates): built. Open points are in `docs/phase-7-checklist.md`.
- Phase 8 (AI helper for creators, group links): built. The helper needs two keys from the owner, see `docs/ai-helper.md`. Open points are in `docs/phase-8-checklist.md`.
- After Phase 8: a Help page with ready answers and an AI assistant (FR-55, FR-56): built. See `docs/help-assistant.md`.
- Phase 9 (calm redesign, Trending on Home, FR-57): built. Open points are in `docs/phase-9-checklist.md`.
- Phase 10 (entrance exams, course statistics, reviews, FR-58 to FR-60): built. Open points, including the YouTube risk of entrance exams, are in `docs/phase-10-checklist.md`.
- Phase 11 (quizzes written by the AI, books, recordings, finish days, intro pages, FR-61 to FR-65): built. Open points are in `docs/phase-11-checklist.md`.
- Phase 12 (lessons with own MP4 and MP3 files, typed entrance questions, public profiles, feedback, FR-66 to FR-68), single attempts (FR-69), trusted accounts and badges (FR-70, FR-71): built. Open points are in `docs/phase-12-checklist.md`.
- After Phase 12: the AI helper is a chat (FR-72): built. See `docs/ai-helper.md`.
- After Phase 12: layouts for tablets and landscape, quieter facts, touch feedback: built. See "Wide screens" in `docs/screens.md`.
- After Phase 12: a reading time for books (FR-73), a course time suggested by the AI helper (FR-74), and cropping of pictures (FR-75): built. See `docs/ai-helper.md` for the time.
- After Phase 12: quizzes that must be passed before the rest of the course appears (FR-76): built. The YouTube risk is under "Q1 in detail" in `docs/requirements.md`.
- Phase 13 (practice of mistakes, streak, notes, undo in the AI chat, hardest questions, course copies, course links, certificate codes, reminders, FR-77 to FR-85): built. Open points are in `docs/phase-13-checklist.md`.
- The app was renamed from CoreTaqwa to TaqwaCore on 2026-12-30. The package ID, Dart package, link scheme, download address and repositories keep the old name, so that updates and shared links go on working. Do not rename those.
- Work on one phase only, then stop. Update this section and `progress/` when a phase ends.

## Read first

| File | For |
|---|---|
| `progress/status.md` | Where work stopped and what is next. Read it first |
| `docs/requirements.md` | Scope, stories, open questions Q1 to Q5 |
| `docs/database.md` | Tables and server functions |
| `docs/security.md` | Permissions. Read before any migration |
| `docs/screens.md` | Screens and their states |
| `docs/architecture.md` | Folders, data flow, naming, auth flows |
| `docs/code-guide.md` | The whole code in simple words, for the owner to explain it. Update it when files are added or moved |
| `docs/roadmap.md` | Phases and "done when" lists |
| `docs/setup.md` | Running the app, hosted Supabase setup |
| `docs/google-sign-in.md` | Google client IDs, and how to test Google sign-in |
| `docs/ai-helper.md` | Keys for the AI helper, what it costs and how it works |
| `docs/help-assistant.md` | The help assistant: keys, limits, and how to change what it knows |
| `docs/launch.md` | Release build, legal web pages, Google Play, requests by email |

If code and docs must differ, ask, then update the docs in the same commit.

## Stack

Flutter stable (Android first, iOS-compatible), Riverpod without code generation, go_router, ARB localization, Supabase. Videos use `youtube_player`, and only `lesson_player.dart` may import it. Books use `pdfx`, and only `lib/core/files/book_view.dart` may import it (`pdfrx` needs a C compiler to build). Own MP4 and MP3 files use `video_player`, and only `lib/core/video/media_player.dart` may import it. Reminders use `flutter_local_notifications`, and only `lib/core/reminders/reminder_scheduler.dart` may import it (version 23 needs Android SDK 37).

Check current versions and official docs before adding or using a package. Do not rely on memory.

## Out of scope

Never build these or add tables for them: comments (a review with stars and a short text, FR-60, is allowed, without replies), PDFs other than books in a course (FR-62), chat or groups inside the app (a course may link to one WhatsApp or Telegram group, FR-52, the help assistant gives one answer to one question, FR-55, and the AI helper for creators is a chat, FR-72), live classes, scheduled lessons (a whole course may open and close at a set time, FR-51, and an item may have a finish day that never locks it, FR-64), payments, notifications (reminders of finish days that the phone schedules itself are allowed, FR-85), website (one download page for testers exists, see `progress/status.md`).

Do not add features that were not requested. If something is unclear or conflicts with the scope, ask.

## Rules

Security
- Enable RLS on every table, in the migration that creates it. Revoke default grants, then grant only what is needed.
- Supabase guests have the `authenticated` role. Creator permissions must check `private.is_permanent_user()`.
- Only approved applicants, trusted accounts (FR-70) and admins create courses (`private.can_create_courses()`). Only courses of trusted accounts go live without a review. The real name in `creator_applications` is for the applicant and admins only.
- Admin status lives only in `private.admins`. Never read it from user metadata.
- Never put an email or private data in `profiles`, a public view, a log or an error message. Only `get_profile` returns an email, and only while its owner has turned on `shows_email` (FR-67).
- Correct answers live only in `answer_keys`, and for entrance exams in `entrance_answer_keys`. Grade on the server.
- `security definer` functions go in the `private` schema with `search_path = ''`.
- Keys for Groq and YouTube exist only as secrets of the functions `course-chat`, `organize-course`, `draft-quizzes` and `answer-question`. The only things from a user that may go to an AI are the text of a help question, a creator's messages in the chat with the AI helper, the course they are building in it, and a text that a creator pastes for a quiz, without emails, links and long numbers (`supabase/functions/_shared/private_data.ts`). Never save what the YouTube Data API returns.
- The app never shows the name of the AI company. It says "an outside AI service", and the privacy policy says "an outside company in the United States".
- When a screen or rule of the app changes, update `supabase/functions/answer-question/guide.ts`, or the assistant gives wrong answers.
- Never put a secret or `service_role` key in the app or repository. Never ask the owner to paste a key or password in chat.

Auth
- Upgrade a guest with `updateUser()` or `linkIdentityWithIdToken()`, never `signUp()` or `signInWithIdToken()`, which would create or open a second user.
- Never copy the name or picture from Google into `profiles` or any screen.
- Start-up code never creates a guest.

UI
- Import Material from `package:material_ui/material_ui.dart`. It is no longer part of the Flutter SDK.
- No hardcoded text. Add every string to both ARB files.
- Use start/end, never left/right.
- Every data screen has loading, empty, offline and error states.
- Say "Your email is hidden from other users" while it is, never "completely anonymous".
- Never cover the YouTube player, play it in the background or download videos. Recordings to download (FR-63) are the creator's own files, never taken from YouTube.
- A certificate depends on passed quizzes only, never on watching. YouTube forbids rewards for viewing.
- Never store the video length or other YouTube data. YouTube limits that to 30 days.
- Show "Video from YouTube" wherever a YouTube picture appears, and `YouTubeLogo` next to every player. Never change the logo files.
- If the app stores or shares something new, update `assets/legal/` in both languages, its date and the data safety table in `docs/launch.md`.

Code
- Only repositories call Supabase. They throw `AppFailure`, never Supabase exceptions.
- Never edit a migration that has been applied to the hosted project. Add a new one.

## Working with the owner

- The owner knows Java, C#, TypeScript and SQL, and is new to Flutter. Explain important decisions simply.
- Show a short task list before a phase. Work in small steps with one git commit each.
- Commit messages use Conventional Commits, such as `feat(auth): add guest session`. One purpose per commit.
- Always push after committing, with the owner's own git identity and GitHub account. Never force-push.
- Before each commit, check that no key, password or env file is staged.
- Give exact step-by-step instructions for anything the owner must do.
- Never say something works unless you ran it. Say what you could not test.

## Commands

On the owner's PC, Flutter is in `~/dev/flutter/bin` and is not on PATH. The Android 37.1 emulator images there crash at boot; use an Android 36 image.

```bash
flutter pub get                                         # install packages, generate translations
flutter gen-l10n                                        # after editing an ARB file
flutter run --dart-define-from-file=config/env.json     # run the app
flutter analyze                                         # must report no issues
flutter test                                            # unit and widget tests
dart run tool/legal_pages.dart SUPPORT_EMAIL            # write the public legal pages to build/legal

npx supabase start                                      # local backend, needs Docker
npx supabase migration up                               # apply new migrations, keeps local data
npx supabase db reset                                   # rebuild the local database, DELETES local accounts
npx supabase test db                                    # permission tests
node --test supabase/functions/tests/*.test.ts          # tests of the AI helper
npx supabase stop
```
