// Run with: node --test supabase/functions/tests/*.test.ts
import assert from "node:assert/strict";
import { test } from "node:test";

import {
  languageRule,
  maxAnswer,
  maxQuestion,
  readAnswer,
  readRequest,
  withoutPrivateData,
} from "../answer-question/question.ts";

test("only a question of a normal length is accepted", () => {
  assert.equal(readRequest({ question: "  Why? " }), "Why?");
  assert.equal(readRequest({ question: "ل".repeat(maxQuestion) }).length, 500);
  for (
    const body of [null, "text", {}, { question: 5 }, { question: " a " }, {
      question: "x".repeat(maxQuestion + 1),
    }]
  ) {
    assert.throws(() => readRequest(body), { message: "invalid_request" });
  }
});

test("emails, links, codes and phone numbers are removed", () => {
  assert.equal(
    withoutPrivateData("My mail sam.x+1@example.com got 123456, why?"),
    "My mail [email] got [number], why?",
  );
  assert.equal(
    withoutPrivateData("رقمي ٠١٢٣٤٥٦٧٨٩ والرمز ١٢٣ ٤٥٦"),
    "رقمي [number] والرمز [number]",
  );
  assert.equal(
    withoutPrivateData("+20 (100) 123-4567 https://x.test/a?b=c"),
    "[number] [link]",
  );
  assert.equal(
    withoutPrivateData("I watched 90% of 2 lessons"),
    "I watched 90% of 2 lessons",
  );
});

test("an unknown answer is null, and thoughts and stars are removed", () => {
  assert.equal(readAnswer("NO_ANSWER"), null);
  assert.equal(readAnswer("<think>hm</think> NO_ANSWER."), null);
  assert.equal(readAnswer("  "), null);
  assert.equal(readAnswer("<think>a\nb</think>\nTap **Home**."), "Tap Home.");
  assert.equal([...readAnswer("ع".repeat(5000))!].length, maxAnswer);
});

test("the answer is in the language of the question", () => {
  assert.match(languageRule("Why is my lesson locked?"), /answer in English/);
  assert.match(languageRule("ليش درس Flutter ما اكتمل؟"), /answer in Arabic/);
});
