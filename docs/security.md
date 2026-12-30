# Security design

> The full reference, for anyone who changes the code. For a short overview, or to report a problem, see [SECURITY.md](../SECURITY.md).

The app runs on the user's phone, so anyone can read its code and call the Supabase API directly. **All real protection is in the database.** App checks exist only for a better experience.

| Rules | Areas | Proof |
|---|---|---|
| [How Postgres decides](#how-postgres-decides) | [AI helper](#ai-helper) | [Known limits](#known-limits) |
| [Roles](#roles) | [Files of courses](#files-of-courses) | [Tests](#tests) |
| [Who can do what](#who-can-do-what) | [Help assistant](#help-assistant) | [Sources](#sources) |
| [Required protections](#required-protections) | [Keys and sessions](#keys-and-sessions) | |
| [Privileged functions](#rules-for-privileged-functions) | [Google sign-in](#google-sign-in) | |

## How Postgres decides

Every request passes two checks:
1. **Grants**: may this role perform this operation on this table and these columns?
2. **RLS policies**: which rows does it apply to? Think of an automatic `WHERE` clause.

Every migration that creates a table must, in the same file: enable RLS, revoke all grants from `anon` and `authenticated`, then grant back only what is needed. New functions are executable by everyone by default, so `execute` is also revoked and granted explicitly.

## Roles

| Role | Postgres role | How it is recognised |
|---|---|---|
| No session | `anon` | No access to any table |
| Guest | `authenticated` | `auth.users.is_anonymous` is true |
| Registered | `authenticated` | `private.is_permanent_user()` |
| Owner | `authenticated` | Registered, and `creator_id = auth.uid()` |
| Admin | `authenticated` | `private.is_admin()` |

## Who can do what

"fn" means only through a server function that checks the rules. "-" means refused. Admins also have the rights of a registered user.

| Table | Read | Create | Update | Delete |
|---|---|---|---|---|
| `profiles` | Everyone signed in: rows with a nickname. Self: own row. Admin: all | Trigger only | Registered: own `nickname`, `bio`, `link` and `shows_email` only | - (removed with the account) |
| `private.admins` | - | - (project owner, SQL editor) | - (project owner) | - (project owner) |
| `private.trusted_creators` | - (admin: fn) | Admin: fn | - | Admin: fn |
| `profile_pictures` | Own row. Others only through `get_creator_card`, for a creator with an open course | Registered: own | Registered: own | Own. Admin: fn |
| `certificate_designs` | Course owner, admin, and holders of a certificate with it | Course owner, while editable: fn | - (a change makes a new row) | Course owner: fn, only if no certificate uses it |
| `course_groups` | Course owner, admin, and registered users while the course is open to learners. Never guests | Course owner, while editable | Course owner, while editable | Course owner, while editable |
| `certificates` | Own | Registered, every quiz passed: fn | - | - (removed with the account or the course) |
| `creator_applications` | Own row. Admin: all | Registered with a nickname: fn | Own, after a refusal: fn. Decision: admin, fn | - (removed with the account) |
| `courses` | Learners: `published` and not closed, not by a creator they blocked. Owner: own. Admin: all | Approved creator or admin, with a nickname: `title`, `description`, `language`, `trailer_video_id`, `open_days`, `estimated_minutes` | Owner: the same 6 columns, while `draft` or `rejected`. Status: fn | Owner: while `draft` or `rejected` |
| `sections` | Same as the course | Owner, while editable | Owner: `title`, while editable. Order: fn | Owner, while editable |
| `lessons` | Same as the course, once it has opened and, with an entrance exam, after the learner passed it or had already started | Owner, while editable | Owner: content columns, while editable. Order: fn | Owner, while editable |
| `questions` | Same as the course | Owner: fn | Owner: fn | Owner: fn |
| `answer_choices` | Same as the course | Owner: fn | Owner: fn | Owner: fn |
| `answer_keys` | **Owner and admin only** | Owner: fn | Owner: fn | Owner: fn |
| `entrance_questions`, `entrance_choices` | Same as the course | Owner: fn | Owner: fn | Owner: fn |
| `entrance_answer_keys` | **Owner and admin only** | Owner: fn | Owner: fn | Owner: fn |
| `entrance_passes`, `entrance_attempts` | Own rows | Learner: fn | - | - |
| `course_reviews` | Same as the course | Registered with a nickname who started it, not the owner: fn | Author: fn | Author: fn. Admin: fn |
| `lesson_progress` | Own rows. Course owner and admin: counts and, for registered learners, nickname and progress, through `get_course_stats` and `get_course_learners` | Learner: fn | Learner: fn | - |
| `quiz_attempts` | Own rows | Learner: fn | - | - |
| `question_results` | Own rows. Course owner and admin: shares of wrong answers from 3 learners, through `get_hardest_questions` | Learner: fn | Learner: fn | - |
| `lesson_notes` | Own rows, not even admins | Learner, for a lesson they can open | Own | Own |
| `study_times` | Nobody. Own number of days through `get_my_streak` | fn | - | - |
| `attempt_answers` | Own rows. Course owner: typed answers that wait, without a name, fn | Learner: fn | Course owner: marks, fn | - |
| `reports` | Admin: all. Learner: own | Guest or registered: for a published course. Creators: about the AI helper | Admin: fn | - |
| `blocked_creators` | Own rows | Guest or registered: own rows | - | Own rows |

"Editable" means the course status is `draft` or `rejected`.

## Required protections

### 1. Guests are also `authenticated`

A Supabase anonymous user has the same `authenticated` role as a registered user. A policy written "for authenticated" therefore includes guests.

- Every creator permission checks `private.is_permanent_user()`, which reads the current value from `auth.users`.
- We do not check the `is_anonymous` claim in the login token. It stays out of date after an upgrade until the token refreshes.
- On `courses` insert, the check is a **restrictive** policy. Ordinary policies combine with OR, so a careless later policy could bypass it. Restrictive policies combine with AND.

### 2. Users cannot make themselves admin

- Admin status lives in `private.admins`, in a schema the API does not expose, with no grants for app users.
- No function adds an admin.
- Admin status is never read from `user_metadata`, which users can edit themselves.
- The app calls `am_i_admin()` only to decide which screens to show. Each admin function checks again on the server.
- A guest can never be an admin, even if listed by mistake.

### 3. Creators cannot publish their own course

- App users have no insert or update grant on `status`, `published_at` or the other review columns.
- `submit_course` sets `pending_review`. Only `private.publish_course` sets `published`. Nobody can call it directly: `review_course` calls it for an admin, and `submit_course` for a trusted account (FR-70).
- Only an admin gives trust. Removing a course ends it, because the creator could publish the course again at once. `private.trusted_creators` cannot be read. Only the badge of one account is public, like the badge of an admin (FR-71).
- Content is locked while a course is `pending_review` or `published`. Otherwise a creator could get approval and then swap the videos.
- A change to a section, lesson or quiz locks the course row (`private.can_edit_course`), so it cannot slip in while the course is being submitted.
- `review_course` needs the `submitted_at` the admin looked at. Withdrawing, swapping a video and resubmitting makes the old approval fail.

- A closed course can be opened again without an approval, because it stays locked while it is `published`.

### 4. Emails and real names are never exposed

- Emails exist only in `auth.users`, which the API does not expose.
- `profiles` has no email column, and the nickname is never generated from the email.
- One exception, chosen by the person (FR-67): `get_profile` returns the confirmed email while `shows_email` is on. It is off by default, and an admin can turn it off with `clear_profile`.
- `app_feedback` is readable by admins only. The app does not show them who wrote it.
- No view may select from `auth.users`.
- `get_creator_email` checks for an admin and returns one address at a time.
- Login and password reset messages do not reveal whether an email is registered. The sign-up form does ("this email already has an account"), because the user must be sent to login. Supabase rate limits slow down guessing.
- The real name in `creator_applications` is visible to the applicant and admins only. It is never copied to `profiles` or shown on a course.
- The app never logs emails, codes, passwords or tokens.

### 5. Correct answers stay on the server

- Answers are in `answer_keys`, which learners cannot read. `answer_choices` contains no hint.
- `submit_quiz` returns only the score and right/wrong per question.
- A learner can still find the answers by trying. That is part of the design (FR-24, FR-25). The limit of 30 attempts per user in an hour slows this down and stops a script from filling `quiz_attempts`.

## Rules for privileged functions

A `security definer` function runs with its owner's rights and ignores RLS, so:
- It lives in the `private` schema. The API sees a thin `public` wrapper without special rights.
- It sets `search_path = ''` and uses full names such as `public.courses`.
- It takes the user from `auth.uid()`, never from a parameter.
- It checks permission first, before reading or changing anything.

## AI helper

- The keys for Groq and YouTube exist only on the server, as secrets of the functions `course-chat`, `organize-course` and `draft-quizzes`. They are never in the app, the repository or a log.
- The function has no database key of its own. It asks the database with the session of the user, so a guest, a learner or a refused applicant gets nowhere.
- Groq gets public titles and descriptions, and nothing about the user. The log names only the kind of an error.
- Titles and descriptions come from strangers and could contain instructions for the AI. The answer can only be a reply and a changed course: the server accepts a fixed form, takes video IDs from its own list and not from the AI, and shortens every text. The creator and an admin then see it before any learner does. The reply is shown only to the creator, as plain text.
- The server remembers no conversation. The app sends it with each message, and the server checks its size and form again. Emails, links, codes and phone numbers are removed from the messages and the course before they go to the AI. Shorter numbers stay, because "verses 25-33" matters.
- The daily limit is counted in the database with a lock, so parallel requests cannot go around it. The free plan of Groq is the last limit: it stops instead of costing money.

- The function `draft-quizzes` works in the same way, with its own limit of 20 requests a day. It also sends a text that the creator pastes, after emails, links and long numbers were removed. That text is not saved or logged. The correct answers it suggests go to the creator only, and are saved through the same function as other quizzes.

## Files of courses

- The bucket `course-files` is private. A file can be read only by someone who can read a lesson or intro page that uses it, so books of drafts, closed courses and courses behind an entrance exam stay hidden. The app gets a link that works for a short time.
- Only an approved creator can upload, only to the folder of an own course that can be edited, and only PDF, MP3, M4A and PNG up to 50 MB. The app also checks that a book really starts like a PDF.
- A published course cannot get other files without a new review. A file on Google Drive can be changed by its owner after the review, which the app cannot see. Learners can report the course.
- The function `clean-files` uses the server's own key, which Supabase gives to functions. Anyone with the public key can start it, but it takes no input and only deletes files that nothing used for a day.

## Help assistant

- The function `answer-question` has no database key of its own and reads nothing about the user. It asks the database, with the session of the user, whether they may ask.
- Emails, links and numbers of four or more digits are removed on the server before the question goes to the AI. A name or password cannot be recognised, so the page asks people not to write them.
- Neither the question nor the answer is saved or logged. A report is the only exception, and the user sends it.
- A question could contain instructions for the AI. The worst result is a wrong answer for the person who wrote it: the assistant knows only the guide, which is public knowledge, and can do nothing.
- Limits: 10 per user and 300 for everyone in 24 hours. Deleting a guest does not give new questions to everyone. Reports: one per question.

## Keys and sessions

- The app contains the Supabase URL and the **publishable** key (`sb_publishable_...`). It is safe to ship, because it only allows what RLS allows.
- The **secret** key (`sb_secret_...`) and the old `service_role` key bypass RLS. They never go into the app, the repository or chat.
- The config file is git-ignored. `--dart-define-from-file` keeps values out of git but does not hide them inside the app, so it must never contain a secret.
- Android backup is turned off for the app, so an old session is not restored to another device.

- A new password can be set only within a day after signing in with a code or password. A stolen old session cannot take the account over, and a password change signs out all other phones. Checked on 2026-12-29 against the local sign-in server.
- Versions for testers are release builds with `TEST_BUILD=true`. The first two were profile builds, which Android marks as debuggable: someone with the unlocked phone, a cable and developer mode could read the saved login. Fixed in 1.1.1.
- The database accepts only encrypted connections. GitHub warns about packages with known security problems.

## Google sign-in

- The server checks Google's signature, that the token was made for this app, and a random value (nonce) that proves this app asked for it.
- Google sends the name, picture address and email. Supabase keeps them in `auth`, which only the user can read. `profiles` gets none of it, so a real name never becomes a nickname.
- Before deleting, the app compares the chosen Google account with the user's own. Otherwise another account would be opened and deleted.
- Only the client ID is in the app. The app refuses to start with a client secret in its place.

## Known limits

| Limit | Plan |
|---|---|
| Bots can create many guests | Supabase limits guest sign-ins per hour per IP address. The owner chose no CAPTCHA at launch (2026-12-27). Add one if bots appear |
| That same limit can block a classroom on one Wi-Fi network | Raise the limit in the dashboard before launch |
| A guest who logs in to another account, or removes the app, leaves the old guest behind | A nightly job deletes guests that were not used for 180 days |
| Nobody checks a course of a trusted account before learners see it | Chosen by the owner on 2026-12-30. Learners can report it, and an admin can remove it |
| An admin can approve their own course | Accepted by the owner on 2026-12-27, because there may be only one admin. Decide again when there are more |
| Watch progress is reported by the phone | Limited by server checks, see [database.md](database.md) |

- Practice (FR-77) lets a learner try a question they got wrong until it is right, without the limit on attempts. This is also true for a quiz with one attempt, whose score it cannot change.
- The code of a certificate has 48 random bits, so it cannot be guessed. Whoever has the code sees the name. It is on the shared picture, which shows the name anyway.
- A link from outside can only open a course page (`linkedCourse` in `routes.dart`).

## Tests

Run all of them with `npx supabase test db`. Open a phase to see what it proves.

<details>
<summary><b>Phase 1</b></summary>

- A user cannot edit another user's profile.
- A user cannot read another user's email, unless that user turned on `shows_email`.
- A user cannot read or join `private.admins`, and `am_i_admin()` returns false for them.
- A guest cannot set a nickname.
- A request without a session reads nothing.
- Every table in `public` has RLS enabled.

</details>

<details>
<summary><b>Phase 2</b></summary>

- Learners, including guests, see only published courses with their sections and lessons. Before the opening time of a course they see its sections, but no lesson, question or choice, and no progress or quiz is accepted (FR-51). Without a session nothing can be read.
- App users cannot create, edit or publish a course. Creator permissions arrive in Phase 4.
- Watch progress is visible to its owner only, not even to admins, and cannot be written directly.
- Skipped, repeated and impossible seconds do not count, and 90% completes a lesson.
- A course taken offline stays in My Learning without its title or content.

</details>

<details>
<summary><b>Phase 3</b></summary>

- Learners, including guests, read questions and choices of published courses, and never a row of `answer_keys`. Creators read the keys of their own courses, admins all.
- Nobody can write a question, a choice, a key, a score or `watched_at` directly.
- Missing, extra, malformed or foreign answers are refused and not stored as an attempt.
- The lesson's own pass mark is used, and a lesson completes only when watched and passed, in either order.
- Attempts are visible to their owner only, not to the creator or an admin.

</details>

<details>
<summary><b>Phase 4</b></summary>

- Guests, and registered users without a nickname, cannot create courses. Creators cannot edit, order, submit or delete the courses of others.
- Nobody can write a status, a review date, an owner or a position directly, and creators cannot approve their own course.
- Waiting and published courses are locked, including their quizzes, and an outdated approval is refused.
- Admin functions refuse everyone else, including `get_creator_email`.
- Reports are visible to their author and admins. Blocks are visible to their owner only, and hide the creator from Home and My Learning.

</details>

<details>
<summary><b>After Phase 4</b></summary>

- The 31st quiz attempt within an hour is refused in every lesson and not stored. Other users are not affected.
- Changing the video of a lesson clears the watched time of unfinished learners, and never undoes a completed lesson.

</details>

<details>
<summary><b>Phase 5</b></summary>

- Users can delete only themselves. Registered users need a login from the last 5 minutes, and the session of someone else does not count.
- Deleting removes the email (also from the sign-in log), profile, progress and courses. Reports stay without a name.
- The clean-up removes only guests that were unused for 180 days, and app users cannot start it.

</details>

<details>
<summary><b>Phase 6</b></summary>

- Without an approved application nobody but an admin creates a course. Nobody approves themselves, writes a status, or reads the application of someone else.
- A separate quiz is complete when passed, and a course with an empty one cannot be submitted.
- A closed course cannot be read, searched, reported, watched or answered by learners. Nobody writes the closing time, and only the owner opens the course again.
- The search finds typos and Arabic spellings, never drafts, closed courses or blocked creators.

</details>

<details>
<summary><b>Phase 7</b></summary>

- An attempt with a typed answer has no score until the course owner marks it. Nobody else reads or marks it, and no name is shown.
- A mark is final, and marking still works after the quiz was changed.
- Guests add no picture, only PNG files are accepted, and nobody adds or removes the picture of someone else, except an admin who removes it.
- Ranks count registered learners only, never guests or the creator.
- A certificate needs every quiz passed, an account and an open course. Watching does not matter. The name cannot be changed, and nobody else can read it, not even the course's creator.
- A design is locked while a course is submitted or published, and a certificate keeps the design it was given with.

</details>

Google sign-in, run on 2026-12-27 with the app's own code against a local Supabase login server that trusted a pretend Google: a guest keeps the user ID, a taken account and a taken email are refused without changing the guest, the wrong Google account deletes nothing, and a deleted email is gone from the sign-in log. This was one run by hand and is not part of the test suite.

Checked by hand with two connections, because one test cannot do it: adding a lesson and submitting the same course wait for each other.

<details>
<summary><b>Phase 10</b></summary>

- An entrance exam hides lessons, progress and quizzes until it is passed, and nobody reads its keys or writes a pass directly. Learners who had started keep their lessons.
- Statistics are refused to everyone but the course owner and admins. Guests are counted without a row, and the creator is not counted.
- Only a registered starter with a nickname, not the creator, writes a review. Links, emails and long texts are refused. An average needs 3 reviews. Only admins remove a review.

</details>

Each later phase adds tests for its own rows in the table above.

## Sources

- [Supabase: anonymous sign-ins](https://supabase.com/docs/guides/auth/auth-anonymous) and [restricting guests](https://supabase.com/docs/guides/auth/auth-anonymous/access-control)
- [Supabase: Row Level Security](https://supabase.com/docs/guides/database/postgres/row-level-security)
- [Supabase: securing the API](https://supabase.com/docs/guides/api/securing-your-api) and [API keys](https://supabase.com/docs/guides/api/api-keys)
- [Supabase: auth rate limits](https://supabase.com/docs/guides/auth/rate-limits)
