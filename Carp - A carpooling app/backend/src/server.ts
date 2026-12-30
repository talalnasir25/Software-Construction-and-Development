// Starts the backend: updates the database tables, loads the places, then listens for the app.

import { createApp } from './app.ts';
import { env } from './config.ts';
import { loadPlaces } from './locations/load-places.ts';
import { migrate } from './migrate.ts';

const newFiles = await migrate();
if (newFiles.length) console.log('Database updated:', newFiles.join(', '));
await loadPlaces();

const server = createApp().listen(env.PORT);
server.on('listening', () => console.log(new Date().toISOString(), `Backend is running on port ${env.PORT}.`));
server.on('error', (error) => {
  console.error('The backend could not start:', error.message);
  process.exit(1);
});
