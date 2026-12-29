// Used by both AI functions before a text of a user goes to the AI.

/**
 * Removes what people paste by mistake: emails, links, and long numbers such as
 * codes and phone numbers. A name or a password cannot be recognised, so the app
 * also asks people not to write them.
 */
export function withoutPrivateData(text: string): string {
  return text
    .replace(/[^\s@<>،,;]+@[^\s@<>،,;]+/gu, "[email]")
    .replace(/\b(?:https?:\/\/|www\.)\S+/giu, "[link]")
    .replace(/\+?\p{Nd}(?:[ ().-]{0,2}\p{Nd}){3,}/gu, "[number]");
}
