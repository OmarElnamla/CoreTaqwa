// Run with: node --test supabase/functions/tests/*.test.ts
import assert from "node:assert/strict";
import { test } from "node:test";

import {
  maxAnswer,
  maxQuestion,
  readAnswer,
  readRequest,
  serviceFrom,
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

test("the testing key of NVIDIA never works on the hosted server", () => {
  const service = (values: Record<string, string>) =>
    serviceFrom((name) => values[name])?.name;
  const keys = { NVIDIA_API_KEY: "n", GROQ_API_KEY: "g" };
  assert.equal(service({ ...keys, SUPABASE_URL: "http://kong:8000" }), "NVIDIA");
  assert.equal(service({ ...keys, SUPABASE_URL: "https://x.supabase.co" }), "Groq");
  assert.equal(service(keys), "Groq");
  assert.equal(
    service({ NVIDIA_API_KEY: "n", SUPABASE_URL: "https://x.supabase.co" }),
    undefined,
  );
});
