// Tells people about their rides, also when Carp is closed on their phone. Everything here runs in
// the background after the change is saved: a ride never waits for a notification or fails because of it.

import { routeText } from '../ai/phrases.ts';
import { query } from '../db.ts';
import { freeDrivers } from '../driver/free-drivers.ts';
import type { Ride } from '../rides/rides.ts';
import { pushSettings, sendPush, type PushMessage } from './firebase.ts';

const running = new Set<Promise<void>>();

function inBackground(work: () => Promise<void>): void {
  if (!pushSettings()) return; // notifications are off
  const job = work()
    .catch((error: Error) => console.error(new Date().toISOString(), 'A notification failed:', error.message))
    .finally(() => running.delete(job));
  running.add(job);
}

/** Only for the tests: waits until everything is sent. */
export const allSent = () => Promise.all(running);

async function send(userIds: number[], message: PushMessage): Promise<void> {
  const phones = await query<{ pushId: string }>(
    'SELECT push_id AS "pushId" FROM sessions WHERE user_id = ANY($1) AND push_id IS NOT NULL AND expires_at > now()',
    [userIds],
  );
  const results = await Promise.allSettled(
    phones.map(async ({ pushId }) => {
      if ((await sendPush(pushId, message)) === 'gone') await query('UPDATE sessions SET push_id = NULL WHERE push_id = $1', [pushId]);
    }),
  );
  const failed = results.find((result) => result.status === 'rejected');
  if (failed) throw failed.reason;
}

const route = (ride: Ride) => routeText(ride, 'english');
const rupees = (amount: number) => `Rs ${amount.toLocaleString('en-US')}`;

/** About one ride. A tap opens it. */
const about = (ride: Ride, title: string, body: string): PushMessage => ({
  title, body, tag: `ride-${ride.id}`, data: { open: 'ride', ride: String(ride.id) }, minutesValid: 12 * 60,
});

const tellRider = (ride: Ride, title: string, body: string) => inBackground(() => send([ride.rider.id], about(ride, title, body)));

export const notify = {
  /** Every free driver whose vehicle fits. A tap opens the list of requests, because another driver may be faster. */
  newRequest: (ride: Ride) =>
    inBackground(async () => {
      const drivers = await freeDrivers(ride);
      const message = about(ride, `New request, ${rupees(ride.estimatedFare)}`, `${route(ride)}.`);
      await send(drivers, { ...message, data: { open: 'requests' }, minutesValid: 60 });
    }),
  accepted: (ride: Ride) => {
    const { name, vehicle } = ride.driver!;
    tellRider(ride, `${name} takes your ride`, `${route(ride)}. Look for a ${vehicle.color.toLowerCase()} ${vehicle.model}, ${vehicle.plate}.`);
  },
  offerTaken: (ride: Ride) => {
    const people = `${ride.passengers} passenger${ride.passengers === 1 ? '' : 's'}`;
    inBackground(() => send([ride.driver!.id], about(ride, `${ride.rider.name} takes the ride you offered`, `${route(ride)}, ${people}.`)));
  },
  driverLeft: (ride: Ride) => tellRider(ride, 'Your driver had to cancel', `Other drivers can see your request again: ${route(ride)}.`),
  driverCancelled: (ride: Ride) => tellRider(ride, 'Your driver cancelled the ride', `${route(ride)}. You can book a new one.`),
  noDriver: (ride: Ride) => tellRider(ride, 'No driver found', `Nobody accepted your ride in time: ${route(ride)}.`),
  started: (ride: Ride) => tellRider(ride, 'Your ride has started', `${ride.pickup.name} to ${ride.dropoff.name}. Have a good trip!`),
  completed: (ride: Ride) =>
    tellRider(ride, 'You have arrived', `Please pay ${rupees(ride.finalFare!)} in cash. How was the ride with ${ride.driver!.name}? Tap to rate it.`),
  riderCancelled: (ride: Ride) =>
    inBackground(() => send([ride.driver!.id], about(ride, `${ride.rider.name} cancelled the ride`, `${route(ride)}. You are free at that time again.`))),
};
