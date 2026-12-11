# CrazyGames submission sheet

The second channel in `founder/demand_2026-12.md`. CrazyGames is chosen over Poki for now: CrazyGames takes a first ("basic") launch without its SDK, while Poki asks for its SDK in every release, keeps its developer tools in a closed beta, asks for web exclusivity and, by a third-party guide, an initial download under 8 MB (Mera's is about 48 MB). Sources: docs.crazygames.com (requirements, technical requirements, FAQ), sdk.poki.com (requirements), and the app.cinevva.com guides for both (third party, 2026), read 2026-12-11.

## What the owner must do

1. Make a developer account on the CrazyGames developer portal and read its developer terms (files.crazygames.com, developer terms of 2025-08-18). Accepting them is the owner's decision: they cover revenue share and rights.
2. Upload `mera_web.zip`: the release web build with the debug folder left out. Rebuild it from the repository root with the commands below.
3. Fill in the fields below and submit for the basic launch.

```
mkdir -p build/web && godot --headless --path game --export-release Web
cd build/web && zip -r ../mera_web.zip . -x "debug/*"
```

## Fields

| Field | Value |
| --- | --- |
| Title | Mera |
| Short description (en) | Realistic shore fishing at real places: the Galata Bridge in Istanbul, Naples, Genoa, Sesimbra and twelve more. No ads, no energy, no paying to catch more. |
| Description (en) | Fish from real bridges, quays, rocks and beaches in five countries. What bites depends on the place, the month, the time of day, your depth and your tackle; push the line too hard and it breaks. Real legal sizes: release the small ones. Walk the Galata Bridge, sell your catch, buy tackle, fill your log. |
| Languages | English, Turkish, Spanish (the game follows the browser's language) |
| Category | Sports (fishing) or Simulation |
| Tags | fishing, simulation, realistic, relaxing, 3D |
| Orientation | Landscape (16:9 design, 1280x720) |
| Devices | Desktop and mobile browsers |
| Controls | Mouse or touch. Hold "Cast" to cast, tap "Strike" when a fish takes, hold the reel pad to reel, drag the drag slider; on a phone, the rod can follow the phone's motion. |
| Age | Fishing with no violence beyond landing a fish; PEGI 12 is CrazyGames' limit |
| Monetisation | None in this build (no ads, no purchases) |

## What was checked (2026-12-11)

- **Size.** 15 files, 48.4 MB unpacked (`index.wasm` 43.7 MB, 9.5 MB gzipped; `index.pck` 4.3 MB); the zip is 13.3 MB. CrazyGames' limit for the initial download is 50 MB by a third-party guide, so this is close. Check the portal's own figure.
- **Inside another site's frame.** The release build was played in a frame on a different origin, the way a portal shows it. The title, one tap to the rail and a cast all worked, and a reload kept the save. The only console messages were about motion: the frame did not allow the accelerometer, so the phone-motion rod is off and play is by touch. A portal that sets `allow="accelerometer; gyroscope"` on its frame keeps it.
- **Gameplay rule "land new users in gameplay immediately".** One tap from the title to the rail; the first trip shows only Cast and Strike.

## Open, for the owner

- **The SDK at full launch.** If CrazyGames invites Mera to a full launch, its SDK is required. That is a new dependency and a script loaded from their servers, and the SDK exists for ads. It needs the owner's approval then, and a decision about ads that the title's promise rules out.
- **The installable app inside a portal.** The release build is an installable web app with a service worker. In the portal's frame it registered and did no harm. Turning it off for a portal build would change the export settings, which needs the owner's approval; it is not needed for the basic launch.
