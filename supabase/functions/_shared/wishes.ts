import { withoutPrivateData } from "./private_data.ts";
import { PlanError } from "./problem.ts";

/** Longest wish in characters. The app has the same limit. */
export const maxInstructions = 300;

/**
 * The creator's own wishes, such as the number of sections. Optional. Emails,
 * links and long numbers are removed before they go to the AI.
 */
export function readInstructions(value: unknown): string {
  if (value === undefined || value === null) return "";
  if (typeof value !== "string") throw new PlanError("invalid_request");
  const text = value.trim();
  if ([...text].length > maxInstructions) {
    throw new PlanError("invalid_request");
  }
  return withoutPrivateData(text);
}
