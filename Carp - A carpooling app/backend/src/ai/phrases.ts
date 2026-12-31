// The sentences that the backend writes itself, in English and Roman Urdu. The important
// ones ("booked", "8 AM or 8 PM?") never come from the AI, so they are always true.

import type { Offer, OfferNearby } from '../offers/offers.ts';
import type { Ride } from '../rides/rides.ts';
import { islamabadClock } from './time-check.ts';

export type Language = 'english' | 'urdu';

const urduWords =
  /\b(?:se|say|ko|hai|hain|he|mujhe|mjhe|muje|mujhy|mera|meri|mere|aap|chahiye|chahie|chaiye|chahye|jana|jaana|janna|kal|aaj|baje|bje|subah|subha|sham|shaam|raat|mein|kar|kr|karo|kardo|krdo|karna|nahi|nai|haan|han|ji|ke|ki|ka|tak|liye|lye|parson|bhai|bhi|yaar|yar|kya|hum|ham|log|gari|gaari|wala|wali|wapsi|wapis|abhi|dopahar|yeh|wo|woh|kitna|kitne|kitni|kiraya|paise|paisay|lagenge|lagega|rehne|ghar|ghanta|ghante|pehle|baad|hoga|hogi|hoon|hun|theek|thik|jaldi|bhejo|shukriya|dein|kaun|kahan|kab)\b/g;

/**
 * Roman Urdu if at least two typical words, or Urdu letters, are in the text. A short
 * message like "cancel" could be both, so then the rider's [earlier] messages count.
 */
export function languageOf(text: string, earlier = ''): Language {
  if (/[\u0600-\u06ff]/.test(text)) return 'urdu';
  const urdu = new Set(text.toLowerCase().match(urduWords)).size;
  if (urdu >= 2) return 'urdu';
  const isShort = (text.match(/[a-z]{2,}/gi) ?? []).length <= 3;
  return earlier && (isShort || urdu === 1) ? languageOf(earlier) : 'english';
}

export const clockText = (hour: number, minute: number): string => `${hour % 12 || 12}:${String(minute).padStart(2, '0')} ${hour % 24 < 12 ? 'AM' : 'PM'}`;
const rupees = (amount: number): string => `Rs ${amount.toLocaleString('en-US')}`;

/** "tomorrow (Fri 1 Jan) at 8:00 AM" */
function whenText(moment: Date, language: Language, now = new Date()): string {
  const { date, time } = islamabadClock(moment);
  const [hour, minute] = time.split(':').map(Number) as [number, number];
  const day = new Date(date).toLocaleDateString('en-GB', { timeZone: 'UTC', weekday: 'short', day: 'numeric', month: 'short' });
  const daysAhead = (Date.parse(date) - Date.parse(islamabadClock(now).date)) / 86_400_000;
  const near = { english: ['today', 'tomorrow'], urdu: ['aaj', 'kal'] }[language][daysAhead];
  const shownDay = near ? `${near} (${day})` : day;
  return language === 'urdu' ? `${shownDay} ${clockText(hour, minute)}` : `${shownDay} at ${clockText(hour, minute)}`;
}

/** "G-11 Markaz to NUST, tomorrow (Fri 1 Jan) at 8:00 AM" */
export const routeText = ({ pickup, dropoff, pickupAt }: Pick<Ride, 'pickup' | 'dropoff' | 'pickupAt'>, language: Language): string =>
  `${pickup.name} ${language === 'urdu' ? 'se' : 'to'} ${dropoff.name}, ${whenText(pickupAt, language)}`;

type Wanted = Pick<Ride, 'pickup' | 'dropoff' | 'pickupAt' | 'passengers' | 'vehicleType' | 'estimatedFare'>;

/** One line with everything about a ride. */
export function rideText(ride: Wanted, language: Language): string {
  const people = `${ride.passengers} passenger${ride.passengers === 1 ? '' : 's'}`;
  return `${routeText(ride, language)}, ${people}, ${ride.vehicleType}, ${language === 'urdu' ? 'taqreeban' : 'about'} ${rupees(ride.estimatedFare)}`;
}

/** "driver Ahmed Khan, white Toyota Corolla, ABC-123" */
function driverText({ driver }: Ride, language: Language): string {
  if (!driver) return language === 'urdu' ? 'abhi driver nahi mila' : 'no driver yet';
  const { model, color, plate } = driver.vehicle;
  return `driver ${driver.name}, ${color.toLowerCase()} ${model}, ${plate}`;
}

const list = (title: string, rides: Ride[], language: Language): string =>
  [title, ...rides.map((ride) => `- ${rideText(ride, language)}, ${driverText(ride, language)}`)].join('\n');

/** The text of the button that cancels exactly this ride. */
export const cancelButton = (ride: Ride, fee: number, language: Language): string =>
  `Cancel ${routeText(ride, language)}${fee ? ` (${rupees(fee)})` : ''}`;

/** The button that takes exactly this offer. */
export const takeButton = (offer: Offer, language: Language): string =>
  language === 'urdu' ? `${offer.driver.name} ki ride lo: ${routeText(offer, language)}` : `Take ${offer.driver.name}'s ride: ${routeText(offer, language)}`;

const postButtons = { alone: { english: 'Yes, post it', urdu: 'Haan, post kar do' }, besideOffers: { english: 'Post my own ride', urdu: 'Apni ride post karo' } };
export const postButton = (language: Language, hasOffers: boolean): string => postButtons[hasOffers ? 'besideOffers' : 'alone'][language];
export const isPostButton = (text: string): boolean => Object.values(postButtons).some((button) => Object.values(button).includes(text));

function partOfDay(hour: number): string {
  if (hour < 4 || hour >= 20) return 'raat';
  if (hour < 12) return 'subah';
  return hour < 16 ? 'dopahar' : 'shaam';
}

const noDriverFree = {
  english: ' No driver is free at that time yet, but drivers can still accept it.',
  urdu: ' Is waqt ke liye abhi koi driver free nahi, lekin drivers isay accept kar sakte hain.',
};

export const phrases = {
  booked: (ride: Ride, driversFree: number) => ({
    english: `Your ride is booked: ${rideText(ride, 'english')}.${driversFree ? '' : noDriverFree.english}`,
    urdu: `Aap ki ride book ho gayi: ${rideText(ride, 'urdu')}.${driversFree ? '' : noDriverFree.urdu}`,
  }),
  offersFound: (from: string, to: string, offers: OfferNearby[]) => {
    const isExact = offers.some((offer) => offer.pickupKm === 0 && offer.dropoffKm === 0);
    const count = offers.length;
    return {
      english:
        `${isExact ? '' : `No driver offers a ride exactly from ${from} to ${to}, but `}${count} ${isExact ? '' : 'nearby '}` +
        `${count === 1 ? 'ride goes' : 'rides go'} ${isExact ? `from ${from} to ${to}, or close to it` : 'close to it'}. ` +
        'You can call the driver first. Take one, or post your own ride.',
      urdu:
        `${isExact ? `${from} se ${to}` : `Bilkul ${from} se ${to} koi ride nahi, lekin us ke qareeb`} ${count} ride mil gayi. ` +
        'Pehle driver ko call kar sakte hain. Koi ride chun lein, ya apni ride post karein.',
    };
  },
  shouldPost: (ride: Wanted) => ({
    english: `No driver offers a ride near this route at that time. Should I post your ride: ${rideText(ride, 'english')}?`,
    urdu: `Is waqt is raaste ke qareeb koi ride nahi mili. Kya aap ki ride post kar doon: ${rideText(ride, 'urdu')}?`,
  }),
  shouldPostRoute: (from: string, to: string) => ({
    english: `No driver offers a ride near this route yet. Should I post your ride from ${from} to ${to}? If yes, what time should the driver pick you up?`,
    urdu: `Is raaste ke qareeb abhi koi ride nahi mili. Kya ${from} se ${to} aap ki ride post kar doon? Agar haan, to driver kitne baje lene aaye?`,
  }),
  notPosted: () => ({ english: 'OK, nothing is booked.', urdu: 'Theek hai, kuch book nahi hua.' }),
  offerTaken: (ride: Ride) => ({
    english: `Your ride is booked: ${rideText(ride, 'english')}, ${driverText(ride, 'english')}.`,
    urdu: `Aap ki ride book ho gayi: ${rideText(ride, 'urdu')}, ${driverText(ride, 'urdu')}.`,
  }),
  offerGone: () => ({ english: 'Sorry, this ride is not available any more. ', urdu: 'Maazrat, yeh ride ab available nahi rahi. ' }),
  changed: (ride: Ride, driversFree: number) => ({
    english: `Your ride is changed: ${rideText(ride, 'english')}.${driversFree ? '' : noDriverFree.english}`,
    urdu: `Aap ki ride badal di gayi: ${rideText(ride, 'urdu')}.${driversFree ? '' : noDriverFree.urdu}`,
  }),
  alreadyBooked: (ride: Ride) => ({
    english: `You already booked this ride: ${rideText(ride, 'english')}.`,
    urdu: `Yeh ride pehle se book hai: ${rideText(ride, 'urdu')}.`,
  }),
  cancelled: (ride: Ride) => ({
    english: `Your ride is cancelled: ${routeText(ride, 'english')}.${ride.cancelFee ? ` The cancellation fee is ${rupees(ride.cancelFee)}.` : ''}`,
    urdu: `Aap ki ride cancel ho gayi: ${routeText(ride, 'urdu')}.${ride.cancelFee ? ` Cancellation fee ${rupees(ride.cancelFee)} hai.` : ''}`,
  }),
  sureToCancel: (ride: Ride, fee: number) => ({
    english: `Should I cancel this ride: ${routeText(ride, 'english')}?${fee ? ` A driver has already accepted, so it costs ${rupees(fee)}.` : ''}`,
    urdu: `Kya yeh ride cancel karun: ${routeText(ride, 'urdu')}?${fee ? ` Driver accept kar chuka hai, is liye ${rupees(fee)} lagenge.` : ''}`,
  }),
  yourRides: (rides: Ride[]) => ({
    english: list('Your upcoming rides:', rides, 'english'),
    urdu: list('Aap ki aane wali rides:', rides, 'urdu'),
  }),
  noRides: () => ({ english: 'You have no upcoming rides.', urdu: 'Aap ki koi aane wali ride nahi hai.' }),
  price: ({ from, to, km, car, bike }: { from: string; to: string; km: number; car: number; bike: number }) => ({
    english: `${from} to ${to} is ${km} km. A car costs about ${rupees(car)}, a bike about ${rupees(bike)}.`,
    urdu: `${from} se ${to} ${km} km hai. Car taqreeban ${rupees(car)}, bike taqreeban ${rupees(bike)}.`,
  }),
  amOrPm: (hour: number, minute: number) => {
    const [morning, evening] = [hour % 12, (hour % 12) + 12];
    const time = clockText(hour, minute).replace(/ .M$/, '');
    return {
      english: `${clockText(morning, minute)} or ${clockText(evening, minute)}?`,
      urdu: `${partOfDay(morning)} ${time} baje ya ${partOfDay(evening)} ${time} baje?`.replace(/^./, (letter) => letter.toUpperCase()),
    };
  },
  noTime: () => ({ english: 'What time should the driver pick you up?', urdu: 'Driver aap ko kitne baje lene aaye?' }),
  arrivalTime: (minutes: number) => ({
    english: `The drive takes about ${minutes} minutes. What time should the driver pick you up?`,
    urdu: `Raasta taqreeban ${minutes} minute ka hai. Driver aap ko kitne baje lene aaye?`,
  }),
  whichDay: () => ({ english: 'Which day do you need the ride?', urdu: 'Ride kis din chahiye?' }),
  timeIsOver: (time: string) => ({
    english: `${time} has already passed today. Should I book it for tomorrow?`,
    urdu: `Aaj ${time} guzar chuka hai. Kal ke liye book karun?`,
  }),
  noPickup: () => ({ english: 'Where should the driver pick you up?', urdu: 'Driver aap ko kahan se le?' }),
  noDropoff: () => ({ english: 'Where do you want to go?', urdu: 'Aap ko kahan jana hai?' }),
  whichPlace: (name: string, areAll: boolean) => ({
    english: `Which "${name}" do you mean?${areAll ? '' : ' If it is none of these, just type it.'}`,
    urdu: `"${name}" se aap ki muraad kaun si jagah hai?${areAll ? '' : ' Koi aur ho to likh dein.'}`,
  }),
  whichToCancel: (wantsAll: boolean) => ({
    english: wantsAll ? 'I can cancel one ride at a time. Which one first?' : 'Which ride should I cancel?',
    urdu: wantsAll ? 'Main ek waqt mein ek ride cancel kar sakta hoon. Pehle kaun si?' : 'Kaun si ride cancel karun?',
  }),
  whichToChange: (wantsAll: boolean) => ({
    english: wantsAll ? 'I can change one ride at a time. Which one first?' : 'Which ride should I change?',
    urdu: wantsAll ? 'Main ek waqt mein ek ride badal sakta hoon. Pehle kaun si?' : 'Kaun si ride badalni hai?',
  }),
  notCancelled: () => ({
    english: 'Nothing was cancelled. Tell me which ride to cancel, or do it in My rides.',
    urdu: 'Koi ride cancel nahi hui. Batayein kaun si cancel karun, ya My rides mein khud kar lein.',
  }),
  notChanged: () => ({
    english: 'Nothing was changed. Tell me what should be different, for example: make it 9:00 AM.',
    urdu: 'Kuch tabdeel nahi hua. Batayein kya badalna hai, maslan: subah 9 baje kar do.',
  }),
  tooLateToChange: () => ({
    english: "A driver has already accepted this ride, so I can't change it. You can cancel it and book a new one.",
    urdu: 'Driver yeh ride accept kar chuka hai, is liye tabdeel nahi ho sakti. Aap cancel kar ke nayi book kar sakte hain.',
  }),
  welcome: () => ({ english: "You're welcome!", urdu: 'Koi baat nahi!' }),
  sayItAgain: () => ({
    english: 'Nothing is booked yet. Please tell me the pickup, the drop-off, the day and the time, for example: G-11 to COMSATS tomorrow 8 AM.',
    urdu: 'Abhi koi ride book nahi hui. Mujhe pickup, drop-off, din aur waqt batayein, maslan: G-11 se COMSATS kal subah 8 baje.',
  }),
} satisfies Record<string, (...values: never[]) => Record<Language, string>>;
