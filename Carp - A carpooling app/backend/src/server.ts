// Starts the backend: updates the database tables, loads the places, then listens for the app.

import { keepAiReady } from './ai/keep-ready.ts';
import { createApp } from './app.ts';
import { env } from './config.ts';
import { loadPlaces } from './locations/load-places.ts';
import { migrate } from './migrate.ts';
import { cancelExpiredRides } from './rides/status.ts';
import { setUpAdmin } from './users/admin.ts';

const newFiles = await migrate();
if (newFiles.length) console.log('Database updated:', newFiles.join(', '));
await loadPlaces();
await setUpAdmin();
await cancelExpiredRides();
setInterval(() => cancelExpiredRides().catch((error) => console.error('Cancelling old requests failed:', error.message)), 60_000);

const server = createApp().listen(env.PORT);
server.on('listening', () => console.log(new Date().toISOString(), `Backend is running on port ${env.PORT}.`));
server.on('error', (error) => {
  console.error('The backend could not start:', error.message);
  process.exit(1);
});

if (env.AI_PROVIDER !== 'off') void keepAiReady();
