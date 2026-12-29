// How the functions for creators ask the database and the AI.

import { PlanError } from "./problem.ts";

/**
 * Asks the database, as the caller, whether they may use the helper now. The
 * database checks the session, so this needs no key of its own.
 */
export async function askDatabase(
  request: Request,
  name: string,
  body: Record<string, unknown>,
) {
  const response = await fetch(
    `${Deno.env.get("SUPABASE_URL")}/rest/v1/rpc/${name}`,
    {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        apikey: request.headers.get("apikey") ?? "",
        Authorization: request.headers.get("Authorization") ?? "",
      },
      body: JSON.stringify(body),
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
  console.error(`${name}: ${response.status} ${code}`);
  throw new PlanError("unavailable");
}

export interface Question {
  system: string;
  text: string;
  answerTokens: number;
  effort: "low" | "medium";
  /** The form of the answer. */
  name: string;
  schema: unknown;
}

export async function askGroq(
  apiKey: string,
  question: Question,
): Promise<string> {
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
          reasoning_effort: question.effort,
          max_completion_tokens: question.answerTokens,
          messages: [
            { role: "system", content: question.system },
            { role: "user", content: question.text },
          ],
          response_format: {
            type: "json_schema",
            json_schema: {
              name: question.name,
              strict: true,
              schema: question.schema,
            },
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
