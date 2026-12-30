// Used by the AI functions before a text of a user goes to the AI.

/**
 * Removes what people paste by mistake: emails, links, and long numbers such as
 * codes and phone numbers. A name or a password cannot be recognised, so the app
 * also asks people not to write them.
 */
export function withoutPrivateData(text: string): string {
  return withoutAddresses(text)
    .replace(/\+?\p{Nd}(?:[ ().-]{0,2}\p{Nd}){3,}/gu, "[number]");
}

/**
 * The same for texts about lessons, where "verses 25-33" and "2026" matter: only
 * codes of 5 digits or more, and numbers as long as a phone number.
 */
export function withoutContacts(text: string): string {
  return withoutAddresses(text)
    .replace(/\+?\p{Nd}(?:[ ().-]{0,2}\p{Nd}){6,}|\p{Nd}{5,}/gu, "[number]");
}

function withoutAddresses(text: string): string {
  return text
    .replace(/[^\s@<>،,;]+@[^\s@<>،,;]+/gu, "[email]")
    .replace(/\b(?:https?:\/\/|www\.)\S+/giu, "[link]");
}
