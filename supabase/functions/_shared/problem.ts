// Shared by the functions that help creators.

/** Why there is no answer. The app has a text for each. */
export type Problem =
  | "invalid_request"
  | "not_logged_in"
  | "not_allowed"
  | "limit_reached"
  | "no_videos"
  | "too_many_videos"
  | "unavailable";

export class PlanError extends Error {
  readonly problem: Problem;

  constructor(problem: Problem) {
    super(problem);
    this.problem = problem;
  }
}

const statusOf: Record<Problem, number> = {
  invalid_request: 400,
  not_logged_in: 401,
  not_allowed: 403,
  no_videos: 422,
  too_many_videos: 422,
  limit_reached: 429,
  unavailable: 503,
};

/** Sends what [work] returns, or why it failed. */
export async function answerWith(work: () => Promise<unknown>) {
  try {
    return Response.json(await work());
  } catch (error) {
    const problem = error instanceof PlanError ? error.problem : "unavailable";
    // Only the kind of error: a message can repeat what was sent.
    if (!(error instanceof PlanError)) {
      console.error("Unexpected:", (error as Error)?.name);
    }
    return Response.json({ problem }, { status: statusOf[problem] });
  }
}
