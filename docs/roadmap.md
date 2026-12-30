# Roadmap

Each phase ends with a stop for approval. Open questions Q1 to Q5 are in [requirements.md](requirements.md).

Every phase is finished only when:
- `flutter analyze` reports no issues and all tests pass
- new tables have RLS and permission tests
- new text exists in Arabic and English, and new screens were checked right to left
- what could not be tested is written down

## Phase 1: Foundation

Project setup, languages, theme, guest session, accounts, nickname, navigation with placeholders. Tables: `profiles`, `private.admins`.

**Needed from you before or during this phase**

| What | Why |
|---|---|
| App name and application ID, such as `com.yourname.appname` | The ID cannot change after publishing on Google Play |
| Docker Desktop running | Runs Supabase locally for development and permission tests |
| A Supabase project | For real devices. Step-by-step instructions will be given |
| An email sending (SMTP) service | See below |

**Why an email service is needed.** With its built-in email service, Supabase sends only 2 emails per hour, and only to members of your Supabase team. Free projects created since 3 June 2026 also cannot edit email templates with it, and the template must be edited to show the 6-digit code. Connecting your own SMTP service removes these limits and works on the free plan. Most services ask you to own a domain name.

This does not block development: locally, templates can be edited and emails arrive in a test inbox.

**Done when**
- A new user opens the app and enters as a guest without signing up
- Closing and reopening keeps the same guest session, also offline
- A guest can create an account with a 6-digit code and keeps the same user ID
- A registered user can log out, log back in and reset the password
- Nicknames are unique and can be changed
- The guest warnings appear before progress can be lost
- The whole app works in Arabic (right to left) and English, in light and dark
- Tests prove that a user cannot edit another profile, read another user's email or become admin

## Phase 2: Courses and video

Home, course details, lesson player, watch tracking, My Learning. Tables: `courses`, `sections`, `lessons`, `lesson_progress`. Courses come from a seed file, because creator tools arrive in Phase 4.

**Decided:** lessons stay open (Q1), the player is `youtube_player` (Q3), and the video length is not stored because YouTube limits stored data to 30 days.

**Done when**
- Learners see only published courses
- Videos play in the app, inline and full screen, on a real Android device
- A lesson is marked watched at 90% of seconds actually played, and skipping ahead does not count
- Progress survives a restart and is not lost by a short network problem
- Every lesson can be opened, and the next one is highlighted
- Removed and non-embeddable videos show a clear message
- Tests prove that drafts are invisible and progress is private

## Phase 3: Quizzes

Quiz under the video, server grading, retries. Tables: `questions`, `answer_choices`, `answer_keys`, `quiz_attempts`.

**Done when**
- Multiple choice and true/false work in both languages
- Grading happens on the server with the lesson's pass mark
- A lesson with a quiz completes only when it is watched and passed
- Tests prove that a learner cannot read `answer_keys` or write their own score

## Phase 4: Creator tools and moderation

My courses, editors, submission, admin review, reports, blocking. Tables: `reports`, `blocked_creators`.

**Decided:** a published course goes back to draft before it can be edited, and needs approval again (Q2).

**Done when**
- A registered user can build, submit, withdraw and resubmit a course on a phone
- A course is public only after approval, and rejection shows a reason
- Pending and published courses cannot be edited
- Learners can report a course, and block and unblock a creator
- Admins can handle the queue and reports in the app
- Tests prove that guests cannot create courses, creators cannot edit others' courses or publish their own, and non-admins cannot use admin functions

## Phase 5: Launch

Policies, store release and operations. No new learning features. The owner's steps are in [launch.md](launch.md).

**Decided (2026-12-27):** no CAPTCHA at launch. Guests are deleted after 180 days without use, or at once when they leave. The legal pages are in a small public GitHub repository. A separate support address is shown in public.

**Done when**
- The YouTube name or logo is shown as YouTube's branding guidelines require
- Privacy policy and terms are published, linked in the app, and mention YouTube as its policies require
- Account deletion works in the app, and a web link for deletion requests exists (Q4). [Google Play requires both](https://support.google.com/googleplay/android-developer/answer/13327111) for apps with accounts. The link can be a simple hosted form, so it does not need a full website
- Google Play's [user-generated content rules](https://support.google.com/googleplay/android-developer/answer/9876937) are checked against reporting and blocking
- Guest sign-in limits, CAPTCHA and clean-up of old guests are decided
- The Supabase plan is chosen. Free projects may be paused after 7 days of low activity and have no downloadable backups
- Accessibility, slow network and low-end device checks are done
- A signed release build passes the full manual checklist and Google Play testing

## Phase 6: Requests of the owner

Creator applications, separate quizzes, search, trailers, limited courses, and a new look for the whole app. Table: `creator_applications`.

**Decided (2026-12-28):** an admin approves creators, without ID or phone checks. A limited course is open for everyone for some days after its approval and then closes. The only filter is Arabic or English, with no topics. The search is smart about spelling, without AI. Every screen gets the new look, and quizzes show one question at a time.

**Done when**
- Nobody but an admin can create a course without an approved application
- A quiz without a video works in a course, in the editor and for learners
- The search finds courses in both languages despite typos and different Arabic spelling
- A trailer plays on the course page and is never counted as progress
- A limited course shows when it closes, closes by itself, and can be opened again
- Every screen has the new look in both languages, light and dark, and with 200% text
- The privacy policy and the data safety table name the application form

## Phase 7: More requests of the owner

Time filter, typed answers, profile pictures, creator ranks and certificates.

**Decided (2026-12-28):** the creator types how long a course takes. The creator marks typed answers. Creators choose an app design or upload their own certificate. Ranks have three levels each. Certificates were out of scope before; the owner asked for them. They are given for passing quizzes, not for watching, because of YouTube's rules.

**Done when**
- Home and the search can be limited by the time a course takes
- A creator marks typed answers, and the learner sees that they are waiting and then the result
- Nobody but the course's creator can read or mark the typed answers of others
- A profile picture can be added, changed, removed, and taken down by an admin
- Ranks follow the number of registered learners and cannot be written by a user
- A certificate shows the typed name in Arabic and English, on an app design and on an uploaded one
- The privacy policy, the terms and the data safety table cover pictures, typed answers and certificate names

## Phase 8: AI helper and group links

An AI helper that turns a playlist into a draft course, and a link from a course to its WhatsApp or Telegram group. Tables: `course_groups`, `private.ai_uses`. First server function outside the database: `organize-course`.

**Decided (2026-12-28):** the helper only organizes and writes no quizzes, because it cannot see the videos. It uses Groq, which is free (changed from Claude Opus 5.6 on 2026-12-29), with 10 uses per creator in a day. Group links were out of scope before; the owner asked for them. Only registered users see a link, after a warning about their phone number.

**Done when**
- A playlist becomes a draft course that the creator checked first, in Arabic and English
- Nobody but approved creators and admins can use the helper, and the limit cannot be passed
- No key and nothing about the user leaves the server
- A suggestion can be reported inside the app
- A course can link to WhatsApp or Telegram and to nothing else, and guests cannot read the link
- The privacy policy, the terms and the data safety table cover both

## Phase 11: Books, recordings, finish days, intro pages and AI quizzes

**Decided by the owner (2026-12-29):** books belong to courses. A missed finish day never closes anything. Recordings are the creator's own files, because YouTube forbids downloads. The AI drafts quizzes by itself, and better ones from a pasted text.

**Done when**
- A learner reads a book inside the app and sees how many pages were read
- Only people who can open a course can open its files
- A late item stays open, and the creator sees who is late
- No AI quiz is saved before the creator saw its questions and answers
- The privacy policy, the terms and the data safety table cover files, pages and pasted texts

## Phase 12: Own files, profiles, feedback and easier filters

**Decided by the owner (2026-12-29):** creators mark typed answers of an entrance exam. Only the email is hidden or shown, and it is hidden at first. Everyone can open the page of a person. Feedback goes to the admins, without answers in the app.

**Done when**
- A lesson works with any mix of YouTube, MP4 and MP3
- Nobody sees an email that its owner did not choose to show
- A bad profile can be reported and cleared
- The AI drafts quizzes without being asked, and says where it could not
- The privacy policy, the terms and the data safety table cover profiles and feedback

## Phase 13: Practice, notes, sharing and reminders

**Decided by the owner (2026-12-30):** all nine ideas are built, also reminders, which were out of scope before.

**Done when**
- A wrong answer can be practised without changing a score, and never shows which answer is right
- Watching never adds to the streak
- Nobody else can read a note
- A shared link opens the course, or the download page without the app
- A certificate can be checked by its code, and nobody can list certificates
- Reminders come only after the user turned them on
- The privacy policy and the data safety table cover results, study times, notes, codes and reminders
