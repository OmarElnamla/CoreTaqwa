# Phase 12: manual test checklist

Do this on a real phone, in Arabic and English, with an admin or approved creator and a learner.

## Lessons with own files (FR-66)
- [ ] A lesson can be saved with only a YouTube link, only an MP4, only an MP3, or several of them
- [ ] A learner switches between "YouTube", "Video file" and "Sound only", and each one plays
- [ ] An upload and a Google Drive link both play, also in full screen
- [ ] 90% of the sound completes the lesson, and skipped parts do not count
- [ ] The sound stops when the lesson or the app is left

## Typed questions in an entrance exam (FR-58)
- [ ] The answers appear in "Answers to mark", and the course opens after they are accepted
- [ ] Meanwhile the learner sees that the creator still has to mark them

## Quizzes by the AI (FR-61)
- [ ] There is no switch. A quiz with 3 questions comes after each video that says enough
- [ ] "No quizzes" and "5 easy questions" in the instructions work
- [ ] A message says for how many videos no quiz could be written, and why

## Profiles (FR-67) and feedback (FR-68)
- [ ] "Edit account" changes picture, nickname, text, link and "Show my email"
- [ ] The email is on the page only while the switch is on
- [ ] Tapping a name on a course or a review opens the page of that person
- [ ] A profile can be reported, and an admin can clear it in Reports
- [ ] A message from "Send feedback" arrives in Profile > Feedback of an admin

## Home and intro page
- [ ] The filter button next to the search field opens the filters, and chips show what is on
- [ ] "Any color" in the intro page editor works, and the texts on it stay readable
- [ ] An admin sees "You are an admin" in Profile
- [ ] "One attempt only" on a quiz: the app asks before sending, then shows the score without a retry, also after reopening (FR-69, version 1.2.1)
- Known limit: a guest can start over as a new guest and take such a quiz again. An account cannot.

## Trusted accounts and badges (FR-70, FR-71, version 1.3.0)
- [ ] Profile > Trusted accounts: add someone by nickname, and take it back
- [ ] After closing and opening the app, that person sees "Publish" instead of "Submit for review", and the course is on Home at once
- [ ] Removing one of their courses ends the trust
- [ ] "Admin" and "Trusted" are next to the name on Home, the course page, reviews and the profile page

## Known limits
- The AI cannot watch videos. It reads titles and descriptions, or a pasted text.
- If typed answers of an entrance exam are not marked, the learner cannot open the course. Creators must look at "Answers to mark" often.
- Google Drive limits how often a public file can be opened in a day, and shows a warning page for large files. The app asks Google to skip that page: on 2026-12-30 a public 565 MB MP4 played on the Android 36 emulator, also after a jump to the middle, and parts of a public 1.6 GB file could be read. A much used 4.1 GB file did not play, because Google answered "Quota exceeded". This is not an official interface, so Google can change it. Not tried: playing a 2 GB file, and any Drive file on a real phone.
- The free plan of Supabase allows 5 GB of downloads a month. One learner who watches a 50 MB video uses 1% of that.
- Files play only while the lesson is open, not in the background.
- An email that was shown can have been copied before it was hidden again.
