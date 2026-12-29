// The AI helper for creators: turns YouTube links into a plan for a course.
//
// It saves nothing. The creator checks the plan in the app, and the app then
// saves it with create_planned_course.

import { askDatabase, askGroq } from "../_shared/ask.ts";
import { answerWith, PlanError } from "../_shared/problem.ts";
import { findVideos } from "../_shared/youtube.ts";
import {
  planFrom,
  planSchema,
  promptFor,
  readRequest,
  systemPrompt,
} from "./plan.ts";

Deno.serve((request) => answerWith(() => organize(request)));

async function organize(request: Request) {
  const groqKey = Deno.env.get("GROQ_API_KEY");
  const youtubeKey = Deno.env.get("YOUTUBE_API_KEY");
  if (!groqKey || !youtubeKey) {
    console.error("GROQ_API_KEY or YOUTUBE_API_KEY is not set");
    throw new PlanError("unavailable");
  }

  const input = readRequest(await request.json().catch(() => null));
  await askDatabase(request, "use_ai_helper", { p_count: false });
  const { playlistTitles, videos, skipped } = await findVideos(input, {
    key: youtubeKey,
    // Only tests set another address.
    url: Deno.env.get("YOUTUBE_API_URL") ??
      "https://www.googleapis.com/youtube/v3",
  });
  await askDatabase(request, "use_ai_helper", { p_count: true });
  const answer = await askGroq(groqKey, {
    ...promptFor(input.language, playlistTitles, videos, input.instructions),
    system: systemPrompt,
    // More thinking leaves too little room for 50 videos.
    effort: "low",
    name: "course_plan",
    schema: planSchema,
  });
  return {
    ...planFrom(answer, videos, input.language, input.instructions),
    skipped,
  };
}
