# Phase 7: manual test checklist

Do this on a real phone, once in Arabic and once in English. You need a creator, an admin ([setup.md](setup.md), step 7) and a learner with an account.

## Time filter
- [ ] The creator types how long a course takes, in "Edit details"
- [ ] The time button next to the languages shows only courses of that length, also in a search

## Typed answers
- [ ] A quiz can mix choices and typed answers
- [ ] After sending, the learner sees that the creator has to mark the answer
- [ ] The creator finds it in Create, "Answers to mark", without a name
- [ ] After marking, the learner sees the score, and right or wrong for each answer

## Picture and rank
- [ ] Profile, "Profile picture": add, change and remove a picture
- [ ] It appears next to the creator's courses, with the rank and the number of learners
- [ ] Another learner with an account who starts a course raises the number by one. A guest does not
- [ ] An admin can remove a picture on the review page

## Certificate
- [ ] In a course, "Certificate" offers three designs and an own picture
- [ ] On an own picture the name follows the finger, and the font, size and color can be changed
- [ ] A course with a certificate and no quiz cannot be submitted
- [ ] The admin sees the certificate in the review
- [ ] After passing every quiz, the learner types a name, confirms it and gets the certificate
- [ ] "Save or share" sends it to another app, or saves it with Photos, Files or Drive
- [ ] It stays in Profile, "My certificates", also after the course closed

## Checked so far

On 2026-12-28, on an Android 36 emulator with the local Supabase:
- In English and light: a picture chosen from the phone, a certificate with an own picture where the name was dragged to its line, a quiz with a choice and a typed answer, the refused submission without a question, and the review and approval.
- In Arabic and dark: the time filter, the quiz sent, the answer marked, the number of learners going up to one, the certificate made and the share sheet opened.
- 200% text on the certificate, a course page, Profile and My certificates, in Arabic and dark.

Checked only by automated tests: the ranks above "New creator", removing a picture (own and by an admin), a certificate in a design of the app, turning a certificate off, a certificate after its course closed or changed, and a guest who passed every quiz.

## Known issues
- Not tested on a real phone or an iPhone.
- Which apps "Save or share" offers depends on the phone. Not every phone offers to save a picture directly.
- The name on a certificate cannot be corrected. An admin would have to delete the certificate in the database, so that the learner can make it again.
- A certificate cannot be checked by others, for example an employer. It shows what the learner typed.
- If a creator deletes a course or the account, the certificates of the learners are deleted with it. The terms say so.
- A new creator has to mark every typed answer. A learner waits, and cannot try again, until that is done.
