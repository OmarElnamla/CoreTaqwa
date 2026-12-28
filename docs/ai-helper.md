# AI helper: setup

The app and the server are ready. The helper works once the server has two keys: one from Anthropic, which makes the AI Claude, and one from Google, to read YouTube playlists. Until then the app says that the helper does not work right now, and creators can still make courses by hand.

Both keys are **secret**. Never put them in the app, in the repository or in a chat. They go in one file on this PC, and later in the Supabase dashboard.

## 1. Key for Claude (costs money)
1. Open the [Claude Console](https://platform.claude.com/) and create an account. It is separate from a claude.ai subscription.
2. Add a payment method and buy a small amount of credit, for example $5. When the credit is used up, the helper stops, so this is also your limit. Leave the automatic reload off.
3. Under **API keys**, create a key named `coretaqwa` and copy it. It is shown only once.

**What it costs.** Claude Opus 5.6 costs $4 for a million tokens (pieces of words) in, and $20 for a million out. For 50 videos that is roughly $0.10 to $0.20. This is an estimate: look at **Usage** in the console after the first few courses. Each creator can use the helper 10 times in 24 hours.

To use a cheaper model, change `model` in `supabase/functions/organize-course/index.ts`. Ask Claude to do it, because other models need other settings.

## 2. Key for YouTube (free)
1. Open the [YouTube Data API](https://console.cloud.google.com/apis/library/youtube.googleapis.com) in the same Google project as Google sign-in, and choose **Enable**.
2. Open [Credentials](https://console.cloud.google.com/apis/credentials), then **Create credentials**, **API key**. Name: `coretaqwa-server`.
3. Under **API restrictions** choose **Restrict key** and select only **YouTube Data API v3**. Leave **Application restrictions** on **None**: the key is used by the server, not by the app.
4. Copy the key.

Google allows 10,000 units a day for free. One use of the helper costs about 3 to 8.

## 3. Give the keys to the server
**On this PC:** open `supabase/functions/.env` and paste each key after its `=`. Git ignores this file. Then restart the local server, or ask Claude to do it. Claude also turns "Continue with Google" on again, which a normal restart leaves off:

```bash
npx supabase stop
npx supabase start
```

**Hosted project:** open [Edge Function Secrets](https://supabase.com/dashboard/project/_/functions/secrets) and add `ANTHROPIC_API_KEY` and `YOUTUBE_API_KEY`. Then install the function:

```bash
npx supabase functions deploy organize-course
```

## 4. Try it
1. In the app: **Create**, **New course**, **Use the AI helper**. Paste a playlist and choose **Organize**.
2. Check that no video is missing, that names and numbers are right, and that nothing was made up.
3. If the app says that the helper does not work, look at the log. It never contains keys or texts:

```bash
docker logs --tail 20 supabase_edge_runtime_coretaqwa
```

| Log | Meaning |
|---|---|
| `... is not set` | A key is missing, or the server was not restarted |
| `YouTube ...: 400` or `403` | Wrong key, the API is not enabled, the restriction is wrong, or the free units of the day are used up |
| `Claude 401` | Wrong key |
| `Claude 400 billing_error`, or another 400 | Usually no credit left. Look in the console |
| `Claude 429` or `529` | Too many requests, or Claude is overloaded. Try again later |

## How it works
1. The app finds playlist and video IDs in the links and sends only those, with the language.
2. The function `organize-course` asks the database, as the user, whether they may use the helper: only approved creators and admins with a nickname, 10 times in 24 hours.
3. It reads the titles and descriptions from YouTube, and leaves out videos that are private, deleted or not allowed in other apps. At most 100 videos.
4. It sends the titles and the first 300 characters of each description to Claude, without anything about the user. The answer must have a fixed form, and every video is used exactly once.
5. The app shows the suggestion next to the titles on YouTube. Nothing is saved until the creator has checked it and chooses **Save as draft**. Then it is a normal draft that an admin has to approve.

A use counts just before Claude is asked, so a wrong link costs nothing. It also counts when Claude then fails.

If Claude declines a request by mistake, another Claude model answers it (`fallbacks`). Anthropic keeps requests to this model for 30 days.

**YouTube's rules.** Nothing that YouTube returns is saved. The titles in a course are the creator's own texts, which they checked. The titles from YouTube are only shown for comparison, marked "On YouTube".

**Google Play's rules.** Apps with AI content need a way to report it inside the app. "Report this suggestion" sends it to the admins, in **Profile > Reports**.

## Sources
- [Claude: structured outputs](https://platform.claude.com/docs/en/build-with-claude/structured-outputs), [refusals and fallback](https://platform.claude.com/docs/en/build-with-claude/refusals-and-fallback), [paying for the API](https://support.claude.com/en/articles/8977456-how-do-i-pay-for-my-api-usage)
- [YouTube Data API: quota](https://developers.google.com/youtube/v3/determine_quota_cost) and [developer policies](https://developers.google.com/youtube/terms/developer-policies)
- [Supabase: function secrets](https://supabase.com/docs/guides/functions/secrets) and [limits](https://supabase.com/docs/guides/functions/limits)
- [Google Play: AI-generated content](https://support.google.com/googleplay/android-developer/answer/13985936)
