# Help assistant

Profile has a **Help** page. It shows ready answers first, then lets people ask an AI one question about the app, then shows the support address.

## Which AI answers

| Server | AI | Why |
|---|---|---|
| This PC, if `NVIDIA_API_KEY` is set | NVIDIA, `qwen/qwen4-35b-a3b` | The key of the owner, for testing |
| Hosted, or without that key | Groq, `openai/gpt-oss-20b` | Its terms allow a published app |

**NVIDIA's free key cannot be used for the published app.** Its [trial terms](https://assets.ngc.nvidia.com/products/api-catalog/legal/NVIDIA%20API%20Trial%20Terms%20of%20Service.pdf) (version of 19 September 2025) allow only "internal testing and evaluation purposes, not in production", forbid personal data, and let NVIDIA use the texts to improve its products and AI models. The function therefore ignores this key on the hosted server. Do not give the test version of the app to other people while the key is set.

**Groq** needs no new key: it is the one of the [AI helper](ai-helper.md). The assistant uses a smaller model with its own free limit, 100 requests a day when tested on 2026-12-29, so it takes nothing away from creators. After that the page says that the assistant does not work right now, and the ready answers still do.

## Installing it on the hosted project
```bash
npx supabase functions deploy answer-question
```
Set only `GROQ_API_KEY` there, never `NVIDIA_API_KEY`.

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
