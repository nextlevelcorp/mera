# itch.io page

The first public page after the ten testers (owner, 2026-12-25). It is free to open and to host, it counts views and plays by itself, so the game still collects nothing, and it takes a build of this size (up to 1,000 files, 500 MB unpacked, 200 MB a file, by itch.io's HTML5 guide; Mera has 15 files, 72 MB). The owner opens the account, reads and accepts the terms, and presses publish. Claude posts nothing.

## The build

```
mkdir -p build/web && godot --headless --path game --export-release Web
cd build/web && zip -r ../mera_web.zip . -x "debug/*"
```

## Fields

| Field | Value |
| --- | --- |
| Title | Mera |
| Short description | Fish from 19 real shores in six countries, free in your browser. |
| Kind of project | HTML, played in the browser |
| Release status | In development |
| Pricing | No payments. Not "donate" yet: income brings tax and a seller's name, which wait for the lawyer |
| Upload | `mera_web.zip`, "This file will be played in the browser" |
| Embed | Click to launch in fullscreen; 1280 x 720 if a size is asked for |
| Mobile friendly | Yes, landscape, after the owner's ten minutes with a phone |
| SharedArrayBuffer | Off: the game uses one thread |
| Genre | Simulation |
| Tags | fishing, realistic, relaxing, 3d, simulation, sports, singleplayer, atmospheric, touch-friendly |
| Languages | English, Turkish, Spanish (Spain), Portuguese (Portugal) |
| Inputs | Mouse, touchscreen |
| Community | Comments on: this is where players say what is wrong |

The names of the fields may differ a little on the form itself.

## AI disclosure

itch.io asks whether a project holds results of generative AI, also when a person edited them, and marks the page with what is ticked. The honest answer for Mera is **yes**, for:

- **Code**: written with an AI coding assistant.
- **Text and dialogue**: the same, with facts from the sources listed in `docs/reference_docs.md`.
- **Graphics**: no image generator was used. The pictures and models are made by scripts the assistant wrote, from CC0 models (MakeHuman) and textures. As the scripts are AI-written, tick it.
- **Sound**: not ticked for the recordings and the music, which are people's (CC0 and CC BY, named in the game's Credits). A few cues are made by the game's own code.

## Description (English)

> Mera is a shore-fishing game set at real places. Stand at the rail of the Galata Bridge in Istanbul, on the harbour wall of Sesimbra, below the walls of Saint-Malo or on a pier in Martinique, and fish the way people fish there.
>
> **What bites is not luck alone.** The place, the month, the hour, the water, your depth and your tackle decide it, and the game shows you why. Pull too hard and the line breaks. Give too much and the hook falls out.
>
> - 19 real shores in six countries, each with its own fish: 46 kinds in all
> - A fight you can read: tension, drag, runs, jumps, and each kind of fish with its own way of fighting
> - Streets to walk, people with errands, a boat to rent later on, and on every shore one big fish the locals tell stories about
> - Small fish go back: legal sizes and closed seasons follow each country's rules (for Greece, unofficial guides)
> - English, Turkish, Spanish and Portuguese
>
> **No ads, no energy, no paying to catch more.** No account either: your progress stays in your browser.
>
> Mera is in development, made by one person with an AI coding assistant. If you fish, tell me what is wrong with it: that is the most useful comment you can leave.
>
> *Play in landscape, with sound. The first start downloads about 35 MB. The game is not an official source: before you fish for real, check the current local rules.*

## Pictures

In `pictures/`: `cover.jpg` (630 x 500) is the page's cover; `shot_1.jpg` to `shot_6.jpg` (1280 x 720) are the screenshots in their order: the fight, the jump, Martinique, the unhooking, the street of Sesimbra, the map. All of them are the game as it runs, nothing painted over. The English clip goes in the page's video field, which takes a YouTube link.

## Look at once it is up

These could not be checked from here, because they need the page:

1. Does the save last? Inside itch.io's frame the browser treats the game as another site's content. Catch a fish, close the browser, come back the next day, on a phone too.
2. "Challenge a friend": does the link open the game for somebody else? It carries the address of itch.io's frame, not of the page.
3. Sound, fullscreen and turning the phone.
