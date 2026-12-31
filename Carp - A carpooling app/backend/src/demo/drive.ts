// Moves a demo driver along the route, as if a phone was driving there. For showing the live map with one phone.
//
//   npm run demo:drive                         Kashif Gill, 90 seconds
//   npm run demo:drive -- naveed.lodhi 60      another demo driver, 60 seconds
//
// It uses the backend like the app does. Accepted ride: drives to the pickup. Started ride: drives to the drop-off.

import { env } from '../config.ts';
import { straightKm } from '../fares/fares.ts';
import type { Position } from '../rides/live-map.ts';
import { demoPassword } from './accounts.ts';

const [name = 'kashif.gill', secondsText = '90'] = process.argv.slice(2);
const seconds = Math.max(3, Number(secondsText) || 90);
const stepSeconds = 3;
let token = '';

async function send(method: string, path: string, body?: object): Promise<any> {
  const response = await fetch(`http://127.0.0.1:${env.PORT}${path}`, {
    method,
    headers: { 'Content-Type': 'application/json', ...(token && { Authorization: `Bearer ${token}` }) },
    body: body && JSON.stringify(body),
  }).catch(() => {
    throw new Error('Carp is not running. Run start.cmd first.');
  });
  const answer = (await response.json()) as any;
  if (!response.ok) throw new Error(answer.error.message);
  return answer;
}

/** A bit beside the straight line, so it looks like a road. It starts and ends exactly at the two points. */
function pointOn(from: Position, to: Position, part: number): Position {
  const side = Math.sin(part * Math.PI * 2) * 0.06;
  const north = to.latitude - from.latitude;
  const east = to.longitude - from.longitude;
  return { latitude: from.latitude + north * part - east * side, longitude: from.longitude + east * part + north * side };
}

async function drive(): Promise<string> {
  token = (await send('POST', '/auth/login', { email: `${name}@example.com`, password: demoPassword })).token;
  const { rides } = await send('GET', '/rides?list=upcoming');
  rides.sort((ride: { status: string }) => (ride.status === 'started' ? -1 : 1)); // the current ride first
  for (const { id } of rides) {
    const { ride, map } = await send('GET', `/rides/${id}`);
    if (!map.isLive) continue;
    const toPickup = ride.status === 'accepted';
    const to: Position = toPickup ? map.pickup : map.dropoff;
    const from: Position = toPickup ? { latitude: to.latitude + 0.02, longitude: to.longitude + 0.015 } : map.pickup;
    console.log(`${ride.driver.name} drives to ${toPickup ? `the pickup, ${ride.pickup.name}` : ride.dropoff.name}. Open the ride in the app and watch the map.`);
    const steps = Math.ceil(seconds / stepSeconds);
    for (let step = 0; step <= steps; step += 1) {
      const here = pointOn(from, to, step / steps);
      const { live } = await send('PUT', '/driver/position', here);
      if (!live) return 'The ride is over.';
      console.log(`${straightKm(here, to).toFixed(1)} km to go`);
      if (step < steps) await new Promise((resolve) => setTimeout(resolve, stepSeconds * 1000));
    }
    return toPickup ? 'Arrived. Start the ride in the app, then run this again.' : 'Arrived. Complete the ride in the app.';
  }
  throw new Error('This driver has no live ride. Book a ride for within the next hour and accept it as this driver.');
}

try {
  console.log(await drive());
} catch (error) {
  console.error((error as Error).message);
  process.exitCode = 1;
} finally {
  if (token) await send('POST', '/auth/logout').catch(() => {});
}
