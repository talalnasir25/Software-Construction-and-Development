// Puts the backend together: security headers, addresses (routes) and error handling.

import express from 'express';
import helmet from 'helmet';
import { query } from './db.ts';
import { errorHandler, notFound } from './errors.ts';

export function createApp() {
  const app = express();
  // The internet tunnel runs on this PC and passes on the phone's real address.
  app.set('trust proxy', 'loopback');
  app.use(helmet());
  app.use(express.json({ limit: '20kb' }));

  app.get('/health', async (_req, res) => {
    const [row] = await query<{ places: number }>('SELECT count(*) AS places FROM locations');
    res.json({ app: 'carp', ok: true, places: row!.places });
  });

  app.use(notFound);
  app.use(errorHandler);
  return app;
}
