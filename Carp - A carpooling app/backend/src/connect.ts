// The page behind the QR code. It opens the app and hands over this server's address.

import { Router } from 'express';

export const connectRoutes = Router();

connectRoutes.get('/connect', (req, res) => {
  // The address that the phone used to get here is the one the app needs.
  const address = `${req.protocol}://${req.get('host') ?? ''}`;
  if (!/^https?:\/\/[a-z0-9.-]+(:\d+)?$/i.test(address)) {
    res.status(400).type('text').send('This address is not valid.');
    return;
  }
  res.type('html').send(page(address));
});

const page = (address: string) => `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="color-scheme" content="light dark">
<title>Connect Carp</title>
<style>
  body { font: 17px/1.5 system-ui, sans-serif; max-width: 24rem; margin: 0 auto; padding: 3rem 1.5rem; text-align: center; }
  a { display: block; margin: 2rem 0; padding: 1rem; border-radius: 1rem; background: #1d4ed8; color: #fff; font-weight: 700; text-decoration: none; }
  code { display: block; padding: .75rem; border: 1px solid #8888; border-radius: .75rem; overflow-wrap: anywhere; user-select: all; }
</style>
</head>
<body>
<h1>Connect Carp</h1>
<p>The Carp app must already be installed on this phone.</p>
<a href="carp://connect?url=${encodeURIComponent(address)}">Open in Carp</a>
<p>If nothing happens, type this address into the app, under "Server address":</p>
<code>${address}</code>
</body>
</html>
`;
