// Made-up people for the demo. First and last names are mixed freely, the emails use
// example.com (a domain nobody can own), and phones and number plates are clearly fake.

import { isCorrectPassword } from '../auth/passwords.ts';
import { query } from '../db.ts';
import type { Vehicle } from '../users/users.ts';

export const demoPassword = 'demo1234';

export const demoRiders = [
  'Ayesha Tariq', 'Hamza Rauf', 'Zainab Qureshi', 'Saad Mirza', 'Hira Javed',
  'Danish Iqbal', 'Mahnoor Sheikh', 'Usama Bhatti', 'Iqra Nadeem', 'Fahad Kiyani',
  'Sana Waheed', 'Taha Rizwan', 'Laiba Akhtar', 'Omer Farid', 'Maryam Siddiqui',
  'Junaid Awan', 'Nimra Yousaf', 'Haris Mughal', 'Areeba Latif', 'Shayan Butt',
  'Komal Zafar', 'Waleed Anjum', 'Rabia Hanif', 'Talha Sohail', 'Eman Rashid',
];

export const demoDrivers: { name: string; vehicle: Vehicle; isOnline: boolean }[] = [
  { name: 'Kashif Gill', isOnline: true, vehicle: { type: 'car', model: 'Suzuki Alto', color: 'White', plate: 'ISB-1001', seats: 4 } },
  { name: 'Naveed Lodhi', isOnline: true, vehicle: { type: 'bike', model: 'Honda CD 70', color: 'Red', plate: 'ISB-1002', seats: 1 } },
  { name: 'Rizwan Satti', isOnline: true, vehicle: { type: 'car', model: 'Toyota Corolla', color: 'Silver', plate: 'ISB-1003', seats: 4 } },
  { name: 'Asif Gondal', isOnline: true, vehicle: { type: 'car', model: 'Suzuki Cultus', color: 'Grey', plate: 'ISB-1004', seats: 4 } },
  { name: 'Imtiaz Raja', isOnline: true, vehicle: { type: 'car', model: 'Honda City', color: 'Black', plate: 'ISB-1005', seats: 4 } },
  { name: 'Zubair Khattak', isOnline: true, vehicle: { type: 'bike', model: 'Yamaha YBR 125', color: 'Black', plate: 'ISB-1006', seats: 1 } },
  { name: 'Waqas Haider', isOnline: true, vehicle: { type: 'car', model: 'Suzuki Wagon R', color: 'Blue', plate: 'ISB-1007', seats: 4 } },
  { name: 'Faisal Janjua', isOnline: false, vehicle: { type: 'car', model: 'KIA Picanto', color: 'White', plate: 'ISB-1008', seats: 3 } },
  { name: 'Adeel Minhas', isOnline: true, vehicle: { type: 'bike', model: 'Honda CG 125', color: 'Black', plate: 'ISB-1009', seats: 1 } },
  { name: 'Sajid Kayani', isOnline: false, vehicle: { type: 'car', model: 'Toyota Yaris', color: 'White', plate: 'ISB-1010', seats: 4 } },
];

export const demoEmail = (name: string) => `${name.toLowerCase().replaceAll(' ', '.')}@example.com`;

const shownOnLoginScreen = [
  { label: 'Rider Ayesha', email: demoEmail('Ayesha Tariq') },
  { label: 'Rider Hamza', email: demoEmail('Hamza Rauf') },
  { label: 'Driver Kashif (car)', email: demoEmail('Kashif Gill') },
  { label: 'Driver Naveed (bike)', email: demoEmail('Naveed Lodhi') },
];

const checked = new Map<string, Promise<boolean>>(); // checking a password is slow on purpose, and most demo accounts share one hash

function hasDemoPassword(passwordHash: string): Promise<boolean> {
  const result = checked.get(passwordHash) ?? isCorrectPassword(demoPassword, passwordHash);
  checked.set(passwordHash, result);
  return result;
}

/** Those of [emails] that still have the public password. */
async function openAccounts(emails: string[]): Promise<Set<string>> {
  const users = await query<{ email: string; passwordHash: string }>(
    `SELECT email, password_hash AS "passwordHash" FROM users WHERE email = ANY($1) AND is_active AND role <> 'admin'`,
    [emails],
  );
  const open = await Promise.all(users.map((user) => hasDemoPassword(user.passwordHash)));
  return new Set(users.filter((_, index) => open[index]).map((user) => user.email));
}

/** Ready-made logins for the login screen. Empty when the demo data is not loaded. */
export async function demoLogins() {
  const open = await openAccounts(shownOnLoginScreen.map((login) => login.email));
  return shownOnLoginScreen.filter((login) => open.has(login.email)).map((login) => ({ ...login, password: demoPassword }));
}

const demoEmails = new Set([...demoRiders, ...demoDrivers.map((driver) => driver.name)].map(demoEmail));

/** Someone from the demo data whose password is still the public one. So nothing about this account is secret. */
export const isDemoAccount = async (email: string): Promise<boolean> => demoEmails.has(email) && (await openAccounts([email])).has(email);
