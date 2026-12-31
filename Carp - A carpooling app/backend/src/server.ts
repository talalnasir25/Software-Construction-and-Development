// Starts the backend: updates the database tables, loads the places, then listens for the app.

import { join } from 'node:path';
import { keepAiReady } from './ai/keep-ready.ts';
import { createApp } from './app.ts';
import { backendDir, env } from './config.ts';
import { loadPlaces } from './locations/load-places.ts';
import { checkMail } from './mail.ts';
import { migrate } from './migrate.ts';
import { startPush } from './notify/firebase.ts';
import { forgetOldPositions } from './rides/live-map.ts';
import { cancelExpiredRides } from './rides/status.ts';
import { setUpAdmin } from './users/admin.ts';

const newFiles = await migrate();
if (newFiles.length) console.log('Database updated:', newFiles.join(', '));
await loadPlaces();
await setUpAdmin();
await cancelExpiredRides();
setInterval(() => cancelExpiredRides().catch((error) => console.error('Cancelling old requests failed:', error.message)), 60_000);
setInterval(() => forgetOldPositions().catch((error) => console.error('Deleting old positions failed:', error.message)), 60_000);

const server = createApp().listen(env.PORT);
server.on('listening', () => console.log(new Date().toISOString(), `Backend is running on port ${env.PORT}.`));
server.on('error', (error) => {
  console.error('The backend could not start:', error.message);
  process.exit(1);
});

if (env.AI_PROVIDER !== 'off') void keepAiReady();
void checkMail();
void startPush(join(backendDir, 'firebase'));
