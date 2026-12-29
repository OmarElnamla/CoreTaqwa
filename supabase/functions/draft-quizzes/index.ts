// Drafts quizzes for creators: for a few videos from their titles and
// descriptions, or for one lesson from a text that the creator pasted.
//
// It saves nothing. The creator checks the questions in the app first.

import { askDatabase, askGroq } from "../_shared/ask.ts";
import { answerWith, PlanError } from "../_shared/problem.ts";
import { findVideos } from "../_shared/youtube.ts";
import {
  promptFor,
  quizSchema,
  quizzesFrom,
  readRequest,
  type Source,
} from "./quiz.ts";

Deno.serve((request) => answerWith(() => draft(request)));

async function draft(request: Request) {
  const groqKey = Deno.env.get("GROQ_API_KEY");
  const youtubeKey = Deno.env.get("YOUTUBE_API_KEY");
  if (!groqKey || !youtubeKey) {
    console.error("GROQ_API_KEY or YOUTUBE_API_KEY is not set");
    throw new PlanError("unavailable");
  }

  const input = readRequest(await request.json().catch(() => null));
  await askDatabase(request, "use_quiz_writer", {});
  const isText = input.text !== "";
  let sources: (Source & { id?: string })[] = [input];
  if (!isText) {
    const { videos } = await findVideos(
      { playlistIds: [], videoIds: input.videoIds },
      {
        key: youtubeKey,
        // Only tests set another address.
        url: Deno.env.get("YOUTUBE_API_URL") ??
          "https://www.googleapis.com/youtube/v3",
      },
    );
    sources = videos.map(({ id, title, description }) => ({
      id,
      title,
      text: description,
    }));
  }
  const answer = await askGroq(groqKey, {
    ...promptFor(input.language, sources, isText, input),
    effort: "medium",
    name: "quizzes",
    schema: quizSchema,
  });
  const quizzes = quizzesFrom(answer, sources.length);
  return {
    quizzes: sources.map(({ id }, index) => ({
      video_id: id ?? null,
      questions: quizzes[index],
    })),
  };
}
