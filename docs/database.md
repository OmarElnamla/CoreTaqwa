# Database design

Postgres on Supabase. This is the design for all of version 1. Each phase creates only the tables it needs, through migrations in `/supabase/migrations`.

Permissions are in [security.md](security.md).

## ER diagram

```mermaid
erDiagram
    AUTH_USERS ||--|| PROFILES : "has"
    PROFILES ||--o| ADMINS : "may be"
    PROFILES ||--o| CREATOR_APPLICATIONS : "sends"
    PROFILES ||--o{ COURSES : "creates"
    COURSES ||--o{ SECTIONS : "contains"
    SECTIONS ||--o{ LESSONS : "contains"
    LESSONS ||--o{ QUESTIONS : "has"
    QUESTIONS ||--|{ ANSWER_CHOICES : "offers"
    QUESTIONS ||--|| ANSWER_KEYS : "graded by"
    ANSWER_CHOICES ||--o| ANSWER_KEYS : "is correct in"
    PROFILES ||--o{ LESSON_PROGRESS : "makes"
    LESSONS ||--o{ LESSON_PROGRESS : "tracked in"
    PROFILES ||--o{ QUIZ_ATTEMPTS : "submits"
    LESSONS ||--o{ QUIZ_ATTEMPTS : "attempted in"
    QUIZ_ATTEMPTS ||--o{ ATTEMPT_ANSWERS : "keeps, if typed"
    PROFILES |o--o{ REPORTS : "files"
    COURSES ||--o{ REPORTS : "receives"
    PROFILES ||--o{ BLOCKED_CREATORS : "blocks"
    PROFILES ||--o{ BLOCKED_CREATORS : "is blocked in"

    AUTH_USERS {
        uuid id PK
        text email "private, managed by Supabase"
        boolean is_anonymous
    }
    PROFILES {
        uuid id PK, FK
        text nickname "null for guests"
        text nickname_key UK "generated"
    }
    ADMINS {
        uuid user_id PK, FK
    }
    COURSES {
        uuid id PK
        uuid creator_id FK
        text title
        text language "ar or en"
        course_status status
        text trailer_video_id "nullable"
        timestamptz opens_at "null means on approval"
        int open_days "or chosen_close_at"
        timestamptz chosen_close_at "or open_days"
        timestamptz closes_at "set by the server"
    }
    CREATOR_APPLICATIONS {
        uuid user_id PK, FK
        text full_name "private"
        text subject
        text motivation
        text link
        application_status status
    }
    SECTIONS {
        uuid id PK
        uuid course_id FK
        text title
        int position
    }
    LESSONS {
        uuid id PK
        uuid section_id FK
        text title
        text youtube_video_id "null for a separate quiz"
        int pass_percent
        int position
    }
    QUESTIONS {
        uuid id PK
        uuid lesson_id FK
        question_type type
        text prompt
        int position
    }
    ANSWER_CHOICES {
        uuid id PK
        uuid question_id FK
        text label
        int position
    }
    ANSWER_KEYS {
        uuid question_id PK, FK
        uuid choice_id FK
    }
    LESSON_PROGRESS {
        uuid user_id PK, FK
        uuid lesson_id PK, FK
        int4multirange watched
        int watched_seconds
        timestamptz watched_at
        timestamptz completed_at
    }
    QUIZ_ATTEMPTS {
        uuid id PK
        uuid user_id FK
        uuid lesson_id FK
        int score_percent
        boolean passed
    }
    REPORTS {
        uuid id PK
        uuid course_id FK
        uuid reporter_id FK
        text reason
        report_status status
    }
    BLOCKED_CREATORS {
        uuid user_id PK, FK
        uuid creator_id PK, FK
    }
```

## Conventions

- Primary keys are `uuid default gen_random_uuid()` unless stated otherwise.
- Times are `timestamptz`, stored in UTC. `created_at` defaults to `now()`. `updated_at` is set by a trigger.
- Columns are `not null` unless marked "nullable".
- Text limits are `check` constraints on the trimmed length, so blank text is refused.
- Two schemas: `public` is reachable through the Supabase API. `private` is not; it holds the admin table and the privileged functions.

Enums:

| Name | Values |
|---|---|
| `course_status` | `draft`, `pending_review`, `published`, `rejected` |
| `question_type` | `multiple_choice`, `true_false`, `typed` (Phase 7) |
| `report_status` | `open`, `resolved`, `dismissed` |
| `application_status` | `pending`, `approved`, `rejected` |

## Tables

### `public.profiles` (Phase 1)

Everything in this table can be read by other users. **Never add an email or any private data here.** `shows_email` is only the choice of the user. The email stays in `auth.users`.

| Column | Type | Constraints |
|---|---|---|
| id | uuid | PK, FK to `auth.users(id)` on delete cascade |
| nickname | text | nullable (guests have none), check format, check not reserved |
| nickname_key | text | generated from `nickname`, unique |
| bio | text | Phase 12, default `''`, up to 300 characters |
| link | text | Phase 12, nullable, an `https` address without a user name, up to 200 characters |
| shows_email | boolean | Phase 12, default `false` |
| created_at, updated_at | timestamptz | |

A trigger on `auth.users` creates the row, with an empty nickname. It never copies the email.

Nickname rules:
- 3 to 20 characters: English letters, Arabic letters, digits and `_`. No spaces, `@`, diacritics or tatweel.
- `nickname_key` is a normalized copy used only to check uniqueness. It ignores letter case, treats أ إ آ as ا, ى as ي, ة as ه, and Arabic digits as 0-9. So `Ahmad` and `ahmad` clash, and so do `أحمد` and `احمد`.
- Reserved words such as `admin`, `support` and `مشرف` are refused.

Indexes: PK, unique on `nickname_key`.

### `public.profile_pictures` (Phase 7)

A separate table, so that reading a nickname never loads a picture. Pictures are kept in the database and not in Supabase Storage: they are small, they are deleted with the account, and the same rules protect them.

| Column | Type | Rules |
|---|---|---|
| `user_id` | uuid | Primary key, references `profiles`, cascade |
| `picture` | text | A PNG in base64, at most 280,000 characters. The app cuts it to 256 x 256 and drops hidden data such as the place of a photo |
| `created_at`, `updated_at` | timestamptz | |

### `private.admins` (Phase 1)

The admin flag. It is a separate, unexposed table and not a column on `profiles`, so there is no column for a user to attack and nobody can list the admins.

| Column | Type | Constraints |
|---|---|---|
| user_id | uuid | PK, FK to `profiles(id)` on delete cascade |
| created_at | timestamptz | |

Rows are added only by the project owner in the Supabase SQL editor.

### `private.trusted_creators` (FR-70)

`user_id` (primary key), `trusted_by` (the admin, null after that account is deleted) and `created_at`. No grants for app users. Admins change it with `set_trusted` and `trust_nickname`, and `remove_course` deletes the row of the creator.

### `public.creator_applications` (Phase 6)

Private: it holds a real name. Only the applicant and admins can read it.

| Column | Type | Constraints |
|---|---|---|
| user_id | uuid | PK, FK to `profiles(id)` on delete cascade. One application per user |
| full_name | text | 3 to 100 characters |
| subject | text | 10 to 500 characters, what they want to teach |
| motivation | text | 10 to 1000 characters |
| link | text | nullable, up to 300 characters, must start with `http://` or `https://` |
| status | application_status | default `pending` |
| rejection_reason | text | nullable, up to 1000 characters, required when `rejected` |
| submitted_at | timestamptz | |
| reviewed_at | timestamptz | nullable |

Index: `(submitted_at) where status = 'pending'`. Written only by functions. Applying again after a refusal replaces the old answers.

### `public.courses` (Phase 2)

| Column | Type | Constraints |
|---|---|---|
| id | uuid | PK |
| creator_id | uuid | default `auth.uid()`, FK to `profiles(id)` on delete cascade |
| title | text | 3 to 100 characters |
| description | text | default `''`, up to 2000 characters |
| language | text | check in (`ar`, `en`) |
| status | course_status | default `draft` |
| rejection_reason | text | nullable, up to 1000 characters, required when `rejected` |
| submitted_at, reviewed_at, published_at | timestamptz | nullable |
| trailer_video_id | text | nullable, check `^[A-Za-z0-9_-]{11}$`. Phase 6 |
| opens_at | timestamptz | nullable. Null means that it opens on approval. After Phase 7 |
| open_days | smallint | nullable, 1 to 365, counted from the opening. Phase 6 |
| chosen_close_at | timestamptz | nullable, after `opens_at`. At most one of this and `open_days` is set. Without both the course never closes. After Phase 7 |
| closes_at | timestamptz | nullable, the closing time that counts. Set by the server at approval and when opened again. Phase 6 |
| estimated_minutes | smallint | nullable, 1 to 6000. Typed by the creator, never taken from YouTube. Phase 7 |
| search_title, search_description | text | generated from `title` and `description`, see "Search". Phase 6 |
| created_at, updated_at | timestamptz | |

Indexes: `(creator_id)`; `(published_at desc) where status = 'published'` for Home; `(submitted_at) where status = 'pending_review'` for the review queue.

Status changes happen only through server functions:

```mermaid
stateDiagram-v2
    [*] --> draft : creator creates
    draft --> pending_review : creator submits
    rejected --> pending_review : creator resubmits
    pending_review --> draft : creator withdraws
    pending_review --> published : admin approves
    pending_review --> rejected : admin rejects
    published --> draft : creator edits (Q2)
    published --> rejected : admin removes
```

### `public.sections` (Phase 2)

| Column | Type | Constraints |
|---|---|---|
| id | uuid | PK |
| course_id | uuid | FK to `courses(id)` on delete cascade |
| title | text | 1 to 100 characters |
| position | int | check >= 0 |
| created_at, updated_at | timestamptz | |

Unique `(course_id, position)`, deferrable so items can swap places in one transaction. This also serves as the index.

### `public.lessons` (Phase 2)

| Column | Type | Constraints |
|---|---|---|
| id | uuid | PK |
| section_id | uuid | FK to `sections(id)` on delete cascade |
| title | text | 1 to 100 characters |
| youtube_video_id | text | nullable, check `^[A-Za-z0-9_-]{11}$`. Null makes the lesson a separate quiz (Phase 6), or a book when `is_book` is true |
| is_book | boolean | default false. A book has no video. Cannot be changed later. Phase 11 |
| due_at | timestamptz | nullable, the finish day. Never closes anything. Phase 11 |
| search_title | text | generated from `title`. Phase 6 |
| pass_percent | smallint | default 70, check 1 to 100. Added in Phase 3 |
| single_attempt | boolean | default false. True allows one quiz attempt per user, checked by `submit_quiz` (`CT007`). FR-69 |
| position | int | check >= 0 |
| created_at, updated_at | timestamptz | |

Unique `(section_id, position)`, deferrable.

- We store only the video ID, never the full link.
- The video length is not stored. YouTube's [developer policies](https://developers.google.com/youtube/terms/developer-policies) (III.E.4) limit stored data to 30 days unless it is refreshed. The player reports the length each time a lesson is watched, so no YouTube API key is needed either.
- A quiz is simply the questions of a lesson, so there is no `quizzes` table. `pass_percent` is ignored when the lesson has no questions.

### `public.questions` (Phase 3)

| Column | Type | Constraints |
|---|---|---|
| id | uuid | PK |
| lesson_id | uuid | FK to `lessons(id)` on delete cascade |
| type | question_type | |
| prompt | text | 1 to 500 characters |
| position | int | check >= 0 |

Unique `(lesson_id, position)`.

### `public.answer_choices` (Phase 3)

| Column | Type | Constraints |
|---|---|---|
| id | uuid | PK |
| question_id | uuid | FK to `questions(id)` on delete cascade |
| label | text | 1 to 200 characters |
| position | int | check >= 0 |

Unique `(question_id, position)`. Unique `(question_id, id)`, needed by `answer_keys`.

There is no "is correct" column here, because learners can read this table. True/false questions have two rows, written in the course language, so both types are graded the same way.

### `public.answer_keys` (Phase 3)

**Learners cannot read this table.**

| Column | Type | Constraints |
|---|---|---|
| question_id | uuid | PK, FK to `questions(id)` on delete cascade |
| choice_id | uuid | |

Composite FK `(question_id, choice_id)` to `answer_choices(question_id, id)` on delete cascade. This guarantees that the correct choice belongs to its own question. The PK guarantees one correct answer per question.

### `public.lesson_progress` (Phase 2)

| Column | Type | Constraints |
|---|---|---|
| user_id | uuid | PK part, FK to `profiles(id)` on delete cascade |
| lesson_id | uuid | PK part, FK to `lessons(id)` on delete cascade |
| watched | int4multirange | default `'{}'` |
| watched_seconds | int | calculated by the database from `watched` |
| watched_at | timestamptz | nullable, set when 90% of the video was played. Added in Phase 3 |
| completed_at | timestamptz | nullable, never cleared once set |
| started_at, last_saved_at | timestamptz | default `now()` |
| pages, pages_read, page_count, last_page | int4multirange, int, int, int | For books: the pages that were open, counted by the database, the length and the last page. Phase 11 |

Index: `(lesson_id)`.

`watched` is the set of seconds actually played, for example `{[0,50),[90,100)}` = 60 seconds. Postgres merges overlapping ranges itself, so rewatching never counts twice and skipped parts are simply missing.

`watched_at` exists because the video length is not stored. Without it, the server could not know that the video was already watched when the quiz is passed later.

When a creator changes the video of a lesson, a trigger clears `watched` and `watched_at` of everyone who has not completed it, because those seconds belong to the old video. Completed lessons stay complete.

There is no enrolment table. A course appears in My Learning once the user has a progress row for any of its lessons.

### `public.quiz_attempts` (Phase 3)

| Column | Type | Constraints |
|---|---|---|
| id | uuid | PK |
| user_id | uuid | FK to `profiles(id)` on delete cascade |
| lesson_id | uuid | FK to `lessons(id)` on delete cascade |
| correct_count | int | check >= 0 |
| question_count | int | check > 0 |
| score_percent | smallint | nullable, check 0 to 100. Null while typed answers wait |
| passed | boolean | nullable, null together with `score_percent` |
| created_at | timestamptz | |

Indexes: `(user_id, lesson_id, created_at desc)`; `(lesson_id)`. Unique `(user_id, lesson_id) where passed is null`: one waiting attempt. A row changes only once, when its typed answers are marked.

### `public.course_groups` (Phase 8)

The group of a course on WhatsApp or Telegram. A table of its own, because guests may read a course but not this link.

| Column | Type | Notes |
|---|---|---|
| `course_id` | uuid | Primary key, references `courses` |
| `link` | text | Only clean invite links to WhatsApp or Telegram, checked by the table |

`has_group(courses)` is a computed column for the course page. It is also true for guests.

### `private.ai_uses` (Phase 8)

When each creator used the AI helper, for the limit of 30 messages in 24 hours. Rows older than a day are deleted every night. Nobody can read it.

### `private.help_uses` (after Phase 8)

When someone asked the help assistant, for its limits. Never what they asked. `user_id` becomes null when the user is deleted, and the row still counts for everyone. Rows older than a day are deleted every night. Nobody can read it.

### `public.attempt_answers` (Phase 7)

The answers of attempts that contain a typed one. Other attempts keep no answers.

| Column | Type | Constraints |
|---|---|---|
| attempt_id | uuid | PK part, FK to `quiz_attempts(id)` on delete cascade |
| position | int | PK part |
| prompt, answer | text | copies, because the creator may change the quiz before marking. `answer` up to 1000 characters |
| is_typed | boolean | |
| is_right | boolean | null until a typed answer is marked |

### `public.certificate_designs` (Phase 7)

One row per saved design. A design never changes: saving makes a new row, and old rows that no certificate uses are deleted. So a certificate keeps the design an admin approved.

| Column | Type | Rules |
|---|---|---|
| `id` | uuid | Primary key |
| `course_id` | uuid | References `courses`, cascade |
| `is_current` | boolean | At most one per course. Without one the course gives no certificate |
| `template` | text | `classic`, `modern` or `night`, or null for an uploaded picture |
| `picture` | text | A PNG in base64, at most 2,100,000 characters (about 1.5 MB). Exactly one of `template` and `picture` is set |
| `font` | text | `plex`, `amiri`, `kufi` or `ruqaa` |
| `name_x`, `name_y`, `name_size`, `name_color` | real, text | Where the name goes on an uploaded picture, as parts of its width and height |
| `created_at` | timestamptz | |

### `public.certificates` (Phase 7)

| Column | Type | Rules |
|---|---|---|
| `id` | uuid | Primary key |
| `user_id` | uuid | References `profiles`, cascade |
| `course_id` | uuid | References `courses`, cascade. Unique together with `user_id` |
| `design_id` | uuid | References `certificate_designs` |
| `name` | text | 2 to 60 characters on one line, typed by the learner. Only the learner can read it |
| `course_title`, `course_language`, `creator_nickname` | text | As they were on the day, because a course can change or close |
| `created_at` | timestamptz | |

A certificate stays when the course closes or goes back to draft. It is deleted with the learner's account, and with the course.

### `public.reports` (Phase 4)

| Column | Type | Constraints |
|---|---|---|
| id | uuid | PK |
| course_id | uuid | FK to `courses(id)` on delete cascade. Empty only for the reason `ai` (Phase 8) |
| reporter_id | uuid | nullable, default `auth.uid()`, FK to `profiles(id)` on delete set null |
| reason | text | check in (`inappropriate`, `copyright`, `misleading`, `spam`, `creator`, `other`, `ai`). `creator` is about the person, not the course. `ai` is about a suggestion of the AI helper |
| details | text | default `''`, up to 1000 characters, or 10000 for `ai`, which carries the suggestion |
| status | report_status | default `open` |
| created_at | timestamptz | |
| resolved_at | timestamptz | nullable |

Unique `(course_id, reporter_id) where status = 'open'`: one open report per user and course. Index: `(created_at) where status = 'open'`.

### `public.blocked_creators` (Phase 4)

| Column | Type | Constraints |
|---|---|---|
| user_id | uuid | PK part, default `auth.uid()`, FK to `profiles(id)` on delete cascade |
| creator_id | uuid | PK part, FK to `profiles(id)` on delete cascade |
| created_at | timestamptz | |

Check `user_id <> creator_id`. Index: `(creator_id)`.

### Phase 10 tables

- `entrance_questions`, `entrance_choices`, `entrance_answer_keys`: as `questions`, `answer_choices` and `answer_keys`, but for one course (`course_id`) and only multiple choice and true/false. `courses.entrance_pass_percent` holds the pass mark, default 70.
- `entrance_passes (user_id, course_id, passed_at)`: one row per learner who passed. `entrance_attempts (user_id, course_id, score, created_at)`: for the limit of 10 an hour.
- `course_reviews (user_id, course_id, stars 1 to 5, body up to 300 characters, created_at, updated_at)`, primary key `(user_id, course_id)`, FK to `profiles` and `courses` on delete cascade.
- `reports` gains `review_user_id` and the reason `review`. A review report always names the review. One open report per reporter and review, and the old one open report per reporter and course for the other reasons.

### Phase 11 tables

- `lesson_files (id, lesson_id, kind 'book' or 'recording', title, drive_id, path, created_at)`: exactly one of `drive_id` (a file on Google Drive) and `path` (in the bucket `course-files`). One book per book lesson, at most 5 recordings per video lesson. A trigger checks the kind and that the file is in the folder of its own course. Who can read a lesson can read its files.
- `course_intros (course_id PK, cover_path, color, tagline, audience, outcomes)`: readable by everyone who can see the course, written by its creator while the course can be edited.
- `private.quiz_writer_uses`: for the limit of 20 AI quiz requests in 24 hours.
- Private bucket `course-files`: PDF, MP3, M4A and PNG (covers), and MP4 files from before `20261230230000`, up to 50 MB each, 200 MB per creator, named `<course id>/<random id>.<type>`. Files that no lesson and no intro page uses are listed by `unused_course_files()` after one day, and the function `clean-files` deletes them once a day.

### Phase 12 tables

- `lessons.unlocks_next` (FR-76): everything after this item stays hidden until its quiz is passed. `private.is_reached` decides, and is used by the read policies of `sections` and `lessons` (questions, choices and files follow the lessons) and by `private.is_published_lesson`, which guards progress and answers. The computed field `courses.hidden_items` tells the app only how many items are still hidden.
- `lessons.read_minutes_from`, `lessons.read_minutes_to` (FR-73): about how long a book takes to read, in minutes, at most 6000. Both or none, and only for a book. Books from before FR-73 have none.
- `create_planned_course` takes `minutes`, the course time that the creator accepted (FR-74). The lengths of the videos are never sent to the database.
- `lessons.is_media`: a lesson with own files and without YouTube. `lesson_files.is_audio`: sound or video. For uploads the database sets it from the ending.
- `entrance_questions` can be typed. `entrance_attempts` gains `mark_id`, `is_waiting`, `score` and `passed`. `entrance_attempt_answers` holds typed answers only until they are marked.
- `course_intros.color`: one of six names or `#RRGGBB`.
- `reports` gains `profile_user_id` and the reason `profile`, with one open report per reporter and person.
- `app_feedback (id, user_id, kind, body, created_at, done_at)`: only admins can read it. `user_id` becomes empty when the account is deleted.

### Phase 13 tables
- `public.question_results` (user_id, question_id, first_right, last_right, answered_at): right or wrong for each question with choices, never the chosen answer. Written by `submit_quiz` and `practice_question`. `last_right = false` is the practice list, `first_right` gives the hardest questions. Changing a quiz makes new questions, so their results start again.
- `private.study_times` (user_id, studied_at): quarters of an hour in which the user answered a quiz, practised or read a new page. `get_my_streak` turns them into days on the clock of the phone.
- `public.lesson_notes` (user_id, lesson_id, body, updated_at): one private note per lesson.
- `certificates.code`: 12 random hexadecimal characters, unique.

## View for Home

`course_cards` has one row per published course that is open: title, language, creator nickname, number of lessons and of separate quizzes, closing time, opening time (null once the course is open), and the video ID for the picture (the trailer, or else the first lesson). Before the opening it has no picture without a trailer. `private.course_contents()` counts the lessons, because learners cannot read them yet. It uses `security_invoker`, so it obeys the same permissions as the tables behind it. `upcoming_at` is a computed column of `courses` with the same opening time, for the course page. The app uses these instead of comparing `opens_at` with the clock of the phone.

## Search

`search_courses` compares texts in a simplified form made by `private.search_text`: no letter case, vowel marks, punctuation or leading "ال", and one form of alef, yeh, teh marbuta, hamza and digits. The form of titles and descriptions is stored, so it is calculated only when they change.

Every searched word must fit somewhere. A word fits if it is found as typed, or with one wrong letter (from 4 letters) or two (from 6 letters), but the first letter must be right. A title counts most, then the nickname, a lesson, and the description. The function has no special rights, so RLS decides what can be found.

It reads every open course on each search. That is fine for some thousand courses. Beyond that it needs an index.

## Server functions

Operations that need a rule checked run as Postgres functions, called with `supabase.rpc(...)`. Think of them as stored procedures.

| Function | Phase | Who | What it does |
|---|---|---|---|
| `am_i_admin()` | 1 | Anyone signed in | Returns true or false for the caller only |
| `get_my_learning()` | 2 | Learner | Started courses with progress. Unavailable courses are returned without a title, closed ones with it. A course that opens later has its opening time |
| `save_watch_progress(lesson_id, ranges, duration)` | 2 | Learner | Merges played ranges, sets `watched_at` at 90%, and completes the lesson if its quiz, if any, was passed. Returns `watched_seconds`, `is_watched`, `completed` and `accepted`. Opening a lesson sends no ranges, which starts it |
| `submit_quiz(lesson_id, answers)` | 3 | Learner | Needs an answer to every question. Grades, stores the attempt, and completes the lesson if it is passed and watched. Returns the score, `passed`, `completed` and right/wrong per question. It also starts the lesson. The 31st attempt of a user within an hour is refused with `CT002`. With a typed question the attempt waits without a score, and another one is refused with `CT004` |
| `get_attempts_to_mark(offset, limit)` | 7 | Course owner | Typed answers that wait in the caller's own courses, oldest first, without saying who the learner is |
| `mark_attempt(attempt_id, marks)` | 7 | Course owner | Marks every typed answer, sets the score, and completes the lesson if it is passed. Final: a second time gives `CT001` |
| `save_quiz(lesson_id, quiz)` | 4 | Course owner | Replaces a lesson's questions, choices and keys in one transaction. Up to 50 questions, and an empty list removes the quiz. The server writes "True" and "False" in the course language |
| `reorder_sections(...)`, `reorder_lessons(...)` | 4 | Course owner | Changes positions in one transaction |
| `submit_course(id)` | 4 | Course owner | Validates, then sets `pending_review`. Returns what is missing: `no_sections`, `empty_section`, `empty_quiz`, `missing_answer`, `certificate_without_quiz`, `closing_passed`. An empty list means submitted |
| `am_i_trusted()` | FR-70 | Anyone signed in | Whether the user is trusted. `submit_course` of a trusted account publishes at once and leaves `reviewed_at` null |
| `use_ai_helper(p_count)` | 8 | Creators | Raises an error when the caller may not use the AI helper now, and counts a use if asked. Called by the function `course-chat` (and `organize-course`, for app versions before 1.4.0) with the session of the user |
| `use_help_assistant()` | After 8 | Anyone signed in | Counts a question to the help assistant, or refuses it: `CT006` after 10 of the caller in 24 hours, `CT007` after 300 of everyone. Called by the function `answer-question` with the session of the user |
| `create_planned_course(p_plan)` | 8 | Creators | Saves a checked plan as a draft, completely or not at all. Runs as the caller, so all policies apply |
| `reopen_course(id, days, closes_at)` | 6 | Course owner | Opens a closed course again, for some days or until a chosen time. Null for both means for good. An open course is refused |
| `get_creator_card(user_id)` | 7 | Learner | Picture and number of learners of someone with an open course, of oneself, or for an admin of anyone. The app turns the number into a rank, so a rank is never stored |
| `remove_profile_picture(user_id)` | 7 | Admin | Deletes someone's picture |
| `save_certificate(course_id, design)` | 7 | Course owner | Saves a design while the course can be edited. Null turns the certificate off |
| `get_certificate_progress(course_id)` | 7 | Learner | Number of quizzes of an open course, and how many the caller passed. No row when the course gives no certificate |
| `claim_certificate(course_id, name)` | 7 | Registered learner | Gives the certificate after every quiz is passed. The name is final, and a second call changes nothing |
| `apply_as_creator(full_name, subject, motivation, link)` | 6 | Registered, with a nickname | Sends an application, or a new one after a refusal |
| `review_application(user_id, approve, reason, submitted_at)` | 6 | Admin | Approves or refuses. An outdated `submitted_at` is refused with `CT001`, as in `review_course` |
| `get_trending_courses()` | 9 | Learner | The Trending row (FR-57): up to 5 course cards, or none. Runs as the caller over `course_cards`, so blocked, closed and unopened courses are gone. The counting is in `private.trending_course_ids()`, which returns only an order, never a number of learners |
| `save_entrance_exam(course_id, exam, pass_percent)` | 10 | Course owner | Replaces the entrance exam while the course can be edited. An empty exam removes it |
| `submit_entrance_exam(course_id, answers)` | 10 | Learner | Grades every question and returns only the score and whether it passed. `CT002` after 10 attempts in an hour |
| `has_entered_course(course_id)` | 10 | Learner | Whether the caller passed the exam or had already started |
| `get_course_stats(course_id)` | 10 | Course owner, admin | Learners, guests, starts in 7 days, finished, certificates, entrance passes |
| `get_hardest_questions(course_id)` | 13 | Course owner, admin | Up to 10 questions with the share of wrong first answers, from 3 learners |
| `copy_course(course_id)` | 13 | Course owner who may create courses | Makes a draft with the same content and returns its ID |
| `practice_question(question_id, choice_id)` | 13 | Whoever got that question wrong | Right or wrong |
| `get_my_streak(offset_minutes)` | 13 | Everyone, for themselves | Days in a row, and whether today counts already |
| `save_note(lesson_id, body)` | 13 | Everyone who can open the lesson | Saves the own note. Empty removes it |
| `check_certificate(code)` | 13 | Everyone with a session, also guests | What is written on the certificate, or nothing |
| `get_my_due_items()` | 13 | Everyone, for themselves | Unfinished items with a day in the future, in started courses |
| `get_course_learners(course_id, offset, limit)` | 10 | Course owner, admin | Registered learners with a nickname: lessons completed, last activity, certificate. Never an email |
| `save_review(course_id, stars, body)`, `delete_my_review(course_id)` | 10 | Registered starter, not the owner | Writes or deletes the caller's own review. Links and emails are refused with `22023` |
| `get_course_rating(course_id)` | 10 | Learner | Average and count, only from 3 reviews |
| `report_review(course_id, user_id)`, `remove_review(course_id, user_id)` | 10 | Anyone signed in / admin | Reports a review of someone else with a copy of its text / deletes it and closes its reports |
| `get_profile(user_id)` | 12 | Anyone signed in | What a profile page shows. The email only if the person turned it on and confirmed it |
| `creator_badge(card)`, `author_badge(review)` | FR-71 | Anyone signed in | Extra columns of `course_cards` and `course_reviews`: `admin`, `trusted` or null. `get_profile` and `get_creator_card` return the same as `badge` |
| `report_profile(user_id)`, `clear_profile(user_id)` | 12 | Anyone signed in / admin | Reports someone else with a copy of the text / deletes picture, text and link, hides the email and closes the reports |
| `send_feedback(kind, body)`, `finish_feedback(id)` | 12 | Anyone signed in / admin | Sends a message, at most 5 a day per person and 200 in total (`CT006`) / marks it as done |
| `get_my_entrance(course_id)` | 12 | Learner | Whether the last attempt still waits, its score and result |
| `save_book_progress(lesson_id, pages, last_page, page_count)` | 11 | Learner | Adds the pages that were open. 90% finish the book |
| `use_quiz_writer()` | 11 | Approved creator | Counts one request for an AI quiz, at most 20 in 24 hours |
| `unused_course_files()` | 11 | Server only | Names files that can be deleted |
| `search_courses(query, language, offset, limit, min_minutes, max_minutes)` | 6 | Learner | Open courses that fit, best first. See "Search" |
| `return_course_to_draft(id)` | 4 | Course owner | Withdraws a submission, or reopens a published course |
| `review_course(id, approve, reason, submitted_at)` | 4 | Admin | Publishes or rejects the submission made at `submitted_at`. If the course was resubmitted or handled since then, it refuses with `CT001`, so an admin never approves a version they did not see. An approval after the chosen closing time is refused with `CT005` |
| `remove_course(id, reason)` | 4 | Admin | Takes down a published course, resolves its open reports and ends the trust of its creator |
| `set_trusted(user_id, trusted)`, `trust_nickname(nickname)`, `get_trusted_accounts(offset, limit)` | FR-70 | Admin | Gives or ends trust, and lists trusted accounts. Refuses guests and people without a nickname with `CT008` |
| `delete_my_account()` | 5 | Any user, own account | Deletes the user with their profile, progress, attempts, blocks, courses and sign-in log. Their reports stay without a name. A registered user must have logged in during the last 5 minutes, otherwise it refuses with `CT003` |
| `private.delete_old_guests()` | 5 | `pg_cron`, every night | Deletes guests that were not used for 180 days |
| `private.delete_old_sign_in_log()` | 5 | `pg_cron`, every night | Deletes entries older than 30 days from Supabase's sign-in log, which contains emails |
| `dismiss_report(id)` | 4 | Admin | Closes a report |
| `get_creator_email(user_id)` | 4 | Admin | Returns one creator's email |

New sections and lessons go to the end: a trigger sets `position`, which app users cannot write.

If a creator removes a quiz, learners who had already watched that lesson complete it when the course is approved again. A course that is approved again keeps its first `published_at`, so editing does not move it to the top of Home.

### How far watch tracking can be trusted

The phone reports which seconds were played, so a skilled user could send false data. The server limits this: ranges must fit inside the video, and new seconds cannot exceed twice the real time since the last save (YouTube allows 2x speed), plus 10 seconds. If more arrive, `accepted` is false and the app sends them again later. The video length also comes from the phone, because we may not store it. Cheating only affects the cheater's own progress, and version 1 has no certificates, so this is enough.

## What was tested

On 2026-12-26 a cut-down version of the riskiest parts ran in an in-memory Postgres (PGlite), not in Supabase. These behaved as designed:
- nickname format, reserved words, and clashes by case and alef
- a user editing another profile, reading emails, reading or joining `admins`, publishing their own course
- a guest creating a course
- watched-range merging, and an answer key pointing at another question's choice

Phase 1 repeats the Phase 1 checks as permanent tests against real Supabase.
