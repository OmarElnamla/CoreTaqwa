# Status

Last updated: 2026-12-30

| Phase | State |
|---|---|
| 0 Design | Approved |
| 1 Foundation | Done |
| 2 Courses and video | Done |
| 3 Quizzes | Built, and checked on an Android 36 emulator |
| 4 Creator tools and moderation | Built, and checked on an Android 36 emulator |
| 5 Launch | Built, and checked as a release build on an Android 36 emulator. Not published |
| 6 Requests of the owner | Built, and checked on an Android 36 emulator |
| 7 More requests of the owner | Built, and checked on an Android 36 emulator |
| After 7: opening and closing at a day and time | Built, and checked on an Android 36 emulator |
| 8 AI helper and group links | Built, and checked on an Android 36 emulator. Uses the free Groq, tried with real playlists of the owner |
| 9 Calm redesign and Trending | Built, and checked on an Android 36 emulator in both languages, both themes and at 200% text |
| 10 Entrance exams, statistics and reviews | Built, tests pass. See the [Phase 10 checklist](../docs/phase-10-checklist.md), with the YouTube risk of entrance exams |
| 11 Books, recordings, finish days, intro pages and AI quizzes | Built, tests pass. Not tried on a phone. See the [Phase 11 checklist](../docs/phase-11-checklist.md) |
| 12 Own files, typed entrance questions, profiles and feedback | Built, tests pass. See the [Phase 12 checklist](../docs/phase-12-checklist.md) |
| After 12: one attempt only, trusted accounts and badges | Built and online in 1.3.0, tests pass. Not tried on a phone |
| After 12: videos only from YouTube or Google Drive | Built and online in 1.3.1, tests pass. A 565 MB Drive video played on the emulator. Not tried on a phone |
| After 12: the AI helper as a chat | Built and online in 1.4.0, tests pass. Tried with the real AI in Arabic and English through the local server. Not tried on a phone or emulator |
| After 12: wide screens and a quieter look | Built and online in 1.4.1, tests pass. Pictures checked at phone and tablet size with sample courses. Not tried on a real phone or tablet |
| After 12: cropping pictures, reading times for books, course time from the AI helper | Built and online in 1.4.2 (`v1.4.2-test10`), tests pass. Migration 20261231120000 is applied online, never edit it. Course time tried with three real playlists and the real AI. Not tried on a phone or emulator |
| After 12: quizzes that open the rest of a course (FR-76) | Built and online in 1.4.3 (`v1.4.3-test11`), tests pass. Migration 20261231130000 is applied online, never edit it. YouTube risk as for entrance exams. Not tried on a phone or emulator |
| 13 Practice, streak, notes, undo, hardest questions, copies, links, certificate codes, reminders (FR-77 to FR-85) | Built and online in 1.5.0 (`v1.5.0-test12`), tests pass. Migration 20261231140000 is applied online, never edit it. On an Android 36 emulator: a course link with the app closed, before the first start, and open, and a real reminder. Not tried on a phone. See the [Phase 13 checklist](../docs/phase-13-checklist.md) |
| New name TaqwaCore (was CoreTaqwa) and an ad on the download page | Online in 1.5.1 (`v1.5.1-test13`), tests pass. Migration 20261231150000 is applied online, never edit it. The package ID, the link scheme `coretaqwa://`, the web address and both repositories keep the old name on purpose. The owner must change the name on Google's consent screen |
| After 8: Help page with an AI assistant | Built. Uses Groq. Tried through the server. On the phone it failed on 2026-12-29 because NVIDIA did not answer, which was then removed |

## Waiting for the owner

All steps are in [launch.md](../docs/launch.md). The first ones block the rest:

1. Create the support address.
2. Done on 2026-12-29: the hosted project `TaqwaApp` (`wkzmjlorwjdlpdodrdcu`, Free plan, Ireland) has every migration, the sign-in settings, Google sign-in, both AI functions and their keys. The app's address and public key are in the ignored `config/env.hosted.json`. Emails go through the owner's Gmail (custom SMTP) with the two code emails of `supabase/templates/`. A test code was accepted by Gmail on 2026-12-29. Before a bigger launch, use a separate address and a real email service. `.github/workflows/keep-awake.yml` signs in as a guest once a day so the free project never pauses, and fails (GitHub emails the owner) if the server does not answer. **Delete the access token that was pasted in the chat** at supabase.com/dashboard/account/tokens.
3. The public repository `coretaqwa-legal` exists and is empty. Claude pushes the three pages when the support address exists and the owner has read the texts.
4. For "Continue with Google", follow [google-sign-in.md](../docs/google-sign-in.md). Until then the button is hidden in the hosted version. On the local backend a real Google account signed in on 2026-12-28.
5. Read the legal texts and the data safety answers.
6. Create the upload key and the Google Play account, and find 12 testers.
7. Test on a real phone with the checklists of [Phase 3](../docs/phase-3-checklist.md), [Phase 4](../docs/phase-4-checklist.md), [Phase 5](../docs/phase-5-checklist.md), [Phase 6](../docs/phase-6-checklist.md), [Phase 7](../docs/phase-7-checklist.md), [Phase 9](../docs/phase-9-checklist.md) and [Phase 10](../docs/phase-10-checklist.md).
10. Decide about entrance exams before publishing: YouTube's policy III.F.3.b forbids requiring anything but pressing play before a video. Ask YouTube, or keep them off in public courses.
8. Done: the owner's account (Google sign-in) is an admin and owns the six courses of `supabase/owner_courses.sql`, locally since 2026-12-28 and in the hosted project since 2026-12-29, with the same user ID.
9. **Replace both keys of the AI helper before the launch**, because they were pasted in a chat, and delete the NVIDIA key, which is no longer used: [ai-helper.md](../docs/ai-helper.md). Turn on Zero Data Retention at Groq. Then the [Phase 8 checklist](../docs/phase-8-checklist.md).

## Hosted data emptied for testers

On 2026-12-30 the owner had every account, course and file in the hosted project deleted, also their admin account. The tables, rules, functions and settings stayed. A copy is on the owner's PC in `coretaqwa-backup-2026-12-30` in the user folder, outside the repository, because it holds private data. **Next: the owner signs up again, then Claude adds that account to `private.admins`.** This replaces point 8 above for the hosted project.

## Download page for testers

https://omarelnamla.github.io/coretaqwa-app/ (public repository `coretaqwa-app`, local copy in `~/dev/coretaqwa-app`), at the owner's request on 2026-12-29. For an update: raise the version in `pubspec.yaml`, run `flutter build apk --release --target-platform android-arm,android-arm64 --dart-define-from-file=config/env.hosted.json --dart-define=TEST_BUILD=true` (never `--profile`: Android then lets a computer read the app's saved login), and add the file as `CoreTaqwa.apk` to a new release. It is signed with the debug key of this PC, so keep `~/.android/debug.keystore`.

## Next for Claude

- Phase 12 is online since 2026-12-30: migrations up to 20261230200000 (one attempt only, FR-69) and the four functions. App version 1.2.1 is on the download page as `v1.2.1-test5`. Never edit those migrations.
- Tried on the Android 36 emulator on 2026-12-30: own MP4 and MP3 (uploaded files), full screen, switching to YouTube, completing a lesson, Edit account, the public page and the filters. Not tried on a device: Google Drive files, a real PDF, choosing a file on the phone.

- When the owner has new keys: restart the local Supabase with Google sign-in on.
- Push the legal pages when the repository and the address exist.
- Fix what the phone test and the testers find.
