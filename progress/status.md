# Status

Last updated: 2026-12-27

| Phase | State |
|---|---|
| 0 Design | Approved |
| 1 Foundation | Done |
| 2 Courses and video | Done |
| 3 Quizzes | Built, and checked on an Android 36 emulator |
| 4 Creator tools and moderation | **In progress**, approved by the owner on 2026-12-27 |
| 5 Launch | Not started |

## Waiting for the owner

- Test Phase 3 on a real phone with [the checklist](../docs/phase-3-checklist.md).

- Check the sample quiz questions against the videos. They were written without watching them.
- Phase 2 was closed by the owner, but its checklist is not ticked. A real phone and hosted Supabase are untested.

## To remember for Phase 4

- Handle a quiz that changes while a learner has it open. See the known limits in the Phase 3 checklist.
- Handle a quiz that is deleted after a learner watched the video. The lesson stays incomplete and still asks for the quiz until progress is saved again.

## To remember for Phase 5

- Quiz attempts have no limit, so a script could fill `quiz_attempts`. Decide on a limit before launch.
