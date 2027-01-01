# Waiting for something

What could not be finished during the night of 31 December 2026, and what it needs.

## 1. The internet address (Cloudflare tunnel)

**It works since 1 January 2027:** 9 of 9 checks passed over it. Cloudflare promises nothing for this free service, so the notes from the night before stay here in case it fails again.

**Problem:** `start.cmd internet` gets an address from Cloudflare, but the address does not work. Cloudflare's own name servers say that it does not exist, and opening it gives their "Error 1016". The connection from this PC to Cloudflare is fine, and their status page shows no matching problem.

**What I tried:** eleven tunnels between 2:47 and 5:31 AM, with the newest version of their program and an older one, both connection types (QUIC and HTTP/2), over IPv4 and IPv6, waiting up to 4 minutes. None became reachable.

**What works without it:** a phone on the same Wi-Fi as this PC, and a phone on a USB cable.

**What to do:** run `.\start.cmd internet` again later. It checks the address before it shows it, so if it prints "Internet: on.", the address works. If it still fails before the demo, these are the other ways. I have not tried them, because each one needs your decision:

| Way | Good | Needs |
|---|---|---|
| **ngrok** (my suggestion) | The address always stays the same, so you scan the code only once | A free account, no card. Free for 20,000 requests a month, which is about 27 hours with one phone |
| localhost.run | No account | The address changes from time to time |
| Tailscale | The address always stays the same | A free account, and their app on the phone |
| A Cloudflare tunnel with your own name | The address always stays the same | A Cloudflare account and a domain, which costs money |
| Bring a laptop that runs Carp, and connect the phone to the same hotspot | Works without this PC | Setting up Carp on that laptop, see the README |

## 2. The test on your real phone

Everything was checked on a virtual Android phone. Your own phone needs you: install the APK, scan the code from `start.cmd`, and book a ride. For the live map, log in as the driver on this phone, accept a ride, allow the location and walk around the house.

Do this soon. From January 2027 on, Google starts to block apps from developers that are not registered, step by step. If your phone already refuses the APK, the README shows the way with a USB cable.

## 3. Notifications and emails

Both are built, but they need a Google account of yours, so I could not try them with Google's real servers. They were tested against pretend servers on this PC. The README shows the steps under "Emails and notifications": about 10 minutes for the notifications and 5 for the emails, both free.

## 4. Must do before the lab terminal: the last tests

The security, performance and reliability tests are written and pass. What is left is in step 20 of [PROGRESS.md](PROGRESS.md).

## 5. Optional: a cloud AI as backup

No Gemini key was in `backend\.env`, so this backup is not built. The local AI did not need it so far.
