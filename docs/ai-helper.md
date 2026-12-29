# AI helper: setup

The app and the server are ready. The helper works once the server has two free keys: one from Groq, which runs the AI, and one from Google, to read YouTube playlists. Until then the app says that the helper does not work right now, and creators can still make courses by hand.

Both keys are **secret**. Never put them in the app, in the repository or in a chat. They go in one file on this PC, and later in the Supabase dashboard. A key that was in a chat must be replaced before the app is published.

## 1. Key for Groq (free)
You must be 18 or older to have an account.

1. Open the [Groq Console](https://console.groq.com/keys), log in and choose **Create API Key**. Name: `coretaqwa`. Copy it. It is shown only once.
2. In the settings, open **Data Controls** and turn on **Zero Data Retention**. Without it, Groq may keep the texts for up to 30 days to find errors and abuse.

**The free plan has limits**, for all creators together. Groq shows yours under [Limits](https://console.groq.com/settings/limits). On 2026-12-29 its documentation listed 8,000 tokens (pieces of words) a minute and 100 requests a day for the model we use, `openai/gpt-oss-120b`. That is why the helper takes at most 50 videos, and sends less of each description when there are many. If two creators use it in the same minute, the second one waits up to a minute.

With many creators you will need Groq's paid plan. Groq can also change or stop the free one.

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

**Hosted project:** open [Edge Function Secrets](https://supabase.com/dashboard/project/_/functions/secrets) and add `GROQ_API_KEY` and `YOUTUBE_API_KEY`. Then install the function:

```bash
npx supabase functions deploy organize-course
npx supabase functions deploy draft-quizzes
npx supabase functions deploy answer-question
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
| `Groq: 401` | Wrong key |
| `Groq: 429` | The free requests of the day are used up, or too many creators at once |
| `Groq: 400` | The answer did not have the fixed form, or the model no longer exists. Try again, then look at the [deprecations](https://console.groq.com/docs/deprecations) |
| `Groq stopped: length` | The answer was too long. Try fewer videos |

## How it works
1. The app finds playlist and video IDs in the links and sends only those, with the language.
2. The function `organize-course` asks the database, as the user, whether they may use the helper: only approved creators and admins with a nickname, 10 times in 24 hours.
3. It reads the titles and descriptions from YouTube, and leaves out videos that are private, deleted or not allowed in other apps. At most 50 videos.
4. It sends the titles and up to 300 characters of each description to Groq, without anything about the user. The answer must have a fixed form, every video is used exactly once, and a number that is not in the YouTube title is refused.
5. The app shows the suggestion next to the titles on YouTube. Nothing is saved until the creator has checked it and chooses **Save as draft**. Then it is a normal draft that an admin has to approve.

6. Unless the instructions ask for no quizzes, the app then asks the function `draft-quizzes` for a few videos at a time. A quiz comes only when the title and description say enough. The number of questions (3, or 1 to 5 from the instructions) comes from the plan. The app tells the creator for how many videos no quiz could be written. From a pasted transcript or notes it writes a better one. Each creator has 20 of these requests in 24 hours.

**Quizzes use up the free plan quickly.** A long playlist needs several of the 100 requests a day that all creators share.

A use counts just before the AI is asked, so a wrong link costs nothing. It also counts when the AI then fails.

**Stronger models (checked on 2026-12-29).** `openai/gpt-oss-120b` gave the best quizzes of the free models at Groq. `qwen/qwen3.8-27b` made up bad questions. Google's Gemini can watch public YouTube videos, but its [terms](https://ai.google.dev/gemini-api/terms) forbid apps that people under 18 are likely to use, and ours starts at 13.

The first version used Claude Opus 5.6, which costs money and takes 100 videos. The owner chose the free Groq on 2026-12-29. The old version is in Git, commit `6fd8ed3`.

**YouTube's rules.** Nothing that YouTube returns is saved. The titles in a course are the creator's own texts, which they checked. The titles from YouTube are only shown for comparison, marked "On YouTube".

**Google Play's rules.** Apps with AI content need a way to report it inside the app. "Report this suggestion" sends it to the admins, in **Profile > Reports**.

## Sources
- Groq: [limits](https://console.groq.com/docs/rate-limits), [structured outputs](https://console.groq.com/docs/structured-outputs), [data](https://console.groq.com/docs/your-data), [services agreement](https://console.groq.com/docs/legal/services-agreement)
- [YouTube Data API: quota](https://developers.google.com/youtube/v3/determine_quota_cost) and [developer policies](https://developers.google.com/youtube/terms/developer-policies)
- [Supabase: function secrets](https://supabase.com/docs/guides/functions/secrets) and [limits](https://supabase.com/docs/guides/functions/limits)
- [Google Play: AI-generated content](https://support.google.com/googleplay/android-developer/answer/13985936)
