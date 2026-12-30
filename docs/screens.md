# Screens

Access: **All** = guest and registered. **Guest**, **Registered**, **Owner**, **Admin** as defined in [requirements.md](requirements.md).

## Navigation

```mermaid
flowchart TD
    Splash[S01 Splash] -->|first launch| Onboarding[S02 Onboarding]
    Splash -->|session found| Home
    Splash -->|no session| Entry[S03 Welcome back]
    Splash -->|password not set yet| SetPassword[S10 Set password]
    Onboarding --> Home
    Onboarding --> Login
    Entry -->|continue as guest| Home
    Entry --> Login[S12 Log in]

    subgraph Tabs[Bottom navigation]
        Home[S04 Home]
        Learning[S05 My Learning]
        Create[S06 Create]
        Profile[S07 Profile and settings]
    end

    Create -->|guest| Email[S08 Add email]
    Profile --> Email
    Profile --> Login
    Profile --> Nickname[S11 Nickname]
    Profile -->|log out| Entry
    Email --> Code[S09 Enter code]
    Code -->|new account| SetPassword
    SetPassword --> Nickname
    Nickname --> Profile
    Login --> Forgot[S13 Forgot password]
    Forgot --> Code
    Code -->|password reset| SetPassword
    Login --> Home

    Home --> Course[S14 Course details]
    Learning --> Course
    Course --> Lesson[S15 Lesson and quiz]
    Course --> Report[S20 Report course]
    Course --> Certificate[S31 Certificate]
    Profile --> Certificates[S32 My certificates]
    Certificates --> Certificate
    Profile --> Blocked[S21 Blocked creators]

    Create -->|registered| MyCourses[S16 My courses]
    MyCourses --> CourseEditor[S17 Course editor]
    CourseEditor --> LessonEditor[S18 Lesson editor]
    LessonEditor --> QuizEditor[S19 Quiz editor]
    CourseEditor --> Design[S30 Certificate design]
    Create --> Marking[S29 Answers to mark]

    Profile -->|admin| Queue[S22 Review queue]
    Queue --> Review[S23 Review course]
    Profile -->|admin| Reports[S24 Reports]
    Reports --> Review
```

## Shared states

Every screen uses the same components, so they look and read the same everywhere.

| State | Behaviour |
|---|---|
| Loading | Placeholder shapes for lists. A spinner inside the button for actions, with the button disabled |
| Empty | Icon, one sentence, and one action where useful |
| Offline | "You're offline" with Retry. Content already on screen stays visible |
| Error | A friendly message with Retry. Never a technical message or code |

The tables below list only what is specific to each screen.

## Wide screens

From 720 wide (`Layout` in `tokens.dart`), and more with larger text:

| Part | Phone | Tablet, or phone held sideways |
|---|---|---|
| Tabs | Bar at the bottom | Rail at the start side |
| Home, My Learning | One column | Two columns |
| Other lists | Full width | Centered, at most 720 wide |
| Course page | One page | What the course is, next to its lessons. Only when wider than high |
| Video lesson, trailer | Player above the page | Player next to the page. Only when wider than high. The video goes on when the device is turned |

## Adjust a picture

Opens after choosing a profile picture (circle, saved as a 256 square) or a course cover (16:9, saved up to 1280 wide). Drag to move, pinch or slider to zoom up to 4 times, turn by a quarter, Use, Close. The frame never shows anything outside the picture. Certificates keep the shape of the picture. Nothing leaves the phone before Use.

## Color and feedback

- A fact, such as "4 lessons", is plain text with an icon. Only what needs attention gets a colored background: a closing time, late, one attempt only.
- The filter button is filled only while a filter is on.
- Choosing an answer gives a light tick and a border that changes in 180 ms. Finishing a quiz gives a stronger tick. Nothing moves when the phone asks for less movement.
- `test/core/contrast_test.dart` keeps text at 4.5:1 and borders at 3:1 in both themes.

## Phase 1: Foundation

| Screen | Purpose and elements | Specific states | Access |
|---|---|---|---|
| **S01 Splash** | Logo while the session and language are restored | Offline with a saved session: continue to Home. It never creates a guest | All |
| **S02 Onboarding** | Language choice (العربية / English), 2 short intro pages, Start, "I already have an account". Consent line that opens the privacy and terms page (Q4) | Start creates the guest session. Offline or rate-limited: message with Retry, stays here | First launch |
| **S03 Welcome back** | Log in, Continue as guest | Creating a guest: loading, error | No session |
| **S04 Home** | Placeholder in Phase 1. Course list from Phase 2 | Empty: "Courses will appear here soon" | All |
| **S05 My Learning** | Placeholder in Phase 1. Started courses with progress from Phase 2 | Empty: "You haven't started a course yet", with a link to Home | All |
| **S06 Create** | Guest: why an account is needed, Create account, Log in. Registered: My courses (Phase 4) | - | All, content differs |
| **S07 Profile and settings** | Nickname, own email with "Your email is hidden from other users", language, theme (system, light, dark). Guest: Create account, Log in, Leave guest session. Registered: Edit nickname, Log out, Delete account | No nickname yet: prompt to choose one | All |
| **S08 Add email** | Email field, hidden-email note, Continue, "Continue with Google" (also on the log in page) | Invalid email. Email already registered: offer Log in. Too many requests: wait message | Guest |
| **S09 Enter code** | 6-digit field, the email it was sent to, Resend with a 60-second countdown, Change email | Wrong code, expired code, too many attempts. Accepts Arabic and English digits. The field is always left to right | Guest, or during a reset |
| **S10 Set password** | Password with show/hide, rules, Save. Used for new accounts and resets | Weak password. Reopened after an interrupted sign-up | After S09 |
| **S11 Nickname** | Nickname field with the rules, Save | Taken, invalid, reserved. "Later" is allowed after sign-up, but creating a course needs a nickname | Registered |
| **S12 Log in** | Email, password, Forgot password | Wrong details: one shared message | Guest or no session |
| **S13 Forgot password** | Email field, Send code | Always the same reply: "If this email has an account, we sent a code" | Guest or no session |

Dialogs:

| Dialog | Shown when | Buttons |
|---|---|---|
| **D1 Progress will not transfer** | A guest logs in to an existing account or resets its password | Create a new account instead, Continue, Cancel |
| **D2 Progress will be lost** | A guest leaves the guest session | Create account, Leave and lose progress, Cancel |
| **D3 Log out** | A registered user logs out | Log out, Cancel |

"Reset the app" and "leave the guest session" are one action. It deletes the guest and returns to S03. It needs a connection.

## Phase 2: Courses and video

| Screen | Purpose and elements | Specific states | Access |
|---|---|---|---|
| **S04 Home** (full) | Published courses, newest first: title, creator nickname, language badge, first video's thumbnail | Empty. Loading more. Pull to refresh | All |
| **S05 My Learning** (full) | Started courses, progress bar, Continue | Course not available: neutral card, progress kept | All |
| **S14 Course details** | Title, description, creator, sections and lessons with status (done, next), Start or Continue | Course no longer available | All |
| **S15 Lesson** | Player on top, title, watched progress, the quiz from Phase 3, Next lesson | Video removed or not embeddable. Progress not saved yet: retried automatically | All |

## Phase 3: Quizzes

| Screen | Purpose and elements | Specific states | Access |
|---|---|---|---|
| **S15 Lesson, quiz part** | Questions below the video, Submit, result with score, right/wrong marks, Retry | Unanswered questions: Submit disabled. Submit failed: answers are kept. No quiz: section hidden | All |

## Phase 4: Creator tools and moderation

| Screen | Purpose and elements | Specific states | Access |
|---|---|---|---|
| **S16 My courses** | Own courses with status, New course | Empty: "Create your first course". Rejected: reason shown | Registered |
| **S17 Course editor** | Title, description, language, sections and lessons that are held and dragged to change their order (the menu has Move up and Move down), Submit, Withdraw, Delete | Locked while pending. Submit refused: list of what is missing. Published: confirm it will leave Home (Q2) | Owner |
| **S18 Lesson editor** | Title, YouTube link, preview, pass mark, Edit quiz | Bad link. Video not embeddable. Unsaved changes warning | Owner |
| **S19 Quiz editor** | Questions, choices, correct answer. A question is dragged by its number | Missing correct answer. Unsaved changes warning | Owner |
| **S20 Report course** | Reason (one is about the creator), optional details, Send. The same menu offers Block creator | Already reported | All, except the owner |
| **S21 Blocked creators** | List with Unblock | Empty | All |
| **S22 Review queue** | Pending courses, oldest first | Empty: "Nothing to review" | Admin |
| **S23 Review course** | Lessons, quizzes with answers, creator nickname and email, Approve, Reject. For a published course: Remove | Reason required. Already handled by another admin | Admin |
| **S24 Reports** | Open reports by course: reason, details, Dismiss, Open course | Empty | Admin |

## Phase 5: Launch

| Screen | Purpose and elements | Access |
|---|---|---|
| **S25 About and legal** | Privacy policy, terms, YouTube Terms of Service and Google Privacy Policy links, open-source licenses, version, "Developed with YouTube" logo. Opens before the first guest is created. The policy and terms also open offline | All |
| **S26 Delete account** (Q4) | What will be deleted, confirmation with password, or with the Google account of someone who has no password. Then S03 with a short message. Wrong password, wrong Google account, offline | Registered |

## Phase 6: Requests of the owner

| Screen | Purpose and elements | Specific states | Access |
|---|---|---|---|
| **S04 Home** | Search field, language filter (All, Arabic, English), course cards with lessons, quizzes and "Closes in 3 days" or "Opens Fri, Jan 1 at 6:00 PM" | Nothing found: suggestion to try other words. Searching keeps the old list until the new one is there | All |
| **S14 Course details** | Trailer at the top, or the course picture. Opening and closing time. Before it opens: section titles with a lock, no lessons and no Start button (FR-51). Separate quizzes among the lessons | Closed course: shown as no longer available | All |
| **S15 Lesson, quiz part** | One question at a time with a progress bar, Back and Next, then Submit. Result with score and all questions | As before | All |
| **S15 Separate quiz** | The same quiz without a player | As before | All |
| **S16 My courses** | Status "Closed" with "Open again" in the editor | Not approved yet: S27 instead of the list | Registered |
| **S17 Course editor** | Trailer link and days in the course details. "Add quiz" next to "Add lesson" | Closed: choose days or no limit, then open again | Owner |
| **S27 Apply to teach** | Real name, subject, reason, optional link, and who can read it | Waiting. Refused: reason and a new form | Registered, not approved |
| **S28 Applications** | Waiting applications, oldest first, with all answers, Approve and Refuse | Empty. Already handled by another admin | Admin |
| **Trusted accounts** | How trust works, the trusted nicknames with "Stop trusting", and "Add an account" by nickname. The menu of a profile page has the same action | Empty. Unknown nickname | Admin |

## Phase 7: More requests of the owner

| Screen | Purpose and elements | Specific states | Access |
|---|---|---|---|
| **S04 Home** | "Time" filter next to the language: under 1 hour, 1 to 3 hours and so on | A course without a time is hidden while a time is chosen | All |
| **S14 Course details** | Picture, rank and number of learners of the creator. Certificate: how many quizzes are passed, then "Get my certificate" | Guest who passed every quiz: asked to create an account | All |
| **S15 Quiz** | Questions with a typed answer, with the note that the creator reads them without a name | Waiting for the creator, then the result with the marks | All |
| **S07 Profile and settings** | Picture: choose, change, remove. Own rank with the next one, for creators. "My certificates" | Not a picture, offline | Registered |
| **S17 Course editor** | How long the course takes. Certificate on or off | A certificate without a quiz cannot be submitted | Owner |
| **S23 Review course** | The certificate. Remove the creator's picture | As before | Admin |
| **S29 Answers to mark** | Typed answers that wait, oldest first, right or wrong for each | Empty. Already marked | Registered, approved |
| **S30 Certificate design** | Three designs of the app or an own picture. Font. For a picture also place, size and color of the name | Picture cannot be used. The course is locked: not available | Owner |
| **S31 Certificate** | Name, asked once with a confirmation. Then the certificate, with "Save or share" | Not every quiz passed: not available | Registered |
| **S32 My certificates** | Every certificate, also of courses that closed | Empty | Registered |

## Phase 8: AI helper and group links

| Screen | Content | Special states | Who |
|---|---|---|---|
| **S14 Course details** | The course group, with a warning before WhatsApp or Telegram opens | Guest: asked to create an account | All |
| **S17 Course editor** | Link to the course group: add, change, remove | Not an invite link. The course is locked: only shown | Owner |
| **S23 Review course** | The group link, which opens the group | As before | Admin |
| **S33 AI helper** | From "New course". A chat, with the note what is sent to an outside AI service, a greeting and three examples. Below the answers the course so far, with its sections, and "Check and save". That opens the course: title, description, sections and lessons with the title on YouTube. Rename, move, delete, save as draft, report, or back to the chat, which knows these changes. The menu of the chat has start again and report | Thinking, up to two minutes. A failed message goes back to the field. Wrong link, no playable video, too many videos, limit of the day, helper not available. Videos that were left out | Registered, approved |
| **S25 Reports** | Reports about the AI helper, without a course | As before | Admin |
| **S34 Help** | From Profile. Ready answers that open one by one, a question for the AI assistant with the note what is sent, the answer marked as AI with "Report this answer", the support address | Waiting. Not known, limit of the day, assistant not available, offline. The ready answers always work | Everyone |

## Phase 9: Calm redesign and Trending

Muted blue-green, pale surfaces, thin lines, no shadows or gradients. The star pattern is only on the splash, onboarding and welcome pages; tabs have a flat header.

| Screen | Content | Special states | Who |
|---|---|---|---|
| **S04 Home** | Search, then "Trending" (cards that scroll sideways: picture with "Video from YouTube", title, creator, lessons), then a Continue bar for the last course that is open and not complete, then the filters, "All courses" and compact rows with the picture at the start | Trending and Continue are hidden while loading, on an error, when empty, and during a search or filter. Large text: the picture goes above the text | All |
| **S05 My Learning** | The same compact rows, with progress and Continue | As before | All |
| **S14 Course details** | A marker for each item: circle for a lesson, diamond for a separate quiz. Done is filled with a check, next is gold, the rest are outlined. The words stay in the row | As before | All |
| **S15 Lesson** | The quiz question on a panel with its progress bar, answers as outlined cards | As before | All |
| **S12 Profile** | A quiet line with circles and a diamond next to the title, for decoration only | Hidden when there is no room, such as very large text | All |

## Phase 10: Entrance exams, statistics and reviews

| Screen | Content | Special states | Who |
|---|---|---|---|
| **S14 Course details** | With an entrance exam that the learner has not passed: the sections without lessons, then the exam, one question at a time. After passing, the lessons appear. At the end of every open course: "Reviews", the average from 3 reviews, "Write a review" or "Edit your review", and the newest 20 reviews with nickname, stars and text. Each review of someone else has a menu with "Report review" | Reviews: loading, error with Try again, empty. Guests see "Create an account to review". People who have not started see no button | All |
| **Review dialog** | 5 star buttons, an optional text of up to 300 characters, Save, Cancel, and Delete for one's own review | Save is off without stars. A link or email shows an error and keeps the text | Registered, started, not the creator |
| **S20 Course editor** | New rows: "Entrance exam" with the number of questions, and "Statistics" | As before | Creator |
| **Entrance exam editor** | The quiz editor without typed questions, with the pass mark | As the quiz editor | Creator |
| **Statistics** | A note that only the creator and admins see it, numbers in cards (learners, guests, last 7 days, finished, certificates, entrance passes), then learners by nickname with progress, last activity and certificate | Loading, empty, offline, error. The list loads more when scrolled | Creator, admin |
| **S23 Reports** | A report about a review shows its stars and text, and "Remove review" | As before | Admin |

## Phase 11: Books, recordings, finish days, intro pages and AI quizzes

| Screen | Content | Special states | Who |
|---|---|---|---|
| **S14 Course details** | With an intro page: the cover and color at the top, the sentence, "who it is for" and what learners will be able to do. Books have the tag "Book" and their pages read. Items with a finish day show "Finish by" or "Late" | Without an intro page as before. A cover that fails to load leaves only the color | All |
| **Book page** | Title, pages read with a bar, "Open the book" or "Continue from page", finish day, quiz, next lesson | As the lesson page | All |
| **Book reader** | The PDF with "Page 3 of 200" | Loading, offline, error, "can't be opened here" with a button to Google Drive | All |
| **Lesson page** | New: the list of recordings, each with "Download" or "Open in Google Drive" | Hidden without recordings | All |
| **S20 Course editor** | The settings (Intro page, Entrance exam, Statistics and others) are now above the sections. New in each section: "Add book" | As before | Creator |
| **Book form, recording form** | Upload or Google Drive link, title, and "I made this file, or I have permission to share it" | Uploading, too large, refused, wrong link | Creator |
| **Intro page editor** | Preview, cover, six colors, texts | As other forms | Creator |
| **AI helper** | A switch "Write a quiz after each video", then the progress. Under each video its quiz, to read with the answers, remove, or write again from a pasted text | Too little text, daily limit, busy: the course can be saved without the rest | Creator |

## Phase 12: Own files, profiles and feedback

| Screen | Content | Special states | Who |
|---|---|---|---|
| **S04 Home** | A filter button next to the search field opens a sheet with language and time. Chips below show what is on, and each can be removed | The button shows how many are on | All |
| **S15 Lesson** | With more than one source: "YouTube", "Video file", "Sound only". Own files play in a simple player with speed and full screen | One source: no choice. A file that fails: Try again | All |
| **Lesson form** | An optional YouTube link, a video file as Google Drive link, and a sound file as upload or Google Drive link | At least one is needed, at most 5 files | Creator |
| **Entrance exam** | Typed questions, then "Waiting for the creator" until they are marked | As the quiz | All |
| **Intro page editor** | Six colors and "Any color" with hue, strength, brightness and a code | A wrong code shows an error | Creator |
| **S12 Profile** | "Edit account", "See my page", "Send feedback". Admins see "You are an admin" and "Feedback" | Without a nickname: choose one first | All |
| **Edit account** | Picture, nickname, text, link, "Show my email" | Loading, error, unsaved changes | Registered |
| **Profile page** | Picture, nickname, rank and learners of a creator, text, link, email if shown, open courses. Menu "Report profile" for others | Loading, error, "not available" | All |
| **Send feedback** | Kind and message | Daily limit, offline keeps the text | All |
| **Feedback** | Messages, the oldest first, each with "Done" | Loading, empty, offline, error | Admin |
| **S23 Reports** | A report about a profile: open it, or "Clear profile" | As before | Admin |
| **AI helper** | No switch: a quiz is drafted for each video when the course is opened from the chat. The chat can change the number and kind, or have one written again | A message says for how many videos no quiz could be written, and why | Creator |

## Right-to-left rules

- Lists, back arrows, progress bars and page swipes follow the app language.
- Video controls, emails, links and the 6-digit code always stay left to right.
- Course content follows the course language, even when the app language is different.
- Numbers use 0-9 in both languages.

## Reading time and course time (FR-73, FR-74)

| Screen | What changed | Not filled in | Who |
|---|---|---|---|
| **Book form** | "About how long does it take to read?", in minutes or hours, from and to | The form is not saved, and the field says what to enter | Creator |
| **Course page, book page, review page** | "About 1 to 3 hours to read" at each book. Gone from the course page once the book is finished | Older books show nothing | All |
| **AI helper** | The time of the course, in the chat and above the sections before saving, with a note where it comes from | The creator can leave it empty | Creator |

## Quizzes that open the rest (FR-76)

| Screen | What changed | Who |
|---|---|---|
| **Lesson, book and quiz form** | A switch "Must be passed to go on", with a warning when "One attempt only" is on too | Creator |
| **Course editor, review page** | The same words at the item | Creator, admin |
| **Course page** | Nothing after the quiz is shown, only a lock and "Pass the quiz in ... and 3 more items appear" | All |
| **Lesson, book and quiz page** | The same line instead of "Next lesson", until the quiz is passed. Then the button appears by itself | All |

## Phase 13: Practice, notes and sharing
- **My Learning** starts with the streak, "Practice my mistakes" with the number of questions, and "My notes". Without a connection the streak and the number are left out.
- **Practice**: one question at a time, Check, then right or wrong. Wrong offers "Try again" and "Next". The end says how many were right. Loading, empty and error states.
- **Note**: below "Next lesson". It is written in place, because a dialog would cover the player. Leaving with unsaved text asks first.
- **My notes**: all notes, the latest first. A note of a lesson that is not available can still be read and deleted.
- **AI helper**: "Undo last change" below the course.
- **Statistics**: "Hardest questions" between the numbers and the learners.
- **Course editor**: "Copy this course", also for a published course.
- **Course page**: a share button. A link opened before the user is in the app waits until they are.
- **Certificate**: its code is at the bottom of the picture and below it. **Check a certificate** is in Profile, also for guests.
- **Reminders**: a switch in Profile, off at first. If the phone refuses, a message says where to allow it.
