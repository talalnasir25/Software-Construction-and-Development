# Load test of the backend

Run on 2027-01-01 with `npm run test:load` in the folder `backend`, on the PC that runs Carp: AMD Ryzen 5 3600 6-Core Processor, 16 GB of memory.
The database held 50,000 past rides, 3,000 riders and 300 drivers. Every pretend phone asked for the same things as the app, and as often. 60% were riders, 40% drivers. The AI was off: its speed is in [ai-test](ai-test/).

**Passed: 0 failed requests, and with 200 phones 95% of the answers came within 38 ms (the goal is 200 ms).**

| Load | Requests per second | Failed | Usually (ms) | 95% within (ms) | At most (ms) | Memory of the backend (MB) |
|---|---|---|---|---|---|---|
| 50 phones, as often as the app asks | 25 | 0 | 6.2 | 34 | 52 | 129 |
| 200 phones, as often as the app asks | 100 | 0 | 6.3 | 38 | 89 | 160 |
| 500 phones, as often as the app asks | 253 | 0 | 7.3 | 48 | 153 | 213 |
| 50 requests at the same time, without a break | 508 | 0 | 81 | 207 | 290 | 229 |

## Every kind of request, with 200 phones

| Request | Number | Failed | Usually (ms) | 95% within (ms) | At most (ms) |
|---|---|---|---|---|---|
| Book a ride | 75 | 0 | 8.1 | 19 | 64 |
| Driver's position | 320 | 0 | 3.3 | 5.7 | 60 |
| Is a ride live? | 105 | 0 | 2.8 | 5.2 | 12 |
| My rides | 240 | 0 | 4.1 | 9.1 | 14 |
| New requests | 319 | 0 | 11 | 16 | 20 |
| One ride with the live map | 479 | 0 | 7.0 | 11 | 68 |
| Price | 120 | 0 | 3.0 | 6.2 | 9.9 |
| Ride history | 69 | 0 | 7.5 | 12 | 15 |
| Rides nearby | 120 | 0 | 41 | 51 | 89 |
| Search for a place | 156 | 0 | 7.5 | 11 | 17 |

Logging in is slow on purpose, so that guessing passwords takes long. With 20 logins at the same moment, the first answer came after 297 ms and the last after 1451 ms.
