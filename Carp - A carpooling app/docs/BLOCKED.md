# Waiting for something

What could not be finished during the night of 31 December 2026, and what it needs.

## 1. The internet address (Cloudflare tunnel)

**Problem:** `start.cmd internet` gets an address from Cloudflare, but the address does not work. Cloudflare's own name servers say that it does not exist, and opening it gives their "Error 1016". The connection from this PC to Cloudflare is fine, and their status page shows no matching problem.

**What I tried:** five tunnels between 2:47 and 3:05 AM, with both connection types (QUIC and HTTP/2), over IPv4 and IPv6, waiting up to 4 minutes. None became reachable.

**What works without it:** a phone on the same Wi-Fi as this PC, and a phone on a USB cable.

**What to do:** run `start.cmd internet` again later. It checks the address before it shows it, so if it prints "Internet: on.", the address works. If it still fails before the demo, these are the other ways. Each needs your decision:

| Way | Needs |
|---|---|
| Tailscale, with a fixed address | A free account, and their app on the phone |
| A Cloudflare tunnel with your own name | A Cloudflare account and a domain (costs money) |
| Bring a laptop that runs Carp, and connect the phone to the same hotspot | Setting up Carp on that laptop, see the README |

## 2. The test on your real phone

Everything was checked on a virtual Android phone. Your own phone needs you: install the APK, scan the code from `start.cmd`, and book a ride.

## 3. Optional: a cloud AI as backup

No Gemini key was in `backend\.env`, so this backup is not built. The local AI did not need it so far.
