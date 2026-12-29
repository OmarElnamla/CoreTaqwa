// The help assistant: one question about the app in, one answer out.
//
// It saves neither. The database only counts that someone asked.
import {
  languageRule,
  type Problem,
  QuestionError,
  readAnswer,
  readRequest,
  systemPrompt,
} from "./question.ts";

/**
 * Asked in this order, until one answers. The second says more often that it does
 * not know. Each has its own free limit, and neither is the model of
 * organize-course.
 */
const models = [
  { model: "openai/gpt-oss-20b", reasoning_effort: "low" },
  { model: "qwen/qwen3.8-27b", reasoning_effort: "none" },
];

const statusOf: Record<Problem, number> = {
  invalid_request: 400,
  not_logged_in: 401,
  limit_reached: 429,
  busy: 429,
  unavailable: 503,
};

Deno.serve(async (request) => {
  try {
    return Response.json({ answer: await answer(request) });
  } catch (error) {
    const problem = error instanceof QuestionError
      ? error.problem
      : "unavailable";
    // Only the kind of error: a message can repeat what was sent.
    if (!(error instanceof QuestionError)) {
      console.error("Unexpected:", (error as Error)?.name);
    }
    return Response.json({ problem }, { status: statusOf[problem] });
  }
});

async function answer(request: Request): Promise<string | null> {
  const key = Deno.env.get("GROQ_API_KEY");
  if (!key) {
    console.error("GROQ_API_KEY is not set");
    throw new QuestionError("unavailable");
  }
  const question = readRequest(await request.json().catch(() => null));
  await countUse(request);
  let problem = new QuestionError("unavailable");
  for (const model of models) {
    try {
      return readAnswer(await ask(key, model, question));
    } catch (error) {
      console.error(`${model.model}: ${(error as Error)?.name}`);
      problem = error instanceof QuestionError ? error : problem;
    }
  }
  throw problem;
}

/** The database checks the session and the limits, as the caller. */
async function countUse(request: Request) {
  const response = await fetch(
    `${Deno.env.get("SUPABASE_URL")}/rest/v1/rpc/use_help_assistant`,
    {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        apikey: request.headers.get("apikey") ?? "",
        Authorization: request.headers.get("Authorization") ?? "",
      },
      body: "{}",
      signal: AbortSignal.timeout(10_000),
    },
  );
  if (response.ok) {
    await response.body?.cancel();
    return;
  }
  const { code } = await response.json().catch(() => ({ code: null }));
  if (code === "CT006") throw new QuestionError("limit_reached");
  if (code === "CT007") throw new QuestionError("busy");
  if (response.status === 401 || code === "42501") {
    throw new QuestionError("not_logged_in");
  }
  console.error(`use_help_assistant: ${response.status} ${code}`);
  throw new QuestionError("unavailable");
}

async function ask(
  key: string,
  model: Record<string, string>,
  question: string,
): Promise<string> {
  const url = Deno.env.get("GROQ_API_URL") ?? "https://api.groq.com/openai/v1";
  const response = await fetch(`${url}/chat/completions`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${key}`,
    },
    body: JSON.stringify({
      ...model,
      temperature: 0.2,
      max_completion_tokens: 1500,
      messages: [
        {
          role: "system",
          content: `${systemPrompt}\n\n${languageRule(question)}`,
        },
        { role: "user", content: question },
      ],
    }),
    signal: AbortSignal.timeout(15_000),
  });
  if (!response.ok) {
    await response.body?.cancel();
    console.error(`Groq: ${response.status}`);
    throw new QuestionError(response.status === 429 ? "busy" : "unavailable");
  }
  const { choices: [choice] } = await response.json();
  if (choice.finish_reason !== "stop" || !choice.message.content) {
    console.error(`Groq stopped: ${choice.finish_reason}`);
    throw new QuestionError("unavailable");
  }
  return choice.message.content;
}
