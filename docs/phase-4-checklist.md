# Phase 4: manual test checklist

Use a real phone if you can. Do it once in Arabic and once in English. You need two accounts: a creator and an admin. [setup.md](setup.md) shows how to make an account an admin.

If your local database is older than Phase 4, run `npx supabase migration up`.

## Building a course
Log in as the creator and open Create.

- [ ] A guest sees why an account is needed, and a user without a nickname is asked for one first
- [ ] New course, sections, lessons and a quiz can be added, renamed, reordered and deleted
- [ ] A YouTube link shows a preview. A link to a missing video shows a message
- [ ] Leaving a form with unsaved changes asks first
- [ ] Submitting without a section, or with an empty section, explains what is missing
- [ ] After submitting, the course is locked. Withdraw unlocks it

## Review
Log in as the admin and open Profile, Review queue.

- [ ] The course shows its videos, its quiz with the correct answers, and the creator's email
- [ ] Reject needs a reason, and the creator can read it
- [ ] After Approve, the course is on Home
- [ ] If the creator withdraws and resubmits while the course is open for review, Approve is refused
- [ ] A normal user sees no Review queue or Reports in Profile

## After publishing
- [ ] To change a published course, the creator takes it back to draft. It leaves Home and needs approval again
- [ ] Learners keep their progress after it is approved again

## Reports and blocking
- [ ] A guest can report a course from its menu, once
- [ ] The report is under Profile, Reports. Dismiss closes it, and Remove course asks for a reason and takes the course off Home
- [ ] Block creator hides their courses from Home and My Learning for this user only. Profile, Blocked creators undoes it

## Look
- [ ] Dark theme and large system text are readable on the editors and admin screens

## Known issues and limits

- Run on an Android 36 emulator on 2026-12-27. In English: building a course with a quiz, a missing video, a refused and an accepted submission, review and approval. In Arabic with the dark theme: moving a section, submit, withdraw, an outdated approval, rejecting (also offline), returning a published course to draft, report, dismissing a report, block, unblock, and removing a course. The report form was also checked with 200% text.
- Checked only by automated tests: moving lessons and questions, the limit on quiz attempts, and a video that changes after learners watched it.
- A real phone, iOS and hosted Supabase are untested. Hosted Supabase needs `npx supabase db push --remote` first.
- If a creator changes the video of a lesson, learners who have not completed it start it again.
- Deleting a course, section or lesson also deletes the learners' progress in it. The app says so before deleting.
- An admin can approve their own course. The owner accepted this on 2026-12-27, see [security.md](security.md).
