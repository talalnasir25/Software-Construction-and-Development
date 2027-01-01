# Carp

An Android app for booking rides in Islamabad. A rider fills in a form, or just writes "I need a ride from G-11 to COMSATS tomorrow at 8", and an AI agent shows rides that drivers offer nearby, or posts the ride for all drivers. A driver accepts and completes it, the rider follows the driver on a live map, and both rate each other. An admin sees all users and rides.

**The PC must be on while the app is used.** The phone only shows the screens. The database, the backend and the AI run on this PC. All data is made up, and no real money is involved.

- [Start and stop](#start-and-stop)
- [Put the app on your phone](#put-the-app-on-your-phone)
- [Demo logins](#demo-logins)
- [Before a demo](#before-a-demo)
- [The live map](#the-live-map)
- [Emails and notifications](#emails-and-notifications)
- [Common problems](#common-problems)
- [Change something](#change-something)
- [Demo data and the database](#demo-data-and-the-database)
- [Build and test](#build-and-test)
- [Set it up on another PC](#set-it-up-on-another-pc)

## Start and stop

Double-click one of these files in this folder:

| File | What it does |
|---|---|
| `start.cmd` | Starts the database, the AI and the backend, then shows the address and a code for the phone |
| `stop.cmd` | Stops all of them |

The app works after a few seconds. Booking by chat needs the AI, which takes about 2 minutes for the first start after switching on the PC. The booking form works in the meantime.

You can close the window afterwards, everything keeps running. Starting twice does no harm.

## Put the app on your phone

Any phone with Android 7 or newer works. **Do this some days before a demo, not on the same day:** from 2027 on, Google makes phones refuse apps from developers that are not registered. If that happens, use a [USB cable](#with-a-usb-cable).

1. Copy `D:\SCD-Mobile-App\APK\Carp.apk` to the phone, for example with a USB cable, and tap it there.
2. Android asks for permission to install from this source. Allow it. If Play Protect warns you, choose **Install anyway**. It warns because the app is not from the Play Store.
3. Connect the phone to the same Wi-Fi as the PC, and run `start.cmd`.
4. Point the phone's camera at the code in the window and open the link. Then tap **Open in Carp**, **Test and save** and **Continue**.

No camera at hand? Type the address from the window into the app. It is under the button with the small server, at the top of the login page.

**In another place than at home?** Right-click in this folder, choose **Open in Terminal**, and run this. It gives the PC an internet address, and the code then holds that address:

```
.\start.cmd internet
```

- The PC stays at home, switched on and online.
- The address changes at every start, so scan the new code each time.
- While it is on, everyone who knows the address can open Carp. `stop.cmd` switches it off.
- It uses a free service from Cloudflare that works since 1 January 2027, but did not in the night before. [docs/BLOCKED.md](docs/BLOCKED.md) says what to do if that happens again.

### With a USB cable

Use this if the phone refuses the APK, or if there is no Wi-Fi.

1. On the phone, open **Settings > About phone** and tap **Build number** seven times. Then switch on **USB debugging** in the new menu **Developer options**. Some phones, such as Xiaomi, also have a switch **Install via USB** there. The names differ a little from phone to phone.
2. Connect the phone to the PC and tap **Allow** on the phone.
3. Right-click in this folder, choose **Open in Terminal**, and install the app:
   ```powershell
   ..\..\tools\android-sdk\platform-tools\adb.exe install -r ..\..\APK\Carp.apk
   ```
4. Only without Wi-Fi: run this too, and enter `http://localhost:3000` as the server address in the app. Repeat it each time you connect the cable.
   ```powershell
   ..\..\tools\android-sdk\platform-tools\adb.exe reverse tcp:3000 tcp:3000
   ```

Google allows this way without registration and without waiting. The other way is a setting on the phone that takes 24 hours: see [Google's answers](https://developer.android.com/developer-verification/guides/faq).

## Demo logins

The login page has a button for each of these four. The password is always `demo1234`.

| Role | Email |
|---|---|
| Rider | `ayesha.tariq@example.com` |
| Rider | `hamza.rauf@example.com` |
| Driver with a car | `kashif.gill@example.com` |
| Driver with a motorbike | `naveed.lodhi@example.com` |

The **admin** has no button, because its password is private. The email is `admin@example.com`. For the password, open `backend\.env` with Notepad: it is next to `ADMIN_PASSWORD`.

New riders and drivers can also sign up in the app.

## Before a demo

1. Close games and other heavy programs. The AI needs almost the whole graphics card.
2. Run `scripts\demo-data.cmd` for fresh data. Rides have dates, so old demo data looks empty after a few days. **This deletes all accounts and rides.**
3. Run `start.cmd` (or `.\start.cmd internet`) and wait for "AI: ready".
4. Connect the phone and book one ride as a test.

A tour that shows everything:

1. Log in as rider Ayesha. In **Chat**, write `I need a ride from G-11 to COMSATS tomorrow at 8`, then tap **8:00 AM**. Drivers already offer rides near this route, so you see them with a phone number. Tap **Take this ride**.
2. Write `I want to go from PWD to COMSATS`, without a time. The rides of Soan Garden, which is next to PWD, show up too.
3. Write `F-10 to Saddar tomorrow 9 pm`. Nobody offers that, so Carp asks if it should post your ride. Tap **Yes, post it**.
4. Try Roman Urdu: `kal shaam 5 baje F-7 se Faisal Mosque jana hai, 2 log`. Say `haan` to post it. Then change it: `6 baje kar do`, and tap **6:00 PM**. Then cancel it: `cancel kar do`.
5. Log out and log in as driver Kashif. Accept a ride, start it and complete it. Then rate the rider. In **Offers**, offer a ride of your own.
6. Show the [live map](#the-live-map).
7. Log in as admin and open **Overview**, **Rides** and **Users**.

## The live map

Every ride page shows a map with the pickup and the drop-off. From 1 hour before the pickup until the ride ends, it also shows the driver, and it updates every 5 seconds. A tap opens it on the full screen. The map comes from OpenStreetMap: free, without an account or a card. The phone needs internet for it. Without internet, only the points show.

The driver opens the ride and taps **Share my location** once. Later rides share it by themselves, also while another app is open. After the ride it stops. If Carp may show notifications, Android shows one during that time. The PC only keeps the newest position. It deletes it when the ride ends, or after 10 minutes without a new one.

**With two phones:** book a ride for within the next hour on one, accept it as a driver on the other, and tap **Share my location** there.

**With one phone,** the PC can play the driver:

1. As rider Ayesha, book a car for about 20 minutes from now, for example from PWD to COMSATS.
2. Log in as driver Kashif and accept it. Log in as Ayesha again and open the ride.
3. Double-click `scripts\demo-drive.cmd`. Kashif's car drives to the pickup, which takes 90 seconds.
4. For the second part, start the ride as Kashif and run the file again. The car then drives to the drop-off.

The dotted line is a straight line, not the real way on the roads.

## Emails and notifications

Both are free and off until you set them up, because they need a Google account of yours. Everything else works without them. `start.cmd` shows at the end if they are ready.

**Notifications when the app is closed** (about 10 minutes, no card needed):

1. Open [console.firebase.google.com](https://console.firebase.google.com), log in and create a project. Any name is fine, and Google Analytics can stay off.
2. Add an app, choose **Android**, and enter the package name `pk.edu.comsats.carp_app`. Tap **Register app** and download `google-services.json`. Skip the steps after that.
3. Open **Project settings > Service accounts** and choose **Generate new private key**. This downloads a second file.
4. Move both files into `backend\firebase`. Then run `stop.cmd` and `start.cmd`.
5. Open the app on the phone, log in and allow notifications. You don't need a new APK.

The second file is a secret key. Git ignores it. Never send it to anyone.

**Emails for "Forgot password"** (about 5 minutes):

1. Use a private Gmail account, not one of a school. Switch on [2-Step Verification](https://myaccount.google.com/security).
2. Create an [app password](https://myaccount.google.com/apppasswords). Google shows 16 letters.
3. Open `backend\.env` with Notepad. Write the Gmail address after `MAIL_USER=` and the 16 letters after `MAIL_PASSWORD=`. Then run `stop.cmd` and `start.cmd`.

The demo accounts have no mailbox. For them, the app shows the code on the screen, so you can show "Forgot password" without any setup.

## Common problems

| Problem | What to do |
|---|---|
| "Can't reach the server" | Is the PC on, and did you run `start.cmd`? Is the phone on the same Wi-Fi, not on mobile data? If so, the address may have changed: scan the code again |
| The phone is on the same Wi-Fi and still can't connect | Windows may treat the Wi-Fi as public. Open Settings > Network & internet, choose your network, and set it to **Private network**. On a new PC the firewall rule is missing too, see [below](#set-it-up-on-another-pc) |
| "App not installed", or a conflict with an existing package | An older Carp with another signature is on the phone. Uninstall it, then install again |
| The phone refuses the APK because the developer is not verified | Install it with a [USB cable](#with-a-usb-cable) |
| "Chat booking isn't available right now" | Wait 2 minutes after the start. If it stays, close games and heavy programs, then run `stop.cmd` and `start.cmd`. The form always works |
| The driver sees no requests | Is the switch at the top on? A driver only sees rides that fit the vehicle, and none within an hour of a ride that is already accepted. After a few days, load fresh demo data |
| The map is empty, only the points show | The phone has no internet. The map pictures come from OpenStreetMap, not from the PC. When the internet is back, the map fills up by itself |
| The rider does not see the driver on the map | The driver has to open the ride and tap **Share my location**. It works from 1 hour before the pickup. In a building, GPS can take a minute |
| No notification arrives | Does `start.cmd` say "Notifications: ready"? Did you allow them on the phone, and log in there? If you closed Carp with **Force stop**, open it once. Xiaomi, Oppo and Vivo phones often need **Autostart** switched on for Carp |
| The email with the code does not arrive | Look in the spam folder. `start.cmd` says if emails work. After you change your Google password, you need a new app password |
| The chat shows no nearby rides | A driver has to offer one first, within 2 km of both places. With a time, only rides within 2 hours of it count. Fresh demo data has some for the next two days |
| "Another program is already using port 3000" | Close that program, or change `PORT` in `backend\.env` |
| `.\start.cmd internet` shows a message about Cloudflare | Try again later. At home, the normal `start.cmd` works without it |
| The internet address worked and then stopped | The PC slept, lost its internet or was restarted. Run `.\start.cmd internet` again and scan the new code |
| "Too many wrong tries" | Wait 15 minutes, or run `stop.cmd` and `start.cmd` |
| Power cut | Switch the PC on and run `start.cmd`. Saved rides are still there |

The programs write down what they do in `D:\SCD-Mobile-App\tools\logs`.

## Change something

After a change in the first four rows, run `stop.cmd` and `start.cmd`.

| What | Where |
|---|---|
| Fares, commission, cancellation fee, time limits, how near a nearby ride is, when the live map starts, only COMSATS emails | `backend\config\business-rules.json` |
| Places | `backend\db\seed\locations.json` |
| Passwords, port, AI model, AI off (`AI_PROVIDER=off`) | `backend\.env` |
| What the AI is told | `backend\src\ai\instructions.md` |
| Colours, light and dark | `carp_app\lib\theme\app_theme.dart`, then build a new APK |

**To add a place,** copy a line in `locations.json` and change it. A right-click in Google Maps shows the two numbers for the position. Every name and nickname may be there only once. Run `npm test` in `backend` afterwards, because it checks the whole list. **To remove a place,** delete its line. It then disappears from the app, unless a ride goes there.

`backend\.env` holds passwords and is not in Git. Never send it to anyone or paste it into a chat.

## Demo data and the database

| Command | What it does |
|---|---|
| `scripts\demo-data.cmd` | Deletes all accounts and rides, then creates 25 riders, 10 drivers with vehicles, 200 past rides with ratings, 8 upcoming ones and 9 offered ones. It asks first |
| `scripts\demo-drive.cmd` | Moves a demo driver along the route of a ride, for [the live map](#the-live-map) |
| `scripts\demo-data.cmd dump` | Saves the demo data as `backend\db\dump\carp-demo-data.sql` |

To load the dump into a new, empty database called `carp_copy`, run this in PowerShell in this folder, while Carp is running. The password is next to `PGPASSWORD` in `backend\.env`.

```powershell
$bin = "..\..\tools\postgres\bin"
& $bin\createdb.exe -h 127.0.0.1 -p 5433 -U carp carp_copy
& $bin\psql.exe -h 127.0.0.1 -p 5433 -U carp -d carp_copy -f backend\db\dump\carp-demo-data.sql
```

To look at the real data, for example at the newest rides:

```powershell
& $bin\psql.exe -h 127.0.0.1 -p 5433 -U carp -d carp -c "SELECT id, status, pickup_at, booked_by FROM rides ORDER BY id DESC LIMIT 5"
```

## Build and test

| Command | What it does |
|---|---|
| `scripts\build-apk.cmd` | Builds the app and saves it as `D:\SCD-Mobile-App\APK\Carp.apk`. Takes 1 to 5 minutes. Run `stop.cmd` first, because it needs a lot of memory |
| `npm test` in `backend` | 197 tests of the backend, also for security and for crashes. They use their own database. Carp must be running. Close games first, because they can make a test run out of time |
| `flutter test` in `carp_app` | 55 tests: the newest screens and the map, and every page on four screen sizes with normal and with very large text. Backend and GPS are only pretend. Run `. D:\SCD-Mobile-App\tools\env.ps1` first |
| `npm run test:load` in `backend` | Up to 500 pretend phones use the backend at the same time. Takes about 2 minutes and saves the result in `docs\load-test.md` |
| `npm run test:ai` in `backend` | Sends 203 chats to the real AI and saves the result in `docs\ai-test`. Takes about 10 minutes |

**Keep a copy of `tools\signing` and `carp_app\android\key.properties`.** They sign the APK. Without them, a new version can't be installed over the old one.

## Set it up on another PC

You need Windows 11, 16 GB of memory and about 12 GB of free space, or 30 GB if you also want to build the APK there. The AI model needs a graphics card with 8 GB. Without one, set `AI_PROVIDER=off` in `backend\.env` and use the form.

1. Create a folder, for example `D:\SCD-Mobile-App`, and copy the folder `code` of this PC into it, for example with a USB stick. Or clone it from GitHub:
   ```
   git clone https://github.com/talalnasir25/Software-Construction-and-Development D:\SCD-Mobile-App\code
   ```
2. Install [Node.js 24](https://nodejs.org) or newer.
3. Create the folder `D:\SCD-Mobile-App\tools` and put these programs into it. The first two are needed.

| Program | Unpack or save it so that this file exists |
|---|---|
| [PostgreSQL 18.7](https://get.enterprisedb.com/postgresql/postgresql-18.7-4-windows-x64-binaries.zip) (the zip holds a folder `pgsql`: rename it to `postgres`) | `tools\postgres\bin\pg_ctl.exe` |
| [Ollama 0.40.26](https://github.com/ollama/ollama/releases/download/v0.40.26/ollama-windows-amd64.zip) | `tools\ollama\ollama.exe` |
| [cloudflared](https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-windows-amd64.exe), only for the internet address (rename the file) | `tools\cloudflared\cloudflared.exe` |
| [Flutter 3.47.8](https://storage.googleapis.com/flutter_infra_release/releases/stable/windows/flutter_windows_3.47.8-stable.zip), only for building the APK | `tools\flutter\bin\flutter.bat` |
| Android SDK, only for building the APK. The easiest way is [Android Studio](https://developer.android.com/studio), which also brings Java | `tools\android-sdk\platform-tools\adb.exe` |

4. Download the AI model (6.6 GB). In PowerShell, in the folder of this README:
   ```powershell
   powershell -ExecutionPolicy Bypass -File scripts\ai.ps1 download
   ```
5. Allow phones in your home network to reach the PC. In PowerShell **as administrator**:
   ```powershell
   New-NetFirewallRule -DisplayName "Carp backend (home network only)" -Direction Inbound -Protocol TCP -LocalPort 3000 -Profile Private -Action Allow
   ```
6. Double-click `start.cmd`. The first start creates the database and the passwords by itself.
7. Run `scripts\demo-data.cmd` for the demo accounts.

An APK that is built on another PC gets another signature, unless you copy the signing files too.

## More

- [docs/PLAN.md](docs/PLAN.md): how everything fits together, the database, the API, the AI agent and every assumption
- [docs/PROGRESS.md](docs/PROGRESS.md): what is finished and how it was checked
- [docs/BLOCKED.md](docs/BLOCKED.md): what is still waiting for something
- The app was tested on Android only. The `ios` and `web` folders are Flutter's defaults.
- The old carpool version is saved in Git under the tag `carpool-demo`.

Map and place positions © [OpenStreetMap](https://www.openstreetmap.org/copyright) contributors. Some sub-sectors are missing on that map, so their positions are calculated from the sectors around them. Icons: Material Icons, Apache License 2.0.
