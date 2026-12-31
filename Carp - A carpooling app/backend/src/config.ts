// All settings in one place. Ports and passwords come from backend/.env,
// fares and limits from backend/config/business-rules.json.

import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { z } from 'zod';

export const backendDir = join(import.meta.dirname, '..');

// Values that are already set (for example by a test) win over the file.
const envFile = join(backendDir, '.env');
if (existsSync(envFile)) process.loadEnvFile(envFile);

export const env = z
  .object({
    PORT: z.coerce.number().int().positive().default(3000),
    ADMIN_EMAIL: z.email().toLowerCase().default('admin@example.com'),
    ADMIN_PASSWORD: z.string().default(''),
    AI_PROVIDER: z.enum(['ollama', 'off'], 'AI_PROVIDER in backend/.env must be ollama or off.').default('ollama'),
    AI_MODEL: z.string().min(1).default('qwen3.5:9b'),
    OLLAMA_URL: z.url().default('http://127.0.0.1:11434'),
    MAIL_USER: z.string().trim().default(''),
    MAIL_PASSWORD: z.string().trim().default(''),
    MAIL_HOST: z.string().trim().min(1).default('smtp.gmail.com'),
    MAIL_PORT: z.coerce.number().int().positive().default(465),
    PGPASSWORD: z.string().min(1, 'The database password is missing in backend/.env. Run start.cmd, it fills it in.'),
  })
  .parse(process.env);

const rupees = z.number().int().min(0);
const percent = z.number().min(0).max(100);
const vehicleRules = z.object({ baseFare: rupees, farePerKm: rupees, maxPassengers: z.number().int().min(1) });

export const rules = z
  .object({
    vehicles: z.object({ car: vehicleRules, bike: vehicleRules }),
    commissionPercent: percent,
    cancellation: z.object({ feePercentAfterAccept: percent }),
    booking: z.object({
      minMinutesAhead: z.number().min(0),
      maxDaysAhead: z.number().min(1),
      cancelUnacceptedAfterMinutes: z.number().min(0),
      roadFactor: z.number().min(1),
    }),
    drivers: z.object({ minMinutesBetweenRides: z.number().min(0) }),
    nearbyRides: z.object({ maxDistanceKm: z.number().min(0), maxMinutesApart: z.number().min(0) }),
    // Whole numbers only, because live-map.ts writes them straight into the SQL.
    liveMap: z.object({
      minutesBeforePickup: z.number().int().min(0),
      endHoursAfterPickup: z.number().int().min(1),
      forgetAfterMinutes: z.number().int().min(1),
    }),
    signup: z.object({ onlyEmailDomain: z.string().toLowerCase() }),
  })
  .parse(JSON.parse(readFileSync(join(backendDir, 'config', 'business-rules.json'), 'utf8')));

/** How a service on the internet is doing (emails, notifications). Without settings it is "off". */
export type ServiceState = 'off' | 'checking' | 'ready' | 'failed';

export type VehicleType = keyof typeof rules.vehicles;
export const vehicleTypes = ['car', 'bike'] as const satisfies VehicleType[];
