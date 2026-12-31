// Which of the booked rides does the rider mean? "Cancel the 8 am ride", "comsats wali 9 baje kar do".
//
// A wrong guess would change or cancel the wrong ride. So if the words fit no ride, or more than
// one, the answer is null, and the rider gets a question with one button for each ride.

import type { SearchablePlace } from '../locations/search.ts';
import type { Ride } from '../rides/rides.ts';
import { hasName, placesIn, takePlaces } from './places-said.ts';
import { canMean, islamabadClock, namesTime, otherWords, saysOnlyTime } from './time-check.ts';
import { asksToCancel, asksToChange, isYes } from './words.ts';

export interface BookedRides {
  rides: Ride[]; // all upcoming ones
  lastRideId: number | null; // the one that was last booked or changed in this chat
  isListShown: boolean; // the rider has just seen the list of these rides, in this order
  buttonsOf(ride: Ride): string[]; // what the button for this ride says, in every language
  places: SearchablePlace[];
  now: Date;
}

// "ride", "wali" and "the 8 am one", but not "one hour later", "one person" or "at one"
const one = String.raw`(?<!\b(?:at|to|by|around|about|till|until) )one(?! ?(?:hours?|hrs?|minutes?|persons?|people|passengers?|more|am|pm|o.?clock|baje)\b)`;
const rideWord = new RegExp(String.raw`\b(?:rides?|trips?|bookings?|wal[aeiy]+|${one})\b`, 'i');
// The description of a ride starts after one of these: "please change the | 8 am ride".
const start = /\b(?:the|my|our|that|this|for|mer[aiey]+|hamar[aiey]+|it|change|move|shift|make|cancel|kar|do|karo|kardo|krdo|please|plz|pls)\b|[,;!?]|\. /i;

const thisOne = /\b(?:(?:this|that|last|latest|newest|new|is|yeh?|a+khri) (?:rides?|trips?|bookings?|one|wal[aeiy]+)|just|make it an?)\b/i;
const newRide = /\b(?:an?|another|ek|aik) (?:ride|trip|booking)\b/i;
const it = /\b(?:it|isko|isay|ise)\b/i;
const hardToTell = new RegExp(
  String.raw`\b(?:first|1st|second|2nd|third|3rd|other|both|all|pehli|pahli|d[ou]+sri|teesri|dono+n?|sa+ri|sab)\b` +
    String.raw`|\b(?:except|besides|keep|ilawa|siwa\w*|not (?:the|my|for)|wal[aeiy]+ (?:nah?i+n?|nai|mat)(?! cha))\b`, // "not the one to NUST"
  'i',
);

// "the second one", but not "wait a second"
const inList = [/\b(?:first|1st|pa?e?hl[aeiy]+)/, /\b(?:second|2nd|d[ou]+sr[aeiy]+)/, /\b(?:third|3rd|teesr[aeiy]+)/].map((number) => new RegExp(`${number.source} (?:one|ride|trip|booking|wal[aeiy]+)\\b`, 'i'));
const isNot = /\b(?:not|except|besides|keep|other|ilawa|siwa\w*|nah?i+n?|nai|mat)\b/i;

/** What stands before each word for a ride: "8 am" in "move the 8 am ride to 9 am". */
const descriptionsIn = (message: string): string[] =>
  message
    .split(rideWord)
    .slice(0, -1)
    .map((before) => before.split(start).at(-1)!)
    .filter((description) => !/^\s*an? /i.test(description)); // "make it a 9 am ride" is about the new time

/** Does the ride start or end at this place? The name can be an alias or a part of it, like "airport". */
export const goesTo = (ride: Ride, name: string, places: SearchablePlace[]): boolean =>
  places.some((place) => (place.id === ride.pickup.id || place.id === ride.dropoff.id) && [place.name, ...place.aliases].some((text) => hasName(text, name)));

/** The rides that fit all places and times in a text. Null if it says nothing about any ride. */
function ridesLike(text: string, { rides, places, now }: BookedRides, moreNames: string[] = []): Ride[] | null {
  const named = [...placesIn(text, places), ...moreNames];
  if (!named.length && !namesTime(text)) return null;
  return rides.filter((ride) => named.every((name) => goesTo(ride, name, places)) && canMean(text, islamabadClock(ride.pickupAt), now));
}

/** The rides that a message describes, like "the 8 am ride". Also "the mosque one", if one of them goes to a mosque. */
function ridesDescribed(message: string, booked: BookedRides): Ride[] | null {
  const description = descriptionsIn(message).join(' ');
  const general = otherWords(takePlaces(description, booked.places).rest).filter((word) => word.length > 3 && booked.rides.some((ride) => goesTo(ride, word, booked.places)));
  return ridesLike(description, booked, general);
}

/** The ride that the rider wants to change or cancel, or null if that is not clear. [words] are all messages about it. */
export function rideMeant(wish: 'change' | 'cancel', words: string[], booked: BookedRides): Ride | null {
  const { rides, lastRideId } = booked;
  const onlyOne = (found: Ride[]) => (found.length === 1 ? found[0]! : null);
  const last = onlyOne(rides) ?? rides.find((ride) => ride.id === lastRideId) ?? null;
  let isWish = true; // false for everything that was said before "cancel it" or "make it 9 am"

  for (const message of words.toReversed()) {
    const pressed = rides.find((ride) => booked.buttonsOf(ride).includes(message));
    if (pressed) return pressed;
    if (rides.length > 1 && hardToTell.test(message)) {
      const index = inList.findIndex((number) => number.test(message));
      return (booked.isListShown && message === words.at(-1) && !isNot.test(message) && rides[index]) || null;
    }
    const described = ridesDescribed(message, booked);
    if (described?.length || (described && isWish)) return onlyOne(described);

    if (wish === 'change' && asksToChange(message)) {
      // "Change the ride from G-11 to COMSATS to 9 am": nobody asks for the places that it already has.
      const [from, to] = placesIn(message, booked.places);
      const sameWay = rides.filter((ride) => from && to && hasName(ride.pickup.name, from) && hasName(ride.dropoff.name, to));
      if (sameWay.length) return onlyOne(sameWay);
    }
    if (wish === 'cancel' && isWish) {
      // "Cancel 8 am" is about the ride at 8. In "make it 8 am" that would be the new time.
      const hinted = ridesLike(message, booked);
      if (hinted && !it.test(message)) return onlyOne(hinted);
      if (hinted?.some((ride) => ride !== last)) return null; // "cancel it, I go tomorrow", and there is a ride tomorrow
    }
    // "Change my ride" or "cancel a ride" could be any of them. "How much is a ride to NUST?" is about none.
    const isAboutNewRide = newRide.test(message) && (it.test(message) || !(asksToCancel(message) || asksToChange(message)));
    const isVague = rideWord.test(message) && !thisOne.test(message) && !isAboutNewRide;
    if (rides.length > 1 && isVague) return null;
    if (!isYes(message) && !saysOnlyTime(message)) isWish = false; // "yes" and "8 am" answer a question about the wish
  }
  return last; // "make it 9 am", right after a booking
}

/** "Move the 8 am ride to 9 am" without "8 am", so that only the new details are left. */
export function withoutDescription(message: string, places: SearchablePlace[]): string {
  const old = descriptionsIn(message).filter((description) => /\d/.test(description) || placesIn(description, places).length);
  return old.reduce((text, description) => text.replace(description, ' '), message);
}
