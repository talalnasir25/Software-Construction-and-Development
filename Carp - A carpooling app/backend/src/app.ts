// Puts the backend together: security headers, addresses (routes) and error handling.

import express from 'express';
import { rateLimit } from 'express-rate-limit';
import helmet from 'helmet';
import { adminRoutes } from './admin/routes.ts';
import { isAiReady } from './ai/keep-ready.ts';
import { aiRoutes } from './ai/routes.ts';
import { authRoutes } from './auth/routes.ts';
import { rules } from './config.ts';
import { connectRoutes } from './connect.ts';
import { query } from './db.ts';
import { demoLogins } from './demo/accounts.ts';
import { driverRoutes } from './driver/routes.ts';
import { AppError, errorHandler, notFound } from './errors.ts';
import { locationRoutes } from './locations/routes.ts';
import { mailState } from './mail.ts';
import { pushSettings, pushState } from './notify/firebase.ts';
import { offerRoutes } from './offers/routes.ts';
import { rideRoutes } from './rides/routes.ts';
import { userRoutes } from './users/routes.ts';

// Stops someone from flooding this PC. High, because all phones in one Wi-Fi share an address.
const generalLimit = rateLimit({
  windowMs: 60_000,
  limit: 1200,
  legacyHeaders: false,
  handler: () => {
    throw new AppError(429, 'TOO_MANY_REQUESTS', 'Too many requests. Please wait a minute.');
  },
});

export function createApp() {
  const app = express();
  // The internet tunnel runs on this PC and passes on the phone's real address.
  app.set('trust proxy', 'loopback');
  app.use(helmet());
  app.use(generalLimit);
  app.use(express.json({ limit: '20kb' }));

  app.get('/health', async (_req, res) => {
    const [row] = await query<{ places: number }>('SELECT count(*) AS places FROM locations');
    res.json({ app: 'carp', ok: true, places: row!.places, chat: isAiReady(), mail: mailState(), notifications: pushState() });
  });

  // Prices and limits that the app shows. The backend checks them again for every booking.
  app.get('/config', async (_req, res) => {
    const { vehicles, booking, cancellation } = rules;
    res.json({ vehicles, booking, cancellation, demoLogins: await demoLogins(), firebase: pushSettings() });
  });

  app.use(connectRoutes, authRoutes, userRoutes, locationRoutes, rideRoutes, offerRoutes, driverRoutes, aiRoutes, adminRoutes);

  app.use(notFound);
  app.use(errorHandler);
  return app;
}
