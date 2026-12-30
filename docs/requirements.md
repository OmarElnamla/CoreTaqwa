# Requirements

Version 1 of a bilingual (Arabic and English) learning app. Creators build courses from YouTube links. Learners watch lessons and take a quiz under each video.

Items marked **[Q1]** to **[Q5]** depend on an open question listed at the end of this file.

## 1. User types

| Type | What it is |
|---|---|
| Guest | Uses the app without signing up. Has a Supabase anonymous session, so progress is saved. |
| Registered user | A guest who added an email and password. Same user ID, same progress. Can create courses. |
| Creator | A registered user whose application to make courses was approved. Not a separate account type. |
| Admin | A registered user listed in the admin table. Reviews courses and reports. |

"Learner" means anyone taking a course: guest or registered.

## 2. Functional requirements

### Access and accounts
- **FR-01** A new user enters the app as a guest without signing up.
- **FR-02** The guest session is restored on later launches. A new guest is created only on first launch, or when the user chooses "Continue as guest" after logging out.
- **FR-03** A guest can add an email and password and keeps the same user ID and progress.
- **FR-04** Email addresses are verified with a 6-digit code typed in the app, not a link.
- **FR-05** A registered user can log in, log out and reset a forgotten password with a 6-digit code.
- **FR-06** A registered user chooses a unique nickname and can change it.
- **FR-07** Before a guest logs in to an existing account, or resets that account's password, the app warns that guest progress on this device will not transfer.
- **FR-37** On Android, "Continue with Google" creates an account or logs in. A guest keeps the same user ID and progress. If the Google account or its email already has an account, the app warns as in FR-07 and then opens that account.
- **FR-08** Before a guest leaves the guest session, the app warns that progress will be lost. Leaving deletes the guest and their data at once. The server also deletes guests that were not used for 180 days.
- **FR-36** A registered user can delete the account in the app, after entering the password. Someone without a password chooses the same Google account again. This deletes their profile, progress and courses at once. **[Q4]**
- **FR-09** Wherever email is requested or shown, the app says "Your email is hidden from other users". It never says "completely anonymous".

### Languages
- **FR-10** All app text is available in Arabic and English, with right-to-left layout for Arabic.
- **FR-11** First launch follows the device language. If the device uses neither language, the app uses English.
- **FR-12** The user can switch language in Settings. The choice is remembered.
- **FR-13** Each course has its own language (Arabic or English), independent of the app language. Course text is laid out in the course's direction.

### Courses and lessons
- **FR-14** Home lists published courses that are open, except those by creators the user has blocked.
- **FR-15** A course contains ordered sections. A section contains ordered lessons. Each lesson has one YouTube video.
- **FR-16** Videos play inside the app in the official embedded YouTube player.
- **FR-17** A lesson counts as watched when at least 90% of the video's seconds were actually played. Skipped parts do not count. Watching the same part twice counts once.
- **FR-18** A lesson is complete when it is watched and its quiz, if any, is passed. Completion is permanent.
- **FR-19** Lessons are never locked. The course page highlights the next lesson to watch. (Q1, option A). Two exceptions, chosen by the owner: an entrance exam (FR-58) hides the lessons of a course until it is passed, and a quiz can hide what comes after it (FR-76).
- **FR-20** My Learning lists the courses the user has started, with progress.
- **FR-38** Home has a search field. It looks in course titles, creator nicknames, lesson titles and descriptions, and shows the best match first. It forgives small typos, words in another order, half typed words, and the different ways to write Arabic (vowel marks, alef, hamza, teh marbuta, "ال").
- **FR-39** Home and the search can be limited to Arabic or English courses. FR-45 adds the only other filter.
- **FR-40** A course can have a trailer: one YouTube video at the top of the course page. It is not a lesson and does not count as progress.
- **FR-41** A course can be limited: it closes after a number of days (1 to 365, 7 is suggested) or at a day and time the creator chooses. The days start when the course opens. Learners see when it closes. Then nobody but its creator and admins can open it. Progress is kept, and My Learning shows it as closed. The creator can open it again, for some days, until a chosen time or for good, without a new approval.
- **FR-51** A creator can choose the day and time when a course opens. Without one it opens as soon as it is approved. An approved course is on Home before that time, with its opening time, description and trailer. Its section titles are shown, and its lessons and quizzes stay locked on the server. A course whose closing time has passed cannot be submitted or approved. Times are shown in the time zone of the phone.

- **FR-45** The creator says how long a course takes, in hours and minutes. Home and the search can be limited to courses under 1 hour, 1 to 3, 3 to 10, or over 10 hours. A course without a time appears only when no time is chosen. The app never calculates it from the videos, because YouTube data may not be kept.

### Quizzes
- **FR-21** A lesson may have a quiz, shown below the video. It never covers the player.
- **FR-42** A quiz can also stand alone in a section, between the lessons. It has no video and is complete when it is passed.
- **FR-43** A quiz shows one question at a time, and then the result with all questions.
- **FR-22** Question types are multiple choice (2 to 6 choices, one correct) and true/false.
- **FR-23** Quizzes are graded on the server. The app never receives the correct answers of a quiz it is taking.
- **FR-24** The default pass mark is 70%. The creator can change it per lesson. Retries are unlimited, with at most 30 attempts per user in an hour, in all lessons together.
- **FR-25** After an attempt, the learner sees the score and which questions were right or wrong, but not the correct choice.

- **FR-46** A third question type: the learner types an answer, up to 1000 characters. The course creator marks it right or wrong. Until everything is marked, the attempt is waiting: it has no score and passes nothing. A learner has at most one waiting attempt per lesson.

### Certificates, pictures and ranks
- **FR-47** A creator can turn on a certificate for a course that has at least one quiz. A learner with an account gets it after passing **every quiz** of the course, and types the name for it once. It never depends on watching: YouTube forbids rewards for viewing content (developer policies, section on playback integrity).
- **FR-48** The creator picks a design made by the app, or uploads a picture, places the name on it, and chooses font, size and color. The admin sees the design in the review.
- **FR-49** A registered user can add, change and remove a profile picture. Other users see it only next to the courses of a creator. It never comes from Google. It can be reported with the creator, and an admin can remove it.
- **FR-50** Creators have a rank from the number of different registered learners who started any of their published courses, without themselves: Teacher 1, 2, 3 from 10, 25, 50, Professor 1, 2, 3 from 100, 250, 500, and Scholar 1, 2, 3 from 1000, 2500, 5000. Below 10 they are a new creator. Guests do not count, because anyone can make many.

### Help
- **FR-55** Profile has a Help page. It shows ready answers to common questions, which also work offline, and the support address. Guests and registered users can also ask an AI assistant one question at a time about using the app. It answers only from a written guide, says when it does not know, and cannot see or change accounts. Emails, links and long numbers are removed before the question leaves our server. Questions and answers are not saved. 10 questions per user, and 300 for everyone, in 24 hours.
- **FR-56** An answer of the assistant can be reported inside the app, once for each question. Admins see the question and answer with the other reports.

### Home
- **FR-57** Home shows a "Trending" row: open courses that the most different registered learners started in the last 14 days. A start is someone's first progress in that course. Guests and the course's creator do not count. A course needs at least 3 such learners. At most 5 courses, newest first when they tie, and no row when fewer than 2 qualify. Courses that have not opened, are closed or come from a blocked creator never appear. The app never shows a number of learners for a course.

### Courses with an entrance exam, statistics and reviews (Phase 10)
- **FR-58** A creator can give a course an entrance exam: multiple-choice, true/false and typed questions with a pass mark (default 70%). Typed answers are marked by the creator under "Answers to mark". Until then the learner waits and cannot try again. Until a learner passes it, the course page shows the exam instead of the lessons, and the server hides the lessons and refuses progress. The trailer stays playable. Learners who had already started keep their lessons. At most 10 attempts per user in an hour, for all exams together. The server grades it, and the result shows only the score. **Risk:** YouTube's policy III.F.3.b forbids requiring any action other than pressing play before a video plays. The owner chose this anyway (see `docs/phase-10-checklist.md`).
- **FR-59** The creator of a course, and admins, see its statistics: learners, of them guests, starts in the last 7 days, learners who completed every lesson, certificates and entrance exam passes. Below that, registered learners with a nickname, most recently active first, with lessons completed, last activity and whether they have the certificate. Guests are only counted. The creator is never counted.
- **FR-60** A registered user with a nickname who started a published course, and is not its creator, can review it: 1 to 5 stars and up to 300 characters, without links or email addresses. One review per person, which they can change or delete. Everyone sees the newest 20 reviews with nicknames, and the average from 3 reviews. Anyone signed in can report a review of someone else. Admins see the stars and text in the reports and can delete the review, which closes its reports.

### Books, recordings, finish days and intro pages (Phase 11)
- **FR-62** A course can contain books. A book is a PDF: uploaded, up to 50 MB, or a public file on Google Drive. It opens inside the app at the last page. A page counts as read after 3 seconds, and the lesson shows "45 of 200 pages read". 90% of the pages, and the quiz if there is one, complete it. The admin sees each book in the review.
- **FR-63** A lesson can have up to 5 own files (MP3, M4A or MP4) to play and download. Sound is an upload of up to 50 MB or a link to Google Drive, and a video only a link to Google Drive. They must be the creator's own files or used with permission, which the creator confirms. Videos from YouTube can never be downloaded. Each creator can store 200 MB.
- **FR-64** A creator can give each lesson, quiz or book a day and time to finish it. Nothing closes afterwards: it shows "Late" until it is complete. The statistics show how many items each learner is late with.
- **FR-65** A course can have an intro page: a cover picture, any color (six are suggested), a sentence, who the course is for and what learners will be able to do. It is at the top of the course page.

### Creating courses
- **FR-26** A registered user with a nickname and an approved application can create courses and edit only their own. Guests see a sign-up prompt.
- **FR-44** To make courses, a registered user sends a form: real name, what they want to teach, why, and an optional link to a channel or website. An admin approves it or refuses it with a reason, and the user can then apply again. Only the user and admins can read the answers. Admins need no application.
- **FR-52** A creator can add one invite link to a course: a WhatsApp group or channel, or Telegram. Links to other places and to phone numbers are refused. Guests see that there is a group, and only registered users get the link. Before it opens, the app says that the creator runs the group and that others there can see the phone number. The link belongs to the reviewed content: the admin sees it, and changing it sends the course back to draft.
- **FR-53** An AI helper for creators turns a YouTube playlist or up to 50 video links into a course: title, description, sections, order and lesson titles. It reads only the public titles and descriptions, never the videos. Nothing is saved before the creator has checked and, if needed, changed the course. The result is a normal draft that needs approval, unless the account is trusted (FR-70).
- **FR-61** The AI helper always drafts a quiz with 3 questions after each video, when the creator opens the course to check it. In the chat the creator can ask for 1 to 5 questions, another kind, or no quizzes. It uses only the title and description, so it skips videos that say too little, tells the creator how many and why, and marks each draft "Check carefully". For a better quiz the creator pastes a transcript or notes, for one lesson at a time. The creator sees every question with its answer before saving, and an admin before publishing. 20 requests per creator in 24 hours. The pasted text is not saved.
- **FR-66** A lesson has a YouTube link, a video file, a sound file, or several of them. A video file must be a public file on Google Drive, not an upload, because the server takes only 50 MB. The learner chooses what plays, for example only the sound on a slow connection. An own file completes the lesson like a video: 90% played, skipped parts do not count. A lesson without any of them cannot be submitted.
- **FR-67** A registered user can add a text of up to 300 characters and one https link to the profile, and choose to show the email. It is hidden unless they turn it on. Anyone signed in, also a guest, can open the page of a person with a nickname from a course or a review: picture, nickname, text, link, email if shown, and for creators rank, learners and open courses. A profile can be reported, and an admin can clear it.
- **FR-68** Anyone signed in can send feedback about the app (a problem, an idea or something else, up to 1000 characters), 5 times in 24 hours. Admins read it in the app and mark it as done. There are no answers in the app.
- **FR-69** A creator can allow only one attempt at the quiz of a lesson, a book or a separate quiz. It is off by default. The app says so before the quiz and asks before sending. Whoever does not pass cannot complete the item or get the certificate, until the creator allows more attempts. Entrance exams keep their own limit.
- **FR-54** A creator can report a suggestion of the AI helper inside the app. Admins see it with the other reports.
- **FR-27** A creator adds, edits, reorders and deletes sections, lessons and quizzes while the course is `draft` or `rejected`.
- **FR-70** An admin can mark an account with a nickname as trusted, and take that back. A trusted account needs no application, and its courses go live at once without a review. Everything else stays: limits, reports, and an admin can remove a course, which also ends the trust. Nobody can trust themselves except an admin.
- **FR-71** The app shows "Admin" or "Trusted" next to the nickname wherever others see a creator or reviewer: Home, course page, reviews and profile page.
- **FR-73** A creator says about how long a book takes to read, as a range such as 1 to 3 hours. It is required in the app for every book that is added or changed, and learners see it in the course and on the page of the book.
- **FR-74** The AI helper suggests how long the whole course takes, from the lengths of its videos and one minute for each quiz question, rounded. The creator checks and can change it, by hand or in the chat.
- **FR-76** A creator can make the quiz of a lesson, a book or a separate quiz a condition for going on. It is off by default. Until a learner passes it, everything after it in the course stays hidden, also the names of later sections, and the server refuses progress and answers there. The app says which quiz to pass and how many items follow. Whoever was already further when the creator turns it on keeps what they had. The creator and admins see everything. With "One attempt only", failing is final, and the app warns the creator.
- **FR-75** Before a profile picture or course cover is saved, the user can move, zoom and turn it inside a frame.
- **FR-77** "Practice my mistakes" in My Learning collects the choice and true or false questions whose latest answer was wrong. A right answer takes the question off the list. Practice changes no score, counts as no attempt and says only right or wrong.
- **FR-78** My Learning shows how many days in a row the user answered a quiz, practised or read a new book page. Watching never counts, because YouTube forbids rewards for viewing. Yesterday keeps the streak alive.
- **FR-79** A user can write one private note of up to 2000 characters below a lesson, book or quiz, and finds all notes in My Learning. Nobody else sees them in the app.
- **FR-80** "Undo last change" in the chat with the AI helper brings back the course from before the last answer, and the message to write it differently.
- **FR-81** The statistics of a course show its 10 hardest questions, by the first answer of each learner, from 3 learners.
- **FR-82** A creator can copy an own course into a new draft. Finish days, opening times, the certificate, the cover and uploaded files are not copied.
- **FR-83** A published course can be shared as a link. It leads to the download page, whose button opens the course in the app.
- **FR-84** Every certificate has a code. Whoever types it in Profile sees the name, course, creator and date on it.
- **FR-85** A user can turn on reminders on their phone: at 18:00 the day before a finish day (FR-64), or 3 hours before if that has passed. No server sends them.
- **FR-72** The AI helper is a chat in Arabic and English. The creator writes in their own words, also in dialect: describes a plan, pastes links, asks why, and changes any part of the course by asking. The AI does what is asked, asks back when something is unclear, and leaves the rest as it is, including changes made by hand. It takes a video out only when asked, and does not answer questions about the subject itself, above all religious ones. It cannot search YouTube, save or publish. The conversation is not saved. 30 messages per creator in 24 hours.
- **FR-28** A creator submits a course for review. The course cannot be edited while it is waiting. The creator can withdraw it.
- **FR-29** A course can be submitted only if it has at least one section, no empty sections, no separate quiz without questions, and every question has a correct answer.
- **FR-30** To change a published course, the creator takes it back to `draft`. It leaves Home and needs approval again. Learner progress is kept. **[Q2]**

### Moderation
- **FR-31** A course becomes public only after an admin approves it, except for a trusted account (FR-70). A rejection includes a reason the creator can read.
- **FR-32** Any learner, including a guest, can report a published course or its creator with a reason.
- **FR-33** Any learner can block a creator. That creator's courses disappear for that learner only. Blocks can be undone in Settings.
- **FR-34** An admin can review reports, dismiss them, or remove a published course with a reason.
- **FR-35** An admin can see a creator's email when reviewing. Nobody else can.

## 3. Non-functional requirements

- **NFR-01 Security** Every table has Row Level Security (RLS). The server enforces every permission; hiding a button is never the only protection. See [security.md](security.md).
- **NFR-02 Privacy** Emails never appear in public tables, public queries, logs or error messages.
- **NFR-03 Secrets** The app contains only the Supabase URL and publishable key. Secret and `service_role` keys never enter the app or the repository.
- **NFR-04 Localization** No hardcoded UI text. Layout uses start/end, never left/right.
- **NFR-05 Accessibility** Touch targets are at least 48x48 dp, text contrast is at least 4.5:1, layouts survive 200% text size, and icon buttons have screen reader labels.
- **NFR-06 Reliability** Every screen that loads data has loading, empty, offline and error states. Being offline never creates a new guest or logs the user out.
- **NFR-07 Performance** Lists load in pages of 20.
- **NFR-08 Platforms** Android first. No Android-only code without an iOS plan.
- **NFR-09 Quality** `flutter analyze` reports no issues and all tests pass before a phase is finished.
- **NFR-10 YouTube rules** The player is never covered, modified or played in the background, and is at least 200x200 px. Videos are never downloaded or cached.

## 4. User stories and acceptance criteria

### Guest

**G1. As a guest, I want to start without signing up, so that I can learn immediately.** (Phase 1)
- Given a first launch, when I finish onboarding, then I reach Home without entering any personal data.
- Given I close and reopen the app, then I have the same user ID.
- Given I am offline on first launch, then I see an offline message with Retry, and no broken Home screen.

**G2. As a guest, I want to use the app in my language.** (Phase 1)
- Given my device is in Arabic, when I first open the app, then it is in Arabic and right to left.
- Given I switch language, then all text and layout change immediately, and the choice survives a restart.

**G3. As a guest, I want to create an account without losing progress.** (Phase 1)
- Given I enter an email, the correct 6-digit code and a password, then I am registered with the same user ID.
- Given a wrong or expired code, then I see a clear message and can request a new code after a countdown.
- Given the email already has an account, then I am offered login, with the progress warning.
- Given the app closes after the code step but before the password step, when I reopen it, then I am asked to set the password.

**G4. As a guest, I want a warning before I lose progress.** (Phase 1)
- Given I log in to an existing account, reset its password, or leave the guest session, then I must confirm a warning first.
- Given I cancel, then nothing changes.

**G5. As a learner, I want to browse and open courses.** (Phase 2)
- Given published courses exist, then Home shows title, creator nickname and course language.
- Drafts, pending and rejected courses never appear.

**G6. As a learner, I want to watch lessons and have my progress saved.** (Phase 2)
- Given I play 90% of the video's seconds, then the lesson is marked watched.
- Given I jump from the start to the end, then it is not marked watched.
- Given I return later, then my progress is still there.

**G7. As a learner, I want to take a quiz under the video.** (Phase 3)
- Given I score at or above the pass mark, then the quiz is passed.
- Given I score below it, then I see my score, which questions were wrong, and Retry.
- Given I inspect network traffic, then I never find the correct answers before submitting.

**G8. As a learner, I want to report a course or block a creator.** (Phase 4)
- Given I report a course, then I get a confirmation and cannot open a second report for it while the first is open.
- Given I block a creator, then their courses disappear from Home and My Learning until I unblock them.

### Creator (registered user)

**C1. As a registered user, I want to log out, log back in and reset my password.** (Phase 1)
- Given correct details, then I am logged in with my progress.
- Given wrong details, then the message does not say whether the email or the password was wrong.
- Given I request a reset, then the message is the same whether or not the email has an account.

**C2. As a registered user, I want a unique nickname.** (Phase 1)
- Given a nickname that is taken, including with different letter case or a different form of alef, then I see "already taken".
- Given an invalid nickname, then I see the rule I broke.
- My email is never shown to another user.

**C3. As a creator, I want to build a course from YouTube links.** (Phase 4)
- Given a valid YouTube link, then I see a preview before saving.
- Given an invalid link, or a video that does not allow embedding, then I see why it cannot be used.
- Given another creator's course, then I cannot edit it, even by calling the API directly.

**C4. As a creator, I want to add a quiz to a lesson.** (Phase 4)
- Given a question without a correct answer, then I cannot save the quiz.

**C5. As a creator, I want to submit my course and know the result.** (Phase 4)
- Given I submit, then the status is `pending_review` and editing is locked.
- Given it is rejected, then I see the reason and can edit and resubmit.
- I cannot publish it myself, even by calling the API directly.

### Admin

**A1. As an admin, I want to review submitted courses.** (Phase 4)
- Given the review queue, then the oldest submission is first, and I can watch lessons and see quizzes with answers.
- Given I approve, then the course appears on Home. Given I reject, then a reason is required.

**A2. As an admin, I want to handle reports.** (Phase 4)
- Given an open report, then I can dismiss it, or remove the course with a reason. Removing it closes all its open reports.

**A3. As an admin, I want admin tools to be unavailable to everyone else.** (Phases 1 and 4)
- Given I am not an admin, then admin screens are hidden and every admin operation is refused by the server.
- Given any user, then there is no way in the app or API to become admin.

## 5. Out of scope

Comments, PDFs other than books in a course (FR-62), chat or groups inside the app (a link to one WhatsApp or Telegram group is not one, FR-52, nor is the help assistant, FR-55, nor the chat of a creator with the AI helper, FR-72, nor a review, FR-60, which has no replies), live classes, scheduled lessons (a course that opens and closes at a set time, FR-41 and FR-51, is not one, nor is a finish day, FR-64), payments, notifications (reminders of finish days that the phone schedules itself are allowed, FR-85), website. Do not build these or add tables for them.

Also not requested, so not planned: categories, ratings other than reviews (FR-60), social login other than Google, transferring guest progress into an existing account.

## 6. Assumptions

- The app is not directed at children under 13. If it is, Google Play and YouTube apply stricter rules and the design must be reviewed.
- "Blocking a creator" is a personal choice by one learner. It is not an admin ban.

## 7. Open questions

| ID | Question | Recommended | Needed by |
|---|---|---|---|
| Q1 | YouTube's rules conflict with locked lessons (details below). | **Built with A:** every lesson is open | Phase 2 |
| Q2 | What happens when a creator edits a published course? | **Built with:** back to draft and re-approval | Phase 4 |
| Q3 | `youtube_player_iframe` is no longer maintained. Use its replacement, `youtube_player`? | **Built with** `youtube_player` | Phase 2 |
| Q4 | Add privacy policy consent at onboarding, and account deletion in the app? | Yes to both | Consent: Phase 1. Deletion: Phase 5 |
| Q5 | App name, application ID, and email sending service? | See the Phase 1 setup in [roadmap.md](roadmap.md) | Phase 1 |

### Q1 in detail

The [YouTube developer policies](https://developers.google.com/youtube/terms/developer-policies) (section on playback integrity) say an app must not "gate access to a video by requiring a user to take an action other than clicking the play button", and must not offer rewards for viewing content. Login and age checks are allowed.

Our reading, which is not legal advice: requiring 90% of video A before video B opens is likely to break this rule. Requiring only a quiz is less clear.

| Option | Behaviour | Risk |
|---|---|---|
| A (recommended) | All lessons open. Completion still needs 90% watched and the quiz passed. The app highlights the next lesson. | Low |
| B | Passing the quiz unlocks the next lesson. Watching is tracked but not required. | Unclear |
| C | Locking exactly as specified. | YouTube could block the app's player access |

The owner later asked for two locks that a creator can turn on: entrance exams (FR-58) and option B as a choice for single quizzes (FR-76). Both are off by default. The risk in the table applies to courses that use them. Ask YouTube before using them in public courses. On 2026-12-30 the owner heard about the risk again and decided to use FR-76 with YouTube videos too.

The database design is the same for all three. Only one server function and the lesson list change.
