# Architecture

## Stack

Versions checked on pub.dev and flutter.dev on 2026-12-26. Check again when adding a package.

| Part | Choice | Latest version | Phase |
|---|---|---|---|
| Framework | Flutter stable (Dart 3.14.4) | 3.50.4 | 1 |
| Material widgets | `material_ui`, now separate from the Flutter SDK | 1.14.0 | 1 |
| State | `flutter_riverpod` | 3.5.0 | 1 |
| Navigation | `go_router` | 18.2.1 | 1 |
| Backend | `supabase_flutter` | 2.18.6 | 1 |
| Localization | `flutter_localizations` and `intl`, ARB files | intl 0.20.3 | 1 |
| Saved settings | `shared_preferences` | 2.5.6 | 1 |
| Linting | `flutter_lints` | 6.0.0 | 1 |
| Test fakes | `mocktail` | 1.0.5 | 1 |
| Video | `youtube_player` 4.0.3 | | 2 |

**About the video package (Q3).** The author of `youtube_player_iframe` marked it as no longer maintained and replaced it with `youtube_player`. Both use the official YouTube IFrame player. The replacement needs Flutter 3.50 and its current form was released in November 2026, so it is new. Only one widget in our app will touch the package, so swapping it stays cheap.

## For a Java, C# or TypeScript developer

| Flutter | Close to |
|---|---|
| Widget | A React component. Describes the UI and is rebuilt when state changes |
| Riverpod provider | A dependency injection registration that the UI can also listen to |
| `Notifier` / `AsyncNotifier` | A view model |
| `Future`, `Stream` | `Promise`/`Task`, and an observable |
| ARB file | `.resx` or an i18n JSON file |
| `sealed class` | A discriminated union. The compiler checks that every case is handled |

## Folder structure

Feature-first: everything about one feature stays together.

```text
bilingual_learning_app/
├── CLAUDE.md
├── docs/
├── config/
│   ├── env.example.json        committed, with fake values
│   └── env.json                git-ignored
├── assets/
│   ├── fonts/
│   ├── google/                 the logo from Google's button kit, never edit these files
│   ├── legal/                  privacy policy and terms, the only source for app and web
│   └── youtube/                official logo, never edit these files
├── tool/                       legal_pages.dart writes the public web pages
├── supabase/
│   ├── config.jsonc            local Supabase settings
│   ├── functions/              course-chat, the AI helper (TypeScript), and others, and its tests
│   ├── migrations/
│   ├── templates/              email templates with the 6-digit code
│   └── tests/                  database permission tests
├── lib/
│   ├── main.dart               start-up only
│   ├── app/                    app widget, router, bottom navigation
│   ├── core/
│   │   ├── config/             reads the env values
│   │   ├── settings/           language, theme and the settings store
│   │   ├── errors/             AppFailure and mapping
│   │   ├── links/              web addresses and opening them
│   │   ├── certificates/       the look of a certificate, and sharing it
│   │   ├── pictures/           choosing a picture and making it small
│   │   ├── ranks/              number of learners to rank
│   │   ├── theme/              colors, spacing, text styles
│   │   ├── video/              the YouTube player, for lessons and trailers
│   │   └── widgets/            state views, paged lists, dialogs, brand header
│   ├── l10n/                   app_en.arb, app_ar.arb
│   └── features/
│       ├── auth/
│       │   ├── data/           repository: the only code that calls Supabase
│       │   ├── domain/         plain Dart models and validation
│       │   └── presentation/   screens, widgets, notifiers
│       ├── onboarding/
│       ├── profile/
│       ├── settings/           language and theme controls, about and legal pages
│       ├── courses/            course data and the course page
│       ├── certificates/       design editor, a learner's certificates
│       ├── lessons/            watch tracking, lesson page with its quiz
│       ├── quizzes/            quiz data, answers and results
│       ├── home/               published courses, search, language and time filter
│       ├── learning/           started courses
│       ├── creator/            application, My courses, the AI helper, the course, lesson and quiz editors, and marking typed answers
│       └── moderation/         applications, reports, blocking, review queue
└── test/                       mirrors lib/
```

A folder is created only when it has a file to hold.

Rules:
- A feature may use another feature's `domain` and providers, never its widgets or `data` files.
- `core` never imports from `features`.
- `domain` does not import Flutter or Supabase.

## Data flow

```mermaid
flowchart LR
    Screen -->|user action| Notifier
    Notifier -->|calls| Repository
    Repository -->|query or rpc| Supabase[(Supabase)]
    Supabase -->|row or error| Repository
    Repository -->|model or AppFailure| Notifier
    Notifier -->|AsyncValue state| Screen
```

- **Screen**: shows state and sends actions. No Supabase calls and no business rules.
- **Notifier**: holds the state of a feature. State used by one form only, such as "busy", stays inside that screen. Riverpod's `AsyncValue` gives loading, data and error in one type.
- **Repository**: talks to Supabase, converts rows to models, and converts exceptions to `AppFailure`. Tests replace it with a fake.

There is no separate "use case" layer. It would only forward calls in an app this size.

Riverpod is used without code generation, so there is less to learn and no build step.

## Session handling

`AuthRepository` turns the Supabase session into one of these states. The router listens and sends the user to the right screen.

| State | Meaning | Goes to |
|---|---|---|
| `Restoring` | Reading the saved session | Splash |
| `NoSession` | First launch, or logged out | Onboarding, or Welcome back |
| `Guest` | Anonymous session | App |
| `PasswordPending` | Email verified, password not set yet | Set password |
| `Registered` | Full account, with a password, with Google, or both | App |

Rules:
- A guest is created only by pressing Start in onboarding or "Continue as guest". Start-up code never creates one, so a network problem can never replace a user's session.
- An expired session while offline is kept and refreshed later.
- If the server says the session is no longer valid, the app goes to Welcome back and explains. It does not silently create a new guest.

Upgrading a guest, which keeps the user ID:
1. `updateUser(email)` sends the code. `signUp()` must **not** be used, because it creates a second user.
2. `verifyOTP(type: emailChange)` checks the code. The user is now permanent.
3. `updateUser(password)` sets the password. Supabase allows this only after step 2 when email confirmation is on.

Step 2 returns a new login token that already says the user is not a guest, so no extra refresh is needed. This was checked against a local Supabase.

If the app closes between steps 2 and 3, the account has no password. Step 3 therefore also saves a `password_set` marker in the user metadata, and its absence produces the `PasswordPending` state. The marker only guides the screens and grants no rights.

Google: the phone gives the app a token signed by Google, and `linkIdentityWithIdToken()` adds it to the guest. `signInWithIdToken()` must **not** be used for a guest, because it switches to another user. If the server answers `identity_already_exists` or `email_exists`, the app warns first and then uses `signInWithIdToken()` to open the existing account. Supabase joins a Google account and an email account with the same verified address. Only `google_accounts.dart` uses the `google_sign_in` package.

Password reset: `resetPasswordForEmail()`, then `verifyOTP(type: recovery)`, then `updateUser(password)`.

## Watch tracking

1. The player reports its position about 10 times a second.
2. `WatchTracker` counts a movement only if it is no faster than playback allows. A skip is a jump, so it is ignored.
3. Every 10 seconds, on pause and when leaving the lesson, the played ranges go to `ProgressController`. It lives as long as the app, so leaving a lesson loses nothing.
4. `save_watch_progress` on the server merges the ranges and decides whether the lesson is watched and complete. The app never decides this.
5. If saving fails, the ranges are sent again every 10 seconds. They are also kept on the device, so closing the app loses nothing. After a restart they are sent when the lesson is played again, because sending needs the video length, which is never stored.

The queue is cleared when the user changes, so one user's progress is never saved for another.

## Quizzes

1. `QuizController` loads the questions when a lesson opens. They contain no hint about the correct choice.
2. `submit_quiz` on the server grades the answers, stores the attempt and decides whether the lesson is complete.
3. The result goes to `ProgressController`, so the course page and My Learning show the same status. Leaving the lesson while a quiz is graded does not lose it.
4. Answers that were not submitted are kept until the app is closed.

The widget is in `lessons`, because a feature may not use another feature's widgets.

## Error handling

```text
AppFailure (sealed)
├── OfflineFailure
├── RateLimitedFailure
├── SessionExpiredFailure
├── PermissionFailure
├── ValidationFailure(reason)     wrong code, nickname taken, weak password...
└── UnexpectedFailure
```

- Repositories catch Supabase and network exceptions and throw an `AppFailure`. Nothing above them sees a Supabase exception.
- One function turns an `AppFailure` into a translated message. The compiler reports an error if a case is missing.
- Mistakes found on the phone appear under the field. Failed actions show a message above the button, and the user's input is kept. Load problems use the shared error view with Retry.
- Unexpected errors are printed in debug builds only, without personal data.

## Localization

- `app_en.arb` is the source file and `app_ar.arb` must have the same keys. Missing translations fail a test.
- Text with a count uses ICU plurals. Arabic has six plural forms.
- Layout uses `EdgeInsetsDirectional`, `AlignmentDirectional` and `TextAlign.start`.
- Database text such as status names is never shown directly. It is translated through ARB keys.
- Emails contain both languages in one message, because Supabase has one template per email type.

## Theme

- Material 3 with one seed color, light and dark.
- Spacing (4, 8, 16, 24, 32), radii and text styles are constants. Screens never use raw colors or sizes.
- Font: **IBM Plex Sans Arabic**, which covers Arabic and Latin in one design. It is bundled in the app, so text looks right offline. It uses the SIL Open Font License, which is included.
- Letter spacing is zero in Arabic, because it breaks joined letters.

## Naming

| Item | Style | Example |
|---|---|---|
| Files and folders | snake_case | `login_screen.dart` |
| Classes | PascalCase | `LoginScreen`, `AuthRepository` |
| Variables and functions | camelCase | `sendCode()` |
| Providers | camelCase, ends in `Provider` | `authRepositoryProvider` |
| Screens and notifiers | end in `Screen`, `Notifier` | `NicknameNotifier` |
| ARB keys | camelCase, starts with the feature | `authInvalidCode` |
| Tables and columns | snake_case, plural tables | `lesson_progress.completed_at` |
| Migrations | timestamp and purpose | `20270105120000_create_profiles.sql` |
| Commits | Conventional Commits | `feat(auth): add guest session` |

## Testing

| Level | Tool | Covers |
|---|---|---|
| Unit | `flutter test` | Auth logic, validation, language settings, failure mapping |
| Widget | `flutter test` | Main screens in Arabic and English, with fake repositories |
| Database | `supabase test db` (pgTAP) | RLS and constraints on a real local Postgres. Needs Docker |
| Function | `node --test supabase/functions/tests/*.test.ts` | Reading links and checking the answer of the AI, without a network |
| Manual | Checklist | Real emails, app restart, right-to-left review on a device |

## Environments

| | Local | Hosted |
|---|---|---|
| Purpose | Development and database tests | Real devices, later launch |
| Runs on | Docker, started with the Supabase CLI | supabase.com |
| Emails | Caught by a local inbox (Mailpit), nothing is sent | Need your own SMTP service |

The Android emulator reaches the local Supabase at `10.0.2.2` instead of `localhost`.
