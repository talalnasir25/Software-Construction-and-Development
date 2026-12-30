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
    signup: z.object({ onlyEmailDomain: z.string().toLowerCase() }),
  })
  .parse(JSON.parse(readFileSync(join(backendDir, 'config', 'business-rules.json'), 'utf8')));

export type VehicleType = keyof typeof rules.vehicles;
export const vehicleTypes = ['car', 'bike'] as const satisfies VehicleType[];
