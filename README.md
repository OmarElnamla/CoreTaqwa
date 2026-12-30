<div align="center">

<img src="docs/images/banner.png" alt="CoreTaqwa: watch, learn, test yourself. Three phones show the app in Arabic, in English and in dark mode." width="100%">

<br><br>

**A learning app in Arabic and English.**<br>
Creators turn YouTube videos, books and their own recordings into courses.<br>
Learners watch, take quizzes and earn certificates.

[![Test version](https://img.shields.io/github/v/release/OmarElnamla/coretaqwa-app?label=test%20version&color=2F6F73)](https://omarelnamla.github.io/coretaqwa-app/)
![Flutter](https://img.shields.io/badge/Flutter-2F6F73?logo=flutter&logoColor=white)
![Supabase](https://img.shields.io/badge/Supabase-2F6F73?logo=supabase&logoColor=white)
![Android](https://img.shields.io/badge/Android-2F6F73?logo=android&logoColor=white)
![Languages](https://img.shields.io/badge/العربية-English-B98A3C)

### [Download the test version for Android](https://omarelnamla.github.io/coretaqwa-app/)

[Screens](#screens) · [Features](#features) · [How it works](#how-it-works) · [Run it](#run-it) · [Documentation](#documentation)

</div>

## Screens

<table>
  <tr>
    <td align="center" width="25%"><img src="docs/images/home.png" alt="Home, with trending courses and a button to continue"><br><b>Find a course</b></td>
    <td align="center" width="25%"><img src="docs/images/quiz.png" alt="A quiz question with four answers"><br><b>Take the quiz</b></td>
    <td align="center" width="25%"><img src="docs/images/learning.png" alt="My Learning, with a streak, practice and progress"><br><b>Keep going</b></td>
    <td align="center" width="25%"><img src="docs/images/certificate.png" alt="A certificate with a code"><br><b>Earn a certificate</b></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/images/course.png" alt="A course page with its intro"><br><b>Course pages</b></td>
    <td align="center"><img src="docs/images/ai-helper.png" alt="A chat in which the AI helper builds a course"><br><b>AI helper for creators</b></td>
    <td align="center"><img src="docs/images/home-arabic.png" alt="Home in Arabic, from right to left"><br><b>Arabic, right to left</b></td>
    <td align="center"><img src="docs/images/home-dark.png" alt="Home in dark mode"><br><b>Dark mode</b></td>
  </tr>
</table>

<sub>The app's real screens, with sample courses, covers and names.</sub>

## Features

### For learners

- **Start without an account.** Look around as a guest and sign up later without losing progress.
- **Videos, books and sound.** Books open at the last page you read.
- **Quizzes** with multiple choice, true or false, and typed answers.
- **Practice my mistakes** collects the questions you got wrong until you get them right.
- **Streak, private notes and reminders** help you to keep going.
- **Certificates** have a code, so anyone can check that they are real.

### For creators

- **An AI helper you can chat with.** Paste a YouTube playlist, and it suggests sections, titles and quizzes. You check everything before it is saved.
- **Your own style:** intro pages with a cover and colors, and certificate designs.
- **Your own rules:** entrance exams, quizzes that open the next part, finish days, and courses that open and close at a set time.
- **Statistics** show how learners are doing and which questions are the hardest.

### For everyone

- **Arabic and English** throughout, with a true right-to-left layout.
- **Private by default.** Your email is hidden from other users unless you choose to show it.
- **Reviewed courses.** An admin checks a course before it goes public, unless its creator is a trusted account.

## How it works

```mermaid
flowchart LR
    A["App<br>Flutter"] -->|sign in| B["Supabase Auth"]
    A -->|courses, progress, quizzes| C[("Postgres")]
    A -->|books and recordings| D["Supabase Storage"]
    A -->|AI helper and help page| E["Edge functions"]
    A -->|videos| H["YouTube player"]
    E -->|check limits| C
    E --> F["Outside AI service"]
    E --> G["YouTube Data API"]
```

**The app asks, and the database decides.** Anyone can change an app on their own phone, so the server never trusts it. Row Level Security protects every table, and quizzes are graded on the server. Correct answers are never sent along with the questions.

| Part | Built with | Where |
|---|---|---|
| App | Flutter, Riverpod, go_router | [`lib/`](lib) |
| Database, permissions and grading | PostgreSQL on Supabase | [`supabase/migrations/`](supabase/migrations) |
| AI and YouTube functions | TypeScript edge functions | [`supabase/functions/`](supabase/functions) |
| Tests | Flutter tests, SQL permission tests, Node tests | [`test/`](test), [`supabase/tests/`](supabase/tests), [`supabase/functions/tests/`](supabase/functions/tests) |

## Run it

You need [Flutter](https://docs.flutter.dev/get-started/install) (stable), [Docker](https://www.docker.com/products/docker-desktop/), [Node.js](https://nodejs.org) and an Android emulator.

```bash
git clone https://github.com/OmarElnamla/CoreTaqwa.git
cd CoreTaqwa
flutter pub get
npx supabase start        # shows a publishable key
```

Copy `config/env.example.json` to `config/env.json` and fill in the address and the publishable key, as the [setup guide](docs/setup.md) explains. Then:

```bash
flutter run --dart-define-from-file=config/env.json
```

<details>
<summary><b>Run the tests</b></summary>

```bash
flutter analyze
flutter test
npx supabase test db
node --test supabase/functions/tests/*.test.ts
```

</details>

## Documentation

| Start here | Build | Run and launch |
|---|---|---|
| [Code guide](docs/code-guide.md), in simple words | [Architecture](docs/architecture.md) | [Setup](docs/setup.md) |
| [Requirements](docs/requirements.md) | [Database](docs/database.md) | [Google sign-in](docs/google-sign-in.md) |
| [Screens](docs/screens.md) | [Security](SECURITY.md) and its [full design](docs/security.md) | [AI helper](docs/ai-helper.md) and [help assistant](docs/help-assistant.md) |
| [Roadmap](docs/roadmap.md) | [Current status](progress/status.md) | [Launch](docs/launch.md) |

## Status

CoreTaqwa is in testing on Android and is not on Google Play yet. The code is written to work on iOS too, but it has not been tested there.

<div align="center">
<br>

Made by [Omar Elnamla](https://github.com/OmarElnamla)

**شاهد وتعلّم واختبر نفسك**

</div>
