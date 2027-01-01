// The tools of the booking agent. This is everything the AI can do: it never touches the
// database itself, and every tool works only for the rider who is logged in.
//
// The AI may be wrong about anything, so each tool checks its input against the rider's
// own words. If only the rider can solve a problem, the tool ends the turn with a question.
// Facts for the rider, like a booking or a price, are written here and not by the AI.

import { z } from 'zod';
import { rules, vehicleTypes, type VehicleType } from '../config.ts';
import { freeDrivers } from '../driver/free-drivers.ts';
import { AppError } from '../errors.ts';
import { fareFor, faresFor } from '../fares/fares.ts';
import { allPlaces } from '../locations/places.ts';
import { familyOf, fillers, hasNumber, identifyPlace, namesOf, normalize, type Place, type PlaceAnswer, type SearchablePlace } from '../locations/search.ts';
import { offersNear, takeOffer, type OfferNearby } from '../offers/offers.ts';
import { checkPassengers, checkPickupTime, createRide, planTrip } from '../rides/booking.ts';
import { findRide, ridesOf, type Ride } from '../rides/rides.ts';
import { cancelFeeOf, cancelRide } from '../rides/status.ts';
import type { User } from '../users/users.ts';
import { cancelButton, clockText, phrases, postButton, rideText, routeText, takeButton, type Language } from './phrases.ts';
import { isMentioned, placesIn, takePlaces } from './places-said.ts';
import type { ToolCall, ToolSpec } from './provider.ts';
import { checkTime, clockIn, fromIslamabadClock, islamabadClock, saysWhen, type TimeCheck } from './time-check.ts';
import { rideMeant, withoutDescription } from './which-ride.ts';
import { asksForAnotherRide, asksForPrice, asksForSame, asksForWayBack, asksToCancel, asksToChange, asksToSwap, saysAll, saysPeople, saysSameDay, saysSameTime, saysVehicle } from './words.ts';

/** What the rider gets to see. */
export interface Reply {
  text: string;
  choices: string[]; // quick answers, shown as buttons
  rideId: number | null;
  offers?: OfferNearby[]; // rides that drivers offer. The first choices take them, in the same order
}

export interface ToolContext {
  rider: User;
  requestKey: string; // the same for the whole chat message, so one message books one ride at most
  words: string[]; // what the rider wrote about this ride, oldest first
  chat: string; // everything that was said in this chat
  chosenOffer: number | null; // the rider has just picked this one of the offered rides
  wantsToPost: boolean; // the rider wants an own ride, even if there are offers
  lastRideId: number | null; // the ride that was last booked in this chat
  isListShown: boolean; // the answer before this message was the list of rides
  isPriceAnswer: boolean; // the rider has just said which place was meant in a question for the price
  language: Language;
  now: Date;
}

export interface ToolOutcome {
  succeeded: boolean;
  /** Goes back to the AI. */
  result: object;
  /** The backend already knows the right answer for the rider, so the AI is not asked again. */
  reply?: Reply | undefined;
  /** Buttons, in case the AI asks the rider now. */
  choices?: string[] | undefined;
}

interface Tool {
  spec: ToolSpec;
  run(input: unknown, context: ToolContext): Promise<ToolOutcome>;
}

const failed = (error: string, hint: string, more: Partial<ToolOutcome> & { details?: object } = {}): ToolOutcome => ({
  succeeded: false,
  result: { error, hint, ...more.details },
  reply: more.reply,
  choices: more.choices,
});

const say = (context: ToolContext, phrase: Record<Language, string>, choices: string[] = [], rideId: number | null = null): Reply => ({
  text: phrase[context.language],
  choices,
  rideId,
});

const newestWords = ({ words }: ToolContext): string => words.at(-1) ?? '';
const languages: Language[] = ['english', 'urdu']; // a button may still be in the other language

// ------------------------------------------------------------ Input from the AI

const details = z.object({
  pickup: z.string().trim().min(1),
  dropoff: z.string().trim().min(1),
  date: z.string().regex(/^\d{4}-\d\d-\d\d$/, 'Write the date like 2027-01-05.'),
  time: z.string().regex(/^([01]\d|2[0-3]):[0-5]\d$/, 'Write the time in 24 hours, like 08:00 or 20:00.'),
  passengers: z.coerce.number().int().min(1),
  vehicle: z.enum(vehicleTypes),
});
const party = { passengers: details.shape.passengers.default(1), vehicle: details.shape.vehicle.default('car') };

// The same for the AI to read
const placeField = (which: string) => ({ type: 'string', description: `The ${which} place, in the rider's words or as search_location named it` });
const rideFields = {
  pickup: placeField('pickup'),
  dropoff: placeField('drop-off'),
  date: { type: 'string', description: 'Date as YYYY-MM-DD' },
  time: { type: 'string', description: 'Time in 24 hours as HH:MM, for example 08:00 or 20:00' },
  passengers: { type: 'integer', description: '1 if the rider did not say it' },
  vehicle: { type: 'string', enum: [...vehicleTypes], description: 'car if the rider did not say it' },
};
const object = (properties: object, required: string[] = Object.keys(properties)) => ({ type: 'object', properties, required });

// ------------------------------------------------------------------- Booking

/** Turns the AI's place into a real one, but only if the rider really said it. */
async function whichPlace(text: string, which: 'pickup' | 'dropoff', context: ToolContext): Promise<Place | ToolOutcome> {
  const places = await allPlaces();
  const answer = identifyPlace(text, places);
  if (answer.status === 'not_found') {
    const closest = answer.closest.map((place) => place.name);
    return failed('PLACE_NOT_FOUND', `Carp does not know "${text}". Tell the rider and ask for a known place nearby.`, { details: { closest }, choices: closest });
  }

  if (answer.status === 'found') {
    const { place } = answer;
    const words = context.words.join(' ');
    const names = placesIn(words, places);
    if (names.includes(place.name)) return place;
    // The AI may change a name: "G-11" for G-11/2, or "airport" for Airport Housing Society. The rider's words count.
    const isInName = (one: SearchablePlace) => namesOf(one).some((name) => ` ${name} `.includes(` ${normalize(text)} `));
    const related = new Set([...familyOf(place, places), ...places.filter(isInName)].filter((one) => names.includes(one.name)));
    if (related.size === 1) {
      const [named] = [...related] as [SearchablePlace];
      const isPart = normalize(place.name).startsWith(`${normalize(named.name)} `); // "gulaiz 3" is Gulraiz Phase 3, not all of Gulraiz
      return isPart && isMentioned(place, words, places) ? place : named;
    }
    if (isMentioned(place, context.chat, places)) return place;
  } else {
    const said = theOneSaid(answer.places, context, places);
    if (said) return said;
  }
  const question = askWhichPlace(answer.status === 'found' ? [answer.place] : answer.places, context, places);
  if (question) return question;
  const ask = which === 'pickup' ? phrases.noPickup() : phrases.noDropoff();
  return failed('NOT_SAID', `The rider never said the ${which} "${text}".`, { reply: say(context, ask) });
}

/** The one of these places that the rider has named. The newest message counts most: it may answer "Which Askari do you mean?" */
function theOneSaid(options: Place[], context: ToolContext, places: SearchablePlace[]): Place | undefined {
  for (const words of [newestWords(context), context.words.join(' ')]) {
    const said = options.filter((place) => isMentioned(place, words, places));
    if (said.length === 1) return said[0];
  }
  return undefined;
}

/**
 * A question with buttons, if the rider's words can mean one of these places but are not clear: "bahria town" has
 * many phases, and "cantt" is only a part of Chaklala Cantt. Undefined if the rider said nothing like it.
 */
function askWhichPlace(options: Place[], context: ToolContext, places: SearchablePlace[]): ToolOutcome | undefined {
  const isOption = (place: Place) => options.some((one) => one.id === place.id);
  const text = context.words.join(' ');
  const wordsOfOptions = new Set(places.filter(isOption).flatMap(namesOf).flatMap((name) => name.split(' ')));
  const general = [...new Set(normalize(text).split(' '))].filter((word) => wordsOfOptions.has(word) && !fillers.has(word) && !hasNumber(word));
  for (const said of [...placesIn(text, places), general.join(' ')]) {
    const answer = identifyPlace(said, places);
    const { places: possible, areAll } = answer.status === 'found' ? { places: [answer.place], areAll: false } : answer.status === 'several' ? answer : { places: [], areAll: false };
    if (!possible.some(isOption)) continue;
    const names = possible.map((place) => place.name);
    return failed('SEVERAL_PLACES', `"${said}" can be several places.`, { details: { places: names }, reply: say(context, phrases.whichPlace(said, areAll), names) });
  }
  return undefined;
}

const isOutcome = (value: object): value is ToolOutcome => 'succeeded' in value;

/** The earliest pickup that the rules allow, with a few minutes to spare. "Now" means this. */
const soonest = (now: Date) => new Date(now.getTime() + (rules.booking.minMinutesAhead + 5) * 60_000);

interface Wish {
  pickup: string | Place; // the AI's word for it, or a place that is already booked
  dropoff: string | Place;
  date: string;
  time: string;
  passengers?: number | undefined;
  vehicle?: VehicleType | undefined;
}

/** "The same on friday too" or "and back at 5 pm": the rest is as in the last ride, even if the AI mixes it up. */
function likeLast(last: Ride, wish: Wish, words: string[], places: SearchablePlace[]): Partial<Wish> {
  const text = words.join(' ');
  const goesBack = asksForWayBack(text);
  if (placesIn(text, places).length || !(goesBack || asksForSame(text))) return {};
  if (goesBack && last.status === 'cancelled') return {}; // here "wapas" can also mean "again"
  const [pickup, dropoff] = goesBack ? [last.dropoff, last.pickup] : [last.pickup, last.dropoff];
  const party = onlySaid({ passengers: wish.passengers, vehicle: wish.vehicle }, words, places);
  return { pickup, dropoff, passengers: last.passengers, vehicle: last.vehicleType, ...party };
}

/** Checks everything against the rider's words and saves the ride. [old] is the ride that it replaces. */
async function book(wish: Wish, context: ToolContext, old?: Ride): Promise<ToolOutcome> {
  const places = await allPlaces();
  const text = context.words.join(' ');
  const namesPlaces = placesIn(text, places).length > 0;
  const last = context.lastRideId === null ? null : await findRide(context.lastRideId);
  const { pickup: from, dropoff: to, time, passengers = 1, vehicle = 'car' } = { ...wish, ...(!old && last && likeLast(last, wish, context.words, places)) };

  const pickup = typeof from === 'string' ? await whichPlace(from, 'pickup', context) : from;
  if (isOutcome(pickup)) return pickup;
  const dropoff = typeof to === 'string' ? await whichPlace(to, 'dropoff', context) : to;
  if (isOutcome(dropoff)) return dropoff;
  const chosen = fromIslamabadClock({ date: wish.date, time });
  if (!chosen) return failed('NO_SUCH_DATE', 'This date does not exist.');
  const { distanceKm } = await planTrip({ pickupId: pickup.id, dropoffId: dropoff.id });

  const isSame = (ride: Ride, at: Date) =>
    ride.pickup.id === pickup.id && ride.dropoff.id === dropoff.id && ride.pickupAt.getTime() === at.getTime() && ride.passengers === passengers && ride.vehicleType === vehicle;
  const alreadyBooked = (ride: Ride) => failed('DUPLICATE_RIDE', 'This ride is already booked.', { reply: say(context, phrases.alreadyBooked(ride), [], ride.id) });

  const isSameWay = (ride: Ride) => ride.pickup.id === pickup.id && ride.dropoff.id === dropoff.id;
  if (!old && !asksForAnotherRide(text)) {
    // "Make it 9 am" or "ok see you" is no second ride, even if the AI thinks so.
    const sameWay = (await ridesOf(context.rider, 'upcoming')).filter(isSameWay);
    const aboutLast = namesPlaces ? undefined : sameWay.find((ride) => ride.id === last?.id);
    if (aboutLast && isSame(aboutLast, chosen)) return alreadyBooked(aboutLast);
    if (aboutLast || (asksToChange(text) && sameWay.length)) return changeBooking.run(wish, context);
  }

  // "The same on friday" keeps the time of the ride before. Otherwise an old time never counts.
  const isRepeat = last && asksForSame(text) && (isSameWay(last) || saysSameTime(text));
  const kept = old ?? (isRepeat ? last : null);
  const earlier = kept ? { booked: islamabadClock(kept.pickupAt) } : { lastDay: last && islamabadClock(last.pickupAt).date };
  const said = last && saysSameDay(text) ? [islamabadClock(last.pickupAt).date, ...context.words] : context.words;
  let { date } = wish;
  let check = checkTime(said, { date, time }, context.now, earlier);
  if (!check.ok && check.problem === 'WRONG_DATE' && check.said.length === 1) {
    // AI models are bad at calendars. If the rider's words mean exactly one day, that day counts.
    date = check.said[0]!;
    check = checkTime(said, { date, time }, context.now, earlier);
  }
  if (!check.ok) {
    if (check.problem === 'NO_TIME' && !old && !context.wantsToPost) return showOffers(pickup, dropoff, passengers, context);
    return timeProblem(check, time, distanceKm, context);
  }

  let pickupAt = fromIslamabadClock({ date, time })!;
  if (check.isFromNow && pickupAt < soonest(context.now)) pickupAt = soonest(context.now);
  if (old && isSame(old, pickupAt)) return alreadyBooked(old);

  try {
    if (!old && !context.wantsToPost) {
      checkPickupTime(pickupAt, context.now);
      checkPassengers(vehicle, passengers);
      const same = (await ridesOf(context.rider, 'upcoming')).find((ride) => isSameWay(ride) && ride.pickupAt.getTime() === pickupAt.getTime());
      if (same) return alreadyBooked(same);
      return await showOffers(pickup, dropoff, passengers, context, { pickupAt, vehicleType: vehicle });
    }
    const request = { pickupId: pickup.id, dropoffId: dropoff.id, pickupAt, passengers, vehicleType: vehicle, requestKey: context.requestKey };
    const { ride } = await createRide(context.rider.id, request, 'ai', { now: context.now, replaces: old?.id });
    const driversFree = (await freeDrivers({ vehicleType: vehicle, passengers, pickupAt })).length;
    const phrase = old ? phrases.changed(ride, driversFree) : phrases.booked(ride, driversFree);
    return { succeeded: true, result: { saved: true, ride_id: ride.id }, reply: say(context, phrase, [], ride.id) };
  } catch (error) {
    if (!(error instanceof AppError)) throw error;
    const same = error.code === 'DUPLICATE_RIDE' ? await findRide((error.details as { rideId: number }).rideId) : null;
    if (same) return alreadyBooked(same);
    return failed(error.code, `${error.message} ${old ? 'Nothing was changed, the old ride is still booked.' : 'Nothing is booked.'} Tell the rider and ask.`);
  }
}

const vehicleSaid = (text: string): VehicleType | undefined => (!saysVehicle(text) ? undefined : /\b(?:bikes?|motor\w*)\b/i.test(text) ? 'bike' : 'car');
const maxOffers = 4;

/** Before a ride is posted, the rider sees what drivers already offer nearby. Without any offer, Carp asks if it should post the ride. */
async function showOffers(
  from: Place, to: Place, passengers: number, context: ToolContext, wanted?: { pickupAt: Date; vehicleType: VehicleType },
): Promise<ToolOutcome> {
  const { pickup, dropoff, distanceKm } = await planTrip({ pickupId: from.id, dropoffId: to.id });
  const date = context.words.map((text) => clockIn(text, context.now).date).findLast((day) => day !== undefined);
  const vehicleType = vehicleSaid(context.words.join(' '));
  const offers = (await offersNear({ pickup, dropoff, passengers, vehicleType, ...(wanted ? { pickupAt: wanted.pickupAt } : { date }) })).slice(0, maxOffers);
  const { language } = context;
  if (offers.length) {
    const choices = [...offers.map((offer) => takeButton(offer, language)), postButton(language, true)];
    const nearby = offers.map(({ id, pickupKm, dropoffKm }) => ({ id, pickupKm, dropoffKm }));
    return { succeeded: true, result: { offers: offers.length }, reply: { ...say(context, phrases.offersFound(pickup.name, dropoff.name, offers), choices), offers: nearby } };
  }
  const ask = wanted
    ? phrases.shouldPost({ pickup, dropoff, passengers, ...wanted, estimatedFare: fareFor(wanted.vehicleType, distanceKm) })
    : phrases.shouldPostRoute(pickup.name, dropoff.name);
  return { succeeded: true, result: { offers: 0 }, reply: say(context, ask, [postButton(language, false)]) };
}

const search = z.object({ pickup: details.shape.pickup, dropoff: details.shape.dropoff, passengers: details.shape.passengers.default(1) });

/** The rider knows where to go, but has said no time yet. The AI gets this only as a form, see agent.ts. */
const findRides: Tool = {
  spec: { name: 'find_rides', description: 'Rides that drivers offer near a pickup and a drop-off.', parameters: object({ pickup: rideFields.pickup, dropoff: rideFields.dropoff }) },
  async run(input, context) {
    const { pickup, dropoff, passengers } = search.parse(input);
    const from = await whichPlace(pickup, 'pickup', context);
    if (isOutcome(from)) return from;
    const to = await whichPlace(dropoff, 'dropoff', context);
    if (isOutcome(to)) return to;
    if (context.wantsToPost) return failed('NO_TIME', 'The rider has not said a time.', { reply: say(context, phrases.noTime()) });
    return showOffers(from, to, passengers, context);
  },
};

/** The rider has picked an offered ride. Undefined if it is gone, then the search starts again. */
async function takeChosen(offerId: number, input: unknown, context: ToolContext): Promise<ToolOutcome | undefined> {
  const { passengers } = z.object({ passengers: party.passengers.catch(1) }).parse(input);
  try {
    const ride = await takeOffer(context.rider, offerId, { passengers, requestKey: context.requestKey }, 'ai');
    return { succeeded: true, result: { saved: true, ride_id: ride.id }, reply: say(context, phrases.offerTaken(ride), [], ride.id) };
  } catch (error) {
    if (!(error instanceof AppError)) throw error;
    if (error.code === 'OFFER_GONE') return undefined;
    return failed(error.code, error.message, { reply: { text: error.message, choices: [], rideId: null } });
  }
}

/** What to do when the AI's time does not fit the rider's words. */
function timeProblem(check: Exclude<TimeCheck, { ok: true }>, time: string, km: number, context: ToolContext): ToolOutcome {
  const ask = (phrase: Record<Language, string>, hint: string, choices: string[] = []) => failed(check.problem, hint, { reply: say(context, phrase, choices) });
  switch (check.problem) {
    case 'NO_TIME':
      return ask(phrases.noTime(), 'The rider has not said a time.');
    case 'AM_OR_PM': {
      const { hour, minute } = check;
      return ask(phrases.amOrPm(hour, minute), 'The rider did not say AM or PM.', [clockText(hour % 12, minute), clockText((hour % 12) + 12, minute)]);
    }
    case 'ARRIVAL_TIME':
      return ask(phrases.arrivalTime(Math.ceil((km / 28) * 12) * 5), 'The rider only said when to arrive.'); // 28 km/h, rounded up to 5 minutes
    case 'WHICH_DAY': {
      if (!check.isOver) return ask(phrases.whichDay(), 'The day is not clear.', context.language === 'urdu' ? ['Aaj', 'Kal'] : ['Today', 'Tomorrow']);
      const [hour, minute] = time.split(':').map(Number) as [number, number];
      const said = clockText(hour, minute);
      return ask(phrases.timeIsOver(said), 'This time is over today.', [`${context.language === 'urdu' ? 'Kal' : 'Tomorrow'} ${said}`]);
    }
    case 'WRONG_TIME':
      return failed(check.problem, `The rider said ${check.said}. Use exactly that, or ask.`);
    case 'WRONG_DATE': {
      const days = check.said.length ? check.said.join(' or ') : `today, ${islamabadClock(context.now).date}`;
      return failed(check.problem, `The rider's day is ${days}. Use that.`);
    }
  }
}

const createBooking: Tool = {
  spec: {
    name: 'create_booking',
    description: 'Books a new ride. Only call it when the rider has said the pickup, the drop-off and the time.',
    parameters: object(rideFields),
  },
  run: async (input, context) => book(details.partial({ passengers: true, vehicle: true }).parse(input), context),
};

// ------------------------------------------------------ Changing a booked ride

const changeBooking: Tool = {
  spec: {
    name: 'change_booking',
    description: 'Changes the ride that is already booked, for example "make it 9 am". Only give the details that change.',
    parameters: object(rideFields, []),
  },
  async run(input, context) {
    const given = Object.entries(input ?? {}).filter(([, value]) => value !== null && value !== '');
    const changes = details.partial().parse(Object.fromEntries(given));
    const rides = await ridesOf(context.rider, 'upcoming');
    if (!rides.length) return failed('NO_RIDES', 'The rider has no upcoming ride.', { reply: say(context, phrases.noRides()) });

    const places = await allPlaces();
    const buttonsOf = (ride: Ride) => languages.map((language) => routeText(ride, language));
    const old = rideMeant('change', context.words, { ...context, rides, places, buttonsOf });
    if (!old) {
      const buttons = rides.slice(0, 5).map((ride) => routeText(ride, context.language));
      return failed('WHICH_RIDE', 'It is not clear which ride to change.', { reply: say(context, phrases.whichToChange(saysAll(newestWords(context))), buttons) });
    }
    if (old.status !== 'requested') return failed('ALREADY_ACCEPTED', 'A driver has already accepted this ride.', { reply: say(context, phrases.tooLateToChange()) });

    // Only what the rider says about the new ride, without "the 8 am ride" and the button for it.
    const words = context.words.filter((text) => !rides.flatMap(buttonsOf).includes(text)).map((text) => withoutDescription(text, places));
    const swapped = asksToSwap(words.join(' ')) && { pickup: old.dropoff, dropoff: old.pickup };
    const newDetails = { ...onlySaid(changes, words, places), ...swapped };
    if (!Object.keys(newDetails).length) return failed('NOT_SAID', 'The rider said nothing about these details. Ask what should change, if anything.');
    const { pickup, dropoff, passengers, vehicleType: vehicle } = old;
    return book({ pickup, dropoff, ...islamabadClock(old.pickupAt), passengers, vehicle, ...newDetails }, { ...context, words }, old);
  },
};

/** AI models like to fill in every field. What the rider doesn't mention has to stay as it was. */
function onlySaid(changes: Partial<z.infer<typeof details>>, words: string[], places: SearchablePlace[]) {
  const text = words.join(' ');
  const { pickup, dropoff, date, time, passengers, vehicle } = changes;
  const saysPlace = (name: string) => {
    const answer = identifyPlace(name, places);
    return answer.status !== 'found' || isMentioned(answer.place, text, places);
  };
  const { rest } = takePlaces(text, places); // the 2 of "G-11/2" are no two passengers
  const saysNumber = (number: number) => new RegExp(`\\b${number}\\b`).test(rest);
  return {
    ...(pickup && saysPlace(pickup) && { pickup }),
    ...(dropoff && saysPlace(dropoff) && { dropoff }),
    ...(date && words.some(saysWhen) && { date }),
    ...(time && words.some(saysWhen) && { time }),
    ...(passengers && (saysPeople(text) || saysNumber(passengers)) && { passengers }),
    ...(vehicle && saysVehicle(text) && { vehicle }),
  };
}

// ---------------------------------------------------------------- Cancelling

const cancelBooking: Tool = {
  spec: {
    name: 'cancel_booking',
    description: "Cancels a booked ride. Carp finds out from the rider's words which one.",
    parameters: object({}),
  },
  async run(_input, context) {
    const rides = await ridesOf(context.rider, 'upcoming');
    if (!rides.length) return failed('NO_RIDES', 'The rider has no upcoming ride.', { reply: say(context, phrases.noRides()) });
    const button = (one: Ride) => cancelButton(one, cancelFeeOf(one), context.language);
    const buttonsOf = (one: Ride) => languages.map((language) => cancelButton(one, cancelFeeOf(one), language));
    const ride = rideMeant('cancel', context.words, { ...context, rides, places: await allPlaces(), buttonsOf });
    if (!ride) return failed('WHICH_RIDE', 'It is not clear which ride.', { reply: say(context, phrases.whichToCancel(saysAll(newestWords(context))), rides.slice(0, 5).map(button)) });

    // "Cancel" is enough if it costs nothing. Otherwise the rider has to see the price first.
    const fee = cancelFeeOf(ride);
    const isPressed = buttonsOf(ride).includes(newestWords(context));
    const isSure = isPressed || (fee === 0 && asksToCancel(newestWords(context)));
    if (!isSure) return failed('NOT_SURE', 'The rider has to confirm it.', { reply: say(context, phrases.sureToCancel(ride, fee), [button(ride)]) });

    const cancelled = await cancelRide(context.rider, ride.id);
    return { succeeded: true, result: { cancelled: true, ride_id: ride.id }, reply: say(context, phrases.cancelled(cancelled), [], ride.id) };
  },
};

// ---------------------------------------------------------- Asking for facts

const searchLocation: Tool = {
  spec: {
    name: 'search_location',
    description: 'Finds a place in Islamabad or Rawalpindi. Typos and nicknames are fine.',
    parameters: object({ text: { type: 'string', description: "One place in the rider's own words, for example g11 or comsts" } }),
  },
  async run(input, context) {
    const { text } = z.object({ text: details.shape.pickup }).parse(input);
    const places = await allPlaces();
    const answer = identifyPlace(text, places);
    if (answer.status === 'not_found') {
      const closest = answer.closest.map((place) => place.name);
      return { succeeded: true, result: { not_found: text, closest }, choices: closest };
    }
    const place = answer.status === 'found' ? answer.place : theOneSaid(answer.places, context, places);
    if (place) return { succeeded: true, result: { found: place.name, area: place.area } };
    const { places: several } = answer as Extract<PlaceAnswer, { status: 'several' }>;
    return askWhichPlace(several, context, places) ?? { succeeded: true, result: { several: several.map((one) => one.name) } };
  },
};

const estimateFare: Tool = {
  spec: {
    name: 'estimate_fare',
    description: 'Distance and price between two places. Always use it when the rider asks what a ride costs.',
    parameters: object({ pickup: rideFields.pickup, dropoff: rideFields.dropoff }),
  },
  async run(input, context) {
    const { pickup, dropoff } = details.pick({ pickup: true, dropoff: true }).parse(input);
    const from = await whichPlace(pickup, 'pickup', context);
    if (isOutcome(from)) return from;
    const to = await whichPlace(dropoff, 'dropoff', context);
    if (isOutcome(to)) return to;
    const { distanceKm: km } = await planTrip({ pickupId: from.id, dropoffId: to.id });
    const { car, bike } = faresFor(km);
    const phrase = phrases.price({ from: from.name, to: to.name, km, car, bike });
    return {
      succeeded: true,
      result: { pickup: from.name, dropoff: to.name, km, car: `Rs ${car}`, bike: `Rs ${bike}` },
      reply: context.isPriceAnswer || asksForPrice(newestWords(context)) ? say(context, phrase) : undefined,
    };
  },
};

const findDrivers: Tool = {
  spec: {
    name: 'find_drivers',
    description: 'How many drivers are free at a time. Use it when the rider asks for available drivers.',
    parameters: object({ date: rideFields.date, time: rideFields.time, passengers: rideFields.passengers, vehicle: rideFields.vehicle }, ['date', 'time']),
  },
  async run(input) {
    const { date, time, passengers, vehicle } = details.pick({ date: true, time: true }).extend(party).parse(input);
    const pickupAt = fromIslamabadClock({ date, time });
    if (!pickupAt) return failed('NO_SUCH_DATE', 'This date does not exist.');
    return { succeeded: true, result: { free_drivers: (await freeDrivers({ vehicleType: vehicle, passengers, pickupAt })).length, vehicle } };
  },
};

const listMyBookings: Tool = {
  spec: {
    name: 'list_my_bookings',
    description: "The rider's upcoming rides, with status and driver.",
    parameters: object({}),
  },
  async run(_input, { rider }) {
    const rides = await ridesOf(rider, 'upcoming');
    return { succeeded: true, result: { rides: rides.map((ride) => `${rideText(ride, 'english')}, ${ride.status}`) } };
  },
};

// --------------------------------------------------------------- For the agent

const toolsForAi: Tool[] = [searchLocation, estimateFare, findDrivers, createBooking, changeBooking, cancelBooking, listMyBookings];
const tools: Tool[] = [...toolsForAi, findRides];

export const toolSpecs: ToolSpec[] = toolsForAi.map((tool) => tool.spec);

const bookThisRide = 'book this ride';
const changeThisRide = 'change the booked ride';
const riderWants = (...options: string[]) => ({ rider_wants: { type: 'string', enum: options } });

/**
 * Forms for an AI that only talks instead of using a tool. In most of them it also has to say
 * what the rider wants, so that nothing is booked or changed by mistake.
 */
export const forms = {
  price: estimateFare.spec,
  ride: {
    name: 'ride_form',
    description: 'What the rider wants now, and the ride it is about',
    parameters: object({ ...riderWants(bookThisRide, 'only know the price', 'cancel a ride', 'no ride', 'something else'), ...rideFields }),
  },
  search: {
    name: 'search_form',
    description: 'What the rider wants now, and between which places',
    parameters: object({ ...riderWants(bookThisRide, 'only know the price', changeThisRide, 'no ride', 'something else'), pickup: rideFields.pickup, dropoff: rideFields.dropoff, passengers: rideFields.passengers }),
  },
  change: {
    name: 'change_form',
    description: 'What the rider wants now. To change the booked ride: only the details that change',
    parameters: object({ ...riderWants(changeThisRide, 'book a second ride', 'nothing', 'something else'), ...rideFields }, ['rider_wants']),
  },
} satisfies Record<string, ToolSpec>;

/** The tool calls that filled-in forms lead to. None if the rider wants something else. */
export function callsFrom(filled: ToolCall[]): ToolCall[] {
  return filled.flatMap((call) => {
    if (call.name === forms.price.name) return [call];
    const wants = (call.input as { rider_wants?: unknown } | null)?.rider_wants;
    if (call.name === forms.search.name) return wants === bookThisRide ? [{ name: findRides.spec.name, input: call.input }] : []; // it has no time, so nothing can be booked yet
    const tool = wants === bookThisRide ? createBooking : wants === changeThisRide ? changeBooking : null;
    return tool ? [{ name: tool.spec.name, input: call.input }] : [];
  });
}

/** Runs a tool that the AI asked for. Wrong input leads to a hint for the AI, never to a crash. */
export async function runTool(name: string, input: unknown, context: ToolContext): Promise<ToolOutcome> {
  const tool = tools.find((other) => other.spec.name === name);
  if (!tool) return failed('NO_SUCH_TOOL', `There is no tool "${name}".`);
  try {
    if (context.chosenOffer === null) return await tool.run(input ?? {}, context);
    const taken = await takeChosen(context.chosenOffer, input ?? {}, context);
    if (taken) return taken;
    const outcome = await tool.run(input ?? {}, { ...context, chosenOffer: null });
    const { reply } = outcome;
    return reply ? { ...outcome, reply: { ...reply, text: phrases.offerGone()[context.language] + reply.text } } : outcome;
  } catch (error) {
    if (error instanceof z.ZodError) {
      const { path, message } = error.issues[0]!;
      return failed('INVALID_INPUT', `${path.join('.')}: ${message}`);
    }
    if (error instanceof AppError) return failed(error.code, error.message);
    throw error;
  }
}

/** The time now and the coming days, because AI models are bad at calendars. */
export function calendarFor(now: Date): string {
  const { date, time } = islamabadClock(now);
  const [hour, minute] = time.split(':').map(Number) as [number, number];
  const names = ['today / aaj = ', 'tomorrow / kal = ', 'day after tomorrow / parson = '];
  const days = Array.from({ length: 8 }, (_, index) => {
    const day = new Date(Date.parse(date) + index * 86_400_000);
    const weekday = day.toLocaleDateString('en-US', { timeZone: 'UTC', weekday: 'long' });
    return `${names[index] ?? ''}${weekday} = ${day.toISOString().slice(0, 10)}`;
  });
  const soon = islamabadClock(soonest(now));
  return `It is now ${clockText(hour, minute)} (${time}) in Islamabad.\n${days.join('\n')}\n"now" / "abhi" means ${soon.date} ${soon.time}.`;
}
