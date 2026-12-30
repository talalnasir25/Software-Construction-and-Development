// The page behind the QR code gives the app the address that the phone used.

import assert from 'node:assert/strict';
import { get } from 'node:http';
import type { AddressInfo } from 'node:net';
import { after, before, test } from 'node:test';
import { createApp } from '../src/app.ts';

let server: ReturnType<ReturnType<typeof createApp>['listen']>;
before(async () => {
  server = createApp().listen(0, '127.0.0.1');
  await new Promise((resolve) => server.once('listening', resolve));
});
after(() => server.close());

const open = (headers: Record<string, string>) =>
  new Promise<{ status?: number; text: string }>((resolve, reject) => {
    const { port } = server.address() as AddressInfo;
    get({ host: '127.0.0.1', port, path: '/connect', headers, agent: false }, async (response) => {
      let text = '';
      for await (const part of response) text += part;
      resolve({ status: response.statusCode, text });
    }).on('error', reject);
  });

test('in the home network', async () => {
  const { status, text } = await open({ Host: '192.168.1.10:3000' });
  assert.equal(status, 200);
  assert.ok(text.includes('href="carp://connect?url=http%3A%2F%2F192.168.1.10%3A3000"'), text);
  assert.ok(text.includes('<code>http://192.168.1.10:3000</code>'), text);
});

test('through the internet tunnel, with https', async () => {
  const { text } = await open({ Host: 'some-words.trycloudflare.com', 'X-Forwarded-Proto': 'https' });
  assert.ok(text.includes('href="carp://connect?url=https%3A%2F%2Fsome-words.trycloudflare.com"'), text);
});

test('a made-up address is not repeated on the page', async () => {
  const { status, text } = await open({ Host: '"><script>alert(1)</script>' });
  assert.equal(status, 400);
  assert.doesNotMatch(text, /script/);
});
