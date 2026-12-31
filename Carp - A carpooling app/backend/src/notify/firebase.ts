// Sends notifications to phones through Firebase Cloud Messaging (Google). They also arrive when
// Carp is closed. It needs two files from the Firebase console in the folder backend/firebase:
//
//   google-services.json    tells the app which Firebase project it belongs to (not secret)
//   the service account key allows this backend to send (secret, never in Git)
//
// Without them everything else works, and notifications are off.

import { createSign } from 'node:crypto';
import { existsSync, readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { setTimeout as wait } from 'node:timers/promises';
import { z } from 'zod';
import type { ServiceState } from '../config.ts';

const packageName = 'pk.edu.comsats.carp_app';

const appFile = z.object({
  project_info: z.object({ project_number: z.string(), project_id: z.string() }),
  client: z.array(
    z.object({
      client_info: z.object({ mobilesdk_app_id: z.string(), android_client_info: z.object({ package_name: z.string() }) }),
      api_key: z.array(z.object({ current_key: z.string() })).min(1),
    }),
  ),
});

const keyFile = z.object({
  type: z.literal('service_account'),
  project_id: z.string(),
  client_email: z.string(),
  private_key: z.string(),
  token_uri: z.url(),
});

/** What the app needs to receive messages. Every app shows these values openly, they are not secret. */
export interface AppSettings {
  apiKey: string;
  appId: string;
  projectId: string;
  messagingSenderId: string;
}

interface Firebase {
  app: AppSettings;
  key: z.infer<typeof keyFile>;
}

/** Reads the two files, whatever their names are. Null if there are none. */
export function readFirebase(folder: string): Firebase | null {
  const files = existsSync(folder) ? readdirSync(folder).filter((name) => name.endsWith('.json')) : [];
  if (!files.length) return null;

  let app: AppSettings | undefined;
  let key: Firebase['key'] | undefined;
  for (const name of files) {
    let json: unknown;
    try {
      json = JSON.parse(readFileSync(join(folder, name), 'utf8'));
    } catch {
      throw new Error(`${name} is not a valid file. Please download it again.`);
    }
    if (keyFile.safeParse(json).success) key = keyFile.parse(json);
    const forApp = appFile.safeParse(json).data;
    if (!forApp) continue;
    const client = forApp.client.find((entry) => entry.client_info.android_client_info.package_name === packageName);
    if (!client) throw new Error(`${name} belongs to another app. The package name in Firebase must be ${packageName}.`);
    app = {
      apiKey: client.api_key[0]!.current_key,
      appId: client.client_info.mobilesdk_app_id,
      projectId: forApp.project_info.project_id,
      messagingSenderId: forApp.project_info.project_number,
    };
  }
  if (!app) throw new Error('google-services.json is missing in backend/firebase.');
  if (!key) throw new Error('The service account key is missing in backend/firebase.');
  if (app.projectId !== key.project_id) throw new Error('The two files in backend/firebase belong to different Firebase projects.');
  return { app, key };
}

let firebase: Firebase | null = null;
let sendTo = '';
let state: ServiceState = 'off';
let token: { value: string; validUntil: number } | null = null;

/** Reads the files and asks Google for access. start.cmd shows the result. */
export async function startPush(folder: string, googleUrl = 'https://fcm.googleapis.com'): Promise<void> {
  [firebase, token, state] = [null, null, 'off'];
  try {
    firebase = readFirebase(folder);
    if (!firebase) return;
    sendTo = `${googleUrl}/v1/projects/${firebase.key.project_id}/messages:send`;
    state = 'checking';
    await accessToken();
    state = 'ready';
  } catch (error) {
    state = 'failed';
    console.error(new Date().toISOString(), 'Notifications do not work:', (error as Error).message);
  }
}

export const pushState = (): ServiceState => state;
export const pushSettings = (): AppSettings | null => firebase?.app ?? null;

const minute = 60_000;
const base64 = (value: object) => Buffer.from(JSON.stringify(value)).toString('base64url');

/** Google gives access for an hour to someone who can sign with the private key. */
async function accessToken(): Promise<string> {
  if (token && token.validUntil > Date.now() + minute) return token.value;
  const { client_email, private_key, token_uri } = firebase!.key;
  const now = Math.floor(Date.now() / 1000);
  const claims = { iss: client_email, scope: 'https://www.googleapis.com/auth/firebase.messaging', aud: token_uri, iat: now, exp: now + 3600 };
  const text = `${base64({ alg: 'RS256', typ: 'JWT' })}.${base64(claims)}`;
  const signature = createSign('RSA-SHA256').update(text).sign(private_key, 'base64url');
  const response = await fetch(token_uri, {
    method: 'POST',
    body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion: `${text}.${signature}` }),
    signal: AbortSignal.timeout(15_000),
  });
  const answer = (await response.json()) as { access_token?: string; expires_in?: number; error?: string; error_description?: string };
  if (!answer.access_token) throw new Error(`Google refused the service account key: ${answer.error_description ?? answer.error ?? response.status}`);
  token = { value: answer.access_token, validUntil: Date.now() + (answer.expires_in ?? 3600) * 1000 };
  return token.value;
}

export interface PushMessage {
  title: string;
  body: string;
  /** A newer message with the same tag takes the place of the older one on the phone. */
  tag: string;
  /** For the app: what a tap opens. */
  data: Record<string, string>;
  /** Google gives up if the phone stays off for longer than this. */
  minutesValid: number;
}

/** The backend waits a little and tries again if Google is busy. */
export const retryAfter = [2_000, 10_000];

/** Sends one message to one phone. "gone" means that Carp is no longer installed there. */
export async function sendPush(pushId: string, { title, body, tag, data, minutesValid }: PushMessage): Promise<'sent' | 'gone'> {
  const message = {
    fid: pushId,
    notification: { title, body },
    data,
    android: { priority: 'HIGH', ttl: `${minutesValid * 60}s`, notification: { channel_id: 'rides', tag } },
  };
  for (let attempt = 0; ; attempt++) {
    let problem: string;
    try {
      const response = await fetch(sendTo, {
        method: 'POST',
        headers: { Authorization: `Bearer ${await accessToken()}`, 'Content-Type': 'application/json' },
        body: JSON.stringify({ message }),
        signal: AbortSignal.timeout(15_000),
      });
      if (response.ok) {
        state = 'ready';
        return 'sent';
      }
      const { error } = (await response.json().catch(() => ({}))) as { error?: { message?: string; details?: { errorCode?: string }[] } };
      const code = error?.details?.find((detail) => detail.errorCode)?.errorCode;
      if (code === 'UNREGISTERED' || code === 'SENDER_ID_MISMATCH') return 'gone';
      problem = `${response.status} ${code ?? ''} ${error?.message ?? ''}`;
      if (response.status === 401) token = null; // maybe only too old
      else if (response.status !== 429 && response.status < 500) throw new Refused(problem);
    } catch (error) {
      if (error instanceof Refused) throw error;
      problem = (error as Error).message; // for example no internet
    }
    const pause = retryAfter[attempt];
    if (pause === undefined) throw new Error(problem);
    await wait(pause);
  }
}

/** Trying again would not help. */
class Refused extends Error {}
