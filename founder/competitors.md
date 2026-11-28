# Competitors: Mera

Sources: the project's sourced survey in `docs/research.md` (read 2026-11-11, every figure linked there), plus a web search on 2026-11-28 for shore and saltwater titles. Search snippets are marked; their store pages were not read. Firecrawl returned HTTP 403 for every request on 2026-11-28, so no new pages were scraped.

## 1. The table (most direct first)

| Name | Type | Channel | Price (comparable item) | What it is | Rating (reviews) |
|---|---|---|---|---|---|
| [Sea Fishing Simulator](https://apps.apple.com/us/app/id1496500579) | Direct | iOS | USD 0.99, no ads, no IAP (snippet) | North Sea shore, pier, boat and kayak; 23 species; "realistic or arcade mode with real time of day and weather" (snippet) | not read |
| [SeaCraft](https://apps.apple.com/us/app/id1414443947) | Direct | iOS | not read | Real-time saltwater sim with shore fishing, 22 species (snippet) | 3.0 (2) |
| [Fishing Planet](https://steamcommunity.com/app/380600/reviews/) | Direct | Steam, iOS, Android | Free-to-play with paid travel, licences and IAP | "All waterways are based on real locations" | Steam 84% (29,654); Play 4.76 (84,691) |
| Russian Fishing 4 | Direct | Steam | Free-to-play, premium items | Hardcore realism on real Russian waters | 79% (7,762) |
| [Fishing Sim World: Pro Tour](https://steamcommunity.com/app/834280/reviews/) | Direct | Steam, consoles | USD 19.99 list, seen at 3.99 | Realistic tournament lake sim | 79% (953) |
| Professional Fishing 2 | Direct | Steam | USD 24.99 | Realistic sim (2025) | 77% (450) |
| Call of the Wild: The Angler | Direct | Steam, consoles | USD 29.99 | Open-world realistic fishing | 71% (3,149) |
| [Ultimate Fishing Simulator 2](https://steamcommunity.com/app/1136380/reviews/) | Direct | Steam | USD 19.99 | Realistic sim, many waters | 62% (701) |
| [Fishing Master](https://apps.apple.com/us/app/fishing-master/id6471659176) | Indirect | iOS, Android | Free, IAP, energy | Casual-realistic at named real places | iOS 4.8 (23,918) |
| Fishing Clash | Indirect | iOS, Android | Free, ads and IAP | Arcade fishing at real places | Play 4.74 (1.96M) |
| [The Big One: Fishing RPG](https://apps.apple.com/app/id6758760528) | Indirect | iOS | not read | Casual fishing RPG with a "Rocky Shore" (snippet, © 2026) | not read |
| [Cast n Chill](https://steamcommunity.com/app/3483740/reviews/) | Indirect | Steam | USD 14.99 | Cozy pixel-art fishing, logbook | 95% (5,352) |
| WEBFISHING | Indirect | Steam | USD 4.99 | Social cozy hangout | 97% (50,091) |
| [DREDGE](https://steamcommunity.com/app/1562430/reviews/) | Indirect | Steam, consoles | USD 39.99 list | Fishing adventure, fish notebook | 96% (33,128) |
| [Fishbrain](https://fishbrain.com/countries/tr-turkey) | Substitute | Mobile, web | Free with ads, Pro subscription | Real-world catch log and spot map; already lists Turkish harbours (e.g. Haydarpaşa Limanı) | Play 4.53 (67,763) |
| Real fishing, YouTube, forums | Substitute | Offline | Tackle and trips | The real thing | n/a |

## 2. Price range (comparable item: a realistic fishing game)
- **Lowest:** free (Fishing Planet, Russian Fishing 4, Fishing Master, Fishing Clash; all paid for through IAP, ads or energy). Lowest one-time price: USD 0.99 (Sea Fishing Simulator).
- **Median one-time price** of the 7 priced realism titles (0.99, 14.99, 19.99, 19.99, 24.99, 29.99 and Fishing Sim World's 19.99): **USD 19.99** on PC. On mobile the only one-time realism price found is USD 0.99.
- **Highest:** USD 29.99 (Call of the Wild), or USD 39.99 list (DREDGE, not realism). Realism titles are often discounted 80-90% (Fishing Sim World at 3.99, Euro Fishing at 2.99).

## 3. Positioning map
Axes: **realism the angler trusts** (left low, right high) and **friction from monetisation** (top heavy, bottom none).

```
              heavy monetisation (ads, IAP, energy)
                         |
  Fishing Clash          |      Fishing Planet
  Hooked Inc  Fishing    |      Russian Fishing 4
              Master     |
 arcade -----------------+----------------- trusted realism
                         |   UFS2  Call of the Wild
  Cast n Chill  WEBFISHING|   Fishing Sim World  Pro Fishing 2
  DREDGE                 |   Sea Fishing Simulator (shore, 0.99)
              no monetisation (one price)        [Mera aims here,
                                                  shore + sourced]
```
The bottom-right corner (one price, realism) is occupied on PC by mid-rated, often abandoned premium sims. On mobile it holds only small titles: Sea Fishing Simulator and SeaCraft, both shore-capable and both obscure.

## 4. What their players complain about (ranked; counts from docs/research.md samples)
1. **Monetisation, ads, energy, pay-to-win**: 59 of 117 mobile reviews (upper bound); 11 of 21 Fishing Planet negatives. "Feels like I'm playing a … mobile game with all the popups begging for money" ([Fishing Planet](https://steamcommunity.com/app/380600/reviews/?browsefilter=mostrecent&filterLanguage=english)).
2. **Bugs and abandonment** (premium sims): UFS2 bugs 10 of 24; Real VR Fishing no updates 7 of 14; Fishing Sim World 5 of 15. "Developers aren't working on this game anymore" ([UFS2](https://steamcommunity.com/app/1136380/reviews/?browsefilter=mostrecent&filterLanguage=english)).
3. **Unrealistic fights, line breaks and lures**, from real anglers (about 6-7 negatives in ~500 reviews; thin per game). "fish fights are way to long for fish size/species" (UFS1).
4. **Shallow and repetitive** (cozy): DREDGE 84 of 188 negatives; Cast n Chill 37 of 141.
5. **Wrong species or places**: thin (2 examples: Cast n Chill, Fishing Master's "Redfish in Key West").
6. **No shore or surf**: Fishing Planet threads ask for surf and saltwater from 2015 to 2025; thin (about 4 requests).

## 5. The gap
There is a gap, but it is **narrow and unproven as demand**. Nobody combines:
- (a) a one-time price with no ads or energy;
- (b) a fight and line model that anglers accept;
- (c) **real, sourced shore spots of one region with their local species, seasons and legal sizes**;
- (d) the player's own language. No realism sim found has Turkish.

The evidence for (a) and (b) is the strongest complaint data in the market. The evidence that anyone wants (c) is thin: about 4 requests, and none for sourced local shore spots. Only a test with real anglers can show whether (c) matters to buyers. The nearest mobile competitor on (a) and (c) is Sea Fishing Simulator, which proves the format exists at USD 0.99 and has not visibly broken out. That is a warning about the size of the corner.

## 6. The threat
- **Fishing Planet** could add a Bosphorus or Mediterranean shore map and a Turkish translation fastest. It has the engine, the real-location brand and 5M+ installs. Its free-to-play model is what Mera answers, but it can out-distribute Mera on any map Mera makes.
- **Fishbrain** already holds Turkish shore spots and the angler community. A light game layer or partnership on its side would reach Mera's buyers first.
- A small studio could copy the format (like Sea Fishing Simulator) quickly. The sourced data is the slower part to copy, and it only defends if players see it and value it.
