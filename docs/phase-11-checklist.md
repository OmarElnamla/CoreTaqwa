# Phase 11: manual test checklist

Do this on a real phone, in Arabic and English, with an admin or approved creator and a learner.

## Quizzes written by the AI (FR-61)
- [ ] The AI helper with "Write a quiz after each video" on shows a quiz under the videos that say enough
- [ ] Every question shows its correct answer, and "Check carefully" when it comes from a title and description
- [ ] A pasted transcript gives a quiz about that text
- [ ] After saving, the quizzes are in the lessons and can be changed

## Books (FR-62)
- [ ] A PDF from the phone and one from Google Drive (shared with "Anyone with the link") open inside the app
- [ ] An Arabic book shows its letters correctly
- [ ] Leaving and opening it again continues at the same page, and the pages read go up
- [ ] A private Google Drive file shows a clear message
- [ ] The admin can open the book in the review

## Recordings (FR-63)
- [ ] An MP3 and an MP4 can be uploaded, and a learner can download and play them
- [ ] A file over 50 MB is refused with a message
- [ ] The form cannot be saved without confirming the right to share

## Finish days (FR-64)
- [ ] A lesson, a quiz and a book show "Finish by" and later "Late", and still open
- [ ] The statistics show who is late

## Intro page (FR-65)
- [ ] The cover, color and texts look right in both themes and at 200% text

## Known limits
- **Pages** that could not be sent are kept only while the app is open.
- An opened book stays in the temporary folder of the phone, but opening it needs internet when Android has cleared it.
- A creator can change a file on Google Drive after the review.
- Google Drive shows a warning page for very large files, and the app then cannot open them as a book.
- The free plan of Supabase has 1 GB for all files and 5 GB of downloads a month. Books on Google Drive do not use it.
- The free plan of Groq allows about 100 requests a day for all creators, and quizzes use several for each course.
- "According to the text" should not appear in questions. The rule was added after the last try with the real AI.
- The number of lessons on Home includes books.
