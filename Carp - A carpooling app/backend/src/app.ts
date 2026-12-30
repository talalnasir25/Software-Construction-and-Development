// Puts the backend together: security headers, addresses (routes) and error handling.

import express from 'express';
import helmet from 'helmet';
import { authRoutes } from './auth/routes.ts';
import { rules } from './config.ts';
import { query } from './db.ts';
import { driverRoutes } from './driver/routes.ts';
import { errorHandler, notFound } from './errors.ts';
import { locationRoutes } from './locations/routes.ts';
import { rideRoutes } from './rides/routes.ts';
import { userRoutes } from './users/routes.ts';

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

  // Prices and limits that the app shows. The backend checks them again for every booking.
  app.get('/config', (_req, res) => {
    const { vehicles, booking, cancellation } = rules;
    res.json({ vehicles, booking, cancellation });
  });

  app.use(authRoutes, userRoutes, locationRoutes, rideRoutes, driverRoutes);

  app.use(notFound);
  app.use(errorHandler);
  return app;
}
