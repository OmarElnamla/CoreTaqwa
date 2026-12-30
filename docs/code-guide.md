# TaqwaCore code guide

This guide explains every part of the code in simple words, so that you can explain it to someone else. It assumes that you know some C#, Java, TypeScript or SQL, and nothing about Flutter. It describes version 1.5.0.

**How to use it:** learn sections 1 to 4 well. They are enough for most talks. Use sections 5 to 9 to look things up. Section 10 has the questions people usually ask.

1. [Explain it in 30 seconds](#1-explain-it-in-30-seconds)
2. [The big picture](#2-the-big-picture)
3. [Flutter words, in terms you know](#3-flutter-words-in-terms-you-know)
4. [Five stories that show how it works](#4-five-stories-that-show-how-it-works)
5. [The app, folder by folder](#5-the-app-folder-by-folder)
6. [The database](#6-the-database)
7. [The server functions with AI](#7-the-server-functions-with-ai)
8. [Security](#8-security)
9. [Tests, texts and other files](#9-tests-texts-and-other-files)
10. [Questions people will ask](#10-questions-people-will-ask)
11. [A plan for learning the code](#11-a-plan-for-learning-the-code)

## 1. Explain it in 30 seconds

> TaqwaCore is a learning app in Arabic and English. Creators turn YouTube videos, books and their own files into courses with quizzes. Learners watch, take the quizzes and can get a certificate. The app on the phone is written in Flutter. The accounts, courses and grades are in a Postgres database at Supabase. The database itself checks who may do what, and it grades the quizzes, so a changed app can't cheat.

**If they want numbers:** about 27,000 lines of Dart in the app, 39 database scripts, 5 small server functions, and more than 500 app tests and 800 database tests.

## 2. The big picture

```mermaid
flowchart LR
    A[App on the phone<br>Flutter] -->|sign in| B[Supabase Auth]
    A -->|read tables, call functions| C[(Postgres database)]
    A -->|upload and open files| D[Supabase Storage]
    A -->|ask the AI| E[Edge functions]
    E -->|check the daily limit| C
    E --> F[Outside AI service]
    E --> G[YouTube Data API]
    A -->|play videos| H[YouTube player]
```

| Part | Where | Job | Language |
|---|---|---|---|
| App | [lib/](../lib) | Everything the user sees | Dart |
| Database | [supabase/migrations/](../supabase/migrations) | Stores data, checks permissions, grades | SQL |
| Edge functions | [supabase/functions/](../supabase/functions) | Talk to the AI and YouTube with secret keys | TypeScript |
| Tests | [test/](../test), [supabase/tests/](../supabase/tests) | Prove that it works | Dart, SQL |

**The most important idea:** the app is only the front. Anyone can change an app on their own phone, so the server never trusts it. The app *asks*, and the database *decides*.

There is no server program of our own between the app and the database. With C# you might write an API with controllers. Here Supabase makes the API from the tables, and our rules live inside the database.

## 3. Flutter words, in terms you know

| Word | Simple meaning | Like |
|---|---|---|
| **Dart** | The language | C# or Java with some TypeScript |
| **Flutter** | The toolkit that draws the screens | React Native, WPF |
| **Widget** | One piece of a screen: a text, a button, a whole page. Widgets contain widgets | A React component |
| **`build()`** | Returns what the widget looks like now. Flutter calls it again when something changes | `render()` |
| **`Future`, `await`** | A value that comes later | `Task` in C#, `Promise` in TypeScript |
| **`String?`** | May be null. Without `?` it can't be | Nullable types in C# |
| **`sealed class`** | A fixed list of cases. The compiler complains if you forget one | A union type in TypeScript |
| **Riverpod** | The package that holds data and gives it to the screens | Dependency injection plus a store |
| **Provider** | One thing that Riverpod holds, such as "the list of courses" | A registered service, or a store |
| **`ref.watch(x)`** | "Give me x, and rebuild me when it changes" | A hook |
| **Notifier, controller** | A class with a state and methods that change it | A view model |
| **go_router** | Turns an address such as `/home/course/5` into a page | React Router |
| **`AsyncValue`** | Loading, data or error, in one type | `{loading, data, error}` |
| **ARB file** | A list of texts in one language | A `.resx` file |

### The three layers

Almost every feature has the same three folders. This is the pattern to explain, because once people know it they can find anything.

```text
features/quizzes/
  domain/         What a quiz IS. Plain classes, no screen, no internet
  data/           Where it COMES FROM. The only place that talks to Supabase
  presentation/   What it LOOKS LIKE. Screens, and the controllers behind them
```

The data moves in one direction:

```text
User taps  ->  Screen  ->  Controller  ->  Repository  ->  Supabase
Screen redraws  <-  new state  <-  a plain class, or an AppFailure
```

**Why do it this way?** A screen never knows that Supabase exists. In tests we replace the repository with a fake one, so the whole app runs in seconds without internet. If we changed the server one day, only the `data` folders would change.

## 4. Five stories that show how it works

If you can tell these five, you can explain the app.

### Story 1: The app starts

1. [main.dart](../lib/main.dart) opens the small settings on the phone (language, theme) and starts the app.
2. [app.dart](../lib/app/app.dart) sets the theme, the language and the direction, right to left for Arabic.
3. [auth_controller.dart](../lib/features/auth/presentation/auth_controller.dart) looks for a saved login. The answer is one of five states in [auth_status.dart](../lib/features/auth/domain/auth_status.dart): `Restoring`, `NoSession`, `Guest`, `PasswordPending` or `Registered`.
4. `redirectFor` in [routes.dart](../lib/app/routes.dart) picks the page. No session means the first pages, a guest goes to Home, and a guest who tries an admin page goes back to Profile.

**The point:** one function decides who may see which page, so no screen has to check it.

### Story 2: A learner takes a quiz

1. [quiz_section.dart](../lib/features/lessons/presentation/quiz_section.dart) shows one question at a time.
2. [quiz_controller.dart](../lib/features/quizzes/presentation/quiz_controller.dart) remembers the answers.
3. On Submit, [quiz_repository.dart](../lib/features/quizzes/data/quiz_repository.dart) sends the chosen IDs to the database function `submit_quiz`.
4. The database checks that the lesson is open to this user, that they have an attempt left, and that every question has an answer. Then it compares with the right answers and saves the score.
5. The app gets the score and which questions were right.

**The point:** the right answers are never sent to a learner's phone. They are in a separate table, `answer_keys`, that learners can't read. Even someone who takes the app apart won't find them.

### Story 3: Watching a video

1. The YouTube player says where it is about ten times a second.
2. [watch_tracker.dart](../lib/features/lessons/domain/watch_tracker.dart) counts only movement that is as slow as real playing. If you jump forward, those seconds don't count.
3. [progress_controller.dart](../lib/features/lessons/presentation/progress_controller.dart) sends ranges such as "10 to 45" to the server. Without internet it keeps them on the phone and sends them later.
4. The database joins all ranges. At 90% the lesson is watched. If it has a quiz, that must be passed too.

**The point:** ranges can be joined without counting anything twice. If you watch the same minute five times, it is still one minute.

### Story 4: A creator publishes a course

1. A person sends an application, and an admin accepts it.
2. The creator builds a course by hand or in the chat with the AI. It starts as a `draft`.
3. "Submit" calls `submit_course`. The database looks for problems, such as an empty section, and sets it to `pending_review`.
4. An admin approves it, and it becomes `published`. Accounts that an admin trusts skip this step.
5. To change it later, the creator takes it back to draft first.

**The point:** a course is always in exactly one state, and only the database can move it to the next one.

### Story 5: The chat with the AI

1. The creator writes a message. The app sends it with the course so far to the function `course-chat`.
2. The function asks the database whether this person may use the AI, and whether today's limit is reached.
3. It reads the titles and descriptions of the videos from YouTube. It removes emails, links and long numbers from the message.
4. It sends everything to the AI and asks for an answer in a fixed form (JSON). Then it checks that answer. For example, the AI can't add a video that nobody gave it.
5. The app shows the new course. Nothing is saved until the creator says so.

**The point:** the AI only suggests. Our code checks its answer, and a person decides.

## 5. The app, folder by folder

`lib` has three parts: `app` (the frame), `core` (tools that every feature shares) and `features` (what users can do). `core` never uses anything from `features`.

### `lib/app`: the frame

| File | What it does |
|---|---|
| [app.dart](../lib/app/app.dart) | The root: theme, language, navigation |
| [app_shell.dart](../lib/app/app_shell.dart) | The four tabs, at the bottom on phones and at the side on wide screens |
| [router.dart](../lib/app/router.dart) | Connects every address to its screen |
| [routes.dart](../lib/app/routes.dart) | All addresses in one place, who may open them, and links from outside |

### `lib/core`: shared tools

**`config`, `errors`, `settings`, `links`, `reminders`, `ranks`**

| File | What it does |
|---|---|
| [env.dart](../lib/core/config/env.dart) | Reads the server address and public key that are given when the app is built |
| [app_failure.dart](../lib/core/errors/app_failure.dart) | Every error the app knows: offline, not allowed, too many attempts and so on |
| [supabase_guard.dart](../lib/core/errors/supabase_guard.dart) | Wraps server calls and turns any technical error into an `AppFailure` |
| [failure_message.dart](../lib/core/errors/failure_message.dart) | Turns an `AppFailure` into a friendly sentence in Arabic or English |
| [settings_store.dart](../lib/core/settings/settings_store.dart) | Small settings saved on the phone |
| [language.dart](../lib/core/settings/language.dart) | The chosen language |
| [theme_mode.dart](../lib/core/settings/theme_mode.dart) | Light, dark or like the phone |
| [links.dart](../lib/core/links/links.dart) | Every web address the app opens |
| [text_sharer.dart](../lib/core/links/text_sharer.dart) | Opens the phone's share menu |
| [reminder_scheduler.dart](../lib/core/reminders/reminder_scheduler.dart) | Asks the phone to show a message later. No server is needed |
| [rank.dart](../lib/core/ranks/rank.dart) | Turns a number of learners into a rank such as Teacher |

**`theme`: how it looks**

| File | What it does |
|---|---|
| [app_theme.dart](../lib/core/theme/app_theme.dart) | All colors and the style of buttons, cards and fields, light and dark |
| [tokens.dart](../lib/core/theme/tokens.dart) | Standard distances and corner sizes, so that screens look alike |
| [intro_colors.dart](../lib/core/theme/intro_colors.dart) | The color a creator picks for a course, with text that stays readable on it |

**`video`, `files`, `pictures`, `certificates`**

| File | What it does |
|---|---|
| [lesson_player.dart](../lib/core/video/lesson_player.dart) | The YouTube player. The only file that uses the YouTube package |
| [media_player.dart](../lib/core/video/media_player.dart) | Plays the creator's own video and sound files |
| [video_stage.dart](../lib/core/video/video_stage.dart) | Gives the player its place and size on the screen |
| [book_view.dart](../lib/core/files/book_view.dart) | Shows a PDF. The only file that uses the PDF package |
| [course_file.dart](../lib/core/files/course_file.dart) | Describes a file that was uploaded or is on Google Drive |
| [file_chooser.dart](../lib/core/files/file_chooser.dart) | Lets the user pick a file |
| [reading_time.dart](../lib/core/files/reading_time.dart) | "About 1 to 3 hours" for a book |
| [picture_picker.dart](../lib/core/pictures/picture_picker.dart) | Picks a picture, makes it small and removes hidden data such as the place |
| [crop_screen.dart](../lib/core/pictures/crop_screen.dart) | Move, zoom and turn a picture in a frame |
| [certificate_design.dart](../lib/core/certificates/certificate_design.dart) | The design: template or own picture, font, color, place of the name |
| [certificate_view.dart](../lib/core/certificates/certificate_view.dart) | Draws the certificate |
| [certificate_sharer.dart](../lib/core/certificates/certificate_sharer.dart) | Shares it as a picture |

**`widgets`: building blocks that many screens use**

| File | What it shows |
|---|---|
| [account_badge.dart](../lib/core/widgets/account_badge.dart) | "Admin" or "Trusted" next to a name |
| [avatar.dart](../lib/core/widgets/avatar.dart) | A profile picture, or the first letter |
| [brand_header.dart](../lib/core/widgets/brand_header.dart), [brand_mark.dart](../lib/core/widgets/brand_mark.dart), [brand_title.dart](../lib/core/widgets/brand_title.dart) | The colored top of a page, the app's name, the title of a tab |
| [closing_tag.dart](../lib/core/widgets/closing_tag.dart), [due_tag.dart](../lib/core/widgets/due_tag.dart), [tag.dart](../lib/core/widgets/tag.dart) | "Closes in 3 days", "Finish by" or "Late", and other small facts |
| [course_row.dart](../lib/core/widgets/course_row.dart) | A course in a list |
| [course_text.dart](../lib/core/widgets/course_text.dart), [user_text.dart](../lib/core/widgets/user_text.dart) | Text by a creator or user, in the direction of its own language |
| [course_time.dart](../lib/core/widgets/course_time.dart) | "1 hour 30 minutes" |
| [creator_line.dart](../lib/core/widgets/creator_line.dart) | Who made a course, with rank and learners |
| [dialogs.dart](../lib/core/widgets/dialogs.dart) | "Are you sure?" and similar windows |
| [form_page.dart](../lib/core/widgets/form_page.dart) | The layout of every form |
| [learning_path.dart](../lib/core/widgets/learning_path.dart) | The decorative line in Profile |
| [list_group.dart](../lib/core/widgets/list_group.dart) | Rows in one card |
| [paged_list.dart](../lib/core/widgets/paged_list.dart) | A long list that loads more while you scroll |
| [progress_marker.dart](../lib/core/widgets/progress_marker.dart), [progress_summary.dart](../lib/core/widgets/progress_summary.dart) | The circle or diamond of an item, and the progress bar |
| [state_views.dart](../lib/core/widgets/state_views.dart) | Loading, empty, offline and error views |
| [text_limit.dart](../lib/core/widgets/text_limit.dart) | Stops typing at the same length as the database |
| [video_thumbnail.dart](../lib/core/widgets/video_thumbnail.dart), [youtube_logo.dart](../lib/core/widgets/youtube_logo.dart) | A picture from YouTube with its source, and the logo that YouTube asks for |

### `lib/features`: what users can do

**`auth`: guests, accounts and login.** A guest is a real user on the server, only without an email. When a guest signs up, the same user gets an email, so the progress stays.

| File | What it does |
|---|---|
| [auth_repository.dart](../lib/features/auth/data/auth_repository.dart) | All calls for login, codes, passwords and deleting an account |
| [google_accounts.dart](../lib/features/auth/data/google_accounts.dart) | Opens Google's own account window |
| [auth_status.dart](../lib/features/auth/domain/auth_status.dart) | The five states of a user |
| [auth_validation.dart](../lib/features/auth/domain/auth_validation.dart) | Quick checks of an email and password |
| [auth_controller.dart](../lib/features/auth/presentation/auth_controller.dart) | Holds the current state. Many parts of the app watch it |
| [auth_dialogs.dart](../lib/features/auth/presentation/auth_dialogs.dart), [auth_fields.dart](../lib/features/auth/presentation/auth_fields.dart), [google_button.dart](../lib/features/auth/presentation/google_button.dart) | Warnings, email and password fields, the Google button |
| [splash_screen.dart](../lib/features/auth/presentation/splash_screen.dart), [welcome_screen.dart](../lib/features/auth/presentation/welcome_screen.dart), [log_in_screen.dart](../lib/features/auth/presentation/log_in_screen.dart), [email_screen.dart](../lib/features/auth/presentation/email_screen.dart), [code_screen.dart](../lib/features/auth/presentation/code_screen.dart), [set_password_screen.dart](../lib/features/auth/presentation/set_password_screen.dart), [delete_account_screen.dart](../lib/features/auth/presentation/delete_account_screen.dart) | One page for each step |

**`onboarding`, `home`, `learning`: finding courses**

| File | What it does |
|---|---|
| [onboarding_screen.dart](../lib/features/onboarding/presentation/onboarding_screen.dart) | The first pages: language, then a short introduction |
| [home_screen.dart](../lib/features/home/presentation/home_screen.dart) | Search, Trending, Continue, filters and all courses |
| [learning_screen.dart](../lib/features/learning/presentation/learning_screen.dart) | The courses you started |

**`courses`: one course, as learners see it**

| File | What it does |
|---|---|
| [course_repository.dart](../lib/features/courses/data/course_repository.dart) | Loads lists, searches, and one course with its sections |
| [course_file_repository.dart](../lib/features/courses/data/course_file_repository.dart) | Uploads and opens books, recordings and covers |
| [course.dart](../lib/features/courses/domain/course.dart) | The classes for a course, section, lesson and progress |
| [course_intro.dart](../lib/features/courses/domain/course_intro.dart), [group_link.dart](../lib/features/courses/domain/group_link.dart) | The intro page, and a WhatsApp or Telegram link |
| [course_providers.dart](../lib/features/courses/presentation/course_providers.dart) | Gives this data to the screens |
| [course_screen.dart](../lib/features/courses/presentation/course_screen.dart) | The course page |
| [course_hero.dart](../lib/features/courses/presentation/course_hero.dart), [locked_rest.dart](../lib/features/courses/presentation/locked_rest.dart) | Its colored top, and "Pass this quiz to see the rest" |

**`lessons`: watching and reading**

| File | What it does |
|---|---|
| [progress_repository.dart](../lib/features/lessons/data/progress_repository.dart) | Sends watched seconds and read pages |
| [pending_progress_store.dart](../lib/features/lessons/data/pending_progress_store.dart) | Keeps progress on the phone until it is sent |
| [watch_tracker.dart](../lib/features/lessons/domain/watch_tracker.dart) | Works out which seconds were really played (story 3) |
| [progress_controller.dart](../lib/features/lessons/presentation/progress_controller.dart) | The queue that sends progress and tries again |
| [book_progress_controller.dart](../lib/features/lessons/presentation/book_progress_controller.dart), [book_reader_screen.dart](../lib/features/lessons/presentation/book_reader_screen.dart) | The same for pages, and the page that shows the book |
| [lesson_screen.dart](../lib/features/lessons/presentation/lesson_screen.dart) | The lesson page: player, progress, quiz, next lesson |
| [quiz_section.dart](../lib/features/lessons/presentation/quiz_section.dart) | The quiz under a lesson, and its result |
| [recordings_section.dart](../lib/features/lessons/presentation/recordings_section.dart) | Files of the creator to download |

**`quizzes`: answering questions**

| File | What it does |
|---|---|
| [quiz_repository.dart](../lib/features/quizzes/data/quiz_repository.dart) | Loads a quiz without its answers, and submits |
| [quiz.dart](../lib/features/quizzes/domain/quiz.dart) | The classes for a quiz, question, choice and result |
| [quiz_controller.dart](../lib/features/quizzes/presentation/quiz_controller.dart) | Remembers the answers and the current question |
| [choice_card.dart](../lib/features/quizzes/presentation/choice_card.dart) | One answer that can be tapped |

**`study`: practice, streak, notes and reminders**

| File | What it does |
|---|---|
| [study_repository.dart](../lib/features/study/data/study_repository.dart) | All its server calls |
| [study.dart](../lib/features/study/domain/study.dart) | The classes: streak, mistake, note, item with a finish day |
| [reminder_time.dart](../lib/features/study/domain/reminder_time.dart) | When to remind: 18:00 the day before, or 3 hours before |
| [study_providers.dart](../lib/features/study/presentation/study_providers.dart), [study_links.dart](../lib/features/study/presentation/study_links.dart) | The data, and the rows at the top of My Learning |
| [practice_screen.dart](../lib/features/study/presentation/practice_screen.dart) | Try your wrong answers again |
| [note_section.dart](../lib/features/study/presentation/note_section.dart), [notes_screen.dart](../lib/features/study/presentation/notes_screen.dart) | A note under a lesson, and all notes |
| [reminder_controller.dart](../lib/features/study/presentation/reminder_controller.dart), [reminder_switch.dart](../lib/features/study/presentation/reminder_switch.dart) | Keeps the reminders up to date, and the switch in Profile |

**`certificates`**

| File | What it does |
|---|---|
| [certificate_repository.dart](../lib/features/certificates/data/certificate_repository.dart) | Saves designs, gives and checks certificates |
| [certificate.dart](../lib/features/certificates/domain/certificate.dart) | A certificate, its code, and how far the learner is |
| [certificate_providers.dart](../lib/features/certificates/presentation/certificate_providers.dart) | Gives this data to the screens |
| [certificate_editor_screen.dart](../lib/features/certificates/presentation/certificate_editor_screen.dart) | Where a creator designs it |
| [certificate_screen.dart](../lib/features/certificates/presentation/certificate_screen.dart), [certificates_screen.dart](../lib/features/certificates/presentation/certificates_screen.dart) | One certificate, and all of yours |
| [check_certificate_screen.dart](../lib/features/certificates/presentation/check_certificate_screen.dart) | Is this code real? |

**`creator`: making courses.** The largest feature.

| File | What it does |
|---|---|
| [creator_repository.dart](../lib/features/creator/data/creator_repository.dart) | Saves courses, sections, lessons and quizzes, and submits them |
| [course_plan_repository.dart](../lib/features/creator/data/course_plan_repository.dart) | Talks to the AI functions |
| [managed_course.dart](../lib/features/creator/domain/managed_course.dart) | A course as its creator sees it, with its state |
| [course_plan.dart](../lib/features/creator/domain/course_plan.dart) | A course that the AI suggested and nobody saved yet |
| [creator_application.dart](../lib/features/creator/domain/creator_application.dart), [youtube_link.dart](../lib/features/creator/domain/youtube_link.dart) | The application, and finding the video ID in a link |
| [creator_providers.dart](../lib/features/creator/presentation/creator_providers.dart) | Gives this data to the screens |
| [create_screen.dart](../lib/features/creator/presentation/create_screen.dart), [apply_screen.dart](../lib/features/creator/presentation/apply_screen.dart) | The Create tab, and the application form |
| [course_form_screen.dart](../lib/features/creator/presentation/course_form_screen.dart) | Title, description, language, trailer, opening times |
| [course_editor_screen.dart](../lib/features/creator/presentation/course_editor_screen.dart) | The content of a course and its way to being public |
| [lesson_editor_screen.dart](../lib/features/creator/presentation/lesson_editor_screen.dart), [book_editor_screen.dart](../lib/features/creator/presentation/book_editor_screen.dart), [quiz_editor_screen.dart](../lib/features/creator/presentation/quiz_editor_screen.dart), [intro_editor_screen.dart](../lib/features/creator/presentation/intro_editor_screen.dart) | A form for each kind of content |
| [course_stats_screen.dart](../lib/features/creator/presentation/course_stats_screen.dart) | Numbers, hardest questions and learners |
| [marking_screen.dart](../lib/features/creator/presentation/marking_screen.dart) | Typed answers that the creator marks |
| [plan_course_screen.dart](../lib/features/creator/presentation/plan_course_screen.dart), [plan_chat_view.dart](../lib/features/creator/presentation/plan_chat_view.dart), [plan_quiz_screen.dart](../lib/features/creator/presentation/plan_quiz_screen.dart), [quiz_text_screen.dart](../lib/features/creator/presentation/quiz_text_screen.dart) | The AI helper: the course, the chat, a drafted quiz, and pasting a text for better questions |
| [drag_to_order.dart](../lib/features/creator/presentation/drag_to_order.dart), [lesson_drop_area.dart](../lib/features/creator/presentation/lesson_drop_area.dart), [item_menu.dart](../lib/features/creator/presentation/item_menu.dart) | Hold and drag to change the order, and the menu that does the same |
| [course_status_view.dart](../lib/features/creator/presentation/course_status_view.dart) | Draft, waiting, published or refused |
| [course_text_fields.dart](../lib/features/creator/presentation/course_text_fields.dart), [course_schedule_fields.dart](../lib/features/creator/presentation/course_schedule_fields.dart), [course_time_field.dart](../lib/features/creator/presentation/course_time_field.dart), [due_field.dart](../lib/features/creator/presentation/due_field.dart), [file_source_field.dart](../lib/features/creator/presentation/file_source_field.dart), [number_field.dart](../lib/features/creator/presentation/number_field.dart), [reading_time_field.dart](../lib/features/creator/presentation/reading_time_field.dart), [unlocks_next_field.dart](../lib/features/creator/presentation/unlocks_next_field.dart), [video_link_field.dart](../lib/features/creator/presentation/video_link_field.dart) | Parts of the forms, one for each kind of input |
| [color_picker.dart](../lib/features/creator/presentation/color_picker.dart), [group_link_dialog.dart](../lib/features/creator/presentation/group_link_dialog.dart) | Pick any color, enter a group link |

**`moderation`: keeping the app clean**

| File | What it does |
|---|---|
| [moderation_repository.dart](../lib/features/moderation/data/moderation_repository.dart) | Server calls for admins, reports and blocking |
| [moderation.dart](../lib/features/moderation/domain/moderation.dart), [moderation_providers.dart](../lib/features/moderation/presentation/moderation_providers.dart) | The classes, and the data for the screens |
| [report_screen.dart](../lib/features/moderation/presentation/report_screen.dart), [blocked_creators_screen.dart](../lib/features/moderation/presentation/blocked_creators_screen.dart) | For everyone: report something, undo a block |
| [applications_screen.dart](../lib/features/moderation/presentation/applications_screen.dart), [review_queue_screen.dart](../lib/features/moderation/presentation/review_queue_screen.dart), [review_course_screen.dart](../lib/features/moderation/presentation/review_course_screen.dart), [reports_screen.dart](../lib/features/moderation/presentation/reports_screen.dart), [trusted_accounts_screen.dart](../lib/features/moderation/presentation/trusted_accounts_screen.dart) | For admins |

**`profile`, `reviews`, `feedback`, `help`, `settings`**

| File | What it does |
|---|---|
| [profile_repository.dart](../lib/features/profile/data/profile_repository.dart) | Loads and saves profiles and pictures |
| [profile.dart](../lib/features/profile/domain/profile.dart), [nickname.dart](../lib/features/profile/domain/nickname.dart), [creator_card.dart](../lib/features/profile/domain/creator_card.dart) | A profile, the rules for a nickname, and what learners see about a creator |
| [profile_providers.dart](../lib/features/profile/presentation/profile_providers.dart), [nickname_controller.dart](../lib/features/profile/presentation/nickname_controller.dart), [creator_card_provider.dart](../lib/features/profile/presentation/creator_card_provider.dart) | Give this data to the screens |
| [profile_screen.dart](../lib/features/profile/presentation/profile_screen.dart), [edit_account_screen.dart](../lib/features/profile/presentation/edit_account_screen.dart), [nickname_screen.dart](../lib/features/profile/presentation/nickname_screen.dart), [person_screen.dart](../lib/features/profile/presentation/person_screen.dart), [picture_tile.dart](../lib/features/profile/presentation/picture_tile.dart) | The Profile tab, editing, choosing a nickname, someone's public page, the picture |
| [review_repository.dart](../lib/features/reviews/data/review_repository.dart), [review.dart](../lib/features/reviews/domain/review.dart), [review_providers.dart](../lib/features/reviews/presentation/review_providers.dart), [reviews_section.dart](../lib/features/reviews/presentation/reviews_section.dart) | Stars and short texts under a course |
| [feedback_repository.dart](../lib/features/feedback/data/feedback_repository.dart), [feedback.dart](../lib/features/feedback/domain/feedback.dart), [send_feedback_screen.dart](../lib/features/feedback/presentation/send_feedback_screen.dart), [feedback_inbox_screen.dart](../lib/features/feedback/presentation/feedback_inbox_screen.dart) | Messages about the app to the admins |
| [help_repository.dart](../lib/features/help/data/help_repository.dart), [help_screen.dart](../lib/features/help/presentation/help_screen.dart) | Ready answers, then the help assistant |
| [legal_document.dart](../lib/features/settings/domain/legal_document.dart), [legal_screen.dart](../lib/features/settings/presentation/legal_screen.dart), [legal_document_screen.dart](../lib/features/settings/presentation/legal_document_screen.dart), [settings_controls.dart](../lib/features/settings/presentation/settings_controls.dart) | Privacy policy and terms, and the switches for language and theme |

## 6. The database

A **migration** is an SQL script that changes the database, a bit like a commit. They run in the order of the date in their name. A script that already ran online is never edited, and a change is always a new script. So the folder [supabase/migrations/](../supabase/migrations) is the full history of the database.

### The tables, in groups

| Group | Tables |
|---|---|
| People | `profiles`, `profile_pictures`, `creator_applications`, `blocked_creators`, and the hidden `admins` and `trusted_creators` |
| Courses | `courses` contains `sections`, which contain `lessons`. Also `lesson_files`, `course_intros`, `course_groups` |
| Quizzes | `questions`, `answer_choices`, `answer_keys` (the secret answers), `quiz_attempts`, `attempt_answers` |
| Entrance exams | `entrance_questions`, `entrance_choices`, `entrance_answer_keys`, `entrance_attempts`, `entrance_attempt_answers`, `entrance_passes` |
| Learning | `lesson_progress`, `question_results`, `lesson_notes`, and the hidden `study_times` |
| Certificates | `certificate_designs`, `certificates` |
| Community | `course_reviews`, `reports`, `app_feedback` |
| Limits for the AI | The hidden `ai_uses`, `quiz_writer_uses`, `help_uses` |

A book and a separate quiz are also rows in `lessons`. That is why order, progress and finish days work the same for all of them.

### Four ideas to explain

1. **Row level security (RLS).** Every table has rules about which *rows* a person may read or change. For example: "you may read a note only if it is yours". If the app asks for all notes, the database returns only your own.
2. **Functions.** Important actions are not simple changes to a table. The app calls a function such as `submit_quiz`, which does all checks and saves in one step. In C# this would be a method of a service.
3. **Two schemas.** `public` is what the app can reach. `private` holds the real logic, the list of admins and the limits, and the app can't reach it directly. A public function is a thin door to the private one.
4. **Scheduled jobs.** The database cleans up by itself. For example, it deletes guests who were away for 180 days.

The details of every table and function are in [database.md](database.md).

### The most important functions

| Function | Job |
|---|---|
| `submit_quiz`, `submit_entrance_exam` | Grade answers |
| `save_watch_progress`, `save_book_progress` | Join watched seconds or read pages, and complete the lesson |
| `private.is_published_lesson` | May this user open this lesson now? It checks the state, opening times, entrance exam and quizzes that open the next level |
| `submit_course`, `review_course` | Move a course from draft to published |
| `search_courses` | Search that forgives typing mistakes |
| `get_trending_courses` | Courses that many learners started in the last 14 days |
| `claim_certificate`, `check_certificate` | Give a certificate after all quizzes, and check its code |
| `create_planned_course` | Save a whole course from the AI at once |
| `delete_my_account` | Delete a user and everything that belongs to them |

## 7. The server functions with AI

These are small TypeScript programs that run at Supabase. They exist for one reason: **keys for the AI and YouTube must stay secret**, and anything inside an app can be read by others.

| Folder | Job |
|---|---|
| [course-chat](../supabase/functions/course-chat) | The chat that builds a course. [chat.ts](../supabase/functions/course-chat/chat.ts) has the instructions for the AI and the checks of its answers |
| [draft-quizzes](../supabase/functions/draft-quizzes) | Drafts questions for a video or a pasted text |
| [answer-question](../supabase/functions/answer-question) | The help assistant. [guide.ts](../supabase/functions/answer-question/guide.ts) is everything it knows about the app |
| [organize-course](../supabase/functions/organize-course) | The first AI helper, before the chat. The newest app no longer calls it, but old versions can |
| [clean-files](../supabase/functions/clean-files) | Deletes uploaded files that nothing uses any more. No AI |
| [_shared](../supabase/functions/_shared) | Code they share: asking the AI, reading YouTube, removing private data, reporting problems |

**Did you train the AI?** No, and say so honestly. It is a ready-made model. We wrote instructions and examples for it (a "prompt"), and code that checks what it returns.

## 8. Security

This is the part that impresses people who know programming.

- **The server decides.** The app hides buttons to be friendly, but every rule is checked again in the database.
- **Answers stay secret.** They are in a table that learners can't read.
- **Admin rights are hidden.** The list of admins is in the `private` schema. Nobody can make themselves an admin, not even with a changed app.
- **Emails are private.** Other users see one only if its owner turned that on.
- **The key inside the app is public on purpose.** It only says "this is the TaqwaCore app". The rules in the database protect the data, not that key. The secret keys are only on the server.
- **Limits stop abuse:** 30 quiz attempts an hour, 30 AI chat messages a day, 10 help questions a day.
- **A certificate depends on quizzes, not on watching.** YouTube forbids rewards for watching.

**Be honest about the limits.** An app can never fully prove that someone watched a video, and nobody should call an app "100% secure". More is in [security.md](security.md).

## 9. Tests, texts and other files

| Where | What it is |
|---|---|
| [test/app/](../test/app) | Tests that use the app like a person: tap, type, look. Most run once in Arabic and once in English |
| [test/core/](../test/core), [test/features/](../test/features) | Tests of single parts, such as readable colors |
| [test/helpers/fakes.dart](../test/helpers/fakes.dart) | Pretend servers for those tests |
| [supabase/tests/](../supabase/tests) | Tests of the database: can a stranger read this note? Can a guest make a course? |
| [supabase/functions/tests/](../supabase/functions/tests) | Tests of the AI functions, without calling the AI |
| [lib/l10n/](../lib/l10n) | Every text of the app in `app_en.arb` and `app_ar.arb`. No text is written inside a screen |
| [assets/](../assets) | Fonts, logos, the privacy policy and the terms |
| [android/](../android), [ios/](../ios) | What each phone system needs: name, icon, permissions |
| [pubspec.yaml](../pubspec.yaml) | The version of the app and the packages it uses, like `package.json` |
| [.github/workflows/keep-awake.yml](../.github/workflows/keep-awake.yml) | Visits the server once a day, because the free plan pauses unused projects |
| [tool/legal_pages.dart](../tool/legal_pages.dart) | Makes web pages from the legal texts |
| [docs/](.) | Decisions and instructions. [requirements.md](requirements.md) lists every feature with a number, such as FR-76 |

The download page is in another repository, `coretaqwa-app`.

## 10. Questions people will ask

**Did you write all this code yourself?**
Tell the truth: "I decided what the app does and tested it, and an AI assistant wrote most of the code with me." Many developers work like this. If this is for school or a job, check the rules about AI first.

**Why Flutter?**
One code for Android and iPhone, and it handles Arabic from right to left well. The iPhone version hasn't been built or tested yet.

**Why Supabase and not your own server?**
It gives a database, login and file storage together, with a free plan. It uses Postgres, which is open source, so the data isn't locked in.

**How does Arabic work?**
The code says "start" and "end", never "left" and "right". Flutter turns the whole screen around by itself.

**What happens without internet?**
Videos need internet. Watched progress is kept on the phone and sent later. Every screen has an offline message with a button to try again.

**Can someone cheat in a quiz?**
They can't find the answers in the app. They can still guess again and again, which is why there is a limit, and a creator can allow only one attempt.

**Where are the videos?**
On YouTube or the creator's Google Drive. We don't copy or download them from YouTube.

**What if a thousand people use it?**
The code can handle more users, but the free plans have limits, above all for the AI and downloads. We would pay for a larger plan. It hasn't been tested with that many people.

**What was the hardest part?**
Good examples are counting only what was really watched (story 3), and keeping the grading safe from a changed app (story 2).

**What would you do better?**
Good honest answers: test on more real phones, publish on Google Play, and split the largest files, such as [plan_course_screen.dart](../lib/features/creator/presentation/plan_course_screen.dart).

## 11. A plan for learning the code

Read with the app open next to you.

| Day | Read | You can then explain |
|---|---|---|
| 1 | Sections 1 to 3, then [main.dart](../lib/main.dart) and [routes.dart](../lib/app/routes.dart) | What the app is, and how it starts |
| 2 | Story 2 with its files, from the screen to `submit_quiz` | How a tap travels to the database and back |
| 3 | Story 3 with [watch_tracker.dart](../lib/features/lessons/domain/watch_tracker.dart). It is short and has no screen | How watching is counted |
| 4 | Sections 6 and 8 | The database and the security |
| 5 | Story 5 with [chat.ts](../supabase/functions/course-chat/chat.ts) | What the AI does and doesn't do |

**Try a small change.** Change a text in `lib/l10n/app_en.arb` and `app_ar.arb`, or `Radii.lg` in [tokens.dart](../lib/core/theme/tokens.dart), and run the app. Nothing teaches faster.

**Where do I look if I want to change...**

| I want to change | Go to |
|---|---|
| A text | `lib/l10n/app_en.arb` and `lib/l10n/app_ar.arb` |
| A color | [app_theme.dart](../lib/core/theme/app_theme.dart) |
| What a page looks like | `presentation/` of that feature |
| Who may do something | A new file in [supabase/migrations/](../supabase/migrations) |
| What the help assistant knows | [guide.ts](../supabase/functions/answer-question/guide.ts) |
| How the AI builds courses | [chat.ts](../supabase/functions/course-chat/chat.ts) |
