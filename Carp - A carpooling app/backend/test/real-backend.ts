// Starts the backend as a program of its own, like start.cmd does, but with the tables of a test.
// So a test can stop it in the middle of its work, and a load test does not slow itself down.

import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { createServer, type AddressInfo } from 'node:net';
import { join } from 'node:path';
import { backendDir } from '../src/config.ts';

export interface RealBackend {
  address: string;
  processId: number;
  isRunning(): boolean;
  /** Ends it at once, like a power cut. */
  kill(): Promise<void>;
}

async function freePort(): Promise<number> {
  const server = createServer().listen(0, '127.0.0.1');
  await once(server, 'listening');
  const { port } = server.address() as AddressInfo;
  server.close();
  return port;
}

/** [schema] holds the tables. [settings] win over those in backend/.env. */
export async function startBackend(schema: string, settings: Record<string, string> = {}): Promise<RealBackend> {
  const port = await freePort();
  const child = spawn(process.execPath, [join(backendDir, 'src', 'server.ts')], {
    env: { ...process.env, PORT: `${port}`, PGDATABASE: 'carp_test', PGOPTIONS: `-c search_path=${schema}`, AI_PROVIDER: 'off', MAIL_USER: '', MAIL_PASSWORD: '', ...settings },
    stdio: 'ignore',
  });
  const isRunning = () => child.exitCode === null && child.signalCode === null;
  const address = `http://127.0.0.1:${port}`;
  const end = Date.now() + 20_000;
  while (!(await fetch(`${address}/health`).then(({ ok }) => ok, () => false))) {
    if (!isRunning() || Date.now() > end) throw new Error('The backend did not start.');
    await new Promise((resolve) => setTimeout(resolve, 100));
  }
  return {
    address,
    processId: child.pid!,
    isRunning,
    async kill() {
      if (!isRunning()) return;
      child.kill('SIGKILL');
      await once(child, 'exit');
    },
  };
}
