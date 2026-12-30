// Made-up people for the demo. First and last names are mixed freely, the emails use
// example.com (a domain nobody can own), and phones and number plates are clearly fake.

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

/** Ready-made logins for the login screen. Empty when the demo data is not loaded. */
export async function demoLogins() {
  const emails = shownOnLoginScreen.map((login) => login.email);
  const found = await query<{ email: string }>('SELECT email FROM users WHERE email = ANY($1) AND is_active', [emails]);
  return shownOnLoginScreen
    .filter((login) => found.some((user) => user.email === login.email))
    .map((login) => ({ ...login, password: demoPassword }));
}
