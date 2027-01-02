# Reference docs: external sources, data sources and licences

| Name | Address | Used for | Licence | Attribution |
| --- | --- | --- | --- | --- |
| Godot Engine 4.4.1 | https://godotengine.org | Game engine, export templates | MIT | Not required in game; keep the notice in credits |
| godot-builds releases | https://github.com/godotengine/godot-builds | Godot binary and templates in CI and setup script | MIT (same as engine) | n/a |
| `game/icon.svg` | this repo | Placeholder project icon, drawn for this project | project's own | n/a |
| Founder skill pack (Jakeschincariol/founder-skill v1.0) | https://github.com/Jakeschincariol/founder-skill | `founder-board` used for the phase 0 stress test; installed per session, not vendored in this repo | MIT | Not required; no network calls or hooks (source read before use) |
| Phase 0 market research sources | see Sources in `docs/research.md` | Market and player-sentiment evidence | Facts and short paraphrase only; no third-party text or data reused | n/a |
| GoatCounter (candidate, not used yet) | https://www.goatcounter.com | Anonymous event counters | Open source, modified EUPL 1.2 (self-hostable); hosted service terms for commercial use not verified | None needed for the library; check hosted terms before use |
| Candidate data sources for species and spots | see `docs/data_model.md` section 7 | Proposed only; nothing imported | Each row lists the licence as found in search summaries on 2026-11-11; none read in full | Read each source's terms before its data is committed, then add a row here |
| Sound sources (none used yet) | see `docs/audio_sources.md` | Shortlist of CC0 and public-domain recordings from opengameart.org and commons.wikimedia.org (scanned 2026-11-12); freesound.org blocks automated clients | CC0 or public domain per source page; nothing committed | Add one row per file here when it is committed |

Add every data, art, audio and tool source here with its licence before it is used (spec 5.4, 7.8).

## Jurisdictions in `game/data/jurisdictions.json` (2026-11-20, R17)
| Source | Licence or terms | How used |
| --- | --- | --- |
| BOJA: Decreto 205/2023 (Andalusia) | Official gazette | Andalusia's rule: EU sizes apply to recreational fishing in inner waters |
| Regulation (EU) 2019/1241 Annex IX | Official EU legal text | Horse mackerel 15 cm where it applies |
| DGRM size table (27.02.2026) and recreational FAQ (2018), Portugal | Government site | Portugal's sizes |
| Normattiva: DPR 1639/1968 | Official legal database | Italy's sizes |
| vgo.gr guide; fishradar.ai | Third-party web pages, read only | Greece, marked unofficial; values cited, text not copied |

## Greece's and Portugal's spots (2026-11-22, R17)
| Value | Source | Licence or terms |
| --- | --- | --- |
| Coordinates: Thessaloniki Q17151, Port of Kavala Q60614830, Patras Q133123, Porto de Sesimbra Q10351944, Lagos Q732548, Cascais Q273059 | Wikidata, P625 | CC0 |
| Monthly sea-surface temperature, 1991-2020 | NOAA OISST v2.1 (`tools/data/sst_climatology.py`) | US public domain |
| Species near each spot (at least 3 records in a box round it) | GBIF.org occurrence search API, accessed 2026-11-22 | Counts only; records carry their datasets' licences |
| Greek shore anglers' catch: gilthead, mullets and Diplodus species over 48%, sea bass prominent (Ionian, northern and central Aegean, 406 anglers) | Moutopoulos, Katselis and Kios, shore-based recreational angling catches in the Greek Seas 1950-2010, https://ir.lib.uth.gr/xmlui/handle/11615/31176 (search summary only) | Facts cited |
| Portugal: squid and picarel have no size in the DGRM table | DGRM size table, 27.02.2026 | Government site |

## Italy's spots (2026-11-22, R17)
| Value | Source | Licence or terms |
| --- | --- | --- |
| Coordinates: Port of Naples Q3398528, Molo Audace Q1535578, Punta Vagno lighthouse Q55630795 (Boccadasse Q3641485) | Wikidata, P625 | CC0 |
| Monthly sea-surface temperature, 1991-2020 | NOAA OISST v2.1 (`tools/data/sst_climatology.py`) | US public domain |
| Species present near each spot: occurrence counts in a box round it, a species listed with at least 3 records | GBIF.org occurrence search API, accessed 2026-11-22 | Counts only; the records carry their datasets' licences (CC0, CC BY, CC BY-NC) |
| Fishing from the Naples piers: mullet, sea bass, some bream and striped sea bream | Visit Naples (Comune di Napoli tourism site), search summary only | Facts cited, text not copied |

## Andalusia's spots (2026-11-22, R17)
| Value | Source | Licence or terms |
| --- | --- | --- |
| Coordinates: Puerto Banús Q2117451, Maro Q3294545, Port of Almería Q3199756 | Wikidata (SPARQL), P625 | CC0 |
| Monthly sea-surface temperature, 1991-2020, at the nearest offshore 0.25 degree cell (every third day) | NOAA OISST v2.1 through NOAA CoastWatch ERDDAP (`ncdcOisst21Agg_LonPM180`), computed by `tools/data/sst_climatology.py` | US public domain (NOAA) |
| The spots and their main species (Puerto Banús breakwaters: gilthead, white sea bream and others; Maro: white sea bream and sea bass; Espigón de Almería: white sea bream, sea bass, gilthead and others) | Junta de Andalucía, "La pesca marítima de recreo en Andalucía" (2008) | Government publication; facts cited |

## Gilthead sea bream, sea bass and white sea bream (2026-11-22, owner decision)
| Value | Source | Licence or terms |
| --- | --- | --- |
| Names: *Sparus aurata* (AphiaID 151523), *Dicentrarchus labrax* (126975), *Diplodus sargus* (127053) | WoRMS REST API | CC BY 4.0 (WoRMS) |
| Gilthead TL 12.1-26.5 cm, W=0.0139 TL^3.009; sea bass smallest TL 18.3 cm (its largest, 40.8 cm, and W=0.0253 TL^2.764 were used until 2026-12-24; now Cefas report 150, n=128, TL 30-76 cm, W=0.0103 TL^3.0047, see Saint-Malo) | Reis (2020) Marine Science and Technology Bulletin 9(2): 136-144, Köyceğiz Lagoon, Table 1, https://dergipark.org.tr/en/download/article-file/1174367 | Open-access journal article; values cited |
| White sea bream TL 14.3-36.7 cm, W=0.01989 TL^2.936 (n=322) | Daban, İşmen and Arslan İhsanoğlu (2024) Ege J. Fish. Aquat. Sci. 41(1): 30-36, https://doi.org/10.12714/egejfas.41.1.05 | Open-access journal article; values cited |
| Turkey: gilthead 20 cm, sea bass 25 cm, white sea bream 21 cm | Tebliğ 6/2 (2024/21) Çizelge 7; Tebliğ 2026/26 Madde 5 does not change these rows | Official gazette |
| Andalusia: 20, 25, 23 cm | Regulation (EU) 2019/1241 Annex IX Part A, through Decreto 205/2023 Article 8 | Official EU and regional law |
| Italy: orata 20 cm, spigola 20 cm (Article 87); white sea bream 23 cm by design (EU) | DPR 1639/1968 Article 87, Normattiva | Official legal database |
| Portugal: dourada 19 cm, robalo 36 cm, sargo legítimo 17 cm | DGRM size table, 27.02.2026 | Government site |
| Greece: sea bass 25 cm (unofficial); gilthead and white sea bream not in the guide, EU sizes by design | vgo.gr guide citing P.D. 373/85 | Third-party page, read only |
| Shore fish of the countries on the map: in 28 shore spots of Andalusia's official guide, white sea bream is a main species at 20, gilthead at 16, sea bass (baila, robalo) at 20 | Junta de Andalucía, "La pesca marítima de recreo en Andalucía", https://juntadeandalucia.es/sites/default/files/2020-04/1337161077Pesca_marxtima_de_recreo.pdf | Government publication; facts cited |

## İzmir Kordon (2026-11-22, R17)
| Value | Source | Licence or terms |
| --- | --- | --- |
| Coordinates: Kordon Q6013884; positions at Alsancak Ferry Terminal Q55808401, Pasaport Ferry Terminal Q18209626, Konak Pier Q6428725 | Wikidata (SPARQL), P625 | CC0 |
| Aegean monthly sea-water temperature, 1970-2025: 13.9, 13.3, 14.0, 15.9, 18.8, 22.1, 24.2, 24.6, 23.3, 20.8, 18.0, 15.6 °C | MGM, "Ege Denizi deniz suyu sıcaklık" 2025, https://mgm.gov.tr/FILES/resmi-istatistikler/denizSuyu/2025-Ege.pdf | Official statistics; values cited |
| Shore anglers' catches in İzmir Inner Bay (Konak, Pasaport, Alsancak and five more districts, 634 interviews in 2016): mostly gilthead sea bream, sea bass and mullets; horse mackerel and squid in small amounts; no bluefish or bonito | Ulaş, Tunca and Aydın (2019) Acta Adriatica 60(2): 157-180, https://hrcak.srce.hr/file/336364 | Open-access journal article; facts cited, text not copied |
| Picarel, horse mackerel and squid in the bay | Gökçe et al. (2005), see the squid section | As above |

## Map land (2026-11-22, R17)
| Value | Source | Licence or terms |
| --- | --- | --- |
| Land polygons for the map's chart, `tools/map/land.json`, baked into `game/assets/map/chart_land.res` and `chart_coast.res` by `tools/map/build_chart_mesh.gd` (clipped to 30° W to 45° E, 21° to 53.5° N, simplified to 0.004°) | Natural Earth 1:10m land (`ne_10m_land`), from https://github.com/nvkelso/natural-earth-vector, built by `tools/map/build_land.py` | Public domain (owner approved its use on 2026-11-22): https://www.naturalearthdata.com/about/terms-of-use/ |
| Relief, land colours and sea bed of the map's chart, `game/assets/map/chart_land.webp` and `chart_sea.webp` (cut to 30° W to 45° E, 21° to 53.5° N, Mercator, 52 pixels per degree); the distance to the coast, `chart_distance.png`, is computed from the land polygons above | Natural Earth 1:10m "Cross-blended Hypsometric Tints with Relief, Water, Drains, and Ocean Bottom" (`HYP_HR_SR_OB_DR`, 2012), https://naturalearth.s3.amazonaws.com/10m_raster/HYP_HR_SR_OB_DR.zip, built by `tools/map/build_chart.py` | Public domain (Natural Earth, approved by the owner on 2026-11-22): https://www.naturalearthdata.com/about/terms-of-use/ |
| The places' pictures, `game/assets/map/places/*.webp` | The game's own streets, drawn by `tools/map/render_places.gd` | Own work |
| Ship lanes, gulls, clouds, where a country's name stands | Design fill | Not applicable |
| Each position's skyline, `game/data/map/horizons.json` (land's top by bearing, from the water's edge along the facing; a boat 400 m further out) | Coast: Natural Earth 1:10m land (as above, unsimplified). Ground heights: NASA SRTM Global 1 arc-second (SRTMGL1 v3), 1-degree tiles from ESA's mirror https://step.esa.int/auxdata/dem/SRTMGL1/; built by `tools/map/build_horizons.py`. Design fill: the town's height on the shore band, the low cap on the shore beside the angler, and the 1.5 times vertical lift on screen | Natural Earth public domain; SRTM public domain (NASA/USGS data, no restrictions; owner approved its use on 2026-11-25) |

## European squid in `game/data/` (2026-11-21)
| Value | Source | Licence or terms |
| --- | --- | --- |
| Name *Loligo vulgaris* Lamarck, 1798 | WoRMS AphiaID 140271 (REST API) | CC BY 4.0 (WoRMS) |
| Mantle length 10.8-39.7 cm, heaviest 755 g, mean 18.2 cm and 166.7 g (n=288, Izmir Bay, Oct-Nov 2003); fished at night | Gökçe, Metin, Aydın and Bayramiç (2005) E.Ü. Su Ürünleri Dergisi 22(3-4): 419-422, https://dergipark.org.tr/tr/download/article-file/57843 | Open-access journal article; values cited, text not copied |
| No legal minimum size | Tebliğ 6/2 (2024/21) Çizelge 7 (not listed: "Diğer türler") | Official gazette |
| Presence at the Galata Bridge, activity, depths, temperatures, diet, the length-weight exponent, fight values, the squid jig and rod, the price | Design fill (owner decision 2026-11-21); GBIF has no occurrence in the Istanbul Strait or the Sea of Marmara (checked 2026-11-21) | Not applicable |

## Picarel in `game/data/` (2026-11-20)
| Value | Source | Licence or terms |
| --- | --- | --- |
| Name *Spicara smaris* | WoRMS AphiaID 126830 | CC BY 4.0 (WoRMS) |
| Length range, length-weight relation, diet | Özpiçak and İbitürk (2024) KMUJENS 6(2): 1-8, https://doi.org/10.55213/kmujens.1478476 | Open-access journal article; values cited, text not copied |
| No legal minimum size | Tebliğ 6/2 (2024/21) Çizelge 7 ("Diğer türler") | Official gazette |

## Legal minimum sizes, second pass (2026-11-20, R17)
| Source | Licence or terms | How used |
| --- | --- | --- |
| Resmî Gazete: Tebliğ 6/2 (2024/21), Çizelge 7 (images), and Tebliğ 2026/26 (PDF), `resmigazete.gov.tr` | Official gazette, public legal text | Horse mackerel 12 cm since 16.09.2026 in `species.json`; facts in `spot_research.md` |
| Tarım ve Orman Bakanlığı, HHGM news 267 (`www.tarimorman.gov.tr`) | Government site | Confirms the date and number of 2026/26 |
| BOE: Real Decreto 347/2011 and Real Decreto 560/1995 (consolidated) | Official gazette, public legal text | Spain's recreational scope and Mediterranean sizes, research only |
| Normattiva: DPR 1639/1968, Articles 87 and 138 to 144 | Official legal database | Italy's sizes and sport-fishing rules, research only |

## Fishing controls design plate (2026-11-20)
`docs/design/tide_instruments.png` is a design reference, not a game asset (not exported). Drawn in code (Pillow) with fonts from the canvas-design skill folder, all SIL Open Font License 1.1: Italiana, Instrument Serif, Jura, DM Mono. The in-game controls (`game/ui/instrument.gd`) are drawn in code with the engine's default font; no font or image was added to the game.

## Interface reference (2026-12-22)
shadcn/ui (`https://ui.shadcn.com`, MIT) was named by the owner as the inspiration for the "Sedef" interface. Only its way of working was followed (few parts, thin borders, colour by role); no code, icon, colour value or font of it is in the game. All parts and glyphs are drawn in code with the engine's default font.

## Galata Bridge look in the top-down world (2026-11-18)
All pixel art is drawn in code for this project (`game/ui/pixel_art.gd`, `game/scenes/world/world_painter.gd`); no image is downloaded. The landmarks (Galata Tower, New Mosque, Spice Bazaar, the T1 tram line across the bridge, city ferries, simit carts, the pigeons of Eminönü) are drawn from general knowledge of the place, simplified and placed for recognition; layout and distances are design fills. Reference for the place: https://en.wikipedia.org/wiki/Galata_Bridge (not opened from the build environment). Place names on signs are proper names (Karaköy, Eminönü, Mısır Çarşısı).

## Float rig and bait (2026-11-18)
`game/data/tackle/baits.json` (shrimp, live horse mackerel), `floats.json` and the `float_*` rod, reel, line and leader records: all values are game-design fills (no source read). Shrimp price in `shop.json` is a design fill. Only legal-size horse mackerel can be live bait: the legal length comes from `species.json` (sourced there).

## Quests (2026-11-18)
`game/data/quests.json`: asks, texts and rewards are game-design fills. The only real-world value they use is the legal minimum length of each species, read from `species.json` (sourced there).

## People in the world (2026-11-17)
`game/data/npcs.json`: the anglers and vendors are fictional; names, looks and routines are design fills, not real people.

## Shop prices (2026-11-17)
`game/data/shop.json`: every price is a game-design fill (labelled in the file); no source for real fish or tackle prices was used.

## CC0 PBR textures in `game/assets/3d/` (2026-11-17, roadmap R7)
Owner approved CC0 assets (2026-11-15) and added the hosts `polyhaven.com`, `dl.polyhaven.org` and `ambientcg.com` to the network list (2026-11-17). Fetched with `scripts/fetch_polyhaven_textures.py` from `dl.polyhaven.org` (the only host of those that served files to the build environment). Each set is the 1k JPG diffuse, OpenGL normal and roughness map, shrunk to 512 px and stored as lossy WebP; each folder has a `source.txt`. **Licence evidence:** Poly Haven's licence policy (https://polyhaven.com/license) puts every asset under CC0 1.0; the build environment could not open `polyhaven.com` (HTTP 403) so the individual asset pages were not read. Before a release, open each page below and confirm CC0.

| Asset (folder) | Source page | Author | Licence | Used for |
| --- | --- | --- | --- | --- |
| `concrete_pavement` | https://polyhaven.com/a/concrete_pavement | per asset page (not read) | CC0 1.0 per Poly Haven policy | Bridge deck paving and coping strip |
| `metal_plate` | https://polyhaven.com/a/metal_plate | per asset page (not read) | CC0 1.0 per Poly Haven policy | Bridge rail and lamp standards (tinted dark green) |
| `cobblestone_floor_04` | https://polyhaven.com/a/cobblestone_floor_04 | per asset page (not read) | CC0 1.0 per Poly Haven policy | Quay apron |
| `rough_concrete` | https://polyhaven.com/a/rough_concrete | per asset page (not read) | CC0 1.0 per Poly Haven policy | Quay coping |
| `rusty_metal_02` | https://polyhaven.com/a/rusty_metal_02 | per asset page (not read) | CC0 1.0 per Poly Haven policy | Quay bollards |
| `stone_wall_04` | https://polyhaven.com/a/stone_wall_04 | per asset page (not read) | CC0 1.0 per Poly Haven policy | Quay wall below the waterline |
| `coast_sand_01` | https://polyhaven.com/a/coast_sand_01 | per asset page (not read) | CC0 1.0 per Poly Haven policy | Beach sand (added 2026-11-24) |
| `rock_face_03` | https://polyhaven.com/a/rock_face_03 | per asset page (not read) | CC0 1.0 per Poly Haven policy | Shore boulders of the rocks stage, greyed in `rocks.gdshader` (added 2026-12-05) |
| `weathered_brown_planks` | https://polyhaven.com/a/weathered_brown_planks | per asset page (not read) | CC0 1.0 per Poly Haven policy | The hut's walls, ceiling, beams and frames (added 2026-12-23) |
| `wood_floor_deck` | https://polyhaven.com/a/wood_floor_deck | per asset page (not read) | CC0 1.0 per Poly Haven policy | The hut's floor, shelves, boards and crate (added 2026-12-23) |

Quaternius (https://quaternius.com, CC0 per its pack pages): the site is reachable from the build environment but every pack download is on `drive.google.com` or `quaternius.itch.io`, which are not on the network list, so nothing was downloaded (checked 2026-11-17 over all 84 pack pages).

ambientCG: its API answers (200) from the build environment but its files redirect to `acg-download.struffelproductions.com`, which the network list does not include (HTTP 403), so no ambientCG file is used. A first-person hand model: no CC0 source is reachable (Poly Haven has none; model sites are not on the list); see `project_status.md`.

## 3D sea textures (2026-11-15)
No image, model or HDRI asset is used yet: the ripple normal map, the cloud and noise map and the sea mesh are generated in code (`game/ui/sea/sea_maps.gd`, Godot's `FastNoiseLite`, MIT as part of the engine). The owner approved CC0 assets for the later 3D steps (2026-11-15); each one gets a row here when it is committed.

## The water's picture and optics (2027-01-01)
`game/assets/water/waves.webp` is our own work, made by `tools/water/bake_water.py` from seeded noise and wave sums; no outside material, no licence. The optics are written from published formulas, with no code copied:

| What | Source | Used as |
|---|---|---|
| Light fades by 1.7 over the depth a white disc is last seen at | Poole & Atkins (1929), Journal of the Marine Biological Association 16: 297-324 | `CLEAR_K`; the constant only. The place's clarity scale (1 to 20) is read as metres: design fill |
| Roughness of the sea by wind, as the variance of its slopes | Cox & Munk (1954), Journal of the Optical Society of America 44: 838-850 | The idea behind the glitter's width |
| Mean Fresnel reflection of a rough sea from the slope variance | Bruneton, Neyret & Holzschuch (2010), Computer Graphics Forum 29(2): 487-496 | The approximation in `sea.gdshader` |

The colours of water and bed, the foam and the strength of the light beams are design fill.

## Fight screen demo data (2026-11-13)
`game/data/demo/` holds invented species, spot, angler and tackle records copied from the test fixtures; every record is `design_fill: true` and names use `DEMO_` keys. No external source, no licence to record. Replace with sourced records before 0.1.

## Generated sound cues (2026-11-13)
`game/ui/audio/cue_synth.gd` computes the nibble, take and landed cues and the ratchet of the drag from formulas at start-up (filtered noise and sine partials, fixed seeds). No external source, no file, no licence. They are generated sound, not recordings of a place.
Added 2026-11-18 (R13), the same way: `tram_bell`, `ferry_horn`, `gull`, `step`, `step_stone` and the looping `traffic` rumble for the top-down world. Generated, not recorded at the Galata Bridge; the sea and wind beds there reuse the CC0 recordings listed below.

## Recorded sounds in `game/audio/` (2026-11-13, owner listened and approved on 2026-11-13)
Converted to mono 22.05 kHz Ogg Vorbis; cuts and loops made with ffmpeg and numpy. All CC0 as shown on the source page on 2026-11-12/13. None is a recording of an Istanbul shore; in the game they are generic recordings.

| File | Source page | Author | Licence | Edit |
| --- | --- | --- | --- | --- |
| `wave_01.ogg` … `wave_04.ogg` | https://opengameart.org/content/beach-ocean-waves | jasinski (extracted from Freesound 18363, not checked) | CC0 | mono, normalised |
| `wind_loop.ogg` | https://opengameart.org/content/mild-wind-background-noise | Bashar3A | CC0 | 12.5-16.5 s cut, 0.6 s crossfade loop |
| `wind_gust.ogg` | https://opengameart.org/content/short-wind-sound | remaxim | CC0 | mono, normalised |
| `reel_loop.ogg` | https://opengameart.org/content/fisheefects | Memoraphile, You're Perfect Studio | CC0 (also offered as CC-BY 4.0 and OGA-BY 3.0; CC0 used) | 0.5-8.0 s loop, pitch follows the line in the game |
| `splash.ogg` | https://opengameart.org/content/fisheefects | Memoraphile | CC0 | first 1.0 s |
| `splash_heavy.ogg` | https://opengameart.org/content/ocean-splash | Thimras | CC0 | mono, normalised |
| `lure_drop.ogg` | https://opengameart.org/content/object-dropping-into-water-0 | angeloyazar | CC0 | 0.15-0.65 s (first drop), gain raised |
| `cast_swish.ogg` | https://opengameart.org/content/swish-bamboo-stick-weapon-swhoshes | qubodup (own recording of a bamboo stick) | CC0 | 5.1-5.7 s of the montage preview; owner go-ahead 2026-11-14 |
| `drag_click.ogg` | https://opengameart.org/content/mechanical-sounds (`rattle1.wav`) | BMacZero | CC0 | mono; one-shots only (the bail, a dive) since 2027-01-02, when the looping drag became a generated ratchet |
| `rod_creak.ogg` | https://opengameart.org/content/tree-creaking | AntumDeluge, cleaned from a recording by Department64 (original page not checked) | CC0 as stated on the page | first 2.5 s |
| `line_zip.ogg` | https://opengameart.org/content/zipper | AntumDeluge (recording of a jacket zipper) | CC0 | mono |
| `rain_loop.ogg` | https://opengameart.org/content/amb-rain-loop-1 | Kresiek The Furry (asks to be credited as "XeonFolf" if at all) | CC0 (as shown on the page on 2026-12-23) | 3.0-15.2 s, mono, level raised, 1.2 s crossfade loop |

**Second set (2026-12-23, owner approved replacing the generated effects with CC0 and CC-BY recordings that day).** Licences as shown on the source page on 2026-12-23. Nobody has listened to these yet: they were chosen and cut by spectrogram, level and loop measurements, and the owner's ear is still to come. None was recorded at a place in the game. Mono 22.05 kHz Ogg Vorbis like the rest.

| File | Source page | Author | Licence | Edit |
| --- | --- | --- | --- | --- |
| `step_stone_1.ogg` … `step_stone_3.ogg` (cobbles), `step_1.ogg` … `step_3.ogg` (paving), `step_sand_1.ogg` … `step_sand_3.ogg` | https://opengameart.org/content/fantozzis-footsteps-grasssand-stone | Fantozzi (submitted by qubodup; the original Freesound pack was not checked) | CC0 | single steps StoneL1-3, StoneR1-3 (above 2.2 kHz softened) and SandL1-3, faded, normalised |
| `purr.ogg` | https://opengameart.org/content/cat-purr-meow (`cat_purrsleepy_loop.wav`) | Kerzoven | CC0 | first 3.0 s, faded |
| `flutter.ogg` | https://opengameart.org/content/flap-splat-poo-yo-frankie (`bird_flap.flac`) | Blender Foundation (Yo Frankie!) | CC BY 3.0, credited in the game | mono, normalised |
| `shutter.ogg` | https://opengameart.org/content/camera | themightyglider, rearranged from a CC0 file on archive.org (not checked) | CC0 | first 0.86 s, mono |
| `plop.ogg` | https://opengameart.org/content/skippy-fish-water-sound-collection (`water.wav`) | jcpmcdonald | CC0 | mono, normalised |
| `slap_1.ogg`, `slap_2.ogg` | https://opengameart.org/content/40-cc0-water-splash-slime-sfx (`slime_02`, `slime_07`) | rubberduck (states the slime sounds are partly recorded from real slime) | CC0 | normalised; a wet fish beating on the ground |
| `bubbles_loop.ogg` | same page (`loop_bubbles_02`) | rubberduck (own sound; whether it is a recording is not stated) | CC0 | 0.5 s crossfade loop |
| `traffic_loop.ogg` | https://opengameart.org/content/high-traffic-road-sounds | IgnasD | CC0 | 40.2-50.0 s, above 2.6 kHz softened so it sounds far off, 2 s crossfade loop |
| `crickets_loop.ogg` | https://opengameart.org/content/crickets | dklon | CC BY 3.0, credited in the game | 1-14 s, below 2.2 kHz removed (hiss), level raised, 1 s crossfade loop |
| `cicadas_loop.ogg` | https://opengameart.org/content/cicada-sounds | syncopika (own phone recording; the author is not fully sure they are cicadas) | CC0 | 16-33 s, below 2.2 kHz removed, level raised, 2 s crossfade loop |
| `birds_loop.ogg` | https://opengameart.org/content/ambient-bird-sounds | isaiah658 | CC0 | 2-21 s, below 0.9 kHz removed, 1 s crossfade loop |

The hours and months in which crickets, cicadas and birds are heard (`LifeBed`) are design fill. Still generated in code, because no recording with a usable licence could be reached: the gull's cry, the ferry's horn and the tram's bell.

## Music in `game/audio/music/` (2026-12-13, owner approved CC0 and CC-BY assets that day)
Converted from the source MP3 to stereo Ogg Vorbis (quality 1, about 75 kbit/s) with ffmpeg; nothing else changed. Both pieces are credited in the game's Credits panel.

| File | Source page | Author | Licence | Use |
| --- | --- | --- | --- | --- |
| `apple_cider.ogg` | https://opengameart.org/content/apple-cider | Zane Little Music | CC0 (as shown on the page on 2026-12-13) | title and walkable world |
| `another_august.ogg` | https://opengameart.org/content/another-august | The Cynic Project (cynicmusic.com) | CC0 (as shown on the page on 2026-12-13; the author asks for a credit, given) | fishing |

Characters (2026-12-23): the people at the rail and in the streets are built from MakeHuman's character assets (http://www.makehumancommunity.org: base mesh, morph targets, skeleton, skins, eyes, hair and clothes), released under CC0 1.0 in September 2020 by Data Collection AB, Joel Palmius and Jonas Hauquier. They were read from the npm package `ara3d-data` 1.4.0 (its `LICENSE.txt` states that release; its CMU motion-capture animations have other terms and are not used). `tools/people/build_people.py` shapes, dresses, simplifies and packs seven people into `game/assets/people/` (`male-a`, `-c`, `-e`, `-g`, `female-b`, `-d`, and since the camera's way down to the water `female-c`, the player: about 6,300 triangles, a 1024 px colour atlas and a 512 px normal map each; since the photo mode the player has 16,200 triangles and a 1536 px atlas, because the camera comes close) and six more that only exist as sprite sheets (`game/assets/people/sprites/`, rendered by `tools/sprites/render_people.gd`). The outfits' colours and which person wears what are design fill; printed logos are painted over, and shoes with a brand mark are not used. The licence text is kept in `game/assets/people/License.txt`, and MakeHuman is named in the in-game credits (voluntary under CC0). They replace Kenney's "Mini Characters" 2.0 (CC0, owner upload 2026-12-13), which are no longer in the game. The five other people a player can be (2026-12-24: `male-h`, `-i`, `-j`, `female-g`, `-h`: about 12,000 triangles, a 1024 px colour atlas and a 512 px normal map each) come from the same data with its African, Asian and European bodies and skins; how they look and dress is design fill. Their portraits in `game/assets/people/portraits/` are rendered from the figures by `tools/people/render_portraits.gd`. The four people of Les Anses-d'Arlet (2026-12-24: `male-k`, `female-i`, and `female-j` and `male-l` as sprite sheets only) are built the same way from the same data.

Title pictures (2026-12-23): `game/assets/title/` is rendered by this repository's own tools (`tools/title/`). The anglers are the CC0 people above, the railing, deck and rocks are the game's own scene, and the far shores (Istanbul's mosques, Galata Tower and houses; Sesimbra's castle, fort and town) are simple solids built in the bake script. No photograph or outside model is used. The shores are illustrations with the recognisable buildings of each place, not surveys: their positions, sizes and number are design fill. Added on 2026-12-25: a jetty with its piles, crate, bucket, lantern and cat, and a sea bed with stones and weed, all built in the bake script (surfaces: Poly Haven's CC0 `weathered_brown_planks`, `rock_face_03` and `coast_sand_01`, listed above); one CC0 MakeHuman angler per figure; and the word mark "mera", drawn as strokes in a shader, so no font is used. The jetty copies no real one.

Fish (2026-12-23): the 26 fish bodies, skins, scales and pictures (`game/assets/fish/`) are made by this repository's own code (`game/ui/sea/fish_model.gd`, `tools/fish/build_fish.py`, `tools/fish/render_pictures.gd`) from the numbers in `game/data/fish_looks.json`. No photograph, scan or outside model is used, so no licence applies. The outlines, colours and marks are design fill drawn to resemble each species; they are not measurements.

Rowing boat (2026-12-24): `game/assets/boat/rowing_boat.webp` is rendered by this repository's own tool (`tools/boat/render_boat.gd`). The boat, its fittings and the bucket are built in code and copy no real boat; the angler in it is one of the CC0 MakeHuman people above. The hills and clouds behind it are drawn in code and show no real shore.

Tackle (2026-12-23): the 40 pictures of lures, baits, terminal tackle, rods with their reels and the wire leader (`game/assets/tackle/`) are rendered from models that `tools/tackle/render_pictures.gd` builds in code. No photograph, scan or outside model is used, so no licence applies, and no real brand or product is shown. Their shapes, sizes and prices are design fill. The board under the bait is Poly Haven's `weathered_brown_planks` (CC0, listed with the hut's wood).

## Spot and species research sources (2026-11-13, `spot_research.md`)
No value from these is in `game/data/` yet.

| Source | Licence or terms | How used |
| --- | --- | --- |
| Wikidata (SPARQL and entity data; items listed in `spot_candidates_tr.csv`) | CC0 (structured data) | Names and coordinates of piers, breakwaters, capes, lighthouses and ports; the Q-number is the source of each row |
| MGM, Marmara sea-water temperature 2025 PDF | Terms of use not found | Twelve monthly means cited as facts with the source; no table copied |
| Zengin (2009), SÜMAE Yunus Araştırma Bülteni 9(3), via DergiPark | Article copyright | Facts cited (species, seasons, angler counts); no text copied |
| Öndes (2019), Anadolu Çev. ve Hay. Dergisi 4(3), via DergiPark | Article copyright | Percentages cited; no table copied |
| WoRMS REST API | WoRMS terms; names cited | Valid scientific names and AphiaIDs |
| GBIF occurrence API | Per record (CC0, CC BY, CC BY-NC) | Counts only; no record copied |
| Search summaries of yemek.com, ensonhaber.com, istanbul.com, rudaw.net | Page copyright; pages not opened | Leads only, marked "S" |

## Galata Bridge data in `game/data/` (2026-11-13)
Single values entered by hand with their citation in each record's `provenance`; no table or text copied.

| Value | Source | Licence or terms |
| --- | --- | --- |
| Coordinates, length | Wikidata Q81523 | CC0 |
| Monthly water temperature | MGM Marmara 2025 PDF | Terms not found; facts cited |
| Angler pressure; seasons of horse mackerel, çinekop, bonito | Zengin (2009), SÜMAE Yunus Araştırma Bülteni 9(3) | Article copyright; facts cited |
| Legal minimum sizes (13, 18, 25 cm), bonito closed season, 5 kg daily limit | Communique 6/2 (2024/21), Resmî Gazete 32629, Çizelge 7 and article 15(4) | Official text; values cited. Article 31 reading still for the legal consultation |
| Horse mackerel length range and LW (5.3-18.8 cm, W=0.00758 L^3.0311); Marmara minimum 9.2 cm | Van, Gümüş & Süer (2019) NESciences 4(1); Dürrani (2023) JAES 8(3) | Article copyright; values cited |
| Bluefish length range and LW (12.3-43.7 cm, W=0.0107 L^2.9574) | Bal, Yanık & Türker (2015), South Marmara | Article copyright; values cited |
| Bonito length range and LW (17.7-63.0 cm FL, W=0.01 FL^3.085) | Kahraman et al. (2014) as tabled in Genç et al. (2025) Turk. J. Marit. Mar. Sci. 11(1) | Article copyright; values cited (the 2014 paper itself was not opened) |
| Valid names (AphiaID 126820, 151482, 127021) | WoRMS REST API | WoRMS terms |

## Agent skills and tooling (2026-11-14, owner request)
Files in `.claude/skills/`; licences and copyright lines in `.claude/skills/THIRD_PARTY_NOTICES.md`. None ships in the game export.

| File | Source | Licence | Use |
| --- | --- | --- | --- |
| CLAUDE.md working principles | github.com/forrestchang/andrej-karpathy-skills @2c60614 | MIT (stated in README) | Paraphrased |
| `caveman.md` | github.com/JuliusBrussee/caveman @b4ee71d | Apache 2.0 | Skill text unchanged, Mera notes added |
| `compound-engineering.md` | github.com/EveryInc/compound-engineering-plugin @ee46dde | MIT | Paraphrased |
| `game-studios.md` | github.com/Donchitos/Claude-Code-Game-Studios @abc0de7; threejs-game-skills | MIT | Paraphrased |
| `threejs-graphics.md` | github.com/scottstts/Threejs-Awesome-Graphics-Agent-Skills @53eb5a2 | MIT | Paraphrased |
| `threejs-game.md`, `rapier.md` (part) | github.com/majidmanzarpour/threejs-game-skills @8286774 | MIT | Paraphrased |
| `founder-skill.md` | github.com/jakeschincariol/founder-skill | MIT | Paraphrased index |
| `design-skills.md` | Anthropic frontend-design skill | Apache 2.0 | Paraphrased; the requested repository was not named |
| `gltf-transform.md`, `rapier.md` (part) | gltf-transform.dev; rapier.rs | MIT; Apache 2.0 | Compiled from general knowledge |
| `.mcp.json` firecrawl | npm firecrawl-mcp 3.35.0 | MIT | Agent tooling; the Firecrawl service needs an API key (free and paid plans) |

## Moda, Kadıköy (2026-11-28)
| Value | Source | Licence |
| --- | --- | --- |
| Spot coordinates (İnciburnu lighthouse) | Wikidata Q6345873, P625, accessed 2026-11-28 | CC0 |
| Sea temperature by month | MGM, Marmara Denizi deniz suyu sıcaklık 2025 (sea-wide monthly means) | Turkish state statistics, cited |
| Bluefish and bonito present | GBIF occurrence search, box 40.93-41.04 N, 28.96-29.10 E: Pomatomus saltatrix 11, Sarda sarda 7 records (accessed 2026-11-28) | GBIF records under their own CC0/CC BY licences; counts only, no records copied |
| Horse mackerel, picarel, monthly abundances, depths, currents | Design fill (one GBIF record each for T. mediterraneus and S. smaris; no study of Moda's shore anglers was found) | n/a |
| Positions (Moda bay, Kadıköy waterfront) | Wikidata Q133817648 (Moda Deniz Kulübü), Q125299505 (Kadıköy Sahili), for naming only | CC0 |


## Almería (2026-12-05)
| Value | Source | Licence |
| --- | --- | --- |
| The walkable area's landmarks and their order along the shore: the Alcazaba west of the port, the Puerta del Mar in the middle of the waterfront, the Cable Inglés to the east | Wikidata Q97265929 (Alcazaba de Almería, P625 36.84108 N, 2.47192 W), Q130281853 (Indalo de la Puerta del Mar, 36.83604 N, 2.46695 W), Q3199756 (Port of Almería, 36.83368 N, 2.4669 W) and Q8254482 (Cargadero de mineral El Alquife, alias Cable Inglés, 36.83215 N, 2.46337 W, inception 1902), accessed 2026-12-04 | CC0 |
| The layout (the breakwater's shape and blocks, distances, the houses), the people and their quests | Design fill | n/a |

## Thessaloniki (2026-12-05)
| Value | Source | Licence |
| --- | --- | --- |
| The walkable area's landmarks and their order along the shore: the port west of the centre, Aristotelous Square in the middle, the White Tower to the east, where Nea Paralia begins | Wikidata Q7231282 (Port of Thessaloniki, P625 40.636 N, 22.922 E), Q667472 (Aristotelous Square, 40.63246 N, 22.94119 E), Q550576 (White Tower of Thessaloniki, 40.62639 N, 22.94833 E) and Q127242062 (Nea Paralia, a park in Thessaloniki, inception 2006, no coordinates), accessed 2026-12-05 | CC0 |
| The flag on the tower: nine equal stripes, five blue and four white, blue at the top and bottom, and a blue canton in the upper hoist corner with a white cross; the blue #014488 | Law 851/1978, Article 1, Clause 1, and the 2010 design guide for the national emblem (HEX #014488 for screens), both as quoted in Wikipedia's "Flag of Greece" (read 2026-12-05) | A national symbol, drawn from its description |
| The layout (the port's sheds and cranes, the mole, the tower's platform, the jetty, distances), the drawings of the landmarks (the flag's canton drawn five stripes square), the people and their quests | Design fill | n/a |

## Sesimbra (2026-12-05)
| Value | Source | Licence |
| --- | --- | --- |
| The walkable area's landmarks and their order along the shore from west to east: the fort and light of Ponta do Cavalo, the fishing harbour, Praia do Ouro, the Fortress of Santiago, Praia da Califórnia, and the castle on the hill above the town | Wikidata Q10284070 (Forte de São Teodósio da Ponta do Cavalo, P625 38.43472 N, 9.11667 W), Q10280187 (Farol do Forte do Cavalo, 38.43456 N, 9.11647 W), Q10351944 (Porto de Sesimbra, 38.43623 N, 9.11487 W), Q99534496 (Clube Naval de Sesimbra, 38.43558 N, 9.11518 W), Q5049828 (Castelo de Sesimbra, 38.45278 N, 9.10667 W), Q99534461 (Praia do Ouro, 38.44289 N, 9.10757 W), Q10283914 (Forte de Santiago de Sesimbra, 38.44289 N, 9.10114 W) and Q99534449 (Praia da Califórnia, 38.44170 N, 9.09535 W), accessed 2026-12-05 | CC0 |
| The layout (the rocky point, the breakwater, the quay, the moored boats, the beach, distances), the drawings of the landmarks, the people and their quests | Design fill | n/a |

## Sarayburnu (2026-12-19)
| Value | Source | Licence |
| --- | --- | --- |
| The walkable area's landmarks: a promontory between the Golden Horn and the Sea of Marmara where Topkapı Palace and Gülhane Park stand and the sea walls of the two shores met; the palace's Tower of Justice as its tallest structure; Sirkeci on the Golden Horn's mouth next to the palace; the southern point in Ahırkapı | en.wikipedia.org/wiki/Sarayburnu, /wiki/Topkapı_Palace, /wiki/Sirkeci, /wiki/Ahırkapı_Lighthouse, read 2026-12-19 | CC BY-SA 4.0 (facts only, no text copied) |
| The Karaköy to Kadıköy ferry leaving from beside the Galata Bridge | en.wikipedia.org/wiki/Ferries_in_Istanbul, read 2026-12-19 | CC BY-SA 4.0 (facts only) |
| The layout (the shore unrolled into one line, the quay, the rocks, distances), the drawing of the walls, the tower's roof and the cypresses, the people and their quests, the crossings' taking no time | Design fill | n/a |

## Lagos (2026-12-19)
| Value | Source | Licence |
| --- | --- | --- |
| The walkable area's landmarks: the Fort of Ponta da Bandeira at the point where the Bensafrim meets the Atlantic, close to the town walls, a square fort built 1680-1690; Lagos at the mouth of the Bensafrim; Meia Praia; Praia da Batata between two small cliffs where the river meets the ocean | en.wikipedia.org/wiki/Fort_of_Ponta_da_Bandeira, /wiki/Lagos,_Portugal, read 2026-12-19 | CC BY-SA 4.0 (facts only, no text copied) |
| The fort's position | Wikidata Q10283735, P625 37.099017 N, 8.6683 W, accessed 2026-12-19 | CC0 |
| The layout (the beaches' order and sizes, the moles, distances), the fort drawn as the game's coastal fort, the people and their quests | Design fill | n/a |

## Cascais (2026-12-18)
| Value | Source | Licence |
| --- | --- | --- |
| The walkable area's landmarks: the Santa Marta lighthouse, a square masonry tower covered with white tiles with blue horizontal stripes and a red lantern, 20 m, south of the centre, a light for the bay and the marina, on the grounds of the Santa Marta Fort; the citadel, basalt fortifications of the 15th to 17th centuries with three bastions, a backdrop for the marina, its first tower at the southwest of the bay, a hotel and an arts centre inside; Praia da Ribeira de Cascais and Praia da Rainha, a beach in the centre; a marina of 650 berths opened in 1999 | Wikipedia (English): en.wikipedia.org/wiki/Santa_Marta_Lighthouse, /wiki/Citadel_of_Cascais, /wiki/Cascais, read 2026-12-18 | CC BY-SA 4.0 (facts only, no text copied) |
| The layout (the order along the shore, sizes, the fishing pier), the citadel and the lighthouse drawn for recognition, the people and their quests, the coach stops and trip times | Design fill | n/a |

## İzmir Kordon (2026-12-19)
| Value | Source | Licence |
| --- | --- | --- |
| The walkable area's landmarks: the clock tower on Konak Square, 25 m, octagonal, four floors, four fountains round its base, the bell on the fourth floor under twelve columns (1901); the Konak (Yalı) mosque beside it, octagonal, faced with Kütahya tiles, one dome and one minaret (1755); the Konak pier, a customs building near the square (a fish market from 1960, a shopping centre since 2003-04); the Kordon, a 3.2 km promenade from Konak, Pasaport quay marking its start; the Alsancak ferry pier | Wikipedia (English), "İzmir Clock Tower", "Konak Mosque", "Konak Pier", "Alsancak" (read 2026-12-19); facts only, no text or images copied | CC BY-SA 4.0 (facts used, nothing copied) |
| The layout (the order along the shore, sizes, the piers), the tower, mosque and hall drawn for recognition (the tower's floors and the tiles' colour not measured), the people and their quests, the coach stops and the six-hour trip (shorter than the real road, not a timetable) | Design fill | n/a |

## Puerto Banús (2026-12-19)
| Value | Source | Licence |
| --- | --- | --- |
| The walkable area's landmarks: the port built by José Banús, opened in May 1970, its design inspired by a traditional Andalusian village; a beach on each side of the marina; a lighthouse by the beach; Dalí's bronze "Rhinoceros dressed in lace" (1956) placed in the port in 2004 (drawn until 2026-12-25; taken out, as the work is still in copyright) | Wikipedia (English), "Puerto Banús" (read 2026-12-19); facts only, no text or images copied | CC BY-SA 4.0 (facts used, nothing copied) |
| The layout (the order along the shore, sizes, the breakwaters' shapes), the houses and the lighthouse drawn for recognition (colours and sizes not measured), the people and their quests, the coach stops and the five-hour trip (not a timetable) | Design fill | n/a |

## Kavala (2026-12-20)
| Value | Source | Licence |
| --- | --- | --- |
| The walkable area's landmarks: Kavala on the Bay of Kavala across from Thasos, a one-and-a-half-hour drive (160 km) from Thessaloniki; fishing was the town's traditional occupation; Panagia, the old town, on the peninsula, with the Byzantine fortress at its highest point, extended by the Ottomans; the Kamares, a 16th-century Ottoman aqueduct dividing the old and new parts of the town | Wikipedia (English), "Kavala" (Q187352) and "Aqueduct of Kavala" (Q6379042), read 2026-12-20; Wikidata, Kavala Fortress (Q58785160); facts only, no text or images copied | CC BY-SA 4.0 (facts used, nothing copied); Wikidata CC0 |
| The layout (the order along the shore, sizes, the mole and quay), the aqueduct and fortress drawn for recognition (the arches' number and size, the fortress's colour not measured), the people and their quests, the coach stops and the two-hour trip (not a timetable) | Design fill | n/a |

## Maro (2026-12-22)
| Value | Source | Licence |
| --- | --- | --- |
| The Águila aqueduct: 19th century, about 40 m high, four tiers of brick arches one on top of another over the Barranco de la Coladilla between Nerja and Maro | andalucia.com, "Eagle Aqueduct", andalucia.com/nerja/eagle-aqueduct.htm, and the same facts on other pages of one web search (search extracts read 2026-12-22, the pages themselves were not opened); its building date differs between sources, so only the century is used | Facts only, no text or images copied |
| The Torre de Maro (Torre de Calaturcos): a 16th-century coastal watchtower in Nerja's municipality, one of a line of towers from Maro to Cerro Gordo; views west to Maro and Nerja | Wikipedia (English), "Torre de Maro", and the Junta de Andalucía's (IAPH) sheet on the coastal defence landscape Maro-Cerro Gordo (search extracts read 2026-12-22) | CC BY-SA 4.0 (facts used, nothing copied); facts only |
| The Maro-Cerro Gordo cliffs: some 12 km of protected coast, cliffs up to 250 m high, where the Tejeda, Almijara and Alhama mountains drop into the sea | esnerja.com and Wikipedia (English), "Sierras of Tejeda, Almijara and Alhama Natural Park" (search extracts read 2026-12-22) | Facts only, no text or images copied |
| The layout (the order from west to east, sizes, the steps), the aqueduct's number of arches and its turret, the tower's round tapering shape (its neighbours in the line are round; no source found for its own), the people and their quests, the coach stops and the trip times (not a timetable) | Design fill | n/a |

## Trieste (2026-12-22)
| Value | Source | Licence |
| --- | --- | --- |
| The Molo Audace: 246 m long, a few steps from the Piazza Unità d'Italia and the Canal Grande; a bronze compass rose at its end since 1925, on a column of white stone | Wikipedia (English), "Molo Audace" (search extract read 2026-12-22) | CC BY-SA 4.0 (facts used, nothing copied) |
| The Canal Grande: built so that boats could unload in the middle of the city, small boats still moored along it, lined with merchants' palaces; Sant'Antonio Nuovo at its end, by Pietro Nobile, a porch of six Ionic columns and a dome | Wikipedia (English), "Canal Grande (Trieste)" and "Sant'Antonio Taumaturgo, Trieste"; discover-trieste.it (search extracts read 2026-12-22) | CC BY-SA 4.0 (facts used, nothing copied); facts only |
| The Piazza Unità d'Italia faces the sea at the foot of San Giusto's hill and castle; the town hall (Giuseppe Bruni, 1873-1875) with a clock tower in its middle and two bronze figures, Micheze and Jacheze, by the bell | Wikipedia (English), "Piazza Unità d'Italia"; discover-trieste (search extracts read 2026-12-22) | CC BY-SA 4.0 (facts used, nothing copied); facts only |
| The layout (the order along the shore, sizes, the pier's drawn length), the palaces' colours, the moored boats, the people and their quests, the coach stops and the ten-hour trip (not a timetable) | Design fill | n/a |

## Genoa (2026-12-22)
| Value | Source | Licence |
| --- | --- | --- |
| The Corso Italia: a seafront promenade of about 2.5 km from the Foce to Boccadasse; the Punta Vagno lighthouse (1931), the San Giuliano fort (1826-1836), the Lido | Wikipedia (English), "Corso Italia (Genoa)"; visitgenoa.it (search extracts read 2026-12-22) | CC BY-SA 4.0 (facts used, nothing copied); facts only |
| Boccadasse: an old fishing village at the promenade's eastern end, houses in ochre, coral and sage green round a small pebble beach, gozzi still hauled up on it, a church on a higher level | Wikipedia (English), "Boccadasse"; dolcevia.com and visititaly.eu (search extracts read 2026-12-22) | CC BY-SA 4.0 (facts used, nothing copied); facts only |
| The layout (the order of the fort and the Lido, sizes), the fort's outline, the lighthouse's look, the sea wall and its steps, the cabins' colours, the bell tower's shape, the people and their quests, the coach stops and the eight and six-hour trips (not a timetable) | Design fill | n/a |

## The day's limits (2026-12-24)
| Value | Source | Licence |
| --- | --- | --- |
| Turkey: 5 kg, or 4 kg beside the largest fish, or one heavier fish; brown meagre 3 | Tebliğ 6/2 (2024/21), Article 15(3) to (6) and Çizelge 7, Resmî Gazete 32629 (https://resmigazete.gov.tr/eskiler/2024/08/20240811-4.htm); Tebliğ 2026/26 (https://resmigazete.gov.tr/eskiler/2026/09/20260916-5.pdf, read in full) changes no amount of a fish in the game | Official gazette |
| Andalusia: 5 kg, one fish not counted | Decreto 205/2023, Article 9(1), BOJA 169 (https://www.juntadeandalucia.es/boja/2023/169/BOJA23-169-00019-13843-01_00288842.pdf) | Official gazette |
| Italy: 5 kg, save for one heavier fish | DPR 1639/1968, Article 142, text in force since 27.5.1983, Normattiva | Official legal database |
| Portugal: 10 kg, the largest not counted | DGRM, Perguntas frequentes, pesca lúdica 2026, on Portaria 14/2014, Article 12 (https://dgrm.pt/documents/20143/121104/FAQ-Pesca+Ludica+2026.pdf/586f6137-df78-25e7-e7ad-8a3dcc1f9ffc) | Public body; values cited |
| Saint-Malo: bass 3, none kept in February and March; pollack 2, none kept from January to April, no catch and release; mackerel 10 | DIRM NAMO, 2026 (https://www.dirm.nord-atlantique-manche-ouest.developpement-durable.gouv.fr/peche-de-loisir-du-bar-du-lieu-jaune-et-du-a585.html) | Official page of the French State, facts used |
| Martinique: 3 snappers and hogfish; 3 dolphinfish, mackerels, tunas, jacks and barracudas | Direction de la Mer, "Mémento de la pêche maritime de loisir en Martinique" (2019), page 4 | Public body; values cited |
| Greece: 5 kg | vgo.gr guide, unofficial: told in the guide, not applied | Third-party page, read only |

Not read, so not applied: the Canary Islands. Spain's Orden of 26 February 1999 leaves out the inner waters and the Canary archipelago, and the text of the Canary Decreto 182/2004 could not be reached.

## Les Anses-d'Arlet, Martinique (2026-12-24)
| Value | Source | Licence |
| --- | --- | --- |
| Coordinates | Wikidata Q1928126, P625 | CC0 |
| The church of Saint-Henri with the jetty in front of its door | monumentum.fr, record PA00135665 (search extract) | Facts only |
| The rocks of the Pointe Burgos, the reef and the islet | snorkeling-report.com (search extract) | Facts only |
| Which fish live there | GBIF occurrence counts (api.gbif.org, read 2026-12-24); the box and the counts are in `spots.json` | Counts only; GBIF terms, no record copied |
| Legal sizes of Martinique: yellowtail snapper (sarde queue jaune) over 40 cm, barracuda over 15 cm, every fish that is not named 15 cm; coney (watalibi) is one of the three groupers that may be caught | Direction de la Mer de la Martinique, "Mémento de la pêche maritime de loisir en Martinique" (2019), pages 4 to 9, https://www.dm.martinique.developpement-durable.gouv.fr/IMG/pdf/memento_peche_loisir.pdf, read 2026-12-24 (host allowed by the owner that day); it follows arrêté préfectoral R02-2019-04-08-004 of 8 April 2019, whose own text was not read | Official leaflet of the French State, facts used; its drawings are P. Martin's and are not used |
| Lengths, weights and the length-weight relations of the eight | "Morphometric Relationships between Length and Weight of 109 Fish Species in the Caribbean Sea (French West Indies)", Animals 2023, 13(24): 3852, found through PubMed, https://doi.org/10.3390/ani13243852: Table 1, and Tables S1, S3 and S5 of its supplement. The barracuda's come from 14 fish only | CC BY 4.0 |
| Scientific names | WoRMS AphiaIDs, in `species.json` | CC BY 4.0 |
| No Turkish size limit for the eight: not in Çizelge 7 | 6/2 Tebliğ (2024/21), as in `species.json` | Official text |
| Monthly sea temperatures | cabaigne.net and seatemperature.info (search extracts); March to June and October are drawn between the months found | Facts cited |
| Days with rain by month | Météo-France normals 1981-2010 for Fort-de-France, as given by Wikipedia (English), "Fort-de-France" | Figures used |
| Legal time | IANA time zone database, America/Martinique | Public domain |
| Skyline, and the islands in the map's frame | Natural Earth and SRTM, as the other places; the headlands beside the bay keep the height SRTM gives them, where the shore beside a town is kept low | Public domain |
| Timber of the jetty | Poly Haven `weathered_brown_planks`, already in the game | CC0 |
| The bodies, colours and patterns of the eight fish, painted by `tools/fish/build_fish.py`; the palms, built in code | Design fill | n/a |
| The Turkish names of the eight where Turkish has no common name: the game's own renderings | Design fill | n/a |
| The layout, the houses, the boats, the people, their quests and L'Amiral; monthly abundances, depths, days of hard wind and fight values | Design fill | n/a |
Not in the game: the cut in the tail fin that marks an amateur's catch, hurricanes, and ciguatera, the poison some reef fish of the Caribbean carry.

## Saint-Malo (2026-12-24)
| Value | Source | Licence |
| --- | --- | --- |
| Coordinates | Wikidata Q163108, P625 | CC0 |
| The walled city, the castle, the cathedral of St Vincent, the Fort National (Vauban's plans, 1689) | Wikipedia (English), "Saint-Malo" and "Fort National" (search extracts read 2026-12-24) | CC BY-SA 4.0 (facts used, nothing copied) |
| The oak trunks of the Sillon beach, early 19th century | tourismebretagne.com (search extract) | Facts only |
| Which fish live there | GBIF occurrence counts (api.gbif.org, read 2026-12-24); the box and the counts are in `spots.json`; bretagne-peche-et-nature.fr on which fish are caught at which of the three places (search extract) | Counts only; GBIF terms, no record copied; facts only |
| Legal sizes, Channel and Atlantic: sea bass 42 cm, whiting 27, mackerel 20, garfish 30, conger 60, black seabream 23, gilthead 23, white seabream 25 | Arrêté du 26 octobre 2012, consolidated 22 February 2013, Annex I, https://www.dirm.mediterranee.developpement-durable.gouv.fr/IMG/pdf/20130308143401084.pdf | Official text, etalab-2.0 |
| Pollack 42 cm; bass 42 and mackerel 20 confirmed for 2026 | https://www.dirm.nord-atlantique-manche-ouest.developpement-durable.gouv.fr/peche-de-loisir-du-bar-du-lieu-jaune-et-du-a585.html (published 16.04.2026, read 2026-12-24); Arrêté du 24 décembre 2024 | Official page of the French State, facts used |
| Lengths, weights and the length-weight relations of the six | Silva, Ellis and Ayers (2013), Cefas Science Series Technical Report 150, Annex 2, rows "British Isles, this study", https://publications-api.cefas.co.uk/api/Attachments/download/1040, read 2026-12-24 (both hosts allowed by the owner that day) | Crown copyright 2013: the text may be reused for non-commercial ends only. Not copied; six rows of figures cited as facts, as with the other papers |
| Scientific names | WoRMS AphiaIDs, in `species.json` | CC BY 4.0 |
| No Turkish size limit for the six: not in Çizelge 7 nor among the forbidden species of Çizelge 1 | 6/2 Tebliğ (2024/21), read in the notice itself | Official text |
| Monthly sea temperatures, normals 1991-2020 | climatsetvoyages.com (search extract) | Facts cited |
| Days with rain by month | Météo-France normals 1991-2020 for Dinard-Pleurtuit, as given by Wikipedia (English), "Saint-Malo" | Figures used |
| The suroît, the south-west wind | figaronautisme.meteoconsult.fr (search extract) | Facts cited |
| Legal time | IANA time zone database, Europe/Paris | Public domain |
| Skyline | Natural Earth and SRTM, as the other places; where SRTM gives 0 m it counts as sea here, and the Pointe de la Varde looks from its own point (48.685 N, 1.988 W, read off the SRTM ground) | Public domain |
| Oak of the 3D trunks | Poly Haven `weathered_brown_planks`, already in the game | CC0 |
| The Turkish names Polak (pollack) and Tavuk balığı (pouting): no source found, the game's own rendering | Design fill | n/a |
| The layout, the colours of the houses, the number of the trunks, the people, their quests and Le Corsaire; monthly abundances, depths, days of hard wind and fight values | Design fill | n/a |
| The tide (2026-12-25): two waves fitted by the game to a mean level of 6.76 m, ranges of about 12 m at coefficient 108 and 7 m at 65, one high water (26 September 2026, 8:20, 12.15 m) and the days of the great tides of 2026 | maree.info 52 (predictions from SHOM), cparici.com, marine.meteoconsult.fr, st-malo.com (search extracts, accessed 2026-12-25; addresses in the spot's provenance) | Facts cited; no tide table copied |

## San Sebastián de La Gomera (2026-12-24)
| Value | Source | Licence |
| --- | --- | --- |
| Coordinates | Wikidata Q512009, P625 | CC0 |
| The Torre del Conde: built between 1447 and 1450 for Hernán Peraza the Elder, Gothic, whitewashed with bare stone at the corners, in a park | Wikipedia (English), "San Sebastián de La Gomera"; lagomera.travel; spain.info (search extracts read 2026-12-24) | CC BY-SA 4.0 (facts used, nothing copied); facts only |
| Black sand and lava cliffs | lagomera.travel (search extract read 2026-12-24) | Facts only |
| Which fish live there | GBIF occurrence counts (api.gbif.org, read 2026-12-24); the box and the counts are in `spots.json` | Counts only; GBIF terms, no record copied |
| The parrotfish as the usual catch of Tenerife and La Gomera | González et al. (1990), https://accedacris.ulpgc.es/handle/10553/123090 (search extract) | Facts cited, text not copied |
| Legal sizes of the Canary fishing ground: parrotfish 22 cm, white seabream 22, two-banded seabream 22, salema 24, blacktail comber 20, gilthead 19, sea bass 22, horse mackerel 12, garfish 25 | Real Decreto 560/1995, Annex III, consolidated text https://www.boe.es/buscar/act.php?id=BOE-A-1995-8639, read 2026-12-24; applied to recreational fishing by Real Decreto 347/2011, Article 4 | Official text, free reuse with the source named |
| Parrotfish: lengths, weight and the length-weight relation | Jurado-Ruzafa and Martín-Sosa (2022), in `species.json` | Facts cited |
| Blacktail comber | Ferreira et al. (2008), J. Appl. Ichthyol. 24: 93-95, https://doi.org/10.1111/j.1439-0426.2007.01027.x (search extract) | Facts cited |
| Ornate wrasse | Morato et al. (2001), Fisheries Research 50: 297-302 (a search extract with its columns run together: to be checked against Table 1) | Facts cited |
| Yellowmouth barracuda: 54.5 to 119 cm, 560 to 5,800 g | Barreiros, Santos and de Borba (2002), https://www.researchgate.net/publication/230692285 (search extract); the length-weight relation is worked out from the two ends | Facts cited |
| Pompano | Length-weight relationships of fishes of the Köyceğiz Lagoon, Marine Science and Technology Bulletin, https://dergipark.org.tr/en/pub/masteb/article/722480 | Open-access article; facts cited |
| Salema | Soldo (2020), length-weight relationships of 50 eastern Adriatic species, in `species.json` | Facts cited |
| Scientific names | WoRMS AphiaIDs, in `species.json` | CC BY 4.0 |
| The trade wind from the north-east, stronger in summer | Climate Dynamics (2017), https://doi.org/10.1007/s00382-017-3861-0 (search extract) | Facts cited |
| At most 18 days with rain a year | Wikipedia (English), "San Sebastián de La Gomera" | CC BY-SA 4.0 (a figure used) |
| Legal time | IANA time zone database, Atlantic/Canary | Public domain |
| Skyline with Teide | Natural Earth and SRTM, as the other places | Public domain |
| Monthly sea temperatures (drawn round three published averages: March 19.5, September 23.9, October 23.8 °C, https://seatemperature.info/la-gomera-water-temperature.html), rain days by month, the wind's days | Design fill | n/a |
| The layout, the houses, the people, their quests and La Abuela; monthly abundances, depths and fight values; the Turkish names other than Sarpa, which no source confirms | Design fill | n/a |
Not in the game: a limit on the weekdays of recreational fishing that the Canary Government may set, not read yet.

## Patras (2026-12-22)
| Value | Source | Licence |
| --- | --- | --- |
| The Faros: the city's first lighthouse stood on the St Nicholas pier, the stone tower that followed was demolished in 1972; the present one was built in 1999 on the waterfront opposite St Andrew's, as a landmark with no maritime use | Wikipedia (English), "Patras Lighthouse"; patrasinfo.com (search extracts read 2026-12-22) | CC BY-SA 4.0 (facts used, nothing copied); facts only |
| The Cathedral of St Andrew: a Greek cross, a central dome under a gold-plated cross of about 5 m, twelve smaller domes for the Apostles, close to the sea; one of the largest churches of Greece | Wikipedia (English), "Cathedral of Saint Andrew, Patras"; visitgreece.gr; agiosandreas.gr (search extracts read 2026-12-22) | CC BY-SA 4.0 (facts used, nothing copied); facts only |
| The castle on the highest point of the city and the St Nicholas stairs that climb to it | Wikipedia (English), "Patras"; patrasinfo.com (search extracts read 2026-12-22) | CC BY-SA 4.0 (facts used, nothing copied); facts only |
| The layout (the beach's place, sizes), the walls' outline, the number of flights, the houses, the Faros's details, the boats, the people and their quests, the coach stops and the six-hour trip (not a timetable) | Design fill | n/a |

## Local species of the later shores (2026-12-22)
| Value | Source | Licence |
| --- | --- | --- |
| Lengths, weights and the length-weight relation of *Diplodus vulgaris* (n=740), *Lithognathus mormyrus* (n=74) and *Coris julis* (n=1472) | Soldo, A. (2020), "Length-weight relationships for the fifty littoral and coastal marine fish species from the Eastern Adriatic", Acta Adriatica 61(2): 205-210, https://hrcak.srce.hr/file/364281 | Published paper; numbers (facts) only |
| The same for *Oblada melanurus* (n=90, 14.2-28.9 cm; the weight of the longest is computed, the table gives none) | Akyol, Demir Sağlam and Ceyhan (2017), Ege J. Fish. Aquat. Sci. 34(2): 235-247, doi:10.12714/egejfas.2017.34.2.16, row Moutopoulos and Stergiou 2002 | Published paper; numbers (facts) only |
| Accepted scientific names (Oblada melanurus, AphiaID 1577363, replaces O. melanura) and the Turkish name of *Coris julis* | WoRMS, https://www.marinespecies.org (AphiaID 127054, 127055, 1577363, 126963) | CC BY 4.0; facts only |
| Minimum sizes in the Mediterranean: D. vulgaris 18, L. mormyrus 20, D. annularis 12, P. erythrinus 15 cm | Regulation (EU) 2019/1241, Annex IX Part A, Official Journal L 198, 25.7.2019, p. 178, Spanish edition, https://www.boe.es/doue/2019/198/L00105-00201.pdf | Official text; facts only |
| Turkey: Karagöz 18 cm; the other three are not in Çizelge 7 | Tebliğ 6/2 (2024/21), Resmî Gazete 32629 | Official text; facts only |
| Greece: 23 cm for the saddled seabream and 28 cm for the golden grey mullet | The unofficial guide's rule that other fish under 150 g go back (vgo.gr), turned into a length with each species' length-weight relation; status `unofficial` | Facts; the conversion is ours |
| Which fish live at Genoa, Patras, Almería and Maro | GBIF occurrence counts (api.gbif.org, read 2026-12-22); boxes and counts in `spots.json` | Counts only; GBIF terms, no record copied |
| Which fish live at Thessaloniki and Kavala | GBIF occurrence counts (api.gbif.org, read 2026-12-24); boxes and counts in `spots.json` and `spot_research.md` | Counts only; GBIF terms, no record copied |
| Which fish live at Puerto Banús, Almería and Naples | Junta de Andalucía, "La pesca marítima de recreo en Andalucía" (2008); Visit Naples (search summary) | Facts only |
| Portuguese names Safia, Ferreira, Dobradiça, Judia | DGRM list (see the Portuguese names above) | Facts only |
| Turkish name Melanur | Species list of the İzmir fish market, E.Ü. Su Ürünleri Dergisi 2005 (search extract) | Facts only |
| Strength, caution, depths, activity, months of abundance, prices, colours, marks and shapes; the four quests | Design fill | n/a |

## Fight moves and unhooking (2026-12-19)
| Value | Source | Licence |
| --- | --- | --- |
| The black scorpionfish (*Scorpaena porcus*) is venomous: "a venomous scorpionfish" with "poisonous needles located on its dorsal, anal, and ventral fins, and on its operculum" (species field `venomous`) | Wikipedia (English), "Black scorpionfish", en.wikipedia.org/wiki/Black_scorpionfish (read 2026-12-19); facts only, no text copied into the game | CC BY-SA 4.0 (facts used, nothing copied) |
| Every species' `dive` and `head_shake`, the other species' `venomous: false`, all fight-move and unhooking constants, the hook's place shares, the drawing of the hand and the hook | Design fill | n/a |

## Jointed hands (2026-12-20)
| Value | Source | Licence |
| --- | --- | --- |
| How a spinning rod is held: the reel's stem between the middle and ring fingers (or two fingers in front of it), the thumb on top of the handle pointing towards the tip; the index finger picks the line up off the spool and lets it go as the rod comes forward | Texas Parks and Wildlife, "Casting" (tpwd.texas.gov, pwd_bk_k0700_0639_casting.pdf), Daiwa Australia, "How to cast a spin rod correctly" (daiwafishing.com.au), Battlbox, "How to hold a spinning rod" (battlbox.com), read 2026-12-20; facts only, no text or picture copied | Facts only |
| The hand's proportions, bone lengths, radii and skin tones, the grip angles, the idle tap, the squeeze with tension and every timing | Design fill | n/a |

## World clock (2026-12-05)
| Value | Source | Licence |
| --- | --- | --- |
| Standard offsets and summer time: Turkey UTC+3 all year (since 2016); Spain and Italy UTC+1, Greece UTC+2 and Portugal UTC+0, each with the EU rule | IANA time zone database, file `europe` (https://github.com/eggert/tz, read 2026-12-04): `Rule EU 1981 max Mar lastSun 1:00u`, `Rule EU 1996 max Oct lastSun 1:00u` and the current lines of Europe/Istanbul, Madrid, Rome, Athens and Lisbon; Turkey's change from Resmî Gazete 2016-09-08, cited in the file | Public domain |
| EU summer-time dates | Directive 2000/84/EC, as cited in the tz file (EUR-Lex returned an empty page) | EU law, cited only |
| Equation of time and declination | J. W. Spencer (1971), "Fourier series representation of the position of the sun", Search 2(5), 172, with the constant term as Spencer corrected it; coefficients read in pvlib-python's `equation_of_time_spencer71` and `declination_spencer71` (https://github.com/pvlib/pvlib-python, read 2026-12-05) | Formulas are facts; pvlib's code (BSD-3-Clause) was read, not copied or shipped |
| Sunrise zenith 90.833° and the hour angle | NOAA GML, "General Solar Position Calculations" (https://gml.noaa.gov/grad/solcalc/solareqns.PDF); the host is not reachable from the build environment (2026-12-05), so the result is checked by computation (next row) | US government work, public domain |
| Check of sunrise and sunset | astral 3.2 (Python), run in a scratch environment, not committed or shipped: within 3 minutes of `WorldClock.sun` at all sixteen spots through 2026 | Apache-2.0 |
| How long dawn and evening last (`DAWN_BEFORE_MIN`, `DAWN_AFTER_MIN`, `DUSK_BEFORE_MIN`, `DUSK_AFTER_MIN`) | Design fill | n/a |


## Sharing the catch card (2026-12-05)
| Value | Source | Licence |
| --- | --- | --- |
| Sharing a file to other apps, and checking first whether the browser can (`navigator.share`, `navigator.canShare` with `files`) | W3C Web Share API (https://www.w3.org/TR/web-share/); MDN "Navigator: share() method" and "Navigator: canShare() method" | Specification and documentation cited only; no text or code copied |
| The share call may come a frame after the tap: transient user activation lasts 5 s in Chrome, and in WebKit since 2022 | WebKit bug 239832 (landed in r293635, 2022), which set WebKit's transient activation to 5 s to match Chrome; HTML Standard, "transient activation" | Cited only |

## Legal drafts and the open items' vendors (2026-12-19, `docs/legal/`)
| Value | Source | Licence |
| --- | --- | --- |
| The contents a KVKK information notice must give, the data subject's rights, the transfer-abroad regime (Art. 9 as amended by Law 7499, in force 1 June 2024; standard contracts notified within five business days) | Law 6698 Arts. 5, 9, 10, 11; Aydınlatma Tebliği (RG 10.03.2018, 30356); KVKK announcements https://www.kvkk.gov.tr/Icerik/8043/Standart-Sozlesme-Bildirim-Modulu-Hakkinda-Kamuoyu-Duyurusu and https://www.kvkk.gov.tr/Icerik/2053/Yurtdisina-Aktarim (search summaries, 2026-12-19) | Official texts; facts only |
| No right of withdrawal for digital goods delivered at once (Turkey) | Mesafeli Sözleşmeler Yönetmeliği Art. 15(1)(ğ), RG 27.11.2014, 29188, https://www.resmigazete.gov.tr/eskiler/2014/11/20141127-6.htm (read 2026-12-19; archive copy, the 2022 amendment not checked) | Official text |
| EU: digital content and the loss of the withdrawal right | Directive 2011/83/EU Art. 16(m) as amended by Directive (EU) 2019/2161; GDPR Arts. 3, 6, 8, 13, 15-21, 27 | Official texts |
| GitHub Pages logs visitors' IP addresses for security | GitHub Docs, "What is GitHub Pages?", Data collection (search summary, 2026-12-19) | n/a |
| Lemon Squeezy closed to new sellers 16 Nov 2026, stops 31 Mar 2027 | https://techstartups.com/2026/11/16/stripe-shuts-down-lemon-squeezy-just-two-years-after-acquisition-giving-businesses-until-march-2027-to-migrate, https://checkoutpage.com/blog/lemon-squeezy-shutting-down (secondary, quoting Lemon Squeezy's announcement) | n/a |
| Paddle 5% + 50¢; Paddle's Türkiye customers; Stripe Managed Payments locations; Creem's Türkiye payouts | https://paddle.com/pricing, https://www.paddle.com/billing/turkey, https://www.paddle.com/resources/stripe-managed-payments, https://docs.stripe.com/payments/managed-payments/eligibility, https://docs.creem.io/faq/supported-countries (search summaries; the hosts are not reachable from the session) | n/a |
| Cloudflare Workers Free and Durable Objects free limits; Cloudflare's DPA and SCCs | https://developers.cloudflare.com/durable-objects/platform/pricing/, https://www.cloudflare.com/cloudflare-customer-dpa/ (search summaries) | n/a |

## Portuguese names of the fish (2026-12-19)
| Value | Source | Licence |
| --- | --- | --- |
| The Portuguese common names of 19 of the 22 species (Carapau-do-Mediterrâneo, Anchova, Sarrajão, Trombeiro for the picarel, Lula-vulgar, Dourada, Robalo, Sargo, Sarda, Biqueirão, Badejo, Salmonete-da-vaza, Sargo-alcorraz, Tainha-garrento, Peixe-agulha, Rascasso for the black scorpionfish, Calafate-de-riscas, Bica, Serrano for the painted comber) | DGRM, "Lista das Denominações Comerciais Autorizadas em Portugal" (Portaria n.º 587/2006, Anexo I, update of 10 November 2026), https://dgrm.pt/documents/20143/56136/Lista+das+Denomina%C3%A7%C3%B5es+Comerciais+Autorizadas+em+Portugal+9JUL2026.pdf/f1336985-bd72-e1f0-34d1-aad177f0d684 (from https://dgrm.pt/pesca-mi-denominacoes-comerciais), accessed 2026-12-19. Trombeiro, Rascasso and Serrano are the list's names for the genus (Spicara, Scorpaena, Serranus) | Official Portuguese public list; names (facts) only, no text reused |
| Trombeiro-malhado (blotched picarel, *Spicara maena*), Corvina-preta (brown meagre, *Sciaena umbra*), Caboz-redondo (round goby, *Neogobius melanostomus*): not in the DGRM list | Design fill | n/a |
| The rest of the Portuguese text (European Portuguese, pt-PT) | Translated for this project; not reviewed by a native speaker | project's own |

## Twenty fish at Istanbul (2026-12-12)
| Value | Source | Licence |
| --- | --- | --- |
| Scientific names of the 13 added fish | WoRMS AphiaIDs (127023, 126426, 126438, 126985, 127049, 1044127, 126375, 127247, 127010, 127012, 126828, 127060, 127043, 126916), accessed 2026-12-12 | CC BY 4.0 database; names cited |
| Legal minimum sizes and the 3-a-day brown meagre limit; "Diğer türler: Yok" for the unlisted fish | Tebliğ 6/2 (2024/21), Resmî Gazete 32629, Çizelge 7 (the table is printed as images in https://resmigazete.gov.tr/eskiler/2024/08/20240811-4.htm: `image024.gif` and `image025.wmz`), not changed by Tebliğ 2026/26 | Official gazette; values cited |
| Presence in the Golden Horn's mouth, Sarayburnu and Moda waters | GBIF occurrence search, box 40.95-41.12 N, 28.93-29.10 E, accessed 2026-12-12: one to five records each (see `spots.json` provenance) | Counts only; the records carry their datasets' licences |
| Mackerel TL 12.0-27.0 cm, W=0.0042 L^3.2782 (Sea of Marmara) | Bal & Türker (2019) NESciences 4(2): 133-140, https://dergipark.org.tr/en/download/article-file/717793 | Open-access article; values cited |
| Whiting TL 10.0-41.2 cm, W=0.0044 L^3.1777 (Sea of Marmara) | Bal (2021) Marine Science and Technology Bulletin 10(1): 99-105, https://dergipark.org.tr/en/download/article-file/1418274 | Open-access article; values cited |
| Anchovy, red mullet, annular seabream, golden grey mullet, garfish, black scorpionfish, brown meagre, blotched picarel, painted comber and round goby lengths and length-weight relations (Turkish Black Sea coast studies) | Samsun (2022) Turkish Journal of Maritime and Marine Sciences 8(2): 131-160, doi:10.52998/trjmms.1112696, Table 2 rows named in each record, https://dergipark.org.tr/en/download/article-file/2411618 | Open-access review; values cited |
| Shi drum TL 4.8-94 cm, W=0.009 L^3.0541 | Aydın & Sözer (2020) Aquatic Sciences and Engineering 35(4): 100-104, https://dergipark.org.tr/en/download/article-file/1141057 | Open-access article; values cited |
| Common pandora FL 5.1-22.0 cm, a=0.0301, b=2.691 (North Aegean) | Akalın, İlhan & Özaydın (2015) Croatian Journal of Fisheries 73: 73-76, https://hrcak.srce.hr/file/208317 | Open-access article; values cited |
| Which place gets which fish, the monthly abundances, behaviour, depths, temperatures, rarity and colours | Design fill | n/a |

## Climates (2026-12-23)
`game/data/legends.json` (2026-12-23) is a game-design fill: the fish, names, stories, hours, places, lengths and fight values are made up, and the album says so. Published upper sizes were read as facts to keep the lengths believable, and no text was copied: European sea bass up to 1 m and 12 kg, European squid mantle up to 40 cm (English Wikipedia, read 2026-12-23), brown meagre 49.2 cm (Chater et al. 2018, *Scientia Marina*, from the search result's summary; the paper itself was not opened). Bluefish and shi drum use the lengths already in `species.json`. For the other species no citable upper size was found.

`game/data/climates.json` holds the days of rain in each month for sixteen climates and the direction of each shore's named wind. The numbers are facts taken from climate tables as Wikipedia lists them (CC BY-SA text; only the figures are used), each table naming its own source: the Turkish State Meteorological Service, AEMET, IPMA, ISPRA, NOAA, Météo Climat, the Hellenic National Meteorological Service and the Kavala Weather Station. Every record carries its page and the date it was read. The winds come from the pages Lodos, Bora (wind), Libeccio, Etesian, Nortada and List of local winds. Two limits: the tables do not count a rainy day alike (0.1 mm or more in some, 1 mm in others), and no table was found for Patras, whose rainy days are a design fill estimated from its monthly rainfall. The days of gale, fog and cloud, and everything the weather does to the fish, are design fills.
