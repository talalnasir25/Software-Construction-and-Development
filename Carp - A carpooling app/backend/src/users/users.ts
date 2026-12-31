// Accounts: riders, drivers (with a vehicle) and the admin.

import { z } from 'zod';
import { rules, vehicleTypes, type VehicleType } from '../config.ts';
import { inTransaction, isDuplicate, query, type Db } from '../db.ts';
import { AppError } from '../errors.ts';

export type Role = 'rider' | 'driver' | 'admin';

export interface Vehicle {
  type: VehicleType;
  model: string;
  color: string;
  plate: string;
  seats: number;
}

/** The stars that someone got from the people they rode with. */
export interface Rating {
  average: number;
  count: number;
}

export interface User {
  id: number;
  name: string;
  email: string;
  phone: string;
  role: Role;
  createdAt: Date;
  rating: Rating | null; // null: nobody has rated this person yet
  isOnline: boolean | null; // only for drivers
  vehicle: Vehicle | null; // only for drivers
}

// ------------------------------------------------------------ What we accept

const text = (label: string, min: number, max: number) =>
  z
    .string(`Please enter ${label}.`)
    .trim()
    .min(min, `Please enter ${label}.`)
    .max(max, `Please use at most ${max} characters for ${label}.`);

/** "+92 300 1234567" and "03001234567" both become "0300-1234567". */
const phone = z
  .string('Please enter your phone number.')
  .transform((value) => value.replace(/[\s-]/g, '').replace(/^(\+|00)?92/, '0'))
  .refine((value) => /^03\d{9}$/.test(value), 'Please enter a mobile number like 0300-1234567.')
  .transform((value) => `${value.slice(0, 4)}-${value.slice(4)}`);

export const profileInput = z.object({ name: text('your full name', 2, 60), phone });

export const vehicleInput = z
  .object({
    type: z.enum(vehicleTypes, 'Please choose car or bike.'),
    model: text('the vehicle model', 2, 40),
    color: text('the vehicle colour', 2, 30),
    plate: z
      .string('Please enter the number plate.')
      .transform((value) => value.trim().toUpperCase().replace(/\s+/g, '-'))
      .refine((value) => /^[A-Z]{2,4}-?\d{1,4}(-\d{1,4})?$/.test(value), 'Please enter a plate like LEA-1234 or ICT-21-555.'),
    seats: z.number('Please choose the number of seats.').int().min(1, 'At least 1 seat is needed.'),
  })
  .refine((vehicle) => vehicle.seats <= rules.vehicles[vehicle.type].maxPassengers, 'This vehicle cannot have that many seats.');

export const emailInput = z
  .string('Please enter your email.')
  .trim()
  .toLowerCase()
  .max(120, 'This email is too long.')
  .pipe(z.email('Please enter a valid email.'));

export const newPassword = z
  .string('Please choose a password.')
  .min(8, 'The password needs at least 8 characters.')
  .max(100, 'The password can have at most 100 characters.');

const domain = rules.signup.onlyEmailDomain;

export const signupInput = profileInput.extend({
  email: emailInput.refine((email) => !domain || email.endsWith(`@${domain}`), `Please use your @${domain} email.`),
  password: newPassword,
  role: z.enum(['rider', 'driver'], 'Please choose rider or driver.'), // nobody can sign up as admin
  vehicle: vehicleInput.optional(),
});

// ------------------------------------------------------------------ Database

/** SQL for the rating of a user, for example ratingOf('u.id'). */
export const ratingOf = (userId: string): string =>
  `(SELECT json_build_object('average', average, 'count', count) FROM user_ratings WHERE user_id = ${userId})`;

export const selectUser = `
  SELECT u.id, u.full_name AS name, u.email, u.phone, u.role, u.created_at AS "createdAt", ${ratingOf('u.id')} AS rating,
         p.is_online AS "isOnline",
         CASE WHEN v.id IS NOT NULL THEN json_build_object(
           'type', v.type, 'model', v.model, 'color', v.color, 'plate', v.plate, 'seats', v.seats
         ) END AS vehicle
  FROM users u
  LEFT JOIN driver_profiles p ON p.user_id = u.id
  LEFT JOIN vehicles v ON v.driver_id = u.id AND v.is_current`;

export async function findUser(id: number, db?: Db): Promise<User | null> {
  const [user] = await query<User>(`${selectUser} WHERE u.id = $1 AND u.is_active`, [id], db);
  return user ?? null;
}

export async function findLogin(email: string): Promise<{ id: number; passwordHash: string } | null> {
  const [login] = await query<{ id: number; passwordHash: string }>(
    'SELECT id, password_hash AS "passwordHash" FROM users WHERE email = $1 AND is_active',
    [email.trim().toLowerCase()],
  );
  return login ?? null;
}

interface NewUser {
  name: string;
  email: string;
  phone: string;
  role: Role;
  passwordHash: string;
  vehicle?: Vehicle;
}

export async function createUser(user: NewUser): Promise<number> {
  if (user.role === 'driver' && !user.vehicle) {
    throw new AppError(400, 'INVALID_INPUT', 'A driver needs a vehicle.');
  }
  try {
    return await inTransaction(async (db) => {
      const [row] = await query<{ id: number }>(
        'INSERT INTO users (full_name, email, phone, password_hash, role) VALUES ($1, $2, $3, $4, $5) RETURNING id',
        [user.name, user.email, user.phone, user.passwordHash, user.role],
        db,
      );
      if (user.role === 'driver') {
        await query('INSERT INTO driver_profiles (user_id) VALUES ($1)', [row!.id], db);
        await saveVehicle(row!.id, user.vehicle!, db);
      }
      return row!.id;
    });
  } catch (error) {
    if (isDuplicate(error, 'users_email_unique')) {
      throw new AppError(409, 'EMAIL_TAKEN', 'This email already has an account. Please log in.');
    }
    throw plateTaken(error);
  }
}

export async function updateProfile(id: number, profile: z.infer<typeof profileInput>): Promise<void> {
  await query('UPDATE users SET full_name = $2, phone = $3 WHERE id = $1', [id, profile.name, profile.phone]);
}

export async function updateVehicle(driverId: number, vehicle: Vehicle): Promise<void> {
  await inTransaction(async (db) => {
    // Locks this driver like acceptRide does, so no ride is accepted with the old vehicle at the same moment.
    await query('SELECT 1 FROM driver_profiles WHERE user_id = $1 FOR UPDATE', [driverId], db);
    const [active] = await query("SELECT 1 FROM rides WHERE driver_id = $1 AND status IN ('accepted', 'started') LIMIT 1", [driverId], db);
    if (active) throw new AppError(409, 'VEHICLE_IN_USE', 'You can change your vehicle when your accepted rides are done.');
    await saveVehicle(driverId, vehicle, db);
  }).catch((error) => {
    throw plateTaken(error);
  });
}

/** Adds a new row and keeps the old one, because old rides point to it. */
async function saveVehicle(driverId: number, { type, model, color, plate, seats }: Vehicle, db: Db): Promise<void> {
  await query('UPDATE vehicles SET is_current = false WHERE driver_id = $1 AND is_current', [driverId], db);
  await query('INSERT INTO vehicles (driver_id, type, model, color, plate, seats) VALUES ($1, $2, $3, $4, $5, $6)', [driverId, type, model, color, plate, seats], db);
}

function plateTaken(error: unknown): unknown {
  return isDuplicate(error, 'vehicles_plate_unique')
    ? new AppError(409, 'PLATE_TAKEN', 'This number plate is already registered.')
    : error;
}
