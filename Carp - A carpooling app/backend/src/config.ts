// All settings in one place. Ports and passwords come from backend/.env.

import { existsSync } from 'node:fs';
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
