// The help assistant: one question about the app in, one answer out.
//
// It saves neither. The database only counts that someone asked.
import {
  type Problem,
  QuestionError,
  readAnswer,
  readRequest,
  type Service,
  serviceFrom,
  systemPrompt,
} from "./question.ts";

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
  const service = serviceFrom((name) => Deno.env.get(name));
  if (!service) {
    console.error("GROQ_API_KEY is not set");
    throw new QuestionError("unavailable");
  }
  const question = readRequest(await request.json().catch(() => null));
  await countUse(request);
  return readAnswer(await ask(service, question));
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

async function ask(service: Service, question: string): Promise<string> {
  const response = await fetch(`${service.url}/chat/completions`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${service.key}`,
    },
    body: JSON.stringify({
      ...service.settings,
      messages: [
        { role: "system", content: systemPrompt },
        { role: "user", content: question },
      ],
    }),
    signal: AbortSignal.timeout(45_000),
  });
  if (!response.ok) {
    await response.body?.cancel();
    console.error(`${service.name}: ${response.status}`);
    throw new QuestionError(response.status === 429 ? "busy" : "unavailable");
  }
  const { choices: [choice] } = await response.json();
  if (choice.finish_reason !== "stop" || !choice.message.content) {
    console.error(`${service.name} stopped: ${choice.finish_reason}`);
    throw new QuestionError("unavailable");
  }
  return choice.message.content;
}
