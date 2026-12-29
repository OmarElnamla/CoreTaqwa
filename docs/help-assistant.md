# Help assistant

Profile has a **Help** page. It shows ready answers first, then lets people ask an AI one question about the app, then shows the support address.

## Which AI answers

Groq, with the same key as the [AI helper](ai-helper.md). It asks `openai/gpt-oss-20b` first, and `qwen/qwen3.8-27b` when that one fails or its limit is reached. Each has its own free limit, 100 requests a day when tested on 2026-12-29, so the assistant takes nothing away from creators. When both fail, the page says that the assistant does not work right now, and the ready answers still do.

Qwen writes better Arabic, but it said "I don't know" to real questions about the app, so it is only the backup.

NVIDIA was used on this PC for a few hours. It stopped answering in time on 2026-12-29, and its [trial terms](https://assets.ngc.nvidia.com/products/api-catalog/legal/NVIDIA%20API%20Trial%20Terms%20of%20Service.pdf) allow only testing, so it was removed.

## Installing it on the hosted project
```bash
npx supabase functions deploy answer-question
```
It uses the secret `GROQ_API_KEY`.

## Changing what it knows
It is not trained. It reads the guide in `supabase/functions/answer-question/guide.ts` with every question. To teach it something, add a line there, in English, with the names of buttons in both languages. Then install the function again. On this PC restart it:

```bash
docker restart supabase_edge_runtime_coretaqwa
```

The ready answers are texts in the ARB files, with names that start with `help`.

## How it works
1. The function `answer-question` removes emails, links and long numbers from the question.
2. It asks the database, as the user, whether they may ask: 10 questions per user and 300 for everyone in 24 hours. Guests can ask too.
3. The AI gets the guide and the question, and nothing about the user. If the guide has no answer, the app says so and shows the support address.
4. Nothing is saved, except a report that the user sends. Admins see it in **Profile > Reports**.

## Manual test
- [ ] Profile, "Help": every ready answer opens and is right, in both languages
- [ ] A question about a real problem gets a short, right answer in the language of the question
- [ ] A question that is not about the app gets "doesn't know"
- [ ] "Report this answer" appears in Profile, "Reports", for an admin
- [ ] Offline, the ready answers open and a question says that you are offline
