# Status

Last updated: 2026-12-27

| Phase | State |
|---|---|
| 0 Design | Approved |
| 1 Foundation | Done |
| 2 Courses and video | Done |
| 3 Quizzes | Built, and checked on an Android 36 emulator |
| 4 Creator tools and moderation | Built, and checked on an Android 36 emulator |
| 5 Launch | Not started. Needs the owner's approval |

## Waiting for the owner

- Test Phases 3 and 4 on a real phone, with the [Phase 3](../docs/phase-3-checklist.md) and [Phase 4](../docs/phase-4-checklist.md) checklists.
- Run `npx supabase db push` before using this version with hosted Supabase.
- Check the sample quiz questions against the videos. They were written without watching them.
- Phase 2 was closed by the owner, but its checklist is not ticked. A real phone and hosted Supabase are untested.

## To remember for Phase 5

- Quiz attempts have no limit, so a script could fill `quiz_attempts`. Decide on a limit before launch.
- An admin can approve their own course. Decide if that is acceptable.
