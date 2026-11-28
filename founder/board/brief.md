# Board brief: Mera

## The idea (founder/idea.md)
- What it is: a realistic shore-fishing RPG set at real, sourced places (the Galata Bridge in Istanbul first, now 15 spots in Turkey, Andalusia, Italy, Portugal and Greece), where the bite, the fight and the landing come from depth, feeding time, tackle match and line tension, and the screen shows enough to reason about them.
- Who it is for: hobby anglers who fish from the shore with rod and lure (Turkey first), who play fishing games when they cannot fish and police realism; later cozy/collection players and fishing-curious people.
- What it sells, at what price: the 0.x web build is free (no ads, no timers, no pay-to-win, no loot boxes), a demo and measurement tool; the plan is a one-time paid native release (iOS/Android) at 1.0. Price not set.
- Where and how: online. Phone-first web build on GitHub Pages now; native iOS and Android later. Player acquisition is not decided.
- Budget and constraints: solo owner, about 3 hours a week, building with an AI coding agent; Godot 4.4 web export; no personal data (anonymous counters approved in principle, not yet built); developer accounts not bought; no money spent; no testers or players yet.

## Design pillars (the owner's)
1. Real places, honestly sourced (every value has a source or is labelled a design fill).
2. Realism you can read (outcomes from depth, feeding time, tackle match, line tension).
3. A living shore (motion from forces, springs, particles, noise).
4. Calm, then tense (walking and waiting relaxed; bite and fight short and intense).
5. Collection and mastery, not hypercasual one-tap rounds.

## What exists today (built, playable in the browser)
- A walkable top-down pixel-art world at the Galata Bridge (Eminönü and Karaköy ends, shops, fictional NPC anglers with daily routines, quests, trams, ferries, crowd) and, since 2026-11-25, a second one at the Naples piers. The owner decided one such walkable waterfront per country.
- First-person 3D fishing: cast with aim and power, wait, bite, strike, fight with line tension, drag and reel, landing up the wall (or up a beach), a bucket; false takes from weed and snags; sabiki multi-hooks; float and live bait; a squid jig.
- 15 real spots in 5 countries on a map (Natural Earth coast), each with sourced coordinates, NOAA sea temperatures, species lists from GBIF or studies, legal minimum sizes per jurisdiction, and a skyline computed from the real coast and NASA SRTM heights. Two beaches, rented boats that drift at 5 spots.
- 8 species (horse mackerel, bluefish, bonito, picarel, squid, gilthead, sea bass, white sea bream).
- Economy (selling fish, tackle shop), ranks and badges, weekly goals, rigs that unlock with rank, a bag and a catch log; hand-baiting minigame; localisation in English, Turkish and Spanish.
- 339 automated tests; about 78 pull requests; a debug menu.
- Not yet: any player or tester, analytics counters, a native build tested on a device (an Android APK was built but not run on a phone), a store page, a price, marketing.

## Market research already done by the project (docs/research.md, 2026-11-11, summarised)
- Big fishing games are free-to-play with ads and IAP: Fishing Clash 100M+ installs; several at 10M+; Fishing Planet 5M+.
- Realistic or real-place sims rate 62-84% positive among English Steam reviewers (Fishing Planet 84%, Russian Fishing 4 79%, Fishing Sim World 79%, Professional Fishing 2 77%, Call of the Wild 71%, UFS2 62%); premium ones ($19.99-29.99) 62-77%.
- Monetisation (pay-to-win, ads, energy) is the largest complaint theme in a 117-review mobile sample; premium sims are hit by bugs and abandonment.
- Real anglers police realism: fight length, line logic, lure behaviour, species and place accuracy.
- Some real anglers play sims as a substitute when they cannot fish (thin evidence, ~6 reviews).
- Cozy fishing (Cast n Chill 95%, WEBFISHING 97%) wins on calm and collection but is called shallow/repetitive.
- Real places are common marketing; explicit requests for real shore spots are thin (~4 found, 0 for a game built on sourced local shore spots).
- Steam Fishing tag: 1,765 results, 77% of dated ones from 2023-2026; discovery, not feasibility, is the constraint. Recent hits are hybrids/comedy (How to Fish 95% of 29,893), not realism.
- US: 39.9M anglers 16+ (FWS 2022). Turkey: no official count (a federation quote of ~2M, unverified). Fishing Planet has no Turkish language.
- PRD evidence status: market evidence moderate; demand for this exact concept weak (0 direct requests found).

## Plan as stated
- MVP free on the web, no ads; later a one-time paid native release. Measure demand with anonymous counters (first 100 visitors set a baseline), and a tester round with 5 anglers (pass bar: 4 of 5 call the fight believable).
