# Carp: ride booking app for Islamabad

Notes for Claude Code. [README.md](README.md) explains how to use everything, [docs/PLAN.md](docs/PLAN.md) how it is built, [docs/PROGRESS.md](docs/PROGRESS.md) what is finished, and [docs/BLOCKED.md](docs/BLOCKED.md) what waits for the owner.

## Naming rule

- **"Claude Code"** = Claude inside VS Code (the coding agent working in this folder).
- **"Claude"** = the Claude chat on claude.ai in Chrome.

## Owner and project

- Owner: beginner student, working solo. The app is for the lab terminal of a university course and is shown on an Android phone.
- Reply in short, simple English. Explain every command in one short line.
- The business model, user flows, UI design and full testing list come from the owner later. Use simple defaults until then, and don't invent detailed rules.
- Carp was a carpooling demo before. That version is saved in Git under the tag `carpool-demo`.

## Ask the owner first

- Anything that needs admin rights, changes PATH or the firewall, costs money, or needs an account or a key.
- A force push, or changing who can see the repository.
- Any other way to reach this PC from the internet than the Cloudflare quick tunnel.

## GitHub

- After each commit, push the branch `ride-booking` to `origin`, and move `main` forward to the same commit. The owner asked for both on 31 December 2026, so that visitors see the current app.
- The repository is public, so check every commit for passwords and keys before the push.

## Never

- Print or commit what is in `backend/.env`, `backend/firebase`, `carp_app/android/key.properties` or `D:\SCD-Mobile-App\tools\signing`, or ask for a key in the chat.
- Use data of real people, or real payments.
- Install something for this project on C:. Programs and their downloads belong in `D:\SCD-Mobile-App\tools`.
- Run the APK build, the virtual phone and the AI at the same time. The PC has 16 GB of memory.

## Work on this PC

- `. D:\SCD-Mobile-App\tools\env.ps1` makes Flutter, Git and adb available. Run it first in every PowerShell window.
- `start.cmd` and `stop.cmd` wait for a key at the end. In scripts, use `scripts\start.ps1` and `scripts\stop.ps1`.
- After a change in `backend`: `npm run check` and `npm test` in that folder, while Carp is running.
- After a change in `backend\src\ai`: also `npm run test:ai`, which takes about 10 minutes.
- After a change in `carp_app`: `flutter analyze` and `flutter test` in that folder, then try it on the virtual phone. `& "$env:ANDROID_HOME\emulator\emulator.exe" -avd Carp_Phone` starts it, and the PC's address inside it is `http://10.0.2.2:3000`.
- After each finished step: update `docs/PROGRESS.md` and commit.

## How it is built

- **Business rules** are only in `backend/config/business-rules.json`, and **colours** only in `carp_app/lib/theme/app_theme.dart`. Screens read them with `context.colors` and `context.palette`.
- **Money** is in whole rupees, rounded up. **Times** are shown in Islamabad time, which is always UTC+5.
- **The backend checks everything.** The app and the AI are never trusted with a fare, a status or someone else's ride.
- **One way to book:** the form and the AI both use `createRide` in `backend/src/rides/booking.ts`. All status changes are in `backend/src/rides/status.ts`.
- **The AI only suggests.** Every fact that the rider reads (booked, changed, cancelled, price, list of rides) is written by the backend in `backend/src/ai/phrases.ts`. If the AI only talks although the wish is clear, `agent.ts` makes it fill in a form instead.
- **Rides nearby come first.** Before a ride is posted, `showOffers` in `tools.ts` looks for rides that drivers offer (`backend/src/offers`). If there is none, the backend asks before it posts. The tests answer that question with yes by themselves (`say` in `test/chat.ts`, and `test/ai/run.ts`).
- **The phone number** of an offering driver is only in the data of the card, never in a text for the AI.
- **An offer has no "taken" status.** It is free as long as it is not withdrawn and its driver has no ride around that time.
- **The live map:** `backend/src/rides/live-map.ts` decides when a ride is live and who sees the driver. The app (`carp_app/lib/data/location_sharing.dart`) asks it, and never starts the GPS or the permission question by itself.
- **OpenStreetMap has rules** ([tile policy](https://operations.osmfoundation.org/policies/tiles/)): keep the credit line, the app name in `userAgentPackageName` and the cache, and never load whole areas in advance.
- **Notifications** (`backend/src/notify`) are sent after a change is saved and never stop it. The app gets its Firebase settings from the backend, so they are not in the APK.
- **The AI never guesses a time.** `time-check.ts` compares it with the rider's own words, and asks "8:00 AM or 8:00 PM?" when they don't say it.
- **The AI never guesses a place.** `places-said.ts` finds the places in the rider's own words. If a name fits several, like "askari" or "bahria town", the backend asks with one button per place.
- **The AI never picks the ride to change or cancel.** `which-ride.ts` finds it from the rider's words, or asks with one button per ride. `buttons.ts` understands typed answers to such questions.
- **Places** are only in `backend/db/seed/locations.json`, which is loaded at every start. For a new kind of name with a number, like "Askari 14", add its word to `numberedPlaces` in `time-check.ts`, so that the 14 is never read as a time. An everyday word in a name, like "family", belongs in `generalWords` in `search.ts`. `npm test` finds most mistakes in the list.
- **Database changes** get a new numbered file in `backend/db/migrations`. Never edit an old one, because each file runs only once.
- **Node runs the TypeScript files directly.** Imports end in `.ts`, and `enum` does not work.
- **The app** shares its state with `AppState` and `AppScope` (`carp_app/lib/ui/app_state.dart`), without a state package.
- **The server address** is saved on the phone and never built into the APK.
