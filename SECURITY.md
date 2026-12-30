<div align="center">

<img src="docs/images/security.png" alt="CoreTaqwa security: the app asks, the database decides" width="100%">

<br><br>

**Anyone can change an app on their own phone.**<br>
So CoreTaqwa never trusts the app. Every rule is checked on the server.

![RLS](https://img.shields.io/badge/Row_Level_Security-every_table-2F6F73)
![Tests](https://img.shields.io/badge/database_tests-850+-2F6F73)
![Grading](https://img.shields.io/badge/quizzes-graded_on_the_server-2F6F73)
![Emails](https://img.shields.io/badge/emails-hidden_by_default-B98A3C)

[Report a problem](#report-a-problem) · [How it works](#how-it-works) · [What is protected](#what-is-protected) · [Known limits](#known-limits) · [Full design](docs/security.md)

</div>

## Report a problem

Found a way around a rule, or data that you should not see? **Please don't write about it in public**, for example in a GitHub issue.

1. In the app, open **Profile > Send feedback** and choose **A problem**. Only admins can read it.
2. Say what you did, what happened and which version you use.
3. Leave out passwords, sign-in codes and other people's data.

Please test only with your own account and your own courses. There are no answers inside the app, so add a way to reach you if you would like one. Fixes go into the newest [test version](https://omarelnamla.github.io/coretaqwa-app/). Older versions are not updated.

## How it works

Every request to the database has to pass two checks. App users cannot turn either of them off.

```mermaid
flowchart LR
    A["Request<br>from a phone"] --> B{"Grant<br>May this role do this<br>to this table?"}
    B -->|no| X["Refused"]
    B -->|yes| C{"Row Level Security<br>Which rows<br>does it apply to?"}
    C -->|none| Y["Nothing returned<br>or changed"]
    C -->|allowed rows| D[("Data")]
```

Sensitive actions, such as grading a quiz or approving a course, only run through server functions. They check who is asking before they do anything else.

## What is protected

| | Protection |
|---|---|
| **Emails** | Hidden from other users unless the owner chooses to show theirs |
| **Quiz answers** | Kept in a table that learners cannot read. The server grades |
| **Admin rights** | Kept outside the public API. No function in the app makes someone an admin |
| **Published courses** | Locked. A creator cannot get approval and then swap the videos |
| **Private notes** | Only their author can read them in the app, not even admins |
| **Files of courses** | In private storage, opened with links that work for a short time |
| **Accounts** | Users can delete their own account, after signing in again |
| **Secret keys** | Only on the server, never in the app or this repository |
| **AI** | Emails, links and long numbers are removed from messages before they are sent |

### Who can do what

| | Guest | Registered | Approved creator | Admin |
|---|:---:|:---:|:---:|:---:|
| Watch lessons and take quizzes | ✓ | ✓ | ✓ | ✓ |
| Earn certificates | | ✓ | ✓ | ✓ |
| Create and edit own courses | | | ✓ | ✓ |
| See the statistics of own courses | | | ✓ | ✓ |
| Approve and remove courses | | | | ✓ |

Courses of **trusted accounts**, which an admin chooses, go live without a review. The [full design](docs/security.md#who-can-do-what) lists the rules for every table.

### Limits against abuse

| Action | Limit for each user |
|---|---|
| Quiz attempts | 30 an hour |
| Messages to the AI helper | 30 a day |
| Questions to the help assistant | 10 a day |

## Tested, not just promised

More than 850 database tests try to break these rules: reading someone else's data, publishing without approval, writing a score directly, becoming an admin. Run them yourself:

```bash
npx supabase start
npx supabase test db
```

## Known limits

No app is 100% secure. These are the limits we know about:

- **Watching is reported by the phone.** The server refuses impossible values, but nobody can fully prove that a video was watched. That is why certificates depend on quizzes only.
- **Answers can be found by trying.** Learners may repeat most quizzes. The hourly limit slows down guessing.
- **Bots could create guests.** Sign-ins are limited for each internet address, but there is no CAPTCHA yet.
- **Files on Google Drive can change after a review.** Their owner controls them, and learners can report the course.

## Read more

- [Full security design](docs/security.md): every table, rule and test
- [Database](docs/database.md): tables and server functions
- [Privacy policy](assets/legal/privacy_en.txt) and [سياسة الخصوصية](assets/legal/privacy_ar.txt)
