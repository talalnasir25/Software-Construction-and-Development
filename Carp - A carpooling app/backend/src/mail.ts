// Sends emails through the account in backend/.env (MAIL_USER and MAIL_PASSWORD), for example Gmail.
// Without these two settings, Carp simply can't send emails.

import nodemailer from 'nodemailer';
import { env, type ServiceState } from './config.ts';

export interface Email {
  to: string;
  subject: string;
  text: string;
}

type Mailer = (email: Email) => Promise<unknown>;

const { MAIL_USER: user, MAIL_PASSWORD: password, MAIL_HOST: host, MAIL_PORT: port } = env;

const transport =
  user && password
    ? nodemailer.createTransport({
        host,
        port,
        secure: port === 465,
        requireTLS: true, // never send the password over an open connection
        auth: { user, pass: password.replaceAll(' ', '') }, // Google shows app passwords in groups of four letters
        connectionTimeout: 15_000,
      })
    : null;

let mailer: Mailer | null = transport && ((email) => transport.sendMail({ from: { name: 'Carp', address: user }, ...email }));
let state: ServiceState = 'off';

const failed = (error: Error) => {
  state = 'failed';
  console.error(new Date().toISOString(), 'Emails do not work:', error.message);
};

/** Asks the mail server if it accepts our settings. start.cmd shows the result. */
export async function checkMail(): Promise<void> {
  if (!transport) return;
  state = 'checking';
  await transport.verify().then(() => (state = 'ready'), failed);
}

export const mailState = (): ServiceState => state;

/** Only for the tests: catches the emails instead of sending them. */
export function useMailer(other: Mailer | null): void {
  mailer = other;
}

export const canSendMail = (): boolean => mailer !== null;

/** Addresses like someone@example.com belong to nobody, so an email there can never arrive. */
export const isMadeUp = (address: string): boolean => /@(?:.+\.)?(?:example(?:\.\w+)?|test|invalid|localhost)$/i.test(address);

/** Sends in the background, so nobody has to wait for the mail server. */
export function sendMail(email: Email): void {
  mailer?.(email).then(() => (state = 'ready'), failed);
}
