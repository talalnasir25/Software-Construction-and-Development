# Progress

What is finished, how it was checked, and what comes next. The steps are described in [PLAN.md](PLAN.md).

## Approvals (30 December 2026)

- Plan approved, with Qwen 3.5 9B as the AI model. Fallbacks only if needed: Gemma 4 E4B, then Qwen 3.5 4B.
- Firewall rule "Carp backend (home network only)", TCP port 3000, private network. Added and checked.
- Cloudflare quick tunnel. Approved, runs only when it is started.
- Everything is installed in `D:\SCD-Mobile-App`, nothing new on C:.
- No Gemini key was given, so the cloud backup is not built.

## Steps

| Step | Status | How it was checked |
|---|---|---|
| 1. Save the carpool version | Done | Tag `carpool-demo` opens the old code, work is on branch `ride-booking`, pushed to GitHub since 31 December 2026 |
| 2. Database on D: | Done | PostgreSQL 18.7 runs without admin rights on port 5433. A test row was still there after a stop and a start. Only this PC can connect, and a wrong password is refused |
| 3. Smallest backend | Done | `start.cmd` starts database and backend, `/health` reads the number of places from the database. A second start does no harm, `stop.cmd` leaves nothing running, and a blocked port gives a clear message |
| 4. First APK | Done | The signed APK (52 MB) runs on the virtual phone and shows how many places the database has (82 at that time). A nonsense address and a wrong address give a clear message. Changing the address works without a new APK and is remembered after a restart. 8 of 8 checks passed |
| 5. Sign up, login, roles | Done | On the virtual phone: a rider and a driver with a vehicle sign up, stay logged in after a restart, and log out. A wrong password, a used email and a bad number plate are refused with a reason. A rider gets "403" on driver pages, and nobody can sign up as admin. 10 of 10 phone checks and 7 backend tests passed |
| 6. Places, fare, booking form | Done | On the virtual phone: G-11 Markaz to COMSATS shows 19.0 km, Rs 1,100 by car and Rs 478 by bike, and the ride is one correct row in `rides`. An empty form, an unknown place, a past time and a second booking of the same ride are refused with a reason. 11 of 11 checks passed |
| 7. Driver side, ride status | Done | One ride went from requested to accepted, started and completed on the virtual phone, with the same steps in the database. New requests appear by themselves and cancelled ones disappear. Cancelling works before the start and is refused after it. 14 of 14 checks passed. When two drivers accept at once, exactly one gets the ride (backend test) |
| 8. History and profile | Done | On the virtual phone: a new name and phone number, the vehicle and the ride history were still there after both the app and the backend restarted. A wrong phone number is refused. 11 of 12 checks passed. The missing one, a notice when the PC can't be reached, was built in step 12 |
| 9. Demo data | Done | `demo-data.cmd` creates all places, 1 admin, 10 drivers with vehicles, 25 riders, 200 past and 8 upcoming rides. The file `backend/db/dump/carp-demo-data.sql` was restored into an empty database and gave the same numbers (it holds no admin, because that password is private). The four demo logins and the admin login work |
| 10. Local AI | Done | Qwen 3.5 9B runs on the graphics card and usually answers in 1.8 seconds, at most 4.2. The tests run the same agent with a second, scripted provider. Results: [ai-test](ai-test/ollama-qwen3.5-9b.md) |
| 11. Booking agent | Done | The example asks "8:00 AM or 8:00 PM?" and then books. 149 of 149 test chats were right in the last full test, which was before step 16. That number flatters the agent, because I fixed what failed. On chats that it had never seen, it got 18 of 24 (one wrong booking) and later 18 of 20 right. With a second ride in the same chat it first got only 8 of 16 (seven wrong bookings), and after a rebuild 18 of 20. Of 29 unusual sentences, 19 were right at once. The last two groups had no wrong booking |
| 12. Chat screen | Done | On the virtual phone: the example asks "8:00 AM or 8:00 PM?", a tap on the button books the ride, it shows in My rides, the card changes by itself when a driver accepts, and Cancel works. A Roman Urdu request with all details books at once. With the AI off, the chat says so and the form still books. When the PC can't be reached, a red bar appears and goes away by itself. 19 of 19 checks passed |
| 13. Admin view | Done | Totals, ride list and user list on the virtual phone match the database, with filters and "Show more", in light and dark mode. Riders and drivers are refused. 8 of 8 checks passed |
| 14. Phone access from anywhere | Partly | The QR code of `start.cmd` is readable, its page opens the app with the address filled in, and the app connects only after a tap. 9 of 9 checks passed over the local network. **The internet address does not work yet**, because Cloudflare does not switch it on: see [BLOCKED.md](BLOCKED.md) |
| 15. Final check | Partly | Setting up a fresh copy with only the README works. The tour in the README passed 12 of 12 checks on the virtual phone, and Carp starts again after a simulated power cut. The old carpool files are gone but still in the tag `carpool-demo`. Five small flaws in the backend are fixed, each with a test except the longer admin lists: old rides keep the vehicle they were driven with, a changed ride never replaces one that a driver has just accepted, a lost database connection does not stop the backend, broken requests get a clear answer, and the admin lists go up to 5,000 entries. **Still to do:** the two commands for the USB cable in the README, and a real phone |
| 16. More places | Partly | Asked for by the owner on 31 December 2026. The list has 395 places instead of 82: 265 in Islamabad, among them 115 sub-sectors such as I-8/3, and 130 in Rawalpindi, such as Askari 1 to 14. The names were compared with online lists, and the positions with OpenStreetMap. "Askari" or "Bahria Town" alone leads to a question with one button for each place. A phase counts even if the society has a typo, as in "gulrez phase 3". All 128 backend tests passed. With a game running, one of them first ran out of time, and it passed when repeated. **Still to do:** the test with the real AI, and a look on the virtual phone |
