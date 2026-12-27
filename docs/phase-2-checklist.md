# Phase 2: manual test checklist

Use a real phone if you can. Do it once in Arabic and once in English. The sample courses are listed in [seed.sql](../supabase/seed.sql).

## Home and course page
- [ ] Home shows 3 courses. "Unfinished draft" is not one of them
- [ ] Pulling down refreshes the list
- [ ] In airplane mode, opening the app shows the offline message, and "Try again" works after reconnecting
- [ ] A course page shows its description, sections and lessons, and marks the next lesson
- [ ] Any lesson can be opened, not only the next one

## Watching
- [ ] "The first YouTube video" (19 seconds) becomes Complete after watching it to the end
- [ ] Dragging the video forward does not add the skipped part to the percentage
- [ ] Watching the same part twice does not add to the percentage
- [ ] Playing at 2x speed still counts
- [ ] Full screen works, and Back returns to the lesson
- [ ] Leaving the app pauses the video
- [ ] Turning on airplane mode during a video shows "not saved yet". The message goes away after reconnecting
- [ ] Next lesson opens the next video

## My Learning
- [ ] A course appears after its first video is played, not just opened
- [ ] The number of completed lessons is right
- [ ] Progress is still there after closing and reopening the app
- [ ] Progress is still there after a guest creates an account

## Look
- [ ] Arabic courses read right to left, also when the app is in English, and the other way round
- [ ] Dark theme is readable on the course and lesson pages

## Known issues and limits

- Tested on an Android 36 emulator only. A real phone, iOS and hosted Supabase are untested.
- A removed video was tested. A video whose owner blocks embedding was not, because no example was found. YouTube reports it with a different code that shows the same message.
- Suggested videos inside the YouTube player cannot be turned off. Links to YouTube open outside the app. If a suggestion plays inside the lesson, the code ignores it, but this was not seen in a real run.
- The video starts from the beginning each time. The parts already watched still count.
- Progress that could not be saved is kept on the device. After a restart it is sent when the lesson is played again. If the app is killed while playing, up to the last 10 seconds are lost.
- "Video from YouTube" is shown as text under each picture. Check YouTube's [branding guidelines](https://developers.google.com/youtube/terms/branding-guidelines) before launch, because its official logo may be required.
- The hosted project has no courses until a creator publishes one.
