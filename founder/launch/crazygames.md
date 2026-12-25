# CrazyGames submission sheet

**Not ready to submit (2026-12-25).** Read in full on that day: their requirements and the developer terms of 18 August 2025 (`docs/legal/web_release_review.md` has them clause by clause). Four things stand in the way, and itch.io (`itch.md`) comes first:

1. **Size.** Without the SDK the whole build may be 50 MB; Mera is 72 MB. With the SDK 250 MB is allowed, of which 50 MB before play starts; the SDK is a new dependency.
2. **Liability.** The developer pays for any claim of infringement, with no upper limit. A lawyer first.
3. **Ads.** None in the basic launch. The full launch is theirs to decide and needs their SDK; no page says that ads inside the game are compulsory then, and without them there is no pay. The title says "no ads", so ask them first whether such a game may have a full launch.
4. **Links.** The catch card and "Challenge a friend" carry our page's address, which their rules do not allow. A build for them has to leave these out.

The second channel in `founder/demand_2026-12.md`. CrazyGames is chosen over Poki for now: CrazyGames takes a first ("basic") launch without its SDK, while Poki asks for its SDK in every release, keeps its developer tools in a closed beta, asks for web exclusivity and, by a third-party guide, an initial download under 8 MB (Mera's is about 48 MB). Sources: docs.crazygames.com (requirements, technical requirements, FAQ), sdk.poki.com (requirements), and the app.cinevva.com guides for both (third party, 2026), read 2026-12-11.

## What the owner must do

1. Get the lawyer's answers to questions 11 and 12 of `docs/legal/open_items.md`, ask CrazyGames whether a game without ads may have a full launch, then make a developer account. Registering accepts the developer terms.
2. Upload `mera_web.zip`: the release web build with the debug folder left out. Rebuild it from the repository root with the commands below.
3. Answer their question about AI as `itch.md` does, if they ask it.
4. Fill in the fields below and submit for the basic launch.

```
mkdir -p build/web && godot --headless --path game --export-release Web
cd build/web && zip -r ../mera_web.zip . -x "debug/*"
```

## Fields

| Field | Value |
| --- | --- |
| Title | Mera |
| Short description (en) | Realistic shore fishing at 19 real places, from the Galata Bridge in Istanbul to a pier in Martinique. No ads, no energy, no paying to catch more. |
| Description (en) | Fish from real bridges, quays, rocks and beaches in six countries. What bites depends on the place, the month, the time of day, your depth and your tackle; push the line too hard and it breaks. Small fish go back: legal sizes follow each country's rules (for Greece, unofficial guides). Walk the shore, sell your catch, buy tackle, fill your log, and go after the big fish the locals talk about. |
| Languages | English, Turkish, Spanish, Portuguese (the game follows the browser's language; it can be changed in Settings) |
| Category | Sports (fishing) or Simulation |
| Tags | fishing, simulation, realistic, relaxing, 3D |
| Orientation | Landscape (16:9 design, 1280x720) |
| Devices | Desktop and mobile browsers |
| Controls | Mouse or touch. Hold "Cast" to cast, tap "Strike" when a fish takes, hold the reel pad to reel, drag the drag slider; on a phone, the rod can follow the phone's motion. |
| Age | Fishing with no violence beyond landing a fish; PEGI 12 is CrazyGames' limit |
| Monetisation | None in this build (no ads, no purchases) |

## What was checked (2026-12-11; the size again on 2026-12-25)

- **Size.** 15 files, 72 MB unpacked (`index.wasm` 43.7 MB, 9.5 MB gzipped; `index.pck` 28 MB); the zip is 35.5 MB. Their limits (docs.crazygames.com, read 2026-12-25): 50 MB for the first download, 250 MB in all with the SDK and 50 MB in all without it, 20 MB for the first download to be shown on phones' home page. Whether they count packed or unpacked is not written.
- **Inside another site's frame.** The release build was played in a frame on a different origin, the way a portal shows it. The title, one tap to the rail and a cast all worked, and a reload kept the save. The only console messages were about motion: the frame did not allow the accelerometer, so the phone-motion rod is off and play is by touch. A portal that sets `allow="accelerometer; gyroscope"` on its frame keeps it.
- **Gameplay rule "land new users in gameplay immediately".** One tap from the title to the rail; the first trip shows only Cast and Strike.

## Open, for the owner

- **The SDK at full launch.** If CrazyGames invites Mera to a full launch, its SDK is required. That is a new dependency and a script loaded from their servers, so it needs the owner's approval then.
- **The installable app inside a portal.** The release build is an installable web app with a service worker. In the portal's frame it registered and did no harm. Turning it off for a portal build would change the export settings, which needs the owner's approval; it is not needed for the basic launch.
