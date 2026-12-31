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

/** "Change my ride", "move it to 9 am", "ride ka time badal do". */
export const asksToChange = contains(/\b(?:chang\w*|(?:move|shift) (?:it|my|the|this)|reschedul\w*|postpone|instead|badal\w*|tabdeel)\b/i);

/** "Swap pickup and drop-off". Not "I am opposite the gate". */
export const asksToSwap = contains(
  /\b(?:swap|reverse|ulta|other way a?round|opposite (?:way|direction)|(?:switch|exchange) (?:the |my )?(?:pick|drop|places))/i,
);

/** "Cancel both". Only one ride at a time is changed or cancelled. */
export const saysAll = contains(/\b(?:both|all|every\w*|dono+n?|sab|sa+r[iey]+)\b/i);

/** "Make it 9 am", "we are 3 people". Times and days are recognized in time-check.ts. */
export const soundsLikeChange = contains(
  /\d|\b(?:make it|chang\w*|instead|actually|later?|earl(?:y|ier)|people|passengers?|log|car|bike|gari|badal\w*|tabdeel|p[ae]hl[ae]y?|pehle|baad)\b/i,
);

export const saysPeople = contains(
  /\b(?:log|logon?|people|ppl|persons?|pax|passengers?|sawari\w*|seats?|band[aeoy]y?|afra+d|dost\w*|friends?|bach[aeoy]\w*|kids?|child\w*|famil\w+|alone|akel[aei]y?|(?:just|only|sirf) (?:me|m[ae]i?n))\b/i,
);
export const saysVehicle = contains(/\b(?:cars?|ga+ri\w*|taxi|cab|bikes?|motor\w*)\b/i);

const aboutRides = contains(/\b(?:driver|status)\b|\b(?:my|our|mer[aei]|hamar[aei]) (?:next |upcoming |agli )?(?:rides?|bookings?)\b/i);
const isQuestion = contains(/\?|\b(?:who|where|when|which|what|any|show|list|kahan|kidhar|kaun|kon|kab|kya|mil[ai]|dikha\w*|bata\w*)\b/i);

/** "Who is my driver?" */
export const asksAboutRides = (text: string): boolean => aboutRides(text) && isQuestion(text);

export const asksForWayBack = contains(/\b(?:return|back|w[ai]+ps?i|w[ai]+pa?s)\b/i);

/** "The same on friday too" is a second ride, "make it 9 am" is not. */
export const asksForAnotherRide = (text: string): boolean =>
  asksForWayBack(text) || /\b(?:another|one more|also|too|again|same|second|aur|bhi|ek or|d[ou]+sr[iae]|phir|dobara)\b/i.test(text);

/** "The same on friday", "book it again". But "on the same day" says nothing about the time. */
export const asksForSame = contains(/\b(?:same|again|w[ao]?hi|dobara|phir se)\b(?! (?:day|date|din))/i);
export const saysSameDay = contains(/\b(?:same|[iu]si) (?:day|date|din)\b/i);
export const saysSameTime = contains(/\b(?:same|w[ao]?hi|[iu]si) (?:time|waqt|wakt)\b/i);

/** "Ok thanks", "great" or "shukriya bhai", and nothing else. */
export function isThanks(text: string): boolean {
  const words = text.toLowerCase().match(/[a-z]+/g) ?? [];
  const thanks = /^(?:thanks|thank|thankyou|thankx|thx|shukriya|shukria|great|perfect|awesome|nice|excellent|jazakallah)$/;
  const small = /^(?:ok|okay|you|so|much|very|a|lot|alright|got|it|good|that|s|is|hai|theek|thek|thik|bhai|yaa?r|sir|ji|jee|boha?t|bahut|ap|aap|ka)$/;
  return words.some((word) => thanks.test(word)) && words.every((word) => thanks.test(word) || small.test(word));
}

/** A short "yes", "ok please" or "haan kar do", and nothing else. */
export function isYes(text: string): boolean {
  const words = text.toLowerCase().match(/[a-z]+/g) ?? [];
  const yes = /^(?:yes|yeah|yep|yup|ya|ok|okay|sure|ha+n?|ji|jee|theek|thek|thik|bilkul|fine|kardo|krdo)$/;
  const polite = /^(?:please|pls|plz|book|cancel|it|that|is|do|post|kar|kr|karo|dein|den|hai|he|good|bhai|yaar|for|tomorrow|kal)$/;
  return words.length <= 6 && words.some((word) => yes.test(word)) && words.every((word) => yes.test(word) || polite.test(word));
}

/** A short "no", "nahi ji" or "no thanks", and nothing else. */
export function isNo(text: string): boolean {
  const words = text.toLowerCase().match(/[a-z]+/g) ?? [];
  const no = /^(?:no|nope|nah|na|nahi+n?|nai|mat)$/;
  const small = /^(?:thanks|thank|you|ji|jee|bhai|yaar|please|pls|plz|post|it|kar|karo|karna|ride|don|t|do|shukriya)$/;
  return words.length <= 6 && words.some((word) => no.test(word)) && words.every((word) => no.test(word) || small.test(word));
}

/** "Post a ride from G-11 to NUST": the rider does not want to see other rides first. */
export const saysPost = contains(/\bpost (?:a|an|my|the|this|it|own|new|ride|kar\w*)\b|\bride post\b/i);

/** "Post my own", and nothing else. */
export const saysOnlyPost = (text: string): boolean =>
  /\bpost\b/i.test(text) && (text.toLowerCase().match(/[a-z]+|\d+/g) ?? []).every((word) => /^(?:yes|ha+n|ok|ji|just|please|pls|plz|post|my|own|a|the|it|one|ride|apni|khud|ki|kar|karo|kardo|krdo|do|dein)$/.test(word));

// --------------------------------------------------------- What the AI writes

/** Does the AI want to know something from the rider? */
export const isAsking = contains(/\?|\b(?:please (?:tell|give|share|provide|let)|tell me|let me know (?:the|your|where|when|what|which)|need to know|bata ?(?:ye?i?n|iye|dein|den|do|o))\b/i);

/** "Which ride do you mean?" The backend can ask that better, with buttons. */
export const asksWhichRide = contains(/\b(?:which|(?:kaun|kon|kis) ?(?:s[aei]+)?)(?: (?:of|your|these|those|the|two|upcoming|booked))* (?:rides?|bookings?|trips?|one|wal[aeiy]+)\b/i);

// Carp books without a confirmation, for one passenger and with a car if the rider says nothing else.
const needlessTopic = /\b(?:cars?|bikes?|ga+ri|vehicle|passengers?|how many|kitne log|confirm\w*)\b/i;
const yesOrNo = /\b(?:(?:shall|should|can|may) i|do you (?:want|need)|would you like|kya (?:aap|main)|book(?:ing)? kar (?:do+n|du+n?|lo+n|d[ou]+ng[aei]))\b/i;
// "Where do you want to go?" asks for something that is missing, and "I can only help with rides" is an answer.
const isUseful = /\b(?:where|when|what|which|kahan|kidhar|kab|kis|kaun|not|nahi+n?|only|sirf)\b|n't/i;

/** "Shall I book it?" or "Do you want to go from G-11 to NUST?", although the rider has just said that. */
export const asksNeedlessly = (text: string): boolean => isAsking(text) && (needlessTopic.test(text) || (yesOrNo.test(text) && !isUseful.test(text)));
