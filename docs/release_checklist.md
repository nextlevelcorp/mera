# Release checklist

Nothing ships to a store until all four gates are closed and recorded here (spec 6.6). Prepared 2026-11-19 (roadmap R15, part 1), gone through again on 2026-12-25 when the game's own work was finished: what is true, what is missing, and which steps are the owner's. Every step that spends money, adds a dependency, changes CI or export settings, touches player data or publishes is the owner's call (CLAUDE.md, NEEDS MY GO-AHEAD FIRST).

Status words: **Done**, **Partial**, **Open**, **Owner** (needs the owner's approval, or something only the owner has).

## Gate 1. Full test pass and audit

| Item | Status | Notes |
| --- | --- | --- |
| Unit tests pass in CI on every pull request | Done | Over 900 tests on 2026-12-25; the job also fails on a `SCRIPT ERROR` or `Parse Error` line in the output |
| Web build exports and deploys to GitHub Pages | Done | `.github/workflows/ci.yml`; the release preset excludes `tests/*` and `debug/*` and CI checks it; "Web Debug" lives under `/debug/` |
| Every panel in four languages at 1280x720 and 844x390 | Done | 2026-12-25, by script: title, thanks, guide, map, hut, the year, four streets with shop, bag, album, wait and every conversation, and the fishing screen with every rig: no text cut or off the screen |
| Stability | Done in the browser and headless | 2026-12-25: all nineteen places with a cast, a bite and a landing in one run, and five trips to the water and back in Chromium: no error, memory level. A closed page keeps the trip; a page that lost its picture starts again (`architecture.md` 3) |
| Played in the browser at 1280x720 and a phone landscape size | Done for each update | A software renderer at about one frame a second: it shows faults, not speed or feel |
| Frame rate on the test phones | **Owner** | Last measured on 2026-11-17 on the owner's iPhone: 58 on average, 47 at the worst 1%, before the realistic people, the weather and the new places. The debug menu shows the numbers. Slow phones get a smaller 3D picture by themselves (`architecture.md` 6) |
| Save migration | Done | Every version from 1 to 7 is read; the old file is copied to `save.json.bak` first; a code carries the save to another phone |
| Localisation en, tr, es, pt | Done, not reviewed | `test_localisation.gd` fails on a missing key or a value that a language formats differently. No native speaker has read the Spanish and the Portuguese |
| Tester round (5 anglers, 5 non-anglers, `prd.md` 9, `tester_kit.md`) | **Owner** | The one check nothing here replaces: nobody but the owner has played it |
| Real phones: motion, sound, share sheet, save code, text size | **Owner** | Motion works on the owner's iPhone. Android is untested |

### The owner's ten minutes with a phone
What no computer here can see. Use the /debug/ build for the first two and the plain one for the rest.
1. Title: open the debug menu at the water and note the frame rate (average and worst 1% over a minute) at Galata, Saint-Malo in the rain and Les Anses-d'Arlet.
2. Heat and battery after ten minutes at one place.
3. The smallest texts: the guide, a catch card, the bag. Can they be read at arm's length?
4. Sound: the volume slider, the reel under load, rain, the gulls. Nobody has listened to the recordings of 2026-12-23 yet (`reference_docs.md`).
5. Close the page in the middle of a trip after keeping a fish, open it again: the fish is in the bag.
6. Leave the game for another app for a few minutes and come back.
7. Settings: copy the save code, paste it on another phone.
8. Share a catch card.
9. iPhone, in Safari: the title shows a yellow key, "Don't lose your save". Follow its three steps and check that the copy on the home screen holds your fish, and that its own title no longer shows the key.

## Gate 2. Security audit

Scan of the repository and the release build on 2026-12-25 (first one 2026-11-19). A separate thread audits before release (`security.md`); this table is its starting point.

| Item | Result |
| --- | --- |
| Network calls from the game | None: no `HTTPRequest`, `HTTPClient`, `WebSocket`, `fetch` or beacon in `game/` |
| Secrets in the repository | None found in the files; only `.env.example` (names, no values) is tracked; no keystore, certificate or `.env` in the history |
| Debug menu in the release build | Absent; CI checks it. The names of test files stay in the engine's list of resources, their contents do not |
| Text from outside | A challenge code in the address is checked field by field against the game's own data (`Challenge.decode`). A save code has a size limit, a checksum and the save's own reading rules, and is JSON only (`SaveCode`). Neither is run as code; text handed to the page's scripts goes through `JSON.stringify` |
| Page scripts (`JavaScriptBridge`) | Phone motion, share sheet, clipboard and file for the save code, the challenge link, reduced motion, app update, and the restart after a lost picture. All are fixed texts in the source |
| Dependencies and actions | Godot 4.4.1 pinned in `.godot-version`; CI uses GitHub's own Actions pinned to a major version. No Godot plugins or addons |
| Third-party assets | CC0, and two sounds under CC BY 3.0 credited in the game with the licence's text; public-domain map and height data. Each has a row in `reference_docs.md`. The Poly Haven pages could not be opened from the build environment: **Open**, look at each before release |
| Player data | On the player's device only (`user://save.json`, IndexedDB on the web), unless the player copies the save code |
| Full audit | **Owner**: starts the separate security thread |

## Gate 3. Store and legal

| Item | Status | Notes |
| --- | --- | --- |
| Developer accounts | **Owner** | Google Play: a one-time fee. Apple Developer Program: a yearly fee. Both cost money. The web build needs neither |
| Age rating questionnaires | Open | Fishing, no violence beyond catching fish, no ads, no purchases, no network. Answered at submission |
| Privacy policy | Draft | `docs/legal/privacy_notice.md` (GDPR Art. 13) and `docs/legal/kvkk_aydinlatma_metni.md` (KVKK Art. 10). Need the controller's name and contact, a lawyer's reading and a public address; then a link in the game |
| Data-safety forms (Play) and privacy labels (App Store) | Open | "No data collected" while the game has no network code |
| Attribution and licence notices | Done | The thanks name every source, and "Licence texts" holds the engine's notice, its libraries' and fonts' and the CC BY 3.0 text (2026-12-24) |
| Legal reading of the Tebliğ 6/2 text (article 31 of Law 5846) and of the open fishing rules | **Owner** | Four questions in `spot_research.md` (R17, second pass): Spain's inner waters, Italy and the EU sizes, the picarel, Greece. The Canary Islands' day limits could not be read. The game says where its text is not the official one |
| Names, brand, store text and art | Open | The name "Mera" has not been checked for trademark or store collisions. The page's description and the shared link name all the shores (2026-12-25) |
| Game content labelled | Done | Every record carries a source or `design_fill`; fictional people say so in `data/npcs.json` |

## Gate 4. Owner sign-off

Open. The owner signs after gates 1 to 3 are closed and recorded here, and names the version (the build says 0.0.1).

## Order of work for R15

1. **Part 1 (this document and `android_spike.md`)**: what is needed, nothing installed or changed. Done 2026-11-19.
2. **Part 2, the Android spike** (owner approved 2026-11-19; the preset is in; the SDK needs `dl.google.com` on the network list and there is no phone or emulator to run it): see `android_spike.md`.
3. **Part 3, iOS**: needs a Mac with Xcode (the owner's machine) and the paid account. Not before the Android spike works.
4. **Part 4, the gates above**, one by one, each recorded here.
