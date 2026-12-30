// Run with: node --test supabase/functions/tests/plan.test.ts
import assert from "node:assert/strict";
import { maxInstructions } from "../_shared/wishes.ts";
import { test } from "node:test";

import {
  planFrom,
  promptFor,
  planSchema,
  readRequest,
  systemPrompt,
  tokensIn,
  tokensPerMinute,
  type Video,
} from "../organize-course/plan.ts";
import { maxVideos } from "../_shared/youtube.ts";

const video = (id: number, title = `Video ${id}`): Video => ({
  id: String(id).padStart(11, "x"),
  title,
  description: "About it",
  seconds: 60,
});
const videos = [video(1), video(2), video(3)];

const answer = (sections: unknown, title = "A course") =>
  JSON.stringify({ title, description: " About ", sections });

const problem = (name: string) => (error: Error) => error.message === name;

test("a request names public videos or playlists once each", () => {
  const id = "jNQXAC9IVRw";
  assert.deepEqual(
    readRequest({ playlist_ids: ["PL1"], video_ids: [id, id], language: "ar" }),
    { playlistIds: ["PL1"], videoIds: [id], language: "ar", instructions: "" },
  );
});

test("bad requests are refused", () => {
  const ok = { playlist_ids: ["PL1"], video_ids: [], language: "en" };
  for (
    const body of [
      null,
      "text",
      {},
      { ...ok, language: "fr" },
      { ...ok, playlist_ids: "PL1" },
      { ...ok, playlist_ids: ["PL1&key=x"] },
      { ...ok, video_ids: ["short"] },
      { ...ok, video_ids: [5] },
      { ...ok, instructions: 5 },
      { ...ok, instructions: "x".repeat(maxInstructions + 1) },
    ]
  ) {
    assert.throws(() => readRequest(body), problem("invalid_request"));
  }
  assert.throws(
    () => readRequest({ ...ok, playlist_ids: [] }),
    problem("no_videos"),
  );
  const many = Array.from({ length: maxVideos + 1 }, (_, i) => video(i).id);
  assert.throws(
    () => readRequest({ ...ok, video_ids: many }),
    problem("too_many_videos"),
  );
});

test("the prompt gives each video a key and shortens descriptions", () => {
  const prompt = JSON.parse(
    promptFor("ar", ["Series"], [{
      ...video(1),
      description: "a \n\n b" + "c".repeat(900),
    }]).text,
  );
  assert.equal(prompt.course_language, "Arabic");
  assert.equal(prompt.videos[0].key, 1);
  assert.equal(prompt.videos[0].description.length, 300);
  assert.ok(prompt.videos[0].description.startsWith("a b"));
});

test("fifty Arabic videos fit the free plan", () => {
  const many = Array.from({ length: maxVideos }, (_, i) => ({
    ...video(i, "تفسير سورة الأحزاب الدرس رقم " + i),
    description: "شرح مفصل للآيات ".repeat(100),
  }));
  const prompt = promptFor("ar", ["سلسلة التفسير"], many);
  const total = prompt.answerTokens + tokensIn(prompt.text) +
    tokensIn(systemPrompt + JSON.stringify(planSchema));
  assert.ok(total <= tokensPerMinute, String(total));
  const sent = JSON.parse(prompt.text).videos;
  assert.equal(sent.length, maxVideos);
  assert.ok(sent[0].description.length >= 20, sent[0].description);
});

test("a good answer becomes a plan", () => {
  const plan = planFrom(
    answer([
      { title: "One", lessons: [{ video: 2, title: " Second\nvideo " }] },
      {
        title: "Two",
        lessons: [{ video: 1, title: "First" }, { video: 3, title: "Third" }],
      },
    ]),
    videos,
    "en",
  );
  assert.equal(plan.description, "About");
  assert.deepEqual(plan.sections[0], {
    title: "One",
    lessons: [{
      video_id: video(2).id,
      title: "Second video",
      youtube_title: "Video 2",
    }],
  });
  assert.equal(plan.sections[1].lessons.length, 2);
});

test("every video is used exactly once, whatever the answer says", () => {
  const plan = planFrom(
    answer([
      { title: "Empty", lessons: [] },
      {
        title: "",
        lessons: [
          { video: 1, title: "First" },
          { video: 1, title: "Again" },
          { video: 9, title: "Invented" },
          { video: 0, title: "Zero" },
        ],
      },
    ]),
    videos,
    "ar",
  );
  assert.equal(plan.sections.length, 1);
  assert.equal(plan.sections[0].title, "الدروس");
  assert.deepEqual(
    plan.sections[0].lessons.map((lesson) => lesson.title),
    ["First", "Video 2", "Video 3"],
  );
  assert.equal(planFrom(answer([]), videos, "en").sections[0].lessons.length, 3);
});

test("a number that is not in the YouTube title is never kept", () => {
  const titles = (youtube: string, suggested: string) =>
    planFrom(
      answer([{ title: "One", lessons: [{ video: 1, title: suggested }] }]),
      [video(1, youtube)],
      "ar",
    ).sections[0].lessons[0].title;
  assert.equal(titles("Series 01 | Faith | Channel", "01 - Faith"), "01 - Faith");
  assert.equal(titles("Series 1 | Faith", "01 - Faith"), "01 - Faith");
  assert.equal(titles("Series 01 | Faith", "02 - Faith"), "Faith");
  assert.equal(titles("Teaser | Series", "01 - Teaser"), "Teaser");
  assert.equal(titles("الدرس ٥ | الآيات ٧-١٧", "05 - الآيات 7-17"), "05 - الآيات 7-17");
  assert.equal(titles("الدرس ٥ | الآيات ٧-١٧", "05 - الآيات 7-18"), "الدرس ٥ | الآيات ٧-١٧");
});

test("texts fit the database", () => {
  const long = "🌙".repeat(150);
  const plan = planFrom(
    JSON.stringify({
      title: "",
      description: "d".repeat(3000),
      sections: [{ title: long, lessons: [{ video: 1, title: "" }] }],
    }),
    [video(1, long)],
    "en",
  );
  assert.equal([...plan.sections[0].title].length, 100);
  assert.equal([...plan.sections[0].lessons[0].title].length, 100);
  assert.equal([...plan.title].length, 100);
  assert.equal(plan.description.length, 2000);
});

test("an answer that is not JSON is no plan", () => {
  assert.throws(
    () => planFrom('{"title":', videos, "en"),
    problem("unavailable"),
  );
});

test("the creator's wishes go to the AI without private data", () => {
  const request = readRequest({
    playlist_ids: ["PL1"],
    video_ids: [],
    language: "en",
    instructions: "  Three sections. Ask me at sam@example.com ",
  });
  assert.equal(request.instructions, "Three sections. Ask me at [email]");
  const prompt = JSON.parse(
    promptFor("en", [], videos, request.instructions).text,
  );
  assert.equal(prompt.teacher_wishes, "Three sections. Ask me at [email]");
  assert.equal(JSON.parse(promptFor("en", [], videos).text).teacher_wishes, undefined);
});

test("the teacher decides about the quizzes", () => {
  const plan = (quiz_questions: unknown, instructions?: string) =>
    planFrom(
      JSON.stringify({
        title: "Course",
        description: "",
        quiz_questions,
        sections: [],
      }),
      videos,
      "en",
      instructions,
    ).quiz_questions;
  // Without wishes, the answer of the model does not count.
  assert.equal(plan(0), 3);
  assert.equal(plan(0, "no quizzes"), 0);
  assert.equal(plan(5, "5 questions"), 5);
  assert.equal(plan(20, "20 questions"), 5);
  assert.equal(plan(undefined, "three sections"), 3);
});
