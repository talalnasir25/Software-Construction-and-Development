// Simple checks on words, in English and Roman Urdu. They don't replace the AI. They stop it
// from doing something that the rider never asked for, and from only talking about it.

const contains = (pattern: RegExp) => (text: string) => pattern.test(text);

// ------------------------------------------------------ What the rider writes

/** "How much is it?" is a question, not a booking. */
export const asksForPrice = contains(/\b(?:how much|price|fare|cost|charges?|rate|rent|kira+y[ae]|kitn[aei]|pais[ae]y?)\b/i);

const cancel = String.raw`\b[ck]an[cs]\w{0,2}l\w*\b`; // also with typos, like "cancle" or "cansel"
const hasCancel = contains(new RegExp(cancel, 'i'));
const isNoOrder = contains(
  new RegExp(String.raw`\b(?:don'?t|not|never|mat|nahi) ${cancel}|${cancel} (?:mat|na|nahi|nahin|nai)\b|\bcancell?ation|\b(?:can i|how|what|if|agar|fee|charges?|kitn\w+)\b`, 'i'),
);

/** "Cancel it", but not "don't cancel" or "can I cancel?". */
export const asksToCancel = (text: string): boolean => hasCancel(text) && !isNoOrder(text);

/** "Leave it, I don't need it any more". */
export const givesUp = contains(
  /\b(?:leave it|forget it|never ?mind|(?:don'?t|do not|no longer) (?:need|want)|no need|not needed|reh?n[ae]y? do|nahi chahiye|zaro+rat nahi)\b/i,
);

/** "Make it 9 am", "we are 3 people". Times and days are recognized in time-check.ts. */
export const soundsLikeChange = contains(
  /\d|\b(?:make it|chang\w*|instead|actually|later?|earl(?:y|ier)|people|passengers?|log|car|bike|gari|badal\w*|tabdeel|p[ae]hl[ae]y?|pehle|baad)\b/i,
);

const aboutRides = contains(/\b(?:driver|status)\b|\b(?:my|our|mer[aei]|hamar[aei]) (?:next |upcoming |agli )?(?:rides?|bookings?)\b/i);
const isQuestion = contains(/\?|\b(?:who|where|when|which|what|any|show|list|kahan|kidhar|kaun|kon|kab|kya|mil[ai]|dikha\w*|bata\w*)\b/i);

/** "Who is my driver?" */
export const asksAboutRides = (text: string): boolean => aboutRides(text) && isQuestion(text);

export const asksForWayBack = contains(/\b(?:return|back|w[ai]+ps?i|w[ai]+pa?s)\b/i);

/** "The same on friday too" is a second ride, "make it 9 am" is not. */
export const asksForAnotherRide = (text: string): boolean =>
  asksForWayBack(text) || /\b(?:another|one more|also|too|again|same|second|aur|bhi|ek or|d[ou]+sr[iae]|phir|dobara)\b/i.test(text);

/** A short "yes", "ok please" or "haan kar do", and nothing else. */
export function isYes(text: string): boolean {
  const words = text.toLowerCase().match(/[a-z]+/g) ?? [];
  const yes = /^(?:yes|yeah|yep|yup|ya|ok|okay|sure|ha+n?|ji|jee|theek|thek|thik|bilkul|fine|kardo|krdo)$/;
  const polite = /^(?:please|pls|plz|book|cancel|it|that|is|do|kar|kr|karo|dein|den|hai|he|good|bhai|yaar|for|tomorrow|kal)$/;
  return words.length <= 6 && words.some((word) => yes.test(word)) && words.every((word) => yes.test(word) || polite.test(word));
}

// --------------------------------------------------------- What the AI writes

/** Does the AI want to know something from the rider? */
export const isAsking = contains(/\?|\b(?:please (?:tell|give|share|provide|let)|tell me|let me know (?:the|your|where|when|what|which)|need to know|bata ?(?:ye?i?n|iye|dein|den|do|o))\b/i);

/** Carp books without a confirmation, for one passenger and with a car if the rider says nothing else. */
export const asksNeedlessly = (text: string): boolean =>
  isAsking(text) && /\b(?:cars?|bikes?|ga+ri|vehicle|passengers?|how many|kitne log|confirm\w*|(?:shall|should|can) i book|book kar (?:do+n|du+n?|lo+n))\b/i.test(text);
