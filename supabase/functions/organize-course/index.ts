// The AI helper for creators: turns YouTube links into a plan for a course.
//
// It saves nothing. The creator checks the plan in the app, and the app then
// saves it with create_planned_course.

import {
  planFrom,
  planSchema,
  PlanError,
  type Problem,
  type Prompt,
  promptFor,
  readRequest,
  systemPrompt,
} from "./plan.ts";
import { findVideos } from "./youtube.ts";

const statusOf: Record<Problem, number> = {
  invalid_request: 400,
  not_logged_in: 401,
  not_allowed: 403,
  no_videos: 422,
  too_many_videos: 422,
  limit_reached: 429,
  unavailable: 503,
};

Deno.serve(async (request) => {
  try {
    return Response.json(await organize(request));
  } catch (error) {
    const problem = error instanceof PlanError ? error.problem : "unavailable";
    // Only the kind of error: a message can repeat what was sent.
    if (!(error instanceof PlanError)) {
      console.error("Unexpected:", (error as Error)?.name);
    }
    return Response.json({ problem }, { status: statusOf[problem] });
  }
});

async function organize(request: Request) {
  const groqKey = Deno.env.get("GROQ_API_KEY");
  const youtubeKey = Deno.env.get("YOUTUBE_API_KEY");
  if (!groqKey || !youtubeKey) {
    console.error("GROQ_API_KEY or YOUTUBE_API_KEY is not set");
    throw new PlanError("unavailable");
  }

  const input = readRequest(await request.json().catch(() => null));
  await useHelper(request, false);
  const { playlistTitles, videos, skipped } = await findVideos(input, {
    key: youtubeKey,
    // Only tests set another address.
    url: Deno.env.get("YOUTUBE_API_URL") ??
      "https://www.googleapis.com/youtube/v3",
  });
  await useHelper(request, true);
  const answer = await askGroq(
    groqKey,
    promptFor(input.language, playlistTitles, videos, input.instructions),
  );
  return { ...planFrom(answer, videos, input.language), skipped };
}

/**
 * Asks the database, as the caller, whether they may use the helper now. The
 * database checks the session, so this needs no key of its own.
 */
async function useHelper(request: Request, count: boolean) {
  const response = await fetch(
    `${Deno.env.get("SUPABASE_URL")}/rest/v1/rpc/use_ai_helper`,
    {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        apikey: request.headers.get("apikey") ?? "",
        Authorization: request.headers.get("Authorization") ?? "",
      },
      body: JSON.stringify({ p_count: count }),
      signal: AbortSignal.timeout(10_000),
    },
  );
  if (response.ok) {
    await response.body?.cancel();
    return;
  }
  const { code } = await response.json().catch(() => ({ code: null }));
  if (code === "CT006") throw new PlanError("limit_reached");
  if (code === "42501") throw new PlanError("not_allowed");
  if (response.status === 401) throw new PlanError("not_logged_in");
  console.error(`use_ai_helper: ${response.status} ${code}`);
  throw new PlanError("unavailable");
}

async function askGroq(apiKey: string, prompt: Prompt): Promise<string> {
  const ask = () =>
    fetch(
      // Only tests set another address.
      `${Deno.env.get("GROQ_API_URL") ?? "https://api.groq.com/openai/v1"}` +
        "/chat/completions",
      {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          Authorization: `Bearer ${apiKey}`,
        },
        body: JSON.stringify({
          model: "openai/gpt-oss-120b",
          // More thinking leaves too little room for 50 videos.
          reasoning_effort: "low",
          max_completion_tokens: prompt.answerTokens,
          messages: [
            { role: "system", content: systemPrompt },
            { role: "user", content: prompt.text },
          ],
          response_format: {
            type: "json_schema",
            json_schema: { name: "course_plan", strict: true, schema: planSchema },
          },
        }),
        signal: AbortSignal.timeout(45_000),
      },
    );

  // The free plan allows a number of tokens in each minute, for all creators
  // together. Supabase stops a function after 150 seconds.
  const lastStart = Date.now() + 85_000;
  let response = await ask();
  let brokenBefore = false;
  while (response.status === 429 || (response.status === 400 && !brokenBefore)) {
    // 400: the answer did not have the fixed form. That is worth one more try.
    if (response.status === 400) brokenBefore = true;
    const seconds = response.status === 400
      ? 0
      : Number(response.headers.get("retry-after") ?? "60") + 1;
    if (!(Date.now() + seconds * 1000 < lastStart)) break;
    await response.body?.cancel();
    await new Promise((done) => setTimeout(done, seconds * 1000));
    response = await ask();
  }
  if (!response.ok) {
    await response.body?.cancel();
    if (response.status === 413) throw new PlanError("too_many_videos");
    console.error(`Groq: ${response.status}`);
    throw new PlanError("unavailable");
  }
  const { choices: [choice] } = await response.json();
  if (choice.finish_reason !== "stop" || !choice.message.content) {
    console.error(`Groq stopped: ${choice.finish_reason}`);
    throw new PlanError("unavailable");
  }
  return choice.message.content;
}
