// The AI helper for creators, as a chat: one message in, an answer and the
// changed course out.
//
// It saves nothing, not even the conversation. The creator checks the course in
// the app, and the app then saves it with create_planned_course.

import { askDatabase, askGroq } from "../_shared/ask.ts";
import { answerWith, PlanError } from "../_shared/problem.ts";
import { findVideos } from "../_shared/youtube.ts";
import {
  allVideoIds,
  answerFrom,
  chatSchema,
  promptFor,
  readRequest,
  systemPrompt,
} from "./chat.ts";

Deno.serve((request) => answerWith(() => chat(request)));

async function chat(request: Request) {
  const groqKey = Deno.env.get("GROQ_API_KEY");
  const youtubeKey = Deno.env.get("YOUTUBE_API_KEY");
  if (!groqKey || !youtubeKey) {
    console.error("GROQ_API_KEY or YOUTUBE_API_KEY is not set");
    throw new PlanError("unavailable");
  }

  const input = readRequest(await request.json().catch(() => null));
  await askDatabase(request, "use_ai_helper", { p_count: false });
  const videoIds = allVideoIds(input);
  const { videos, skipped } = videoIds.length + input.playlistIds.length === 0
    ? { videos: [], skipped: 0 }
    : await findVideos({ playlistIds: input.playlistIds, videoIds }, {
      key: youtubeKey,
      // Only tests set another address.
      url: Deno.env.get("YOUTUBE_API_URL") ??
        "https://www.googleapis.com/youtube/v3",
    });
  await askDatabase(request, "use_ai_helper", { p_count: true });
  const answer = await askGroq(groqKey, {
    ...promptFor(input, videos),
    system: systemPrompt,
    name: "course_chat",
    schema: chatSchema,
    spareModel: "openai/gpt-oss-20b",
  });
  return { ...answerFrom(answer, input, videos), skipped };
}
