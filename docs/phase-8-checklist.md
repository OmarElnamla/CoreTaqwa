# Phase 8: manual test checklist

Do this on a real phone, once in Arabic and once in English. You need a creator, an admin ([setup.md](setup.md), step 7), a learner with an account and a guest. For the AI helper, first do [ai-helper.md](ai-helper.md).

## AI helper
- [ ] Create, "New course", "Use the AI helper": write what you want, then paste a playlist of your own
- [ ] Ask for changes in your own words, in Arabic and English: other sections, a video less, easier quizzes, "why?"
- [ ] "Check and save", change something by hand, go back to the chat and ask for something else: your change stays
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

On 2026-12-28 and 29, with the local Supabase and stand-ins for the AI (then Claude) and YouTube:
- On an Android 36 emulator in Arabic and dark: a playlist of nine videos organized, a lesson moved, deleted and renamed, a report sent, the draft saved with every change, the group link added, a phone number refused as a group link, the review, the approval, the report seen by an admin, the warning before the group opens, and the view of a guest. In English and light: the start page, a suggestion of 57 videos, and the question before leaving.
- 200% text on the course page with the group card.
- With the real server function: guests, learners and strangers are refused, the 11th use in a day is refused, wrong links cost nothing, no key and nothing about the user is sent, and slow, failing and missing services give a clear message.

On 2026-12-29 the AI changed from Claude to Groq (`openai/gpt-oss-120b`), and the server function was tried with the real Groq and YouTube:
- Five of the owner's Arabic playlists, and 41 videos from four of them at once. Every video was there, in the right order, in 2 to 30 seconds.
- The first tries numbered lessons wrongly. The server now refuses every number that is not in the YouTube title, and then shows the title from YouTube.
- With a stand-in for Groq: a busy, a slow and a failing AI, an answer that was cut off, and the daily limit.

## Known issues
- The AI writes the description in its own words. Arabic words were sometimes wrong or clumsy, and once it repeated an advertisement. The creator has to read it.
- The same playlist can give other sections the next time, and sometimes only one.
- With many videos at once, the titles are cleaned less.
- The free plan of Groq is shared by all creators: 8,000 tokens a minute and 100 requests a day when tested. After that, the helper stops until later.
- Not tried in the app with the real AI, only through the server.
- Not tested on a real phone, an iPhone or the hosted project.
- WhatsApp and Telegram themselves were not installed on the emulator. The link opened in the browser instead.
- A lesson deleted from a suggestion cannot be brought back. Start again, or add it later in the editor.
- Anyone in a group can pass its link on. The app cannot prevent that.
