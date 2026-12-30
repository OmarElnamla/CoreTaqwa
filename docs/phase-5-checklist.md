# Phase 5: manual test checklist

Do this on a real phone with the release version, connected to your hosted Supabase project. [launch.md](launch.md) shows how to build it (steps 1 to 6). Do it once in Arabic and once in English.

## The whole app
- [ ] The app icon is an open book, and the app is called TaqwaCore
- [ ] The [Phase 1](phase-1-checklist.md), [Phase 2](phase-2-checklist.md), [Phase 3](phase-3-checklist.md) and [Phase 4](phase-4-checklist.md) checklists pass
- [ ] The codes for a new account and a new password arrive by email, in your own inbox

## Legal
- [ ] Before "Start" on the first launch, the privacy policy and the terms can be read
- [ ] Profile, About: both texts show your support address, and tapping it opens the email app
- [ ] The links to the YouTube terms and the Google policy open
- [ ] The three web pages open on a phone without logging in anywhere
- [ ] "Developed with YouTube" is under the video and opens that video in YouTube

## Deleting
Use an account you do not need.

- [ ] A wrong password deletes nothing
- [ ] With the right password the account is gone, and logging in again fails
- [ ] A course that this account had published is no longer on Home
- [ ] A guest who leaves the guest session starts again without progress

- [ ] The checks in [google-sign-in.md](google-sign-in.md), step 5

## Reports
- [ ] A course menu offers to report the course or its creator, and an admin sees the reason

## Phone
- [ ] TalkBack (Settings, Accessibility) reads the buttons of Home, a lesson, the quiz and Profile
- [ ] With the largest system text, nothing is cut off
- [ ] On mobile data with a weak signal, courses and lessons open or show a message with Retry
- [ ] The app is usable on the cheapest phone you can borrow

## Checked so far

On 2026-12-27, a signed release build on an Android 36 emulator with 2.5 GB of memory, connected to the local Supabase:
- First launch in 2.6 seconds. A video, its saved progress and the logo link work. About 138 MB of memory, no crash.
- Legal pages, licenses and version, in Arabic.
- Deleting an account: wrong password, offline, right password. Leaving as a guest. Reporting a creator. Each was checked in the database.
- YouTube with half a second of delay: the lesson opens at once and the video appears later. With Supabase answering 3 to 6 seconds late, starting as a guest, Home, a lesson and its quiz showed that they were loading, and pressing a button twice saved only one guest and one quiz attempt.

Automated tests check tap sizes, names for screen readers and text contrast on the main screens, in both languages and themes. Contrast inside forms cannot be measured by the tool.

## Known issues and limits

- Untested: a real phone, iOS, hosted Supabase, real emails, TalkBack, and Google Play itself. For the emulator test, the check for an https address was switched off, because the local Supabase has none.
- Google's data safety answers in [launch.md](launch.md) and the legal texts need the owner's review. A lawyer should read the legal texts.
- If the connection breaks at the exact moment an account is deleted, the app shows the offline message although the account may be gone. Pressing the button again finishes it. Checked on the emulator with a guest.
- "Continue with Google" is untested with a real Google account. Checked on the emulator in a release build: the button in both languages, and the message on a phone without a Google account.
- Banning a user is done in the Supabase dashboard, not in the app.
