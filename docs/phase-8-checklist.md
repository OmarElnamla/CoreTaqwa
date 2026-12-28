# Phase 8: manual test checklist

Do this on a real phone, once in Arabic and once in English. You need a creator, an admin ([setup.md](setup.md), step 7), a learner with an account and a guest. For the AI helper, first do [ai-helper.md](ai-helper.md).

## AI helper
- [ ] Create, "New course", "Use the AI helper": paste a playlist of your own and choose "Organize"
- [ ] The suggestion comes within two minutes, in the language you chose
- [ ] No video is missing. Names, numbers and verses are right, and nothing was made up
- [ ] A lesson can be renamed, moved up and down, moved to another section and deleted
- [ ] "Save as draft" opens the course in the editor, in the same order
- [ ] A private playlist, and a link that is not from YouTube, are explained
- [ ] "Report this suggestion" appears in Profile, "Reports", for an admin

## Group link
- [ ] In a course, "Course group" takes an invite link to WhatsApp or Telegram, and refuses other links
- [ ] The admin can open the link in the review
- [ ] A learner sees the warning, and then WhatsApp or Telegram opens with the right group
- [ ] A guest sees that there is a group, but is asked to create an account

## Checked so far

On 2026-12-28 and 29, with the local Supabase and stand-ins for Claude and YouTube, because there are no keys yet:
- On an Android 36 emulator in Arabic and dark: a playlist of nine videos organized, a lesson moved, deleted and renamed, a report sent, the draft saved with every change, the group link added, a phone number refused as a group link, the review, the approval, the report seen by an admin, the warning before the group opens, and the view of a guest. In English and light: the start page, a suggestion of 57 videos, and the question before leaving.
- 200% text on the course page with the group card.
- With the real server function: guests, learners and strangers are refused, the 11th use in a day is refused, wrong links cost nothing, no key and nothing about the user is sent, and slow, failing and missing services give a clear message.

## Known issues
- **Never tried with the real Claude or the real YouTube Data API.** How good the suggestions are, in Arabic above all, is not known. Neither is the exact cost.
- Not tested on a real phone, an iPhone or the hosted project.
- WhatsApp and Telegram themselves were not installed on the emulator. The link opened in the browser instead.
- A lesson deleted from a suggestion cannot be brought back. Start again, or add it later in the editor.
- Anyone in a group can pass its link on. The app cannot prevent that.
