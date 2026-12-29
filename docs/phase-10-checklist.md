# Phase 10: manual test checklist

Do this on a real phone, in Arabic and English. You need three accounts with a nickname: a creator, a learner and an admin. Guests are tested with a fresh install.

## Entrance exam (FR-58)
- [ ] In the course editor, "Entrance exam" opens an editor with choices and true/false only, and a pass mark
- [ ] A learner who has not passed sees the sections without lessons, and the exam below them
- [ ] The trailer still plays before the exam is passed
- [ ] A wrong attempt shows only the score, never which answers were right
- [ ] After passing, the lessons appear without leaving the page
- [ ] A learner who had started the course before the exam was added still sees the lessons
- [ ] After 10 attempts in an hour the app asks to wait

## Statistics (FR-59)
- [ ] In the course editor, "Statistics" shows the numbers and the learners with an account by nickname
- [ ] Guests are counted, but not listed. The creator is never counted
- [ ] A learner's row shows lessons completed, last activity and the certificate when there is one
- [ ] Another creator cannot open the statistics of your course

## Reviews (FR-60)
- [ ] A learner who started the course can write a review: stars are needed, the text is optional
- [ ] A text with a link or an email address is refused, and the text stays in the field
- [ ] The review can be changed and deleted
- [ ] The creator of the course, guests and people who have not started cannot write one. Guests see "Create an account"
- [ ] The average appears only from 3 reviews
- [ ] Arabic reviews read from right to left, English ones from left to right, in both app languages
- [ ] Another user can report a review from its menu. The admin sees the stars and text in Reports, and "Remove review" deletes it

## Known limits and risks
- **YouTube.** YouTube's developer policy III.F.3.b forbids requiring "an action other than clicking the play button" before a video plays. An entrance exam does exactly that. The owner chose it anyway. YouTube could cut the app's access to its player. Before publishing, ask YouTube through https://support.google.com/youtube/contact/yt_api_form, or keep entrance exams off in public courses.
- Reviews have no replies, by design, so they do not become comments.
- Only the newest 20 reviews are shown. There is no page with all reviews yet.
- The statistics list only learners with a nickname. A registered learner without a nickname is counted but not listed.
- Checked on the emulator: see `progress/log.md`. Not checked on a real phone or on the hosted Supabase project.
