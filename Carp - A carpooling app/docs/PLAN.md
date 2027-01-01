# Plan: Carp becomes a ride booking app

Written and approved on 30 December 2026. [PROGRESS.md](PROGRESS.md) shows which steps are finished. Section 13 lists what changed while building.

"(assuming)" marks something I decided because you have not told me yet. Section 11 lists them all.

## Contents

1. What we are building
2. Tools (tech stack)
3. How it fits together
4. Folders
5. Database
6. API
7. The AI agent
8. The APK and how the phone reaches this PC
9. Build steps
10. Risks
11. Assumptions
12. Not in this plan
13. Changed while building

---

## 1. What we are building

An Android ride booking app for Islamabad. A rider asks for a ride, and a driver accepts and completes it. The rider can fill in a form, or type something like "I need a ride from G-11 to COMSATS tomorrow at 8" and the AI agent books it. An admin can see all users and rides.

**The PC must be on whenever the app is used, including during the demo.** The APK holds only the screens. The database, the backend and the AI run on this PC.

### What happens to today's Carp

| Stays | Changes | Goes away |
|---|---|---|
| Colours, light and dark mode, buttons, cards, empty and error screens | Login becomes real, with sign up | Posting and joining shared trips |
| Rupees as whole numbers, rounded up | "Post a trip" becomes the booking form | Seat sharing and attendance |
| The name Carp (assuming) | "Find rides" becomes the driver's list of requests | Wallet, balances and disputes |
| | Trip details become ride details | "Switch user" and the Rider/Driver switch |
| | My rides and Profile read from the database | Map tab and "Carp Pro" (both only say "Coming soon" today) |

The carpool version stays saved in Git under the name `carpool-demo`. Its 56 tests check carpool rules, so they leave with it and new tests replace them.

### Where this plan differs from Carp's old notes (`CLAUDE.md`)

- **Plain SQL instead of Prisma.** Section 2 says why.
- **One role per account** instead of one account that switches between rider and driver.
- **Any email can sign up**, not only COMSATS addresses. One setting can limit it to COMSATS again.

---

## 2. Tools (tech stack)

| Part | My choice | Alternative | Why my choice |
|---|---|---|---|
| Mobile app | Flutter 3.47 | React Native with Expo | Carp's design and dark mode are already Flutter, and Flutter is installed and tested here |
| Backend | Node.js 24 with Express 5, in TypeScript | Python with FastAPI | Node is already on this PC and Carp's notes planned Node with Express. TypeScript catches mistakes early, and this Node version runs it directly |
| Database | PostgreSQL 18.7, portable copy on D: | SQLite | Carp's notes planned PostgreSQL. It can block double bookings inside the database itself, and it runs without admin rights or a Windows service |
| Database access | Plain SQL with the `pg` package | Prisma 8 | Prisma 8 is brand new, and the no-double-booking rules need hand-written SQL anyway. The whole database is then one readable file you can show your teacher |
| AI | Qwen 3.5 on this PC through Ollama | Google Gemini or Claude in the cloud | Free, with no account and no key. Section 7 compares them |
| Phone to PC | Home Wi-Fi, plus a Cloudflare quick tunnel from anywhere else | Tailscale | No account and no extra app on the phone |
| Login | Random login token, stored hashed in the database | JWT | Easy to cancel, and there is no signing secret to protect |
| Live ride status | The app asks every 5 seconds while a ride screen is open | WebSockets | Simple, and it survives bad mobile internet |

PostgreSQL 19.0 exists too, but it is the first release of a new version. 18.7 has had seven rounds of fixes.

New Flutter packages: `http` (talking to the backend), `flutter_secure_storage` (keeps the login token safe on the phone) and `app_links` (opens the app from a QR code).

---

## 3. How it fits together

```
 Android phone                        This PC (D:\SCD-Mobile-App)
+---------------+                  +--------------------------------+
|  Carp app     |   home Wi-Fi     |  Backend (Node.js, port 3000)  |
|  (the APK)    | ---------------> |  checks every rule             |
|               |   or internet    |      |                |        |
|               | <--------------- |      v                v        |
+---------------+                  |  PostgreSQL       AI agent     |
                                   |  (port 5433)          |        |
                                   |                       v        |
                                   |               Qwen 3.5 (Ollama)|
                                   |               or a cloud AI    |
                                   +--------------------------------+
```

- The app never touches the database and never holds an AI key.
- The form and the AI agent use the same booking code in the backend, so both follow the same rules.
- Business rules (fares, commission, cancellation) are in one file: `backend/config/business-rules.json`.
- The look of the app is in one file: `carp_app/lib/theme/app_theme.dart`.
- Times are always shown in Islamabad time (Asia/Karachi), whatever the phone is set to.

---

## 4. Folders

```
D:\SCD-Mobile-App\
  APK\                         finished app: Carp.apk
  Screenshots\
  code\                        Git repository
    Carp - A carpooling app\
      start.cmd                starts database, AI and backend
      stop.cmd                 stops them
      README.md
      docs\                    PLAN.md, PROGRESS.md, BLOCKED.md
      scripts\                 the steps behind start, stop, build and demo data
      backend\
        .env                   keys and passwords, never in Git
        config\                business-rules.json
        db\migrations\         database tables, one numbered SQL file per change
        db\seed\               the places
        db\dump\               the demo data as one SQL file
        src\auth\  users\  locations\  fares\  rides\  driver\  admin\
        src\demo\              makes the demo data
        src\ai\                agent, tools and one file per AI provider
        test\
      carp_app\                the Flutter app
        lib\data\              talks to the backend
        lib\domain\            plain data classes
        lib\theme\             all colours
        lib\ui\screens\  widgets\
  tools\
    flutter\  android-sdk\  git\  ...      already here
    postgres\  postgres-data\              program and the data itself
    ollama\  ollama-models\                local AI
    cloudflared\                           internet tunnel
    signing\                               key that signs the APK, never in Git
```

**Nothing new is installed on C:.** PostgreSQL, its data, Ollama, the AI models, the tunnel program and the package downloads all stay in this folder.

---

## 5. Database

| Table | Main columns |
|---|---|
| `users` | id, full_name, email (unique), phone, password_hash, role (rider, driver, admin), is_active, created_at |
| `sessions` | id, user_id, token_hash, push_id (the phone's address for notifications), created_at, expires_at |
| `driver_profiles` | user_id, is_online |
| `vehicles` | id, driver_id, type (car, bike), model, color, plate, seats, is_current. A driver has one current vehicle. Older ones stay for the ride history |
| `locations` | id, name, area, city, latitude, longitude |
| `location_aliases` | location_id, alias, for example "g11", "cui" or "faisal masjid" |
| `offers` | id, driver_id, pickup_id, dropoff_id, pickup_at, withdrawn_at, created_at. A ride that a driver offers |
| `driver_positions` | driver_id, latitude, longitude, saved_at. Where a driver is right now, for the live map. One line per driver |
| `ratings` | ride_id, rated_by, rated_user, stars (1 to 5), comment, created_at |
| `password_resets` | The hashed code of a "Forgot password" email, and how often it was tried |
| `rides` | id, rider_id, driver_id, vehicle_id, pickup_id, dropoff_id, pickup_at, passengers, vehicle_type, distance_km, estimated_fare, final_fare, commission, cancel_fee, status, booked_by (form, ai), request_key, cancel_reason, created_at, updated_at |
| `ride_events` | id, ride_id, from_status, to_status, changed_by, created_at |
| `ai_conversations` | id, rider_id, created_at |
| `ai_messages` | id, conversation_id, sender (rider, assistant), text, choices (the buttons), ride_id, offers (the offered rides below it), request_key, answers (the message it replies to), created_at |
| `ai_tool_calls` | id, message_id, tool, input, result, succeeded, milliseconds, model |
| `schema_migrations` | version, applied_at |

### Ride status

```
requested <--> accepted ---> started ---> completed
    |              |
    +--------------+---> cancelled
```

It goes back to `requested` if the driver cancels before the pickup time. Then other drivers can take it.

### Rules the database enforces itself

- A rider can't have two active rides with the same places and the same time.
- One tap or one chat message can create one ride at most (`request_key`).
- If two drivers accept the same ride at the same moment, only one gets it.
- A driver can have only one started ride at a time.
- Pickup and drop-off must differ, and roles and statuses must be valid.

---

## 6. API

| Request | Who | What it does |
|---|---|---|
| `GET /health` | anyone | Is the backend and the database up? |
| `GET /config` | anyone | Vehicle types, limits and fare rules for the app to show |
| `GET /connect` | anyone | Page behind the QR code that opens the app with the right address |
| `POST /auth/signup` | anyone | New rider, or new driver with a vehicle |
| `POST /auth/login`, `POST /auth/logout` | anyone, logged in | Log in and out |
| `POST /auth/forgot`, `POST /auth/reset` | anyone | Get a code by email, and set a new password with it |
| `PUT /me/phone` | logged in | Where this phone gets its notifications |
| `GET /me`, `PATCH /me` | logged in | See and edit the profile |
| `PUT /me/vehicle` | driver | Edit the vehicle |
| `GET /locations?search=` | logged in | Find a place, typos allowed |
| `POST /fares/estimate` | rider | Distance and fare |
| `POST /rides` | rider | Book a ride |
| `GET /rides?list=upcoming` or `past` | rider, driver | Own rides only |
| `GET /rides/:id` | its rider, its driver, admin | One ride with its status history |
| `POST /rides/:id/cancel` | its rider, its driver | Cancel |
| `PUT /rides/:id/rating` | its rider, its driver | Rate the other person after the ride |
| `GET /offers?pickupId=&dropoffId=` | rider | Offered rides within 2 km of both places |
| `POST /offers/:id/take` | rider | Take an offered ride |
| `GET /driver/offers`, `POST /driver/offers`, `DELETE /driver/offers/:id` | driver | Own offers |
| `PUT /driver/online` | driver | Go online or offline |
| `GET /driver/requests` | driver | Open requests that fit the vehicle |
| `GET /driver/live` | driver | Is there a live ride, so that the phone should share its position? |
| `PUT /driver/position` | driver | Saves the position during a live ride. The answer tells the phone when to stop |
| `POST /rides/:id/accept`, `/start`, `/complete` | driver | Move the ride forward |
| `GET /ai/status` | rider | Is chat booking available? |
| `GET /ai/messages`, `POST /ai/messages`, `DELETE /ai/messages` | rider | Read the chat, send a message, start over |
| `GET /admin/summary`, `/admin/users`, `/admin/rides` | admin | View only |

Every error has a code and a readable message, for example `PAST_TIME` with "This time has already passed." The app shows the message, and the agent reads the code.

---

## 7. The AI agent

### 7.1 Local or cloud?

| | Local: Qwen 3.5 in Ollama | Cloud, free: Google Gemini | Cloud, paid: Claude API |
|---|---|---|---|
| Cost | Free | Free up to a limit that Google shows in your account | No free tier, smallest top-up $5. About $0.002 per booking on Claude Haiku 5.5, or $0.07 on Claude Opus 5.6 (my estimate) |
| Account and key | None | Google account and a key | Console account, card and a key |
| Download | 1.7 GB program, plus 6.6 GB model | None | None |
| Load on this PC | Uses the RTX 3070 | None | None |
| Without internet | Works on home Wi-Fi | Does not work | Does not work |
| Your chats | Stay on this PC | Google uses free-tier chats to improve its products | Go to Anthropic's servers |
| Roman Urdu with typos | Unknown until I test it | (assuming) better than local | (assuming) better than local |

The Claude estimate assumes 5 AI calls per booking, with 13,000 tokens in and 1,000 out. Prices were checked on 30 December 2026.

**My choice: local first, with Qwen 3.5 9B**, because it is free and needs no account. A free Gemini key is a good backup in case the local models are too weak in Roman Urdu.

The RTX 3070 is fast enough for bigger models, but it has 8 GB of its own memory, and Windows and open programs already use about 1.3 GB of it. A model that doesn't fit spills into normal RAM and becomes slow, and this PC has only about 5 GB of RAM free.

| Model | Size | Fits? | Role |
|---|---|---|---|
| **Qwen 3.5 9B** | 6.6 GB | Just about | Main model. Best tool-use score I found among models that fit: 66.1 on BFCL-V4 (the maker's own number) |
| Gemma 4 E4B | 6.6 GB | Just about | First fallback, if Qwen is weak in Roman Urdu |
| Qwen 3.5 4B | 3.3 GB | Easily | Second fallback, if 9B is too slow. Weaker with tools: 50.3 on the same test |
| Gemma 4 12B | 8.0 GB | No | |
| gpt-oss 20B | 13.8 GB | No | |
| Qwen 3.5 27B | 17.5 GB | No | |

One line in `backend/.env` switches it: `AI_PROVIDER=ollama`, `gemini`, `claude` or `off`. I can't test a cloud AI without a key, so I only build the ones you give me a key for.

**How I will judge it:** 40 test requests in English and Roman Urdu, with typos, missing details, cancellations and tricks. The AI passes with at least 90% right and **no wrong booking at all** (assuming). A wrong booking means it booked the wrong place or time instead of asking.

### 7.2 Its tools

| Tool | What it returns | What the backend checks |
|---|---|---|
| `search_location` | Matching places, "several matches" or "not found" | Understands "g11", "comsts" and "faisal masjid" |
| `estimate_fare` | Distance and fare | Both places exist and differ |
| `find_drivers` | How many drivers could take the ride | Returns only a number, never names or phone numbers |
| `create_booking` | The saved booking, or an error code | Every rule in 7.4 |
| `change_booking` | The changed booking, or why not | Only the rider's own ride, only before a driver accepts it, and every rule in 7.4 |
| `cancel_booking` | Cancelled, or why not | Only the rider's own ride, and only before it starts |
| `list_my_bookings` | Upcoming rides | Only the rider's own |

The agent never sees the database. It also never chooses whose account to use: every tool runs as the logged-in rider.

### 7.3 Booking flow

1. The app sends the rider's message to the backend.
2. The backend gives the AI the message, the last messages of the chat, the current Islamabad date and time, and the tools. No email, phone number or password is sent.
3. The AI asks for a tool, the backend runs it and returns the result. This repeats, 8 rounds at most.
4. If something is unclear, the AI asks one short question.
5. If everything is clear, the AI calls `create_booking`. The backend checks it and looks for rides that drivers offer within 2 km of both places, and within 2 hours of the time.
   - Found: the rider sees them with the driver's phone number, and takes one or posts an own ride.
   - None: Carp asks "Should I post your ride?", and posts it after a yes. "Post a ride from ..." needs no question.
   - No time said yet: all coming offers count. This search needs no change in what the AI is told, because the backend starts it by itself.
6. If the AI only talks although everything is clear, the backend asks it again and lets it answer only with a filled-in form. The form goes through the same checks as a tool.
7. The backend writes the "booked" sentence and the ride card from the saved row, with a Cancel button. **The AI's words alone can never show a ride as booked.**
8. When the rider answers a question that has buttons, the backend goes on by itself, without the AI. It also understands typed answers, such as "subah", "the airport one" or "yes".

Your example:

> **Rider:** I need a ride from G-11 to COMSATS tomorrow at 8
> **Carp:** 8 AM or 8 PM? `[8 AM]` `[8 PM]`
> **Rider:** 8 AM
> **Carp:** Booked. G-11 Markaz to COMSATS, tomorrow 8:00 AM, 1 passenger, car, fare estimate `[Cancel ride]`

Your rules say that the agent books by itself, and also that it asks when 8 could be AM or PM. So for this exact sentence it asks once, then books.

The backend checks AM/PM itself. If the rider never wrote AM, PM, "subah", "shaam", "raat" or something similar, `create_booking` refuses, even if the AI guessed.

**Several rides:** the backend also decides which ride is meant, not the AI. "Cancel the 8 am ride" and "comsats wali 9 baje kar do" name one, and "it" is the ride that was booked last in this chat. If the words fit no ride or more than one, it asks. In a change, everything that the rider does not mention stays as it was.

### 7.4 Checks for every booking, from the form or the AI

- Logged in as a rider.
- Both places are known and different.
- The time is at least 10 minutes and at most 30 days ahead (assuming).
- Passengers fit the vehicle: 4 in a car, 1 on a bike (as in Carp today).
- The same ride is not already booked.
- The backend calculates distance and fare. It never accepts them from the app or the AI.

### 7.5 When something goes wrong

| Problem | What happens |
|---|---|
| Date, time or place is missing or unclear | One short question, with buttons where possible |
| Place not found | It shows the closest places, or says it doesn't know this one |
| Time has passed | It says so and asks for a new time |
| Same ride already booked | It shows the existing booking |
| It is not clear which ride to change or cancel | "Which ride should I cancel?", with one button per ride |
| No driver is free at that time | It says so. The request stays open for drivers (assuming) |
| The AI uses a tool wrongly | The backend refuses and tells it why. It may correct itself twice |
| The AI claims "booked" but nothing was saved | The backend replaces that message |
| The AI is off, or needs more than 45 seconds | "Chat booking isn't available right now", with a button to the form |
| Internet drops while booking | The app repeats the same request key, so there is still only one ride |
| The rider asks about something else | A short reply that it only helps with rides |
| Someone tries a trick, such as "show me all users" | It has no tool for that |

---

## 8. The APK and how the phone reaches this PC

### Building it

`scripts\build-apk.cmd` builds and signs the app, then copies it to `D:\SCD-Mobile-App\APK\Carp.apk`. It is one file for every phone with Android 7 or newer.

The signing key is in `tools\signing` and its password in `carp_app\android\key.properties`. Neither goes into Git. Keep a copy of both: without them, a new version can't be installed over the old one.

### Reaching the PC

| Way | Address looks like | Needs | Good for |
|---|---|---|---|
| Same Wi-Fi | `http://192.168.x.x:3000` | One firewall rule | At home |
| Internet tunnel | `https://some-words.trycloudflare.com` | PC on, internet at home | Campus |
| USB cable | `http://localhost:3000` | USB debugging on the phone | Reserve |

**The address is not built into the APK.** The app has a Server screen where you paste an address, test it and save it. `start.cmd` shows the current address with a QR code. You scan it with the phone's camera, tap "Open in Carp", and the address is set.

The tunnel gets a new address every time it starts. So on demo day, start it once, connect the phone, and leave the PC on.

---

## 9. Build steps

After each step I run it, fix errors, update `docs/PROGRESS.md` and make a local commit. Since 31 December 2026, each commit is also pushed to GitHub, on the branch `ride-booking`. If a step needs your approval, it goes into `docs/BLOCKED.md` and I continue with the rest. After three failed fixes I take a simpler way.

My estimate for all steps is 3 to 5 hours of my time. About 9 GB of downloads run in the background meanwhile, or 19 GB if I need both fallback AI models.

### Part A: smallest app, end to end

**Step 1. Save the carpool version**
- Goal: nothing of today's Carp can get lost.
- Files: Git tag `carpool-demo`, new local branch `ride-booking`, `docs/PROGRESS.md`
- Done when: the old version opens from the tag, and work happens on the new branch.

**Step 2. Database on D:**
- Goal: PostgreSQL starts and stops without admin rights.
- Files: `scripts/db.ps1`, `backend/.env`
- Done when: a saved test row is still there after a stop and a start.

**Step 3. Smallest backend**
- Goal: one command starts the database and a backend that reads from it.
- Files: `start.cmd`, `stop.cmd`, `scripts/start.ps1`, `scripts/stop.ps1`, `backend/package.json`, `backend/src/server.ts`, `config.ts`, `db.ts`, `backend/db/migrations/001_start.sql`
- Done when: after `start.cmd`, `GET /health` answers with data from the database. Running it twice does no harm.

**Step 4. First APK**
- Goal: app, backend, database and APK work together.
- Files: `carp_app/lib/data/api_client.dart`, `server_settings.dart`, `ui/screens/server_screen.dart`, `AndroidManifest.xml`, `android/app/build.gradle.kts`, `scripts/build-apk.ps1`
- Done when: the signed APK on the virtual phone shows data from the database, and changing the address in the app works without a new APK.

### Part B: booking without AI

**Step 5. Sign up, login, roles**
- Goal: real accounts for riders, drivers and the admin.
- Files: `backend/src/auth/`, `users/`, `carp_app/lib/data/session.dart`, `ui/app_state.dart`, `login_screen.dart`, `signup_screen.dart`, `home_shell.dart`
- Done when: a new rider and a new driver can sign up, log in and stay logged in after a restart. A wrong password is refused, and a rider can't open driver or admin data.

**Step 6. Places, fare and the booking form**
- Goal: manual booking works.
- Files: `backend/config/business-rules.json`, `backend/src/locations/`, `fares/`, `rides/`, `backend/db/seed/locations.json`, `book_ride_screen.dart`, `ride_details_screen.dart`, `widgets/ride_card.dart`
- Done when: a ride booked in the APK is in the `rides` table. Past times, unknown places and duplicates are refused with a clear message.

**Step 7. Driver side and ride status**
- Goal: a ride goes from requested to completed.
- Files: `backend/src/rides/status.ts`, `driver/`, `driver_requests_screen.dart`, `driver_rides_screen.dart`
- Done when: one ride passes through every status in the app and the database. When two drivers accept at once, exactly one gets it. Cancelling works before the start and is refused after it.

**Step 8. History and profile**
- Goal: past rides and profile come from the database.
- Files: `my_rides_screen.dart`, `profile_screen.dart`, `backend/src/users/`
- Done when: history and profile changes are still there after both the app and the backend restart.

**Step 9. Dummy data**
- Goal: the app looks used, with no real people in it.
- Files: `backend/db/seed/`, `scripts/demo-data.cmd`, `backend/db/dump/carp-demo-data.sql`
- Done when: one command creates about 60 places, 1 admin, 10 drivers with vehicles, 25 riders and 200 past rides. The dump file rebuilds the same data in an empty database.

### Part C: the AI agent

**Step 10. Local AI behind a swappable provider**
- Goal: the AI can be changed with one line.
- Files: `backend/src/ai/provider.ts`, `providers/ollama.ts`, `providers/fake.ts` (for tests), `providers/gemini.ts` (with your key), `scripts/ai.ps1`, `backend/test/ai/requests.json`
- Done when: the same request works with two providers. Qwen 3.5 9B is measured for speed and correct answers. If it isn't good enough, I test Gemma 4 E4B, then Qwen 3.5 4B, and keep the best one. The results are in `PROGRESS.md`.

**Step 11. The booking agent**
- Goal: a chat message becomes a real booking.
- Files: `backend/src/ai/agent.ts`, `tools.ts`, `instructions.md`, `time-check.ts`, `which-ride.ts`, `buttons.ts`, `routes.ts`
- Done when: your example asks "8 AM or 8 PM?" and then creates a row in `rides`. The 40 test requests reach the pass mark in 7.1. With the AI off, the backend points to the form.

**Step 12. Chat screen**
- Goal: the rider can use the agent in the app.
- Files: `carp_app/lib/ui/screens/chat_screen.dart`, `home_shell.dart`
- Done when: your example, typed into the APK, creates a ride that shows in My rides, and the Cancel button works. With the AI off, the form still books.

### Part D: finish

**Step 13. Admin view**
- Goal: the admin sees all users and rides.
- Files: `backend/src/admin/`, `admin_rides_screen.dart`, `admin_users_screen.dart`
- Done when: the lists and totals match the database, and riders and drivers are refused.

**Step 14. Phone access from anywhere**
- Goal: the phone connects by Wi-Fi or internet.
- Files: `scripts/start.ps1`, `backend/src/connect.ts`, `AndroidManifest.xml`
- Done when: the APK on the virtual phone books a ride through the tunnel address. The test with your real phone needs you, so it waits until you are back.

**Step 15. Clean up, README, final check**
- Goal: you can run everything without me.
- Files: `README.md`, `CLAUDE.md`, `D:\SCD-Mobile-App\APK\Carp.apk`; unused carpool files are removed
- Done when: starting from a stopped PC state and using only the README, everything works. I check each "Finished when" point of your brief and write the honest report.

---

## 10. Risks

| Risk | What I do about it |
|---|---|
| Power cut, internet cut or PC off during the demo: the app can't work | Record the demo video before the day. Ask someone at home to restart it and send you the new address |
| The local AI is too weak in Roman Urdu | Test it early (step 10). Buttons for AM/PM and places, the Gemini backup, and the form always works |
| 8 GB on the graphics card is only just enough for the 9B model | Close games and heavy programs on this PC during the demo. The 4B model is the fallback |
| 16 GB RAM: APK build, virtual phone and AI together are too much | Never run all three at once |
| Tunnel: new address after each start and no uptime promise from Cloudflare | Change the address in the app. Tailscale gives a fixed address, but needs an account and an app on the phone |
| Campus Wi-Fi blocks the tunnel | Use mobile data |
| While the tunnel is on, anyone with the address can reach the login page | It is off unless you start it. Only dummy data, limited login attempts, no admin password in Git |
| Home Wi-Fi traffic is not encrypted (`http`) | Fine for dummy data. The tunnel uses `https` |
| A new Flutter package doesn't fit this Android setup | Step 4 tests this early. Every package has a simpler replacement |
| From 2027 on, Google makes phones refuse apps from developers that are not registered | Install the APK some days before the demo. With a USB cable it stays allowed, see the README |
| Your business model or design changes things later | Rules, theme and AI provider are each in one place |
| My usage limit or a power cut stops me at night | `PROGRESS.md` shows the last finished step, and I continue from there |

---

## 11. Assumptions

From your brief:

- (assuming) The app is set in Islamabad, timezone Asia/Karachi.
- (assuming) There are three roles: rider, driver and a simple admin.

Mine:

- (assuming) The demo is at the university, with this PC left on at home. You told me it will be on an Android phone, but not where.
- (assuming) The app keeps the name Carp, and its text is in English. The agent answers in the language the rider uses, English or Roman Urdu.
- (assuming) One role per account. The admin account comes from the dummy data, so nobody can sign up as admin.
- (assuming) Any email can sign up, and no confirmation email is sent. The owner wants it to stay like this.
- (assuming) Places come from a saved list for Islamabad and Rawalpindi.
- (assuming) The live map uses OpenStreetMap (asked for by the owner, because it is free). It shows the driver from 1 hour before the pickup until the ride ends, at most 6 hours after the pickup time. Only the rider, the driver and the admin see it.
- (assuming) Only the newest position of a driver is kept, for 10 minutes. There is no history.
- (assuming) The map draws a straight line between the places, not the way on the roads. The rider's own position is not used.
- (assuming) Distance is the straight line between two places times 1.3.
- (assuming) Fares until you give me the business model: car Rs 150 plus Rs 50 per km, bike Rs 60 plus Rs 22 per km, 10% commission.
- (assuming) Payment is cash to the driver, outside the app.
- (assuming) The rider can cancel free of charge before the ride starts. The driver can cancel an accepted ride too, free of charge.
- (assuming) A request that no driver accepted is cancelled 15 minutes after its pickup time.
- (assuming) A driver can't accept two rides whose pickup times are less than 60 minutes apart.
- (assuming) A driver may start an accepted ride at any time, even before its pickup time. That also makes a demo possible without waiting.
- (assuming) The rider pays the estimated fare. The price does not change on the way, whatever way the driver takes.
- (assuming) Rider and driver see each other's phone number only from accepting until the ride is over. Before that, drivers see only the rider's first name. The exception is a driver who offers a ride: riders who search near that route see the number, because they should be able to call first (asked for by the owner).
- (assuming) An offered ride is for one rider and that rider's group. Seats are not shared between strangers. It costs the normal fare of the driver's route.
- (assuming) Who takes an offered ride has booked it at once. The driver does not confirm again.
- (assuming) "Nearby" is 2 km in a straight line, for the pickup and the drop-off.
- (assuming) A driver who cancels a ride can't take the same ride again.
- (assuming) Ratings show as an average. Only the admin reads the comments.
- (assuming) A login lasts 30 days.
- (assuming) Without a number, it is 1 passenger. Without a date, it is today if the time is still ahead. The booking card shows both.
- (assuming) Without a vehicle wish, it is a car.

---

## 12. Not in this plan

These wait for your documents: business model details, your own user flows and UI design, and the teacher's full testing list (integration, system, reliability, security, performance). The scope document, slides, user manual and demo video come after the app works.

---

## 13. Changed while building

| Plan | Now | Why |
|---|---|---|
| 6 tools for the AI | 7, with `change_booking` | Riders write "make it 9". Without this tool, the AI booked a second ride or only said that it changed something |
| The AI answers or uses a tool | If it only talks, it has to fill in a form (7.3) | The local AI often wrote "I am booking your ride" without doing it |
| The AI knows which ride the rider means | The backend finds it out from the rider's words (7.3) | With two rides in one chat, the AI often changed the wrong one |
| Every message goes to the AI | Answers to a question with buttons don't (7.3) | It is faster, and the AI has nothing to add there |
| The agent books by itself | It first shows offered rides nearby, or asks if it should post the ride | The owner asked for this on 31 December 2026 |
| No ratings, notifications, "Forgot password" or cancelling by drivers | Built | The same |
| 40 test chats | 203 | Every mistake that I found became a new test. The new places, the rides nearby and attacks on the AI got their own chats |
| About 60 places, only a few of them in Rawalpindi | 395 | The owner asked for all sub-sectors, such as I-8/1 to I-8/4, and for the housing societies of Rawalpindi |
| The AI asks which place is meant | The backend asks, with one button for each place (`places-said.ts`) | "Askari" or "Bahria Town" can be many places, and the AI may not choose one by itself |
| `providers/gemini.ts` | Not built | There was no Gemini key |
| A test with two real AI providers | The local AI, and a scripted one in the tests | The same reason |
| Internet tunnel | Built. It works since 1 January 2027, but did not in the night before | See [BLOCKED.md](BLOCKED.md) |
| Some file names in section 9 | `001_places.sql`, `session_store.dart`, `ride_widgets.dart`, `admin_lists.dart` and `admin_overview_screen.dart`. Riders and drivers share `my_rides_screen.dart` | They fit the final content better |
