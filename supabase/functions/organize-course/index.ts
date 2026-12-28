// The AI helper for creators: turns YouTube links into a plan for a course.
//
// It saves nothing. The creator checks the plan in the app, and the app then
// saves it with create_planned_course.

import Anthropic from "npm:@anthropic-ai/sdk@1.25.0";

import {
  planFrom,
  planSchema,
  PlanError,
  type Problem,
  promptFor,
  readRequest,
  systemPrompt,
  type Video,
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
      console.error(
        "Unexpected:",
        error instanceof Anthropic.APIError
          ? `Claude ${error.status} ${error.type}`
          : (error as Error)?.name,
      );
    }
    return Response.json({ problem }, { status: statusOf[problem] });
  }
});

async function organize(request: Request) {
  const anthropicKey = Deno.env.get("ANTHROPIC_API_KEY");
  const youtubeKey = Deno.env.get("YOUTUBE_API_KEY");
  if (!anthropicKey || !youtubeKey) {
    console.error("ANTHROPIC_API_KEY or YOUTUBE_API_KEY is not set");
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
  const answer = await askClaude(
    anthropicKey,
    promptFor(input.language, playlistTitles, videos),
  );
  return { ...planFrom(answer, videos as Video[], input.language), skipped };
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

async function askClaude(apiKey: string, prompt: string): Promise<string> {
  const message = await new Anthropic({ apiKey }).beta.messages.create(
    {
      model: "claude-opus-5-6",
      max_tokens: 20_000,
      system: systemPrompt,
      messages: [{ role: "user", content: prompt }],
      output_config: {
        effort: "medium",
        format: { type: "json_schema", schema: planSchema },
      },
      // Another Claude model answers if the first declines by mistake.
      betas: ["server-side-fallback-2026-07-01"],
      fallbacks: "default",
    },
    // Supabase stops a function after 150 seconds, retries included.
    { signal: AbortSignal.timeout(130_000), timeout: 130_000 },
  );
  const text = message.content.findLast((block) => block.type === "text");
  if (message.stop_reason !== "end_turn" || !text) {
    console.error(`Claude stopped: ${message.stop_reason}`);
    throw new PlanError("unavailable");
  }
  return text.text;
}
