import assert from "node:assert/strict";
import { test } from "node:test";
import {
  maxText,
  promptFor,
  quizzesFrom,
  readRequest,
  spread,
  withoutTimes,
} from "../draft-quizzes/quiz.ts";

const video = "jNQXAC9IVRw";
const choice = (over = {}) => ({
  type: "multiple_choice",
  prompt: "Which one?",
  choices: ["a", "b", "c", "d"],
  correct: 2,
  ...over,
});
const answer = (questions: unknown[], source = 1) =>
  JSON.stringify({ quizzes: [{ source, questions }] });

test("a request has a few videos or one text", () => {
  assert.deepEqual(
    readRequest({ language: "ar", video_ids: [video, video] }).videoIds,
    [video],
  );
  const text = readRequest({
    language: "en",
    title: " Lesson ",
    text: "0:05 Write to me@example.com\n1:02:03 now",
  });
  assert.equal(text.title, "Lesson");
  assert.equal(text.text, "Write to [email]\nnow");
  for (
    const body of [
      null,
      { language: "fr", video_ids: [video] },
      { language: "en" },
      { language: "en", video_ids: [] },
      { language: "en", video_ids: ["short"] },
      { language: "en", video_ids: Array(5).fill(video) },
      { language: "en", title: "a", text: "a".repeat(maxText + 1) },
    ]
  ) assert.throws(() => readRequest(body), { problem: "invalid_request" });
});

test("times of a transcript are removed, other numbers stay", () => {
  assert.equal(withoutTimes("(12:30) Hello\nAt 5:10 we go"), "Hello\nAt 5:10 we go");
});

test("a long text is taken from its whole length and fits", () => {
  const text = Array.from({ length: 8000 }, (_, i) => `w${i}`).join(" ");
  const short = spread(text, 6000);
  assert.ok(short.startsWith("w0 ") && short.endsWith("w7999"));
  const arabic = "كلمة عربية طويلة ".repeat(2300);
  const prompt = promptFor("ar", [{ title: "درس", text: arabic }], true);
  assert.ok(prompt.text.length / 2 + prompt.answerTokens < 8000);
  assert.ok(prompt.text.length > 3000);
});

test("only clear questions are kept", () => {
  const [questions] = quizzesFrom(
    answer([
      choice(),
      choice(),
      choice({ prompt: "Same", choices: ["a", "A"], correct: 0 }),
      choice({ prompt: "None", correct: 4 }),
      choice({ prompt: "Empty", choices: ["a", " "], correct: 0 }),
      choice({ prompt: "Long", choices: ["a", "b".repeat(201)], correct: 0 }),
      { type: "true_false", prompt: "Yes", choices: ["x"], correct: 1 },
      { type: "true_false", prompt: "Bad", choices: [], correct: 2 },
    ]),
    1,
  );
  assert.deepEqual(questions.map((q) => q.prompt), ["Which one?", "Yes"]);
  assert.deepEqual(questions[1].choices, []);
});

test("the right choice moves but stays right", () => {
  const places = new Set<number>();
  for (let i = 0; i < 100; i++) {
    const [[question]] = quizzesFrom(answer([choice()]), 1);
    assert.equal(question.choices[question.correct], "c");
    assert.equal(question.choices.length, 4);
    places.add(question.correct);
  }
  assert.ok(places.size > 1);
});

test("a source without questions has an empty quiz", () => {
  assert.deepEqual(quizzesFrom(answer([choice()], 7), 2), [[], []]);
  assert.throws(() => quizzesFrom("{", 1), { problem: "unavailable" });
});
