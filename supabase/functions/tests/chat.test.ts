import assert from "node:assert/strict";
import { test } from "node:test";
import {
  allVideoIds,
  answerFrom,
  chatSchema,
  minutesFor,
  promptFor,
  readRequest,
  systemPrompt,
} from "../course-chat/chat.ts";
import { secondsFrom } from "../_shared/youtube.ts";
import { tokensIn, tokensPerMinute } from "../organize-course/plan.ts";

const id = (n: number) => `video${String(n).padStart(6, "0")}`;
const videos = (count: number, title = "Lesson", description = "About it") =>
  Array.from({ length: count }, (_, i) => ({
    id: id(i + 1),
    title: `${title} ${i + 1} | Channel`,
    description,
    seconds: 600,
  }));
const lesson = (n: number, title = `Mine ${n}`) => ({
  video_id: id(n),
  title,
  questions: 3,
});
const course = {
  title: "My course",
  description: "Mine",
  quiz_questions: 3,
  quiz_wishes: "easy",
  sections: [
    { title: "A", lessons: [lesson(1), lesson(2)] },
    { title: "B", lessons: [lesson(3, "Verses 25-33")] },
  ],
};
const ask = (more: Record<string, unknown> = {}) =>
  readRequest({
    messages: [{ role: "user", text: "Hello" }],
    playlist_ids: [],
    video_ids: [],
    left_out_ids: [],
    language: "en",
    app_language: "en",
    course,
    ...more,
  });
const nothing = {
  language: "en",
  title: "",
  description: "",
  sections: [],
  leave_out: [],
  lesson_titles: [],
  teacher_wants_numbers: false,
  course_minutes: -1,
  quiz_questions: -1,
  new_quiz_wish: "",
  rewrite_quizzes: [],
  reply: "Done.",
};
const answer = (more = {}) => JSON.stringify({ ...nothing, ...more });
const shape = (result: ReturnType<typeof answerFrom>) =>
  result.course!.sections.map((section) =>
    `${section.title}:${
      section.lessons.map((item) => Number(item.video_id.slice(5))).join()
    }`
  ).join(" ");

test("a chat needs a new message of the creator", () => {
  for (
    const bad of [
      { messages: [] },
      { messages: [{ role: "assistant", text: "Hi" }] },
      { messages: [{ role: "system", text: "Hi" }] },
      { messages: [{ role: "user", text: " " }] },
      { messages: [{ role: "user", text: "a".repeat(6001) }] },
      { language: "fr" },
      { app_language: null },
      { video_ids: ["short"] },
      { course: { title: 5 } },
      { course: { ...course, sections: [null] } },
    ]
  ) {
    assert.throws(() => ask(bad), { problem: "invalid_request" });
  }
  assert.throws(() => readRequest(null), { problem: "invalid_request" });
  assert.throws(
    () => ask({ video_ids: videos(51).map((video) => video.id) }),
    { problem: "too_many_videos" },
  );
  assert.deepEqual(
    allVideoIds(ask({ video_ids: [id(5)], left_out_ids: [id(4)] })),
    [1, 2, 3, 4, 5].map(id),
  );
});

test("links, emails and codes stay here, but verses and years do not", () => {
  const { turns } = ask({
    messages: [{
      role: "user",
      text: "https://youtu.be/a https://youtu.be/b me@example.com " +
        "+20 100 123 4567, code 493817, verses 25-33 in 2026",
    }],
  });
  assert.equal(
    turns[0].text,
    "[link] [email] [number], code [number], verses 25-33 in 2026",
  );
});

test("an answer that changes nothing keeps the course as it is", () => {
  const result = answerFrom(answer(), ask(), videos(3));
  assert.equal(shape(result), "A:1,2 B:3");
  assert.equal(result.course!.title, "My course");
  assert.equal(result.course!.description, "Mine");
  assert.equal(result.course!.quiz_wishes, "easy");
  assert.equal(result.course!.sections[1].lessons[0].title, "Verses 25-33");
  assert.deepEqual(result.rewrite_quiz_ids, []);
  assert.deepEqual(result.left_out_ids, []);
});

test("only the creator takes a video out, and it can come back", () => {
  const forgot = answerFrom(
    answer({ sections: [{ title: "One", videos: [3, 1] }] }),
    ask(),
    videos(3),
  );
  assert.equal(shape(forgot), "One:3,1,2");

  const out = answerFrom(answer({ leave_out: [1] }), ask(), videos(3));
  assert.equal(shape(out), "A:2 B:3");
  assert.deepEqual(out.left_out_ids, [id(1)]);

  const still = answerFrom(
    answer({ sections: [{ title: "One", videos: [1, 2, 3] }] }),
    ask({ left_out_ids: [id(4)] }),
    videos(4),
  );
  assert.equal(shape(still), "One:1,2,3");
  assert.deepEqual(still.left_out_ids, [id(4)]);

  const back = answerFrom(
    answer({ sections: [{ title: "One", videos: [1, 2, 3, 4] }] }),
    ask({ left_out_ids: [id(4)] }),
    videos(4),
  );
  assert.equal(shape(back), "One:1,2,3,4");
  assert.deepEqual(back.left_out_ids, []);
});

test("a lesson moves to a new section, and the others stay", () => {
  const titles = (sections: { title: string; videos: number[] }[]) =>
    shape(answerFrom(answer({ sections }), ask(), videos(3)));
  // Named in its old section too.
  assert.equal(
    titles([
      { title: "A", videos: [1, 2] },
      { title: "B", videos: [3] },
      { title: "Review", videos: [2] },
    ]),
    "A:1 B:3 Review:2",
  );
  // Only the new section is named.
  assert.equal(titles([{ title: "Review", videos: [3] }]), "A:1,2 Review:3");
  assert.equal(titles([{ title: "B", videos: [3] }]), "A:1,2 B:3");
});

test("the course time comes from the videos, unless the teacher says it", () => {
  const timeOf = (more: Record<string, unknown>, old = {}) => {
    const { minutes, is_time_fixed } = answerFrom(
      answer(more),
      ask({ course: { ...course, ...old } }),
      videos(3),
    ).course!;
    return [minutes, is_time_fixed];
  };
  // 3 x 10 minutes and 9 questions: 39 minutes, rounded.
  assert.deepEqual(timeOf({}), [40, false]);
  assert.deepEqual(timeOf({ leave_out: [3] }), [25, false]);
  assert.deepEqual(timeOf({ course_minutes: 120 }), [120, true]);
  assert.deepEqual(timeOf({}, { minutes: 90 }), [90, true]);
  assert.deepEqual(timeOf({ course_minutes: 0 }, { minutes: 90 }), [40, false]);
  assert.deepEqual(timeOf({ course_minutes: 99999 }), [6000, true]);
  const prompt = promptFor(ask({ course }), videos(3)).text;
  assert.equal(JSON.parse(prompt).course.minutes, 40);
  assert.ok(!prompt.includes("600"));

  const live = videos(2).map((video) => ({ ...video, seconds: 0 }));
  assert.equal(minutesFor([id(1)], 3, live), null);
  assert.equal(secondsFrom("PT1H2M3S"), 3723);
  assert.equal(secondsFrom("P1DT2M"), 86520);
  assert.equal(secondsFrom("PT45S"), 45);
  assert.equal(secondsFrom("P0D"), 0);
  assert.equal(secondsFrom("?"), 0);
});

test("new videos wait while the AI asks, and are never lost", () => {
  const fresh = ask({ course: null, video_ids: [id(1), id(2)] });
  const asks = answerFrom(answer({ reply: "For whom?" }), fresh, videos(2));
  assert.equal(asks.course, null);
  assert.deepEqual(asks.new_ids, [id(1), id(2)]);

  const built = answerFrom(
    answer({
      sections: [{ title: "", videos: [2, 2, 9] }],
      quiz_questions: 9,
    }),
    fresh,
    videos(2),
  );
  assert.equal(shape(built), "Lessons:2,1");
  assert.equal(built.course!.quiz_questions, 5);
  assert.equal(built.course!.title, "Lesson 2 | Channel");
  assert.deepEqual(built.new_ids, []);
});

test("numbers in titles are real, unless the creator wants numbers", () => {
  const titles = [
    { video: 1, title: "07 - Lesson" },
    { video: 2, title: "2 - Lesson" },
    { video: 3, title: "[link]" },
  ];
  const names = (more: Record<string, unknown>) =>
    answerFrom(answer({ lesson_titles: titles, ...more }), ask(), videos(3))
      .course!.sections.flatMap((s) => s.lessons.map((item) => item.title));
  assert.deepEqual(names({}), ["Lesson", "2 - Lesson", "Verses 25-33"]);
  assert.equal(names({ teacher_wants_numbers: true })[0], "07 - Lesson");
});

test("quizzes are written again only where it was asked", () => {
  const one = answerFrom(
    answer({ rewrite_quizzes: [2, 8], new_quiz_wish: "harder" }),
    ask(),
    videos(3),
  );
  assert.deepEqual(one.rewrite_quiz_ids, [id(2)]);
  assert.equal(one.course!.quiz_wishes, "easy; harder");
  const all = answerFrom(answer({ quiz_questions: 5 }), ask(), videos(3));
  assert.deepEqual(all.rewrite_quiz_ids, [1, 2, 3].map(id));
});

test("a wish for the quizzes is never lost", () => {
  const wishes = (old: string, more: Record<string, unknown>) =>
    answerFrom(
      answer(more),
      ask({ course: { ...course, quiz_wishes: old } }),
      videos(3),
    ).course!.quiz_wishes;
  assert.equal(wishes("easy", { new_quiz_wish: "easy" }), "easy");
  assert.equal(wishes("easy", { new_quiz_wish: "easy and short" }), "easy and short");
  // The AI forgot to repeat it, so the words of the creator count.
  assert.equal(wishes("easy", { rewrite_quizzes: [1] }), "easy; Hello");
  const long = "a".repeat(200);
  assert.equal(wishes(`old; ${long}`, { new_quiz_wish: "b".repeat(97) }).length, 299);
  assert.equal(wishes(long, { new_quiz_wish: "b".repeat(200) }), "b".repeat(200));
});

test("a reply is plain, and never about the fields", () => {
  const reply = (text: string) =>
    answerFrom(answer({ reply: text }), ask(), videos(3)).reply;
  assert.equal(
    reply("**Done.** I set quiz_wishes to easy. Anything else?"),
    "Done. Anything else?",
  );
  assert.throws(() => reply(" "), { problem: "unavailable" });
  assert.throws(() => answerFrom("{", ask(), videos(3)), {
    problem: "unavailable",
  });
});

test("the AI answers in the language of the creator", () => {
  const language = (app: string, ...said: string[]) =>
    JSON.parse(
      promptFor(
        ask({
          app_language: app,
          messages: said.map((text) => ({ role: "user", text })),
        }),
        videos(3),
      ).text,
    ).reply_language;
  assert.equal(language("ar", "make it shorter"), "English");
  assert.equal(language("en", "خليها اقصر"), "Arabic");
  assert.equal(language("ar", "https://youtu.be/x"), "Arabic");
  assert.equal(language("ar", "Use this", "https://youtu.be/x"), "English");
});

test("50 videos and a long chat fit in the free plan", () => {
  const many = videos(50, "درس في أحكام التجويد", "شرح طويل ".repeat(200));
  const long = ask({
    course: null,
    video_ids: many.map((video) => video.id),
    messages: Array.from({ length: 15 }, (_, i) => ({
      role: i % 2 ? "assistant" : "user",
      text: "كلمة ".repeat(180),
    })),
  });
  assert.equal(long.turns.length, 10);
  const prompt = promptFor(long, many);
  const used = tokensIn(
    systemPrompt + JSON.stringify(chatSchema) + prompt.text +
      prompt.history.map((turn) => turn.content).join(""),
  );
  assert.ok(used + prompt.answerTokens <= tokensPerMinute, `${used}`);
  // With few videos the AI also reads what was said before.
  const short = promptFor(
    ask({
      messages: [
        { role: "user", text: "For children" },
        { role: "assistant", text: "Good" },
        { role: "user", text: "Shorter" },
      ],
    }),
    videos(3),
  );
  assert.deepEqual(short.history.map((turn) => turn.content), [
    "For children",
    "Good",
  ]);
});
