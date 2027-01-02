# Data model and catch resolution

**Status:** Approved by the owner (2026-11-11), with the open questions in section 9. Schema, validator and the formulas of section 5 (except the cast model, the shoal follow-up and the real-time fight) are implemented in `game/sim/` and `game/data/`; see section 11.

Inputs: `project_spec.md` 5.2-5.4, `prd.md` (F2-F12, F14), `research.md`. Companion workbook: `data_model_examples.xlsx` (the three worked examples with live formulas; 136 cells checked against a reference calculation, 0 mismatches).

**Read this first**
- Every number in the formulas, the constants and the example records is a **design fill**: a starting value to be tuned in tests and by the owner's judgement as an angler. None is a sourced fact about real fish, places or tackle.
- The example species (horse mackerel, bluefish, sea bass) are candidates for illustration. The owner still chooses the three slice species (PRD open question).
- Section 8 lists where this design narrows or adds to the spec. Those points need the owner's approval.

## 1. Decision record: where the data lives

**Context.** The spec leaves format and schema validation to phase 2. Requirements: data in files with a schema and a source field, loaded and validated at start-up, failing loudly (PRD F12); no new dependency without approval; one owner with about 3 hours a week who must be able to read and correct values; a simulation core that is plain GDScript and headless-testable.

| Option | Complexity | Fit | Pros | Cons |
| --- | --- | --- | --- | --- |
| **A. JSON files + one schema file + a GDScript validator (recommended)** | Low | High | Plain text, readable diffs in pull requests, built-in JSON parser, no dependency, nested records (positions, monthly arrays) are natural, easy to export to a spreadsheet for review | JSON has no comments (provenance fields carry the notes); numbers arrive as floats, so the validator checks integer fields |
| B. Godot custom Resources (`.tres`) | Medium | Medium | Typed in the editor, loads fast | Tied to scene/engine classes, noisy diffs, harder for the owner to edit, validation still has to be written |
| C. CSV per entity | Low | Low | Opens directly in a spreadsheet | Nested data (positions, depth profiles, per-field provenance) does not fit; needs many joined files |

**Decision (proposed):** option A. Files under `game/data/`:

```
game/data/
  schema.json          # field name, type, range, required, per entity
  fish_looks.json      # how each species is drawn (design fill): outline, colours, marks; read by FishModel and tools/fish
  constants.json       # simulation constants (section 5.8), all design fills
  species.json
  spots.json           # each spot contains its standing positions
  tackle/rods.json  reels.json  lines.json  leaders.json  lures.json  baits.json
  angler.json          # starting angler attributes
```

**Consequences.** Easier: review in pull requests, tests over every record, a later spreadsheet round-trip. Harder: no editor UI; a validator must be written and tested first. Revisit if the MVP's 15-25 species make hand-editing painful.

## 2. Conventions

- **Scale.** Attributes are integers 1-20 unless a unit is given. `n(a) = (a - 1) / 19` maps them to 0..1.
- **Band function.** `band(x, lo, hi, m)` = 1 inside `[lo, hi]`, falling linearly to 0 at distance `m` outside.
- **Ids.** `snake_case`, unique per entity, never reused. Records refer to each other by id.
- **Names.** `name_key` points into the localisation table (en, tr, es, pt). Species also carry `scientific_name` (not translated).
- **Provenance (pillar 1).** Every record has a `provenance` block. `default` applies to every field; `fields` overrides single fields. Each entry is either a `source` (URL or citation, with `accessed` date) or `design_fill: true`. The validator rejects a record without it; the in-game log shows design fills as such.

```json
{
  "id": "example_species",
  "name_key": "SPECIES_EXAMPLE",
  "scientific_name": "Genus species",
  "strength": 6,
  "provenance": {
    "default": { "design_fill": true },
    "fields": {
      "length_max_cm": { "source": "Author (Year), Journal, page", "accessed": "2026-11-11" }
    }
  }
}
```

## 3. Entity schemas

Types: `int20` = integer 1-20; `float01` = 0..1. Units are in the field name. "0.1" marks fields the slice formulas use; the rest are stored for the MVP.

### 3.1 Species

| Field | Type | Used in | Meaning |
| --- | --- | --- | --- |
| `id`, `name_key`, `scientific_name` | string | 0.1 | Identity and names |
| `strength` | int20 | 0.1 fight | Peak pull relative to body weight |
| `stamina` | int20 | 0.1 fight | How long it can pull |
| `speed` | int20 | 0.1 attraction | Preferred prey speed; also run speed in the fight |
| `caution` | int20 | 0.1 commit | Sensitivity to visible line and fishing pressure |
| `aggression` | int20 | 0.1 commit, strike window | Readiness to hit a lure |
| `schooling` | int20 | 0.1 (section 5.3) | Chance of follow-up takes after a take |
| `feeding_depth_min_m`, `feeding_depth_max_m` | float | 0.1 presence, attraction | Depth band below the surface where it feeds |
| `temp_min_c`, `temp_max_c` | float | 0.1 presence | Water temperature range |
| `activity_by_slot` | {dawn, day, evening, night: float01} | 0.1 presence | Feeding activity per time slot |
| `activity_by_month` | float01 x 12 | MVP | Seasonal activity (in 0.1 the spot's monthly abundance carries the season) |
| `salinity` | list of `marine`, `brackish`, `fresh` | 0.1 validation | Must include the spot's water class |
| `mouth_gape_mm` | float | 0.1 attraction, hook | Mouth opening |
| `diet_tags` | list (`small_fish`, `crustacean`, `worm`, `plankton`, `squid`, ...) | 0.1 attraction | What it eats |
| `surface_thrash` | int20 | 0.1 visuals; MVP hook pull-out | Thrashing at the surface |
| `teeth` | int20 | 0.1 fight | How easily it cuts a leader (1 = none). Added by the owner's decision of 2026-11-11 |
| `dive` | int20 | 0.1 fight | How often a run is a dive for the bottom or cover (1 = never). Design fill, 2026-12-19 |
| `head_shake` | int20 | 0.1 fight | How often it shakes its head when it stops running (1 = never). Design fill, 2026-12-19 |
| `venomous` | bool | 0.1 unhooking | Venomous spines that sting a careless grip (5.7.5). Sourced where true (the scorpionfish), 2026-12-19 |
| `length_min_cm`, `length_max_cm`, `length_record_cm` | float | 0.1 size draw | Catchable size range |
| `lw_a`, `lw_b` | float | 0.1 fight | Length-weight relation: weight in g = `a x length_cm ^ b` |
| `weight_record_kg` | float | log | Record weight |
| `rarity` | int20 | log display | How rare it feels; at or above `RARE_FROM` the fish is rare (5.7.3); not used in formulas |
| `regulation` | object, optional | log display | Minimum legal length, daily limit, closed season, with source and date |
| `provenance` | object | validator | Section 2 |

### 3.2 Spot and standing positions

| Field | Type | Used in | Meaning |
| --- | --- | --- | --- |
| `id`, `name_key`, `region` | string | 0.1 | Identity |
| `lat`, `lon` | float | display | Coordinates |
| `shore_type` | `rock`, `sand`, `pier`, `harbour` | display | Spec 5.3 |
| `water_class` | `marine`, `brackish`, `fresh` | 0.1 validation | Against species `salinity` |
| `typical_clarity` | int20 | 0.1 environment | Clarity on a calm day |
| `pressure` | int20 | 0.1 commit | How heavily it is fished |
| `access_difficulty` | int20 | MVP | Effort to reach it |
| `water_temp_by_month_c` | float x 12 | 0.1 presence | Monthly water temperature |
| `sea_look` | `tropical`, optional | view | The colour of the water in both views (`WaterView.SEA_LOOKS`); none means the sea of the other shores |
| `wind_by_month` | object, optional | 0.1 seed | Typical directions and speeds the date seed draws from |
| `species` | list of {`species_id`, `abundance_by_month`: float01 x 12} | 0.1 presence | Who is here, and when |
| `positions` | list of 3-4 objects | 0.1 | Below |
| `provenance` | object | validator | Section 2 |

Standing position (inside a spot):

| Field | Type | Used in | Meaning |
| --- | --- | --- | --- |
| `id`, `name_key`, `map_x`, `map_y` | string, float | 0.1 map | Identity and place on the top-down map |
| `facing` | N, NE, E, SE, S, SW, W, NW | 0.1 cast | Compass direction the angler faces when casting; with the wind direction it gives the headwind |
| `depth_profile` | list of {`distance_m`, `depth_m`} | 0.1 presence, attraction | Depth along the cast line; interpolated at the lure's distance |
| `bottom_type` | `rock`, `sand`, `mud`, `weed`, `mixed` | display; MVP | Bottom |
| `structure` | int20 | 0.1 presence, line abrasion | Cover: rocks, pilings, weed, drop-offs |
| `structure_tags` | list | display | What the structure is |
| `exposure_by_wind` | {N, NE, E, SE, S, SW, W, NW: float01} | 0.1 environment | How much each wind direction roughens the water here |
| `current` | int20 | MVP | Current strength |
| `landing_difficulty` | float01 | 0.1 landing | Height and awkwardness of the landing |
| `stage` | `bridge`, `quay`, `boat`, `beach`, `rocks`, optional | view | Which 3D standing-place scene is shown (`architecture.md` 5); none means the sea only. A shore position stands on `rocks` when one of its `structure_tags` names rock (a rock point or rock armour; test), else on a `quay`. On the rocks, a tag naming armour, an apron or rubble picks the armour look, angular quarry blocks (`Rocks3D.look_for`; three positions, test). A view choice, labelled design fill by the record's default provenance |

### 3.3 Tackle

| Entity | Fields (type) | Used in 0.1 |
| --- | --- | --- |
| Rod | `blank_colour` (optional, `#rrggbb`, look only, R18), `length_m` (float), `power` (int20), `action` (int20), `cast_weight_min_g`, `cast_weight_max_g` (float), `sensitivity` (int20), `durability` (int20) | length, cast weights (cast); power (hook); sensitivity (strike window). `action`, `durability`: MVP |
| Reel | `size` (int), `drag_max_kg` (float), `retrieve_m_per_s` (float), `smoothness` (int20), `line_capacity_m` (float) | drag limit, retrieve speed, smoothness (tension spike). `line_capacity_m`: MVP |
| Line | `type` (`mono`, `braid`, `fluorocarbon`), `diameter_mm`, `breaking_strain_kg` (float), `stretch`, `visibility`, `abrasion_resistance` (int20) | breaking strain, stretch |
| Leader | `type`, `length_m`, `breaking_strain_kg` (float), `visibility`, `abrasion_resistance` (int20) | breaking strain, visibility (commit), abrasion |
| Lure | `rig` (`lrf`, `spin`, `capari`, `egi`: the rod it is for; a rig starts with its first lure in the file; 2026-12-23), `type` (`soft_plastic`, `metal_jig`, `spoon`, `minnow`, `popper`, `sabiki` for a multi-hook çapari rig, added 2026-11-14, `squid_jig`), optional `call_m` (a popper: how much deeper its noise is heard; 2026-12-23), `length_cm`, `weight_g` (float), `flash`, `action`, `scent`, `durability` (int20), `imitates` (diet tags), `run_depth_min_m`, `run_depth_max_m`, `sink_rate_m_per_s` (float), `hook_gape_mm` (float), `hook_pattern` | length, weight, flash, action, imitates, depths, hook gape |
| Bait (Implemented R12) | `type`, `size_cm`, `scent`, `durability`, `target_diet_tags`, `effective_depth_min_m`, `effective_depth_max_m`; optional `action`, `hook_gape_mm`, `from_species` (live bait) | size, scent, diet tags (attraction, through `Presentation.float_lure`); the effective depths are stored only |
| Float rig (Implemented R12, file `tackle/floats.json`) | `weight_g` (float and shot, the casting weight), `hook_gape_mm`, `depth_min_m`, `depth_max_m`, `depth_default_m` | casting weight (cast), hook gape (hook), depth range |
| Bottom rig (Implemented 2026-12-17, file `tackle/sinkers.json`) | `weight_g` (the pear lead, the casting weight), `hook_gape_mm`, `sink_rate_m_per_s` (used from a boat) | casting weight (cast), hook gape (hook) |

All tackle records carry `id`, `name_key` and `provenance`. Tackle is fictional and labelled design fill (PRD non-goal: real brands).

### 3.4 Angler

`casting_distance`, `casting_accuracy`, `strike_timing`, `fight_control`, `knot_strength`, `patience`, `species_knowledge`, `spot_knowledge` (all int20). In 0.1 there is no progression: every value is fixed at 10. The slice formulas use `casting_distance`, `casting_accuracy` and `knot_strength`; the player's own input stands in for `strike_timing` and `fight_control`.

### 3.5 Conditions (not stored; produced per session)

`slot`, `month`, `wind_dir`, `wind_ms`, derived `water_temp_c`, and in the real game the place's local `day`, `hour` and `minute` with that day's `rise_min` and `set_min` (minutes after local midnight). Since 2026-12-05 they come from the game's clock read at the place (`WorldClock`): the real time plus what the player chose to wait this session (`Game.now_utc`, not saved).

- **Legal time**: the jurisdiction's `utc_offset_h` (section 19), plus one hour where `summer_time` is `eu`, from 01:00 UTC on the last Sunday of March to 01:00 UTC on the last Sunday of October (IANA time zone database, `reference_docs.md`).
- **Sun**: day angle g = 2π / (days in the year) x (day of year - 1); Spencer's (1971) series give the equation of time E = 229.18 x (0.0000075 + 0.001868 cos g - 0.032077 sin g - 0.014615 cos 2g - 0.040849 sin 2g) minutes and the declination δ = 0.006918 - 0.399912 cos g + 0.070257 sin g - 0.006758 cos 2g + 0.000907 sin 2g - 0.002697 cos 3g + 0.00148 sin 3g radians. Solar noon is 720 - 4 x longitude - E + 60 x offset minutes after local midnight (longitude in degrees east); sunrise and sunset are noon ∓ 4 x H, with cos H = cos 90.833° / (cos φ cos δ) - tan φ tan δ (the zenith takes in refraction and the sun's half disc). No rise or set (|cos H| > 1): the slot is day. Checked against astral 3.2: within 3 minutes at all sixteen spots through 2026.
- **Slot**: dawn from `DAWN_BEFORE_MIN` (60) before sunrise to `DAWN_AFTER_MIN` (90) after it, day until `DUSK_BEFORE_MIN` (90) before sunset, evening until `DUSK_AFTER_MIN` (60) after it, night otherwise. The four lengths are design fills. Galata on 4 December 2026: sunrise 08:12:22 and sunset 17:36:42 (astral: 08:12:42 and 17:35:37), so the wait panel offers dawn from 07:12, day from 09:42, evening from 16:06 and night from 18:36.
- **Choosing the time of day** (PRD F3): the player waits for one of the other three slots; the wait is the time until it next begins at the place (`WorldClock.until`, which takes the offset at the start itself, so a night when the clocks change is right), added to the clock. A slot it already is there takes no wait (a panel opened a moment before the slot changed, or a slot set by hand in a debug menu): the screen goes back to the clock.
- **Wind**: drawn from one design-fill distribution (`SessionConditions.WIND_WEIGHTS`, Istanbul's poyraz and lodos) with a random generator seeded by the place's local date and hour, so it is the same for everyone at that hour and reproducible in tests.

### 3.6 The tide (2026-12-25; `Tide`, only where the spot has the field `tide`: Saint-Malo)

`tide` is `{moon_m, sun_m, spring_high_utc}`; a position may carry `tide_share` (0 to 1, default 1). With s the seconds since `spring_high_utc`, the sea's level over its middle is

level = moon_m x cos(2π s / 44,714.16) + sun_m x cos(2π s / 43,200) metres,

the moon's half day (12.4206 h) and the sun's (12 h). flow is its rate of change over the fastest it can be, -1 to 1. Saint-Malo's 3.89 m, 1.39 m and 2026-09-28 07:35 UTC are fitted to published figures (the spot's provenance): 10.55 m at a mean spring, 5.0 m at a mean neap. On 26 September 2026 the curve gives 08:21 and 11.66 m where the table gives 8:20 and 12.15 m. The hours of low water are not checked, and the real sea rises and falls in unequal times, which two waves cannot show. The guide says it is an estimate and not a tide table.

`conditions.tide` is `{level_m, flow}` (`WorldClock.at`). It changes, all design fills (`TIDE_*`):
- **Depth**: every point of the position's profile becomes max(depth + level x `tide_share`, `TIDE_DEPTH_MIN` (0.3) x depth). The share is 1 on the mole, 0.5 on the rocks and 0.2 on the sand, where the angler moves with the water's edge.
- **Current**: the position's `current` x lerp(`TIDE_SLACK` (0.3), 1, |flow|).
- **Appetite**: presence (5.1) x lerp(0.7, 1.35, |flow|) (`TIDE_FEED`): fish feed while the water runs and rest at high and low water. The "why" panel says so.
- **A wall**: on a `quay` the deck stands `drop_m` = clamp(-level x share x `TIDE_WALL` (0.55), `TIDE_WALL_M` (-0.3 to 2.8 m)) higher over the sea than usual; the 3D view and the height a fish is lifted (`FightSim.lift_height`) follow it.
- **Waiting**: besides the times of day the player can wait until the tide runs hard: |flow| at `TIDE_RUNS` (0.7) or more of what it is halfway between this high and low water.

Between casts the conditions follow the tide when the level has moved `TIDE_STEP_M` (0.25 m). A link challenge carries no tide: both anglers fish the middle of it.

## 4. Validation rules (start-up and tests)

1. Every required field present, of the right type and inside its range; integer fields are whole numbers.
2. `provenance.default` exists; every provenance entry is a non-empty `source` or `design_fill: true`.
3. Ids unique; every `species_id`, tackle id and `name_key` resolves; every `name_key` exists in en, tr, es and pt.
4. A spot has 3-4 positions; no two share both depth profile and structure (PRD F2); depth profiles are sorted by distance.
5. `feeding_depth_min_m < feeding_depth_max_m`, `temp_min_c < temp_max_c`, `length_min_cm < length_max_cm <= length_record_cm`, `cast_weight_min_g < cast_weight_max_g`.
6. A species listed at a spot accepts the spot's `water_class`.
7. Any failure stops the game at start-up with the file, record id and field named.

## 5. Staged catch resolution

A catch attempt passes six stages. Each stage takes named inputs, returns a number and writes both to the attempt log (PRD F10), so the "why" view and the tests read the same record. All randomness comes from one seeded generator.

Symbols: `K.*` are constants (5.8). `sp` species, `pos` position, `spot`, and the tackle records.

### 5.0 Environment and cast

```
chop        = pos.exposure_by_wind[wind_dir] * min(wind_ms / 10, 1)
clarity_eff = clamp(spot.typical_clarity - K.CHOP_CLARITY * chop, 1, 20)
light       = K.LIGHT[slot]                       # dawn 0.6, day 1.0, evening 0.6, night 0.25
visibility  = n(clarity_eff) * light

reach_ref_m = K.CAST_LEN_FACTOR * rod.length_m * (1 + ln(1 + lure.weight_g) / ln(1 + K.CAST_WEIGHT_REF_G))
weight_fit  = max(K.CAST_FIT_MIN, band(lure.weight_g, rod.cast_weight_min_g, rod.cast_weight_max_g, rod.cast_weight_max_g))
headwind    = max(0, cos(angle between wind_dir and pos.facing)) * min(wind_ms / 10, 1)
cast_max_m  = reach_ref_m * weight_fit * (K.CAST_SKILL_BASE + (1 - K.CAST_SKILL_BASE) * n(angler.casting_distance)) * (1 - K.CAST_HEADWIND * headwind) * rig_factor
cast_m      = cast_max_m * power_input            # power_input 0..1 from the player
aim_error   = normal(0, 0.15 - 0.12 * n(angler.casting_accuracy)) radians
water_depth = interpolate(pos.depth_profile, cast_m)
```

`rig_factor` is 1 for a lure and `K.FLOAT_CAST_FACTOR` (0.65, design fill) for a float rig: the float and the bait hanging under it drag in the air and on the line (R12, 2026-11-19: the 4 m float rod showed 52 to 62 m, now about 40 m). `headwind` is 0..1: 1 when a wind of 10 m/s or more blows straight into the angler's face, 0 with the wind from the side or behind (a tail wind does not add distance in 0.1). The reference reach grows with rod length and with lure weight (a 30 g lure reaches twice as far as a weightless one); the first version of this formula ignored lure weight and gave a medium rod only 33 m, so it was replaced. A lure outside the rod's casting range sets `lure_out_of_range`, which drives the rig warning (PRD F4). The lure's depth during the retrieve comes from its sink rate, the count-down the player allows and the retrieve speed, kept between `run_depth_min_m` and `run_depth_max_m`; the formulas below take it as `lure_depth_m`.

### 5.1 Stage 1: presence (is the species here now?)

```
A     = spot.species[sp].abundance_by_month[month]
T     = sp.activity_by_slot[slot]
D     = clamp((water_depth - sp.feeding_depth_min_m) / (0.5 * (sp.feeding_depth_max_m - sp.feeding_depth_min_m)), 0, 1)
Theta = band(water_temp_c, sp.temp_min_c, sp.temp_max_c, K.TEMP_M)
S     = K.STRUCT_BASE + (1 - K.STRUCT_BASE) * n(pos.structure)
presence = A * T * D * Theta * S                  # 0..1
```

**Weather** (2026-12-23, `game/sim/weather.gd`; constants `WEATHER*`, all design fill). `cond.weather` is one of clear, cloud, rain, fog, gale; conditions without it are clear. `Weather.kind_at(place's climate, local date and hour)` is seeded by the climate and the date, so everyone has the same weather and a forecast is never wrong. A day is rainy with p = rain_days_by_month / days in the month (`climates.json`, sourced per place), else a gale day (gale_days_by_month, design fill), else foggy (`WEATHER_FOG_DAYS`), else cloudy with `WEATHER_CLOUD_P`. The day has four parts of six hours: rain falls in one to three of them, fog lasts until noon, a gale blows from its part to midnight.

| Kind | light x | clarity + | dull | rough |
| --- | --- | --- | --- | --- |
| cloud | 0.85 | 0 | 0.35 | 0 |
| rain | 0.70 | -1.5 | 0.70 | 0 |
| fog | 0.65 | 0 | 0.60 | 0 |
| gale | 0.85 | -1.0 | 0.35 | 0.45 |

- `light` and `clarity` act through the environment (visibility), so scent and flash count for more.
- By day only: `T = T_day + dull * max(max(T_dawn, T_evening) - T_day, 0)`.
- `presence *= 1 + rough * (2 * aggression - 1)` with aggression 0..1: hunters come in, grazers leave.
- Fog brings at most `WEATHER_FOG_WIND_MS` of wind; a gale blows `WEATHER_GALE_MS` from the climate's `gale_dir`.

The season lives in `abundance_by_month`; the temperature range must not take away a fish a source places at a spot all year. Rule (2026-12-11, test): horse mackerel and picarel, which Zengin (2009) records at the Galata Bridge all year, keep Theta of at least 0.9 in every month of the bridge's water (minima 8 °C, design fill; the bridge's coldest monthly mean is 8.2 °C).

### 5.2 Stage 2: attraction (does the presentation reach it and appeal?)

```
bright = clamp((light - K.DAY_LIGHT_FROM) / (1 - K.DAY_LIGHT_FROM), 0, 1)
from = sp.feeding_depth_min_m + K.DAY_DEEP * bright * (min(sp.feeding_depth_max_m, water_depth) - sp.feeding_depth_min_m)
band_at(top) = band(lure_depth_m, top - lure.call_m, min(sp.feeding_depth_max_m, water_depth), K.REACH_BASE + K.REACH_CLAR * n(clarity_eff))
G = max(band_at(from), K.DAY_HIGH * band_at(sp.feeding_depth_min_m))
M = 1 if lure.imitates has sp.diet_tags[0], K.DIET_SECOND if it has another of them, else K.DIET_MISS
g = sp.mouth_gape_mm / 10                         # gape in cm
Z = band(lure.length_cm, K.SIZE_LO * g, K.SIZE_HI * g, K.SIZE_M * g)
V = 1 - K.SPEED_PEN * abs(n(retrieve_speed) - n(sp.speed))
V_float = 1 - K.SPEED_PEN * K.BAIT_STILL_PEN * (1 - n(lure.action)) * n(sp.speed)   # a bait under a float (R12); a live bait swims
cue = max(0.5 * n(lure.flash) + 0.5 * n(lure.action), n(lure.scent))
F = K.DETECT_BASE + (1 - K.DETECT_BASE) * (visibility + (1 - visibility) * cue)
B = clamp(1 - K.FLASH_SHY * clamp((lure.flash - K.FLASH_SHY_FROM) / (20 - K.FLASH_SHY_FROM), 0, 1) * n(sp.caution) * visibility, 0, 1)
attraction = G * M * Z * V * F * B                # 0..1, times Q of the baiting (below)
```

**What tells one lure from another (U7, Implemented 2026-12-23, design fill).** Three rules came with the twelve lures and four baits, so that no single one is best everywhere. *Main food*: the first of `diet_tags` is what a species eats most; a bait that stands for it counts fully, one of its other foods `DIET_SECOND`. *Daylight*: in full day the shallow edge of the feeding band sinks by `DAY_DEEP` of its range, and what stays up counts `DAY_HIGH`; at dawn, in the evening and under a dull sky nothing changes. *Glare* (`B`): metal brighter than `FLASH_SHY_FROM` puts a cautious species off when it can see well, and does nothing at night or in murk. A popper's `call_m` lifts the shallow edge for itself. The why view tells each of them: the food line always, the daylight line when the edge moved half a metre or more, the glare line when `B` is under 0.85.

In murky water or low light, flash and action do the work that visibility cannot; in clear daylight they add little. Since R12 (2026-11-18) a scented bait does the same work by smell: the cue is whichever is stronger, sight or scent. Every lure in `lures.json` but the scented soft sandworm (2026-12-23) has a sight cue above its scent. `BAIT_STILL_PEN` (0.6, design fill) replaces the retrieve match for a bait under a float: it barely moves, so fast hunters pass it more often than slow grazers.

**Float rig (R12, Implemented 2026-11-18).** `Presentation.float_lure(bait, float, depth_m)` turns a bait (`baits.json`) under a float (`floats.json`) into the lure-shaped record every stage reads: `imitates` = the bait's `target_diet_tags`, `length_cm` = `size_cm`, flash 1, action 2, `scent` from the bait, `weight_g` and `hook_gape_mm` from the float rig, and `run_depth_min_m` = `run_depth_max_m` = the depth the angler sets, clamped to the float's `depth_min_m`..`depth_max_m` (default `depth_default_m`). In `WaitSim` the bait hangs at that depth or at 0.9 of the water depth, whichever is shallower; it stays where it landed until the angler reels (then it comes in at the same depth). A bait is used when it goes on the hook (R20, below), not on every cast; a line break loses no extra bait.

**Bottom rig (Implemented 2026-12-17, design fill).** The tackle `bottom` (a 3.9 m rod for 30 to 120 g, a 5000 reel, 0.30 mm monofilament, a 0.6 m monofilament hook length) fishes the same baits on the bottom under a pear lead (`sinkers.json`, 50 g). `Presentation.bottom_lure(bait, sinker, vigor)` is the float record with `presentation = "bottom"`, the lead's weight and hook gape, and no float. `rig_factor` in the cast is 1 (no float drags). The bait lies at `FightSetup.BOTTOM_ON_BED` (0.97) of the water's depth where it landed: `lure_depth_m = 0.97 * depth_at(cast_m)`, so a deep feeder that a float set at 3 m misses is in reach (stage 2's `G`). It stays put while the angler waits; reeled, it is dragged along the bed (its depth follows `depth_at`). A lead lying still never snags; dragged, it can, by the same `SNAG_RATE_PER_S` as a lure near the bottom. From a boat it is a sinker like any other (falls at `sink_rate_m_per_s`, rises when reeled). Baiting, stock, fly-off, theft and snag losses are the float rig's: `Presentation.is_bait` covers both. At 30 m from the Karaköy end and Sarayburnu's tip at dawn and in the day, 40 casts of 120 s gave 24 to 35 takes with the bottom rig against 30 to 37 with the float, with scorpionfish, goby and red mullet first at Sarayburnu.

**Drifting float (Implemented 2026-12-17, design fill).** From the shore, a float rig whose line is given out (the wait's "Give line" key, `WaitSim` input `drift`) travels with the current along the edge, to the angler's right: speed `c = FLOAT_DRIFT_PER_CURRENT (0.02) * position.current` (the position's `current`, 1 to 20, until now unused; 0.06 to 0.32 m/s over today's positions), up to `FLOAT_DRIFT_MAX_M` (30 m) along. The float keeps its distance out and its depth; its sideways place is `lure_x = lure_x0 + lure_x_per_m * distance + float_drift_m`, which the bait shoals read. While it moves, interest is multiplied by `1 + FLOAT_DRIFT_GAIN (0.4) * clamp(c / FLOAT_DRIFT_REF_MS (0.2), 0, 1)`. A strike's hook chance is multiplied by `1 - FLOAT_DRIFT_HOOK_LOSS (0.35) * clamp(float_drift_m / 30, 0, 1)` (the belly of line the drift leaves). Reeling stops the drift and scales the drift with the distance, `float_drift_m *= distance_after / distance_before`, so the float comes back along the line. Not from a boat, and not for a lure or a bait on the bottom (`FloatDrift`, `game/sim/float_drift.gd`). At 30 m, 60 casts each, the first take came after 41 s still against 28 s drifting at the Karaköy end at dawn (59 against 42 s by day), and 25 against 17 s at Sarayburnu's tip.

**Live bait (R12 extension, Implemented 2026-11-18).** A bait with `from_species` is a fish from the bag: `live_istavrit` is a horse mackerel of at least its legal length (`regulation.min_length_cm`; an undersize fish must go back, so it is never bait). The smallest legal one goes on the hook at the first cast and **stays out between casts** (2026-11-19): `FishingSession.live` holds it with a `vigor` from 1 to 0. A cast that ends without a fish wears it by `K.LIVE_WEAR_PER_CAST` (0.15) plus `K.LIVE_WEAR_PER_S` (0.003) per second waited, plus `K.LIVE_BITTEN_WEAR` (0.3) if a fish only mouthed it (a missed take or a failed hook); at 0 it is spent and the next cast takes the next fish. Its `action` is the data value times vigor (at least 1), so a tired bait draws fewer fish. A fish that takes it (a hooked fish) keeps it; leaving the view puts a live bait that is still alive back in the bag. `Presentation.bait_stock` counts the bag's fish, plus the one out. Optional bait fields: `action` (1-20, default 1; a live fish swims, so action 16), `hook_gape_mm` (overrides the float's hook: 14 mm for a fish bait), `from_species`. Through `V_float` the swimming bait suits the fast hunters (bluefish, bonito) and through `M` its `small_fish` tag matches their diet, while shrimp stays the horse mackerel bait (test). The rig is `float` in `FightSetup.TACKLES` (`float_rod`, `float_reel`, `float_line`, `float_leader`, bait `shrimp`, float `float_rig`); all values are design fills.

**Baiting by hand (R20, Implemented 2026-11-19).** `FishingSession.needs_baiting(ctx)` is true when a float rig has no bait out (`shrimp_on` or a live fish) or a lure rig is not the one last rigged (`rigged`; the rig in hand at arrival is rigged; a lure lost to a line break or a cut leader clears it). Then Cast opens the baiting screen. Its movements and the quality `q` (good at 0.75 and above, fair at 0.4) are below, under "Baiting by hand, the movements". `bait_hook(ctx, q)` takes a shrimp or the smallest legal live fish from the bag and stores `rig_quality = q`. Effects: attraction is multiplied by `Q = RIG_Q_MIN + (1 - RIG_Q_MIN) * q` (`RIG_Q_MIN` 0.8; the result's `"Q"`); on a cast a natural bait flies off with probability `BAIT_FLYOFF * (1 - q)` (0.35); a fish that mouths a shrimp without being hooked steals it with probability `BAIT_STEAL * (1.2 - q)` (0.5); a live fish's wear per cast is multiplied by `1.5 - 0.5 * q`. Changing the rig or the bait (`rig_changed`) puts a live fish back in the bag and needs a new baiting. All constants are design fills. The session's draws use its own seeded generator (seed 4241).

**Boat drift (Implemented 2026-11-23, R23, design fill).** A position with `stage: "boat"` (and `rent_tl`) is a rented boat. Drift `d = clamp(BOAT_DRIFT_PER_WIND * wind_ms, 0, BOAT_DRIFT_MAX_MS)`; the boat's distance out `x = BOAT_DROP_M + d * t`, and the water under it is the position's depth profile at `x`. The cast is a drop of `BOAT_DROP_M`. A sinker's deepest point is `min(run_depth_max, 0.95 * water) * cos(atan(d / sink_rate))`. Interest is multiplied by `1 + BOAT_DRIFT_GAIN * clamp(d / BOAT_DRIFT_REF_MS, 0, 1)`. Reeling lifts the lure (as a sinker from the shore) and the drop ends at the surface. Lift at the end of a fight: `LIFT_HEIGHT_BOAT_M`. At anchor (R23 part 2, 2026-11-28) `d = 0`: the boat holds over the water at `BOAT_DROP_M`, the line hangs straight down (`cos = 1`) and the drift's interest gain is 1 (`FishingSession.anchored`, passed to `WaitSim` as `ctx.anchored`).

**Spots and their rules (Implemented 2026-11-21, R17).** A spot's optional `jurisdiction` names a record in `jurisdictions.json` (default `tr_national`). On the street, the fishmonger, the bag and the quests get `Regulations.species_at(database, jurisdiction)`: the species list with each `regulation` replaced by that country's rule (a species without a rule there keeps its own; 2026-12-22). `FishingSession.release_undersize` and the result's undersize line use `Regulations.is_undersize(database, jurisdiction, species, length)`. The map projects a spot at `x = (lon - lon_mid) * cos(lat_mid) * s`, `y = -(lat - lat_mid) * s`, with `s` the largest scale that fits the bounds (spots plus 0.012 degrees) in the chart.

**Squid and the squid jig (Implemented 2026-11-21, design fill).** In `CatchModel.hook`, H1 (the gape fit) is 1 for a species with `cephalopod: true` on a lure whose `hook_pattern` is `squid_jig`, `SQUID_ON_HOOK` (0.15) for it on any other hook, and the usual gape band times `FISH_ON_SQUID_JIG` (0.1) for a fish on the jig. A cephalopod's `mouth_gape_mm` stands for the size of prey its arms seize, so it only sets the lure size band in the attraction stage. `Baiting.good_for` names a cephalopod only for a squid jig and a fish only for other lures.

**The landing up the wall (Implemented 2026-11-21, design fill).** `FightSim._step_landing`: the lift goes from 0 to 1 at `reel * LAND_LIFT_M_PER_S / H` per second, with `H = FightSim.lift_height` (`LIFT_HEIGHT_BRIDGE_M` for a bridge position, `LIFT_HEIGHT_QUAY_M` for a quay or the rocks, `LIFT_HEIGHT_BEACH_M` of sand for a beach). Line tension is `T = W * s * (1 + surge)`, with `s = BEACH_WEIGHT_SHARE` on a beach (the wash and the sand carry most of a fish drawn up the slope; added 2026-11-24, design fill) and 1 elsewhere: surge is 0 between kicks, `LAND_KICK_SURGE` while a kick is reeled through after `LAND_KICK_GRACE_S`, and 0.4 of that otherwise; `T > Beff` parts the line (`line_break`). The kick and hanging hazards and the last share at the rail (`LAND_HANG_HAZARD`, `LAND_KICK_HAZARD`, `LAND_BASE_SHARE`, scaled by `1 - landing_q`) are unchanged. `FishingSession.release_undersize(n)` sets `kept = false` on the undersize fish among the last n catches; `SaveGame.apply_result` adds only kept fish to the bag.

**Pulls that are not fish, torn lures and the sabiki (Implemented 2026-11-21, design fill).** In `WaitSim.step`, while fishing and not already in a take, weed opens a false take with probability `WEED_RATE_PER_S * dt`; a lure that is not under a float and lies within `SNAG_NEAR_BOTTOM_M` of the bottom opens a snag with probability `SNAG_RATE_PER_S * dt`. A false take lasts `FOUL_WINDOW_S`; left alone it passes (`take_missed` with its `kind`, nothing lost). A strike on weed sets `fouled = "weed"` and ends the cast; on a snag the line parts with probability `SNAG_BREAK` (`fouled = "snag_break"`, the lure is lost, `FishingSession.lose_to_snag`) or the lure comes free and fishing goes on. A failed hook on a soft plastic tears it off with probability `SOFT_TEAR` (`FishingSession.lure_torn`). On landing a sabiki fish, `FishingSession.sabiki_extras` gives each of the other `SABIKI_HOOKS - 1` hooks another fish of the same species with probability `p = SABIKI_EXTRA_P * schooling`; its length is drawn as the hooked fish's (`FightController.draw_length_cm`) and its weight is `lw_a * L^lw_b / 1000` kg. Constants in `constants.json`. A sabiki fish that is not struck before its window ends hooks itself with probability `SABIKI_SELF_HOOK * h(timing 0.5)` (2026-11-28, design fill: the jigging string of flies hooks schooling fish on its own); it is played as a hooked fish with `timing_quality` 0.5.

**Several lures for a rig (U7, Implemented 2026-12-23).** `FishingSession.lures` (rig: lure id) holds the choice; a rig not in it fishes its first lure. `rigged` is the lure tied on, so another lure of the same rig must be put on by hand too. The game keeps the choice in `Game.lures` until it is closed; it is not saved, and a challenge starts without it. A cut bait comes off in proportion to its softness: the fly-off and steal chances are multiplied by `BAIT_TOUGH / durability` (shrimp 1, ragworm 0.8, mussel 2). `Baiting.good_for` names the species whose diet, size band and hook band multiply to at least `GOOD_FOR_FIT` (0.3), best first, among those of the place. Six lures open by level (`unlocks.json`) and come as that level's gift (`levels.json`).

**Better outfits and the wire leader (U8, Implemented 2026-12-23, design fill).** `Gear` (`game/sim/gear.gd`, pure) adds two better grades of rod and reel to every rig. `rods.json` holds them as `{rig}_rod_2` and `{rig}_rod_3` with a `grade`, `reels.json` as `{rig}_reel_2` and `_3`. No formula is new; the records feed the rules that were there: a longer rod with a heavier `cast_weight_max_g` casts farther (stage 1), a more sensitive one gives a longer strike window (`TW_SENS * n(sensitivity)`), and a smoother reel lowers the jerk `1 + SPIKE * (1 - n(smoothness))`, so more drag can be set before a run breaks the line. `Gear.gains` measures those three against the grade below and the shop shows them:

| Rig | Grade 2: cast, strike, drag | Grade 3: cast, strike, drag |
| --- | --- | --- |
| lrf | +1.3 m, +0.06 s, +0.13 kg | +1.3 m, +0.06 s, +0.15 kg |
| spin | +1.8 m, +0.09 s, +0.41 kg | +3.5 m, +0.09 s, +0.49 kg |
| capari | +3.6 m, +0.09 s, +0.21 kg | +3.6 m, +0.09 s, +0.19 kg |
| float | +2.0 m, +0.06 s, +0.12 kg | +3.0 m, +0.06 s, +0.14 kg |
| bottom | +4.1 m, +0.09 s, +0.29 kg | +2.0 m, +0.09 s, +0.35 kg |
| egi | +1.7 m, +0.06 s, +0.20 kg | +1.7 m, +0.09 s, +0.24 kg |

An outfit is an item of the bag under its rod's id, so the save has no new field; `Gear.grade_of` fishes with the best one owned. `shop.json` sells them (`gear`, once each, `Economy.is_gear`), `unlocks.json` opens them by level (kind `gear`, levels 6 to 30).

The wire leader (`wire_leader` in `leaders.json`; its `rigs` say where it fits: spin, float, bottom) is bought by the piece and chosen on the baiting board or in the rig panel. `FishingSession.wired` (rig: true) holds the choice for the run in `Game.wired`, like the lures. While the bag has one, `FightSetup.build` gets it as `leader_id`: `WIRE_CUT_FACTOR` 0 stops teeth, and its visibility (18 of 20) raises `suspicion` in stage 3. Measured at the Galata Bridge in October with the minnow: a bluefish cuts the rig's own leader in 26 of 100 fights and the wire one in none; by day its commit falls from 0.750 to 0.732, a sea bass's from 0.386 to 0.353. A line break or a snag that breaks the line takes the leader with it. `WhyReport` adds `WHY_WIRE` when a wire leader makes the fish more suspicious than 0.15. A link challenge is fished with the first outfit and the rigs' own leaders (`own_gear` false).

**Baiting by hand, the movements (R20, Implemented 2026-12-25; replaces the traced lines of 2026-11-20, which players could not make sense of).** The baiting screen (`BaitScreen`) first lists `Baiting.options(database, save)`: one entry per lure of a rig and per bait on each bait rig, each with its stock, in one tray per rig; choosing one switches the rig (and the bait or lure). Then the bench (`BaitBench`) shows the hook upright, held by its eye, 1 unit wide and `Baiting.ASPECT` (0.56) high. Only the finger's movement counts, never where it is, so it may lie anywhere. Each kind has two or three strokes (`Baiting.STROKES`, design fill) of four types:
- **thread**: the bait goes along the hook's wire (`Baiting.wire`: the point, the bend, up the shank to the eye). `at` is how far its head is up the wire, from `-GAP` (before the point). A finger step `b` moves it by the largest `b . tangent(at + l)` for `l` in 0..`BAIT_LEAD` (0.13), so a finger that turns the bend a little early still brings it round. Until `at` reaches `BAIT_BARB` (0.05) the bait slips off when let go; past it the barb holds it and it does not come back. `mark` is where the head belongs; let go within `BAIT_MARK_TOL` (0.035) of it or past it, the bait is on. Past the mark it bunches up: `bunched = clamp((at - mark - BAIT_MARK_TOL) / BAIT_BUNCH, 0, 1)` (`BAIT_BUNCH` 0.12). Pushed faster than `BAIT_TEAR_SPEED` (1 board width a second) it tears: `tear += (v - BAIT_TEAR_SPEED) * dt * BAIT_TEAR * soft` (`BAIT_TEAR` 1.5; `soft` is the stroke's own). Score: `(1 - bunched) * (1 - tear)`.
- **hold**: a live bait is held for `hold_s`; every finger step beyond `BAIT_STEADY` (0.004) adds to `shake`. Score: `1 - clamp(shake / BAIT_SHAKE, 0, 1)` (`BAIT_SHAKE` 0.25). Let go, it starts over.
- **slide**: a part goes along a line (a shell off, a snap shut, a tail to the side); made at its end, or when let go past `BAIT_NEAR` (0.85) of it.
- **wind**: the thread goes round once for each turn of the finger, whichever way.

Slides and turns cannot go wrong. The quality is the mean score of the strokes that can, and 1 where none can (a hard lure, a sabiki); it feeds the rules above unchanged. The bench ends with a word on what the quality came from (`Baiting.fault`: torn, over the mark, shaken).

### 5.3 Stage 3: commit (nibble or take?)

While the lure is fished, each species produces **interest events** as a Poisson process:

```
rate_interest = K.R0 * presence * attraction      # events per second
suspicion     = n(sp.caution) * n(leader.visibility) * visibility
pressure      = n(sp.caution) * n(spot.pressure)
c = clamp(K.COMMIT_BASE + K.COMMIT_AGG * n(sp.aggression) - K.COMMIT_LINE * suspicion - K.COMMIT_PRESS * pressure, K.COMMIT_MIN, K.COMMIT_MAX)
rate_take     = rate_interest * c
```

Each interest event is a **committed take** with probability `c`, otherwise a **nibble** (a visible sign, no hook-up). The wait for a take is exponential with the summed `rate_take` of all species present: `median wait = ln(2) / sum(rate_take)`. After a take, that species' rate is multiplied by `1 + n(sp.schooling)` for 60 s (a shoal is under the lure).

**The follower (2027-01-01, design fill).** Half of the interest events (`FOLLOW_SHARE`, 0.5) on a lure that is wound in by hand from the shore are not decided at once: the fish swims after the lure for up to `FOLLOW_S` (2.6 s). Baits, sabikis and boats have none. What it wants (`WaitSim.follow_want`) comes from the species' `speed`: from `FOLLOW_CHASE_SPEED` (15) on it chases and wants the lure **faster** (`FOLLOW_STEP`, 0.25 of the reel's range more, or 0.9); a slower one stalks and wants it to **stop**, or to **move** when it lay still. Done for `FOLLOW_TAKES_S` (0.35 s), the fish takes with `c + (1 - c) * FOLLOW_GAIN` (0.8); left alone it takes with `c * FOLLOW_LEFT_K` (0.6); the opposite sends it off at once. The draw uses its own random numbers.

**Mouths (2027-01-01, design fill).** Whether the hook fits the mouth (stage 4's `H1`) is settled before the take: an interest event from a fish whose mouth does not go round the hook (chance `1 - H1`, its own random numbers) is a nibble marked `mouth`. So a take can always be hooked, and the fish landed over time stay the same but for the better strike (5.4).

**Beginner's luck (2027-01-01, design fill).** While nothing is in the angler's log, every interest rate is multiplied by `FIRST_FISH_GAIN` (3); not in a link challenge. Until that first fish, also (2027-01-02, design fill):
- the place's clock gives clear weather instead of the day's (`Profile.clock_at`, `WorldClock.at(..., fair)`); hour and month stay real;
- a strike at nothing frightens no fish, a take waits at least `FIRST_FISH_STRIKE_S` (3 s) and a strike inside it always holds (`H` with timing 1), and no weed or snag bites;
- what goes wrong by chance in the fight goes wrong `FIRST_FISH_RISK` (0.2) times as often (`FightSim.lend_luck`: the hook, teeth, the rocks, the lift). A line pulled past its strength breaks as ever, and a fish left without the reel is lost;
- the fish is never below the place's legal size (`FishingSession._length_cm`), nor are its companions on a sabiki.

**The first day's steps (`FirstSteps.next`, 2027-01-02, design fill).** With a fish in the log and no more than one day fished, the street's arrow points to the first of these that holds: `bring`, the nearest person whose quest the bag fulfils; `show`, while no quest was ever taken, the nearest person who offers one; `sell`, the fishmonger, while the bag holds a fish of legal size with a price that no taken quest counts. Talking to someone answers `show` and opening the fishmonger answers `sell` until the next trip. With no step left the arrow shows the nearest fishing place, as on every other day.

**The forecast (`BiteForecast`, 2027-01-01, design fill).** For a bait or lure at a position, in the present conditions: takes a minute = the sum over the species of `rate_interest * c * H1` on a cast of 20 m, at the best of four depths and two retrieve speeds. Level 1, 2 or 3 when a take comes at least every 30, 8 or 2.5 minutes (`BITE_LEVELS_MIN`). Shoals, the follower and the named fish are not in it. After `QUIET_CASTS` (2) casts in a row of at least `QUIET_CAST_S` (15 s) without a take or a follower, the screen points to the tackle box if something in the bag has a higher level.

**Striking at nothing** sends the fish near the lure off for `STRIKE_WARY_S` (4 s): no interest in that time, and a follower is gone. Before, tapping all the time hooked 75 % of the takes against 83 % for a strike on time.

Strike window after a take: `window_s = K.TW_BASE + K.TW_SENS * n(rod.sensitivity) + K.TW_AGG * n(sp.aggression)`. A strike outside it misses (PRD F7). `timing_quality` is 1 at the centre of the window and 0 at its edges.

### 5.4 Stage 4: hook hold

```
H1 = band(lure.hook_gape_mm, K.GAPE_LO * sp.mouth_gape_mm, K.GAPE_HI * sp.mouth_gape_mm, K.GAPE_M * sp.mouth_gape_mm)
H2 = K.PEN_BASE + (1 - K.PEN_BASE) * (0.5 * n(rod.power) + 0.5 * (1 - n(line.stretch)))
H3 = K.TIMING_BASE + (1 - K.TIMING_BASE) * timing_quality
h  = clamp(H1 * H2 * H3, 0, K.HOOK_MAX)           # probability the hook sets and holds
```

In the live wait the mouth is settled before the take (5.3), so the strike rolls `min(H2 * H3, HOOK_MAX)`, and from `timing_quality` `HOOK_TIMED_FROM` (0.4) on this rises evenly to `HOOK_MAX` (0.98) at the centre of the window (2027-01-01, design fill).

### 5.5 Stage 5: fight (does the tackle survive, does the fish tire?)

The fish drawn: `length_cm = length_min + (length_max - length_min) * u^2` with `u` uniform 0..1 (small fish common, big fish rare).

```
W      = sp.lw_a * length_cm ^ sp.lw_b / 1000                         # kg
F_max  = W * (K.PULL_BASE + K.PULL_STR * n(sp.strength))             # peak pull, kgf
E0     = F_max * (K.STA_BASE + K.STA_RANGE * n(sp.stamina))          # energy pool, kgf.s
B_eff  = min(line.breaking_strain_kg, leader.breaking_strain_kg)
         * (K.KNOT_BASE + K.KNOT_SKILL * n(angler.knot_strength))
         * (1 - K.ABRASION * n(pos.structure) * (1 - n(leader.abrasion_resistance)))
```

Real-time rules, per simulation tick:
- The fish alternates run, rest and thrash states (seeded). Its pull is `F_fish = F_max * effort * sqrt(energy / E0)`.
- The angler's pull is `P = angler_pull_max * (0.5 * reel + 0.5 * rod)` with `angler_pull_max = K.ANGLER_PULL_BASE + K.ANGLER_PULL_RANGE * n(rod.power)`; `reel` and `rod` are the two thumb inputs, 0..1.
- Line tension is `T = min(F_fish + P, drag)`. When fish and angler together exceed the drag, the drag slips and line pays out at `run_speed * effort * sqrt(energy / E0) * (F_fish + P - drag) / (F_fish + P)`, with `run_speed = K.RUN_SPEED_BASE + K.RUN_SPEED_RANGE * n(sp.speed)`.
- When the drag holds and the player reels, line comes in at `reel * reel.retrieve_m_per_s * (1 - F_fish / drag)`. So a fish strong enough to slip the drag cannot be brought closer until it tires.
- At the start of a run the tension overshoots: `spike = drag * (1 + K.SPIKE * (1 - n(reel.smoothness)))`.
- **Line break:** immediately if `T` or `spike` exceeds `B_eff`; also if `T` stays above `0.8 * B_eff` for more than 2 s.
- **Hook pull-out:** the line is slack when the fish is not running and the angler keeps less than `K.SLACK_SHARE` of the possible pull on it; then a hazard of `K.SLACK_HAZARD * (1 - h)` per second. Keep reeling when it rests.
- **Tiring:** `d(energy)/dt = -(T + K.REST_DRAIN * F_max)`. More drag tires the fish faster and risks the line. That trade-off is the fight.
- **Teeth (owner decision 2026-11-11):** a species with teeth cuts the leader at a constant hazard over the fight:
  `cut_rate = K.TEETH_RATE * n(sp.teeth) * (1 - n(leader.abrasion_resistance)) * (K.WIRE_CUT_FACTOR if leader.type == "wire" else 1)`, and `p_cut = 1 - exp(-cut_rate * min(t_fight, 90 s))`. A cut ends the fight at once. Wire is immune, but its visibility feeds stage 3 suspicion like any leader's.
- **Landing phase** starts when `energy <= K.LAND_ENERGY * E0` and the fish is close.
- **90 s rule (PRD F8):** if a fight reaches 90 s it is resolved at once: landed if `energy <= 0.4 * E0` and the fish is within `K.CAP_LAND_DISTANCE_M` (5 m) of the shore, otherwise the hook pulls out. The distance condition was added by the owner on 2026-11-13 after a 93 cm sea bass was counted as landed 69 m out. This is a deliberate game rule, not realism. It is not rare: with the drag set to a third of the line strength, the closed-form estimate exceeds 90 s on light tackle for a 62 cm sea bass (109 s) and an 80 cm bluefish (133 s), and on medium tackle for an 80 cm bluefish (95 s) and an 80 cm sea bass (102 s); it stays under it for the small and mid-size fish tested (50 cm bluefish on light tackle: 83 s). The owner decided on 2026-11-11 that the rule stays and that the game warns the player (PRD F19, P1) when light tackle meets a big fish.

Closed-form estimate at a constant drag, used in the worked examples and as the test oracle for the tick model:

```
T_bar   = min(drag, F_max)
t_tire  = (1 - K.LAND_ENERGY) * E0 / (T_bar + K.REST_DRAIN * F_max)
t_reel  = hook_distance_m / reel.retrieve_m_per_s
t_fight = (t_tire + t_reel  if F_max > drag  else  max(t_tire, t_reel)) + K.LAND_PHASE
```

### 5.6 Stage 6: landing

```
q         = 1 - clamp(W / B_eff - K.LAND_FREE, 0, 1) * pos.landing_difficulty   # probability the fish is landed at the edge
visible_m = K.VIS_BASE + K.VIS_RANGE * visibility                               # fish becomes visible inside this distance
```

### 5.7 The chain

`P(landed | take) = P(strike inside the window) * h * (1 - p_cut) * P(no break, no pull-out) * q`. The first and third factors are the player's doing; the others come from the match between tackle and fish. The attempt log stores every symbol above, per stage.

### 5.7.1 Link challenge (2026-12-12, design fill)

Today's water (`Challenge.daily`): the date's seed `year x 10000 + month x 100 + day` picks one of the shore positions of `DAILY_SPOTS` (no boat) and one of the four slots; the hour is `DAILY_SLOT_HOURS[slot]`, the wind `SessionConditions.from_clock` at that date and hour, the rig `DAILY_RIG`. The same date gives the same water on every phone (by the phone's local date).

A challenge is `CHALLENGE_CASTS` (10) casts at one spot, position and rig under fixed conditions (slot, month, hour, wind direction, wind speed in half metres a second; no minute, so the clock does not move them). The score is `score_g = round(sum of weight_kg x 1000)` over every fish landed in those casts, fish put back included, with `best_mm = round(max length_cm x 10)` as the tie-break: more grams wins, then the longer fish, else a tie. Fairness comes from the seeds: `FishingSession` seeds the wait and the fight from the cast count and the shoals from `month x 1000 + hour`, so two anglers who play a challenge meet the same fish on the same cast; only their casting, retrieve, strike and fight differ. The code (`Challenge.encode`) is `1.spot.position.rig.month.hour.slot.wind_dir.wind_half_ms`, plus `.score_g.best_mm` when it carries a score; `Challenge.decode` refuses an unknown version, place, rig, slot or direction, a boat position, and values out of range (month 1-12, hour 0-23, wind 0.5-12 m/s, score 0-10,000 kg).

### 5.7.2 Fight feel (2026-12-12, design fill)

`FightFeel.step`: no pulse while `tension_ratio < FEEL_BUZZ_FROM` (0.75). Above it, `u = (ratio - FEEL_BUZZ_FROM) / (1 - FEEL_BUZZ_FROM)`; a pulse of `lerp(FEEL_BUZZ_MS_MIN, FEEL_BUZZ_MS_MAX, u)` ms (12 to 35) fires each time a countdown of `lerp(FEEL_BUZZ_GAP_SLOW_S, FEEL_BUZZ_GAP_FAST_S, u)` s (0.7 to 0.18) runs out, so the rate does not depend on the frame rate. `FightFeel.landing_scale(t)`: the game speed for `t` real seconds after a catch, `lerp(FEEL_LAND_SLOW, 1, (t / FEEL_LAND_S)^2)` (0.35 to 1 over 0.7 s), then 1.

`FightFeel.moment_scale(moment, t)` (2026-12-23) names the moments that slow the clock, `t` in real seconds: `strike` holds FEEL_STRIKE_SLOW (0.06) for FEEL_STRIKE_HOLD_S (0.08 s) and is back at 1 by FEEL_STRIKE_S (0.32 s); `jump` holds FEEL_JUMP_SLOW (0.45) for FEEL_JUMP_HOLD_S (0.7 s) and is back by FEEL_JUMP_S (1.2 s); `land` is `landing_scale`. The way back is `smoothstep`. Only the clock changes: the fight runs on game time with a fixed step, so its result does not. The slowed jump also gives the player about twice the real time to ease the rod. `FightFeel.strike_word(timing_quality)`: "perfect" from FEEL_STRIKE_PERFECT (0.8), "hooked" from FEEL_STRIKE_GOOD (0.45), else "only just". The picture's own reactions (zoom, jolt, shake, the coral edge, splashes, the line's hum) are presentation and hold no rule: `ViewFeel`, `Splash3D`, `SoundDirector`.

The load shown (2027-01-01, `LinePulse`, drawing only): `1 + depth x beat + 0.4 x yank^2` times the sim's tension, on average 1. The beat runs at `lerp(5.5, 2.0, (length_m - 0.15) / 0.7)` Hz times 1 in a run, 0.45 at rest, 1.3 in a thrash, with a depth of 0.20, 0.07 and 0.38; a head shake beats at `SHAKE_HZ` with 0.5; the yank lasts 0.45 s from the start of a run. The rod's bend, the arms' spring, the buzz and the tug of the picture read it. The sim keeps the mean on purpose: a pull that dips under 0.8 of the line's strength on every beat would reset the strain clock, and a line would hardly ever break.

`FishFlap` (drawing only, seeded): a flip every `lerp(0.075, 0.17, (length_m - 0.15) / 0.65)` s times 0.7 to 1.5, as hard as `(0.55 + 0.45 x n(surface_thrash)) x vigor`, where the vigor falls by 0.05 a second to 0.55. The front half's bend is a spring after the muscle, the tail's a softer one after the front.

Two loads (2027-01-02). `tension_ratio` is the tension over the line's strength and means danger: the bar, the hum, the tremor of the arms, the buzz. `rod_load = max(tension / angler_pull_max, tension_ratio)` is what the rod and the arms carry: the bend, the arms' spring, the grip, the beats of the tail, the creak (from 0.75) and the labouring reel. `line_rate_m_s` is the change of the distance in the last tick of the rules, 0 in the landing; above 0 the drag ticks 25 times a metre (the loop's speed is `clamp(rate x load, 0.3, 2.6)`).

### 5.7.3 Rare fish (2026-12-12, design fill)

`Almanac.is_rare(species)`: `rarity >= RARE_FROM` (15). Today the brown meagre (17), the common pandora (16) and the shi drum (19). The log hides a rare fish's name until it is caught; nothing else uses `rarity`.

### 5.7.4 Calendar events (2026-12-12, design fill)

`CalendarEvents.current(spots, date)` over the `DAILY_SPOTS`: "open" when a fish's closed season ended 1 to `EVENT_OPEN_DAYS` (14) days ago (score 3); "closed" while it is closed (0.5); "run" when this month's abundance at a place is at least `EVENT_RUN_MIN` (0.2) and at least `EVENT_RUN_RATIO` (1.6) times its yearly mean, and the fish is not closed (score `1 + now / mean + now`, so the fuller place wins). One event per fish and kind, the highest score first; the title shows the first.

### 5.7.5 Unhooking (2026-12-19, design fill)

`Unhook` (`game/sim/unhook.gd`), started by `FishingSession.start_unhook` after a landed fish is swung in. The hook's place: `deep` with probability `UNHOOK_DEEP_BAIT` (0.25) x (1 - 0.6 x timing_quality) on bait and 0 on a lure; of the rest, `mouth` with `UNHOOK_MOUTH_SHARE` (0.35), else `lip`. The fish lies still for `UNHOOK_CALM_S` (0.7 to 1.6 s) x (1.3 - 0.6 x thrash_n) and kicks for `UNHOOK_KICK_S` (0.55 s) x (0.6 + 0.8 x thrash_n), thrash_n = n(surface_thrash). Grip: in a kick it slips (`UNHOOK_SLIP_S`, 1.5 s), or stings a venomous fish's handler (`UNHOOK_STING_S`, 4 s; `venomous` is sourced, today the scorpionfish); still, it is held. Tool, while the held fish lies still (a kick: `UNHOOK_FUMBLE_S`, 1.2 s): fingers near teeth of `UNHOOK_BITE_TEETH` (10) or more bite (`UNHOOK_BITE_S`, 3 s); fingers take a lip hook out but cannot reach one in the mouth or swallowed; pliers take a lip or mouth hook out and would tear a swallowed one (`UNHOOK_FUMBLE_S`); cutting the line always ends it, cleanly only for a swallowed hook. Every failure is a mistake and adds its seconds to the time out of the water. A cut costs nothing in the inventory: only bait is swallowed. The result (place, time, mistakes, clean, cut) is shown with the catch and is not saved.

### 5.7.6 Named big fish (2026-12-23, design fill)

`game/data/legends.json` holds one per spot: `{id, spot, species, length_cm, name_key, story_key, position, slot, rig, tellers {who, where, when, how}, fight {strength, stamina, teeth}, reward}`. `Legends.load_legends` refuses a species that is not at the spot in every month, a teller who does not live there, an unknown position, slot or rig, and a reward the shop does not sell. Rules (`game/sim/legends.gd`, pure):

- **Clues**: `who` (the fishmonger's story) opens the rest; the tackle seller answers with `how` at once; the two anglers tell `where` and `when` after one of their own quests is done.
- **About today**: a draw seeded by the id and the date, the same for every player, on `LEGEND_HERE_SHARE` (0.67) of the days.
- **Hunted** when the player has heard of it, it is about, it was not met today and never landed, and the place and the hour are its own. It never comes in a link challenge.
- **In the wait** (`WaitSim`, its own random numbers, so the other fish bite as they would without it): it shows itself every `LEGEND_SIGN_S` (6 to 13 s). With its own rig at least `LEGEND_OUT_M` (6 m) out it takes with a mean of `LEGEND_TAKE_S` (45 s), at most `LEGEND_TAKES` (2) times a cast; the strike window is `LEGEND_WINDOW_K` (1.25) times the species', and the hook holds with `LEGEND_HOOK` (0.6 to 0.98) by the strike's timing.
- **The fight** is the ordinary one with its own `strength`, `stamina` and `teeth`: the species' values make a fish of that weight impossible inside the 90 s of PRD F8. A neighbour's net takes the weight at the wall, `NET_WEIGHT_SHARE` (0.3) of it stays on the line, and never more than `NET_LINE_SHARE` (0.5) of the line's strength. Measured over 24 fights each (skill 0.7): easing the rod except in a dive with the drag at 0.7 of the line's strength lands 83 to 100 % in 42 to 70 s on average; winding on the preset drag without answering lands 0 to 66 %, except for the slow Commodore (91 %) and Pulcinella (95 %); pulling all the time lands none. Measured again on 2027-01-01 with the corrected line rule (16 fights each): answering the fish lands 75 to 100 %, pulling all the time 37 to 93 %, winding on the preset drag 0 to 87 %. Le Corsaire and L'Amiral could not be landed at all before that day; their strength and stamina were lowered to 6 / 3 and 5 / 4, and both want the steel leader (`test_every_named_fish_can_be_landed`).
- **After**: lost or spooked, it is gone for the day; landed, it is let go, `wall.legends` keeps it (section 12) and it pays its reward and `LEVEL_XP_LEGEND` (300).

### 5.7.7 The angler's hut (2026-12-23, design fill)

- **The tank** holds `min(TANK_START + floor(level / TANK_LEVELS_PER_PLACE), TANK_MAX)` fish (4, 5 and 10): four at first, ten from level 30. A fish of the bag moves in with its species, length and the day it was caught, and leaves the bag. `Hut.refusal` keeps out an undersized fish (`small`, by the home shore's own law), one longer than `TANK_FISH_CM` (50, `big`) and any fish when it is `full`. A fish of the tank cannot be sold or taken back; it can be let go into the sea.
- **Its fish** (`TankShoal`, looks only: no hunger, no growth, nothing is lost by staying away). `tank: [level, rests]` in `fish_looks.json` says how high a species keeps (0 the sand, 1 the surface) and whether it lies on the bottom. Species with `schooling` of 10 or more follow the first of their kind; cruising speed comes from `speed`. Food sinks at 5 cm/s and lies 14 s; feeding is free and only for show.
- **The records** (`Hut.records`): one per species in the catch log, ordered by the best length over the species' `length_max_cm`, the first eight in frames with the album's medal (`Album.medal_for`).
- **The boards** are `legends.json` in its order; the shelf shows `finds.counts`.

### 5.8 Constants (`constants.json`, all design fills)

| Constant | Value | Constant | Value | Constant | Value |
| --- | --- | --- | --- | --- | --- |
| R0 | 0.04 /s | COMMIT_BASE | 0.25 | PULL_BASE | 1.0 |
| LIGHT dawn / day / evening / night | 0.6 / 1.0 / 0.6 / 0.25 | COMMIT_AGG | 0.75 | PULL_STR | 2.0 |
| CHOP_CLARITY | 8 | COMMIT_LINE | 0.6 | STA_BASE | 6 s |
| STRUCT_BASE | 0.7 | COMMIT_PRESS | 0.3 | STA_RANGE | 18 s |
| TEMP_M | 3 C | COMMIT_MIN / MAX | 0.05 / 0.95 | REST_DRAIN | 0.1 |
| REACH_BASE / REACH_CLAR | 0.5 m / 1.5 m | TW_BASE / TW_SENS / TW_AGG | 0.4 / 0.6 / 0.4 s | LAND_ENERGY | 0.15 |
| DIET_MISS | 0.4 | GAPE_LO / HI / M | 0.25 / 0.7 / 0.25 | KNOT_BASE / KNOT_SKILL | 0.75 / 0.2 |
| SIZE_LO / HI / M | 1.0 / 4.0 / 2.0 | PEN_BASE | 0.6 | ABRASION | 0.3 |
| SPEED_PEN | 0.8 | TIMING_BASE | 0.7 | SPIKE | 0.5 |
| DETECT_BASE | 0.4 | HOOK_MAX | 0.98 | VIS_BASE / VIS_RANGE | 1 m / 7 m |
| LAND_FREE | 0.3 | LAND_PHASE | 5 s | TEETH_RATE | 0.02 /s |
| WIRE_CUT_FACTOR | 0.0 | FIGHT_CAP_S | 90 s | CAP_LAND_ENERGY | 0.4 |
| RUN_SPEED_BASE / RANGE | 0.3 / 1.2 m/s | ANGLER_PULL_BASE / RANGE | 0.5 / 3.5 kgf | EFFORT run / rest / thrash | 1.0 / 0.5 / 0.7 |
| STATE_SECONDS run / rest / thrash | 3-6 / 1-2 / 1-2 s | STRAIN_SHARE / LIMIT | 0.8 / 2 s | SLACK_SHARE / HAZARD | 0.1 / 0.15 /s |
| LAND_DISTANCE_M | 2 m | THRASH_DISTANCE_M | 10 m | CAST_LEN_FACTOR | 12 |
| CAST_WEIGHT_REF_G | 30 g | CAST_FIT_MIN | 0.3 | CAST_SKILL_BASE | 0.6 |
| CAST_HEADWIND | 0.3 | AIM_SIGMA_BASE / SKILL | 0.15 / 0.12 rad | WAIT_RETRIEVE_M_PER_S | 0.4 m/s |
| WAIT_END_M | 3 m | SHOAL_BOOST_S | 60 s | CAP_LAND_DISTANCE_M | 5 m |
| JIG_GAIN | 0.6 | DIET_SECOND | 0.75 | DAY_DEEP / DAY_HIGH / DAY_LIGHT_FROM | 0.2 / 0.55 / 0.6 |
| FLASH_SHY / FLASH_SHY_FROM | 1.2 / 15 | BAIT_TOUGH | 4 | BAIT_BARB / LEAD / NEAR | 0.05 / 0.13 / 0.85 |
| BAIT_MARK_TOL / BUNCH | 0.035 / 0.12 | BAIT_TEAR_SPEED / TEAR | 1.0 /s / 1.5 | BAIT_STEADY / SHAKE | 0.004 / 0.25 |

`RISE_PER_M` (0.5) and `DIVE_M_PER_S` (1.0) are design fills added 2026-11-15: how fast a reeled sinker rises per m/s of retrieve and how fast a diving lure changes depth. `LIFT_M_PER_S`, a pull that gained line for as long as it was held, was replaced by the pumped rod on 2027-01-01 (5.5). In the real-time wait the player's reel effort sets retrieve speed and, with the lure's sink rate, the live lure depth that stages 2 and 3 read; with no reel input the wait uses `WAIT_RETRIEVE_M_PER_S` and the play's fixed depth and speed. Slot, month and wind come from the game's clock read at the place and a date-and-hour seed in the real game (3.5).

The food chain (`ShoalField`, 2026-12-31, replaces the drifting patches of 2026-11-16; all design fills). It runs in steps of 0.1 s. `SHOAL_FIELD_COUNT` (2) x `SHOAL_FIELD_FISH` (18) bait fish; each looks at the others within `SHOAL_FIELD_SEES_M` (5 m) and wants to go: away from those nearer than `SHOAL_FIELD_KEEP_M` (0.8 m), 0.8 x their mean velocity, 1.5 x towards their middle, at up to `SHOAL_FIELD_SWIM_M_PER_S` (0.35), plus the position's current (the drifting float's speed, `FLOAT_DRIFT_PER_CURRENT` x `current`). A hunter on the hunt within 2.5 m makes it bolt at `SHOAL_FIELD_BOLT_M_PER_S` (2). What drifts out on the right comes in on the left. `SHOAL_FIELD_HUNTERS` (5) hunters: hunger rises from 0 to 1 in `SHOAL_FIELD_HUNGER_S` (60 s); at 1 the hunter makes for the nearest bait fish at `SHOAL_FIELD_HUNT_M_PER_S` (2.8) and strikes at 0.6 m; `SHOAL_FIELD_MEALS` (3) strikes feed it. A strike sets every hunter within `SHOAL_FIELD_FRENZY_M` (12 m) and above hunger 0.4 hunting. Interest (5.3) is multiplied by 1 + `SHOAL_FIELD_GAIN` (2.5) x (q x crowd + (1 - q) x feeding), q = `SHOAL_FIELD_QUIET` (0.5), where crowd = min(1, sum over bait fish of exp(-(d/r)^2) / 18), feeding = min(1, sum over strikes of exp(-(d/r)^2) x (1 - age / `SHOAL_FIELD_BOIL_S` (15 s)) / `SHOAL_FIELD_BOIL_STRIKES` (2)), r = `SHOAL_FIELD_RADIUS_M` (7 m) and d is measured from where the lure is drawn (before, the rule put it 4.6 m nearer than the picture did). A lure landing scares bait fish within `SHOAL_FIELD_LURE_SCARE_M` (2.5 m), a lost fish within `SHOAL_FIELD_LOST_SCARE_M` (6 m). Balance, over 12 seeds and four currents, at random points of the casting water: mean multiplier 1.44 (1.44 before), above 2 for 15% of points (17.5% before); water boils 43% of the time, longest quiet spell 66 s. The model does not take the eaten fish away, and the hunters are not tied to the season.

**The pumped rod (2027-01-01, design fill).** `held = (1 - fish_pull / drag) x min(drag / demand, 1)`, 0 when the fish pulls above the drag. Pulled, the rod rises towards the key's position by `(0.35 + 0.65 x held) / PUMP_UP_S` (1.1 s) a second and brings `PUMP_M` (1.3 m) x the rise x `held`; at the top it brings nothing. Let go, it comes down in `PUMP_DOWN_S` (0.6 s). With the reel under 0.2 the way down leaves as much loose line; loose line takes `1 - loose / LOOSE_FULL_M` (0.5 m) off both pulls, and is taken up by the reel (`LOOSE_REEL_M_PER_S`, 2.5) or by a run. The boat's single key pumps by itself (`BoatWater.pull_input`). `spent` is an energy under `SPENT_ENERGY` (0.3) of the start: the screen shows such a fish on its side near the shore.

**A run against the rod (2027-01-02, design fill).** `load = min(fish_pull, drag) / angler_pull_max`. In a run with `load > RUN_HOLD_SHARE` (0.35) the rod cannot rise; held, it goes down by one stroke in `RUN_DOWN_S (1.2) x (1 - 0.35) / (load - 0.35)` seconds, let go in `PUMP_DOWN_S`, and `PUMP_M` x the way down is added to the distance (no loose line: the run keeps it tight). `flat_s` counts while the rod is down, Pull is above 0.5, the fish is not diving and it pulls no harder than the drag. After `FLAT_GRACE_S` (0.7) the hook tears out at `FLAT_HAZARD (0.8) x (1 - hook_hold)` a second (`torn_flat`).

**Who gives line (corrected 2027-01-01).** The fish takes line only when its own pull is above the drag. The angler's pull on top of it makes the spool slip, and the gain is then multiplied by drag / (fish + angler). Before, the angler's own pull ran the line out: on the drag the game sets (a third of the reel's), a player who used the Pull pad landed 0 % of any fish. Landed now at that drag, over 60 fights each (reel and pull held / reel only / a player who answers the fish): horse mackerel 68 / 71 / 100 %, bluefish of 35 cm 45 / 58 / 78 %, bonito of 50 cm 46 / 30 / 76 %, sea bass of 48 cm 60 / 70 / 98 %. At 0.9 of the reel's drag the big ones part the line in the first run.

Fight additions of 2026-11-15, all design fills. Sideways: in a run the fish moves sideways at `LATERAL_SHARE` (0.5) of its run speed towards a seeded heading, inside `SIDE_MAX_SHARE` (0.6) of the distance; side strain (steer against the heading, times rod pull) cuts that by `SIDE_STRAIN_TURN` (0.8) and raises the energy drain from tension by `SIDE_STRAIN_DRAIN` (0.5); out of a run the angler's pull brings it back at `SIDE_RETURN_M_PER_S` (0.6). Jump: on entering thrash, with probability thrash_n x `JUMP_SHARE` (0.6), the fish jumps for `JUMP_S` (0.8 s); after `JUMP_GRACE_S` (0.3 s), rod pull above 0.5 gives a hook-throw hazard of `JUMP_HAZARD` (1.5 per s) x (1 - hook hold). Landing: lift rises by reel effort over `LAND_PHASE` (replaced 2026-11-21 by the lift up the wall, below; `LAND_PHASE` stays in the closed-form fight time); the fish kicks for `LAND_KICK_S` (0.7 s) every 1.0 to 2.2 s; hazard per second is (1 - landing_q) x (`LAND_HANG_HAZARD` 0.05, plus `LAND_KICK_HAZARD` 1.5 while reeling above 0.3 in a kick; since 2027-01-01 that second part counts (1 - landing_q) as at least `LAND_KICK_RISK_MIN`, 0.08, except on a beach, so that a small fish can flap off too); at the rail a last roll loses the fish with (1 - landing_q) x `LAND_BASE_SHARE` (0.25). The closed-form landing_q of 5.6 is the average between careless and careful play. These use a second seeded generator, so the earlier fight stream is unchanged.

Species moves of 2026-12-19 (owner: each species reacts in its own way), all design fills, on a third seeded generator. Dive: on entering a run, with probability n(sp.dive) x `DIVE_SHARE` (0.5), the run is a dive. While the rod is under 0.5 the fish closes on the cover, `dive_reach` += dt / `DIVE_REACH_S` (2.0 s); a rod above 0.5 turns it, `dive_reach` -= rod x dt / `DIVE_TURN_S` (1.0 s). At `dive_reach` 1 the dive ends and the line chafes through (a line break, `cut_on_dive`) with `p_chafe = DIVE_CUT_SHARE (0.6) x n(position.structure) x (1 - n(leader.abrasion_resistance))`, so clean ground or an abrasion-proof leader never chafes. The dive ends with the run. Head shake: on entering rest or thrash without a jump, with probability n(sp.head_shake) x `SHAKE_SHARE` (0.6), the fish shakes for `SHAKE_S` (1.2 s); each shake adds up to `SHAKE_PULL` (0.3) of its pull at `SHAKE_HZ` (4 per s), and after `SHAKE_GRACE_S` (0.3 s) a rod above 0.5 gives a hook-throw hazard of `SHAKE_HAZARD` (1.2 per s) x (1 - hook hold) (`thrown_on_shake`). A run ends a shake; the landing ends both. The two moves ask opposite things of the rod (up for a dive, eased for a shake or a jump), and the closed-form estimate stands for a player who answers them; unit tests `test_fight_moves.gd`.

`WAIT_RETRIEVE_M_PER_S` is how fast the lure comes back while the player waits; the cast ends when the lure is `WAIT_END_M` from the shore. `SHOAL_BOOST_S` is the 60 s shoal follow-up of 5.3. All three were added with the real-time wait (2026-11-13).

Calibration targets from the PRD: best-case median wait for a take 20-40 s (the examples give 28 s); worst case at least 120 s (608 s); fights 20-90 s (30-60 s in the examples).

## 6. Three worked examples

Illustrative records (design fills). The spot is an imagined pier with two positions: **pier end** (8 m of water, structure 12, exposed to south-west wind 0.8, landing difficulty 0.5) and **inner corner** (3 m, structure 5, sheltered, landing difficulty 0.2); typical clarity 11, pressure 15.

| Species (illustrative) | str | sta | spd | cau | agg | teeth | feeding depth m | temp C | activity dawn/day/eve/night | gape mm | lw a, b |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Horse mackerel | 6 | 6 | 12 | 5 | 14 | 1 | 1-15 | 12-24 | 0.8 / 0.5 / 1.0 / 0.7 | 14 | 0.0085, 3 |
| Bluefish | 15 | 13 | 17 | 9 | 18 | 18 | 1-20 | 14-24 | 1.0 / 0.4 / 0.9 / 0.5 | 30 | 0.011, 3 |
| Sea bass | 14 | 15 | 11 | 16 | 10 | 3 | 0.5-10 | 10-24 | 0.9 / 0.2 / 0.8 / 1.0 | 45 | 0.010, 3 |

| Tackle set | Rod power / sens | Reel smoothness / retrieve | Main line | Leader (strain / visibility / abrasion) | Lure |
| --- | --- | --- | --- | --- | --- |
| Light (LRF) | 4 / 16 | 12 / 1.0 m/s | 3.5 kg, stretch 2 | 2.7 kg / 4 / 12 | Soft plastic 5 cm, flash 5, action 14, imitates small fish and crustacean, hook gape 6 mm |
| Medium spin | 10 / 11 | 9 / 1.2 m/s | 9 kg, stretch 2 | 7 kg / 13 / 8 | Minnow 12 cm, flash 14, action 12, imitates small fish, hook gape 12 mm |

### Example A: a good match (horse mackerel, light tackle, October evening)

Pier end, south-west wind 3 m/s, lure at 4 m, retrieve speed 11, strike timing quality 0.8, a 20 cm fish, drag 0.8 kg, hooked at 25 m.

| Stage | Inputs to result |
| --- | --- |
| Environment | chop 0.8 x 0.3 = 0.24; clarity 11 - 8 x 0.24 = 9.08; light 0.6; visibility 0.255 |
| 1 Presence | A 0.9 x T 1.0 x D 1.0 x temp 1.0 x S 0.874 = **0.786** |
| 2 Attraction | G 1.0 x M 1.0 x Z 1.0 (5 cm inside 1.4-5.6 cm) x V 0.958 x F 0.753 = **0.721** |
| 3 Commit | suspicion 0.009, pressure 0.155; c = **0.712**; take rate 0.04 x 0.786 x 0.721 x 0.712 = 0.0161 /s; strike window 1.15 s |
| 4 Hook | H1 1.0 x H2 0.821 x H3 0.94 = **0.772** |
| 5 Fight | W 0.068 kg; peak pull 0.10 kgf; line strength 2.11 kg; spike 0.97 kg, no break; tire 8 s, recover line 25 s; **fight 30 s** |
| 6 Landing | q **1.0**; fish visible inside 2.8 m |

Result: with all three species in the water the summed take rate is 0.0247 /s, a **median wait of 28 s** (horse mackerel 65% of takes, bluefish 26%, sea bass 9%). A well-timed strike lands the fish 77% of the time. What the player reads: right depth, right size, right hour.

### Example B: wrong time and place (sea bass, medium tackle, October midday)

Inner corner, north wind 1 m/s, lure at 1.5 m, retrieve speed 16, timing quality 0.5, a 50 cm fish, drag 2.0 kg, hooked at 20 m.

| Stage | Inputs to result |
| --- | --- |
| Environment | chop 0.01; clarity 10.9; light 1.0; visibility 0.522 |
| 1 Presence | A 0.25 x T 0.2 (midday) x D 0.526 (3 m of water for a fish that feeds down to 10 m) x temp 1.0 x S 0.763 = **0.020** |
| 2 Attraction | G 1.0 x M 1.0 x Z 1.0 x V 0.789 (retrieve too fast) x F 0.894 = **0.706** |
| 3 Commit | suspicion 0.260 (cautious fish, visible leader, bright clear water), pressure 0.582; c = **0.275**; take rate 0.00016 /s |
| 4 Hook | 1.0 x 0.884 x 0.85 = **0.752** |
| 5 Fight | W 1.25 kg; peak pull 2.96 kgf; line strength 5.68 kg; spike 2.58 kg, no break; tire 21 s, then recover 17 s (the fish can slip a 2.0 kg drag), land 5 s; **fight 43 s** |
| 6 Landing | q **1.0**; visible inside 4.7 m |

Result: the lure itself is fine, but a sea bass alone would take about 74 minutes to arrive (median). With all species the median wait is 608 s, far above the 120 s "bad choice" bar. The "why" view shows the three weak inputs: time slot (0.2), depth (0.53) and commit (0.27). Evening, the pier end and a less visible leader each fix one of them. A sea bass that does get hooked has a 5.5% chance of cutting the leader (teeth 3), so a hooked fish lands with probability 0.752 x 0.945 x 1.0 = **0.71**.

### Example C: the fight is lost, then won (bluefish, light tackle, September dawn)

Pier end, south-west wind 6 m/s, lure at 3 m, retrieve speed 16, timing quality 0.9, a 45 cm fish, hooked at 30 m.

| Stage | Inputs to result |
| --- | --- |
| Environment | chop 0.48; clarity 7.16; light 0.6; visibility 0.195 |
| 1 Presence | A 0.8 x T 1.0 x D 0.737 x temp 1.0 x S 0.874 = **0.515** |
| 2 Attraction | 1.0 x 1.0 x 1.0 x 0.958 x 0.733 = **0.702** |
| 3 Commit | c = **0.820**; take rate 0.0119 /s (median 58 s for bluefish alone); strike window 1.23 s |
| 4 Hook | H1 0.8 (a 6 mm hook is small for a 30 mm mouth) x 0.821 x 0.97 = **0.637** |
| 5 Fight | W 1.00 kg; peak pull 2.48 kgf; line strength 2.11 kg |

- **Drag 2.6 kg:** spike 2.6 x 1.21 = 3.15 kg, above the 2.11 kg the leader really holds. **The line breaks on the first run.** P(landed) = 0.
- **Drag 1.2 kg:** spike 1.45 kg, under 2.11 kg. Tire 25 s, then recover line 30 s (a fish pulling 2.48 kgf slips a 1.2 kg drag, so no line comes in while it tires), land 5 s: **fight 60 s**; landing q 0.913 (a 1 kg fish lifted on a 2.1 kg line from a high pier). The bluefish's teeth cut the fluorocarbon leader with probability **0.37** over a 60 s fight (hazard 0.0075 /s). P(landed | take, good strike) = 0.637 x (1 - 0.37) x 0.913 = **0.37**.

What the player learns: the leader's label says 2.7 kg, but knot and abrasion leave 2.11 kg, and a jerky drag overshoots its setting. Setting the drag near a third of the weakest link is the lesson, and the screen shows each of those numbers. The teeth add a second lesson: against a bluefish a wire leader is never cut (spin tackle, same conditions: landing probability 0.86 with wire against 0.51 with fluorocarbon, the commit probability only slightly lower, 0.78 against 0.80, because a bluefish is not very cautious). A cautious, toothless species shifts that balance the other way (unit test `test_teeth_cut_fluorocarbon_but_not_wire`).

### Cast distance examples

Angler casting distance and accuracy 10; pier end, facing south-west. Workbook sheet `Cast`.

| Example | Reference reach | Weight fit | Skill | Headwind | Result |
| --- | --- | --- | --- | --- | --- |
| 1. Light rod 2.1 m (1-7 g), 3 g lure, calm, full power | 12 x 2.1 x 1.404 = 35.4 m | 1.0 | 0.789 | 0 | **27.9 m** |
| 2. Medium rod 2.7 m (7-28 g), 18 g lure, south-west wind 8 m/s in the face, full power | 12 x 2.7 x 1.857 = 60.2 m | 1.0 | 0.789 | 0.8 | 47.5 x (1 - 0.24) = **36.1 m** |
| 3. Light rod, 18 g lure (11 g over its range), west wind 5 m/s (quartering), half power | 46.8 m | 0.3 | 0.789 | 0.354 | maximum 9.9 m, cast **5.0 m**; rig warning shown |

Aim error is 0.093 rad (1 sigma, about 5 degrees) at accuracy 10.

### The real-time fight against the estimate

200 seeded fights per row with a simple policy (reel all the time, never touch the rod or the drag). The estimate is the closed form of 5.5.

| Example | Estimate | Real-time fight (200 seeds) |
| --- | --- | --- |
| A, horse mackerel, drag 0.8 kg, the reel still while it kicks | 30 s, always landed | mean 30 s, 200 of 200 landed |
| B, sea bass 50 cm, drag 2.0 kg | 43 s, landed 0.94 of hooked fish | mean landed fight 47 s; within 0.1 of the estimated landing rate |
| C, bluefish, drag 2.6 kg | line breaks | line breaks on the first tick, 200 of 200 |
| C2, bluefish, drag 1.2 kg | 60 s, landed 0.58 of hooked fish | mean landed fight 71 s; within 0.1 of the estimated landing rate |

The real-time fight runs up to 18% longer than the estimate because the fish also takes line while it tires; the unit tests hold the two within 25% for time and 0.1 for landing rate. Not reeling at all loses more than a quarter of example A's fish to hook pull-outs (tested), against none with a tight line.

## 7. Data sources and licences (proposal)

How each licence was checked on 2026-11-11: **S** = search-result summary of the cited page (the page itself was not opened); **M** = from general knowledge, not checked this session. None was read in full, so every row needs a check of the source's own terms page before its data is committed, and the result goes into `reference_docs.md`. Nothing here is legal advice.

### Species

| Source | Use for | Licence or terms | Check | Recommendation |
| --- | --- | --- | --- | --- |
| Owner's own notes and catches | Local behaviour, hours, lures that work, sizes | Own work | n/a | Primary source for local patterns; date every note |
| Published papers and regional studies | Length-weight relations, sizes, depth, diet, temperature | Each paper's own copyright | M | Enter single values by hand with a full citation; do not copy tables or text |
| FishBase ([citation page](https://fishbase.de/summary/citation.php), [GBIF listing](https://www.gbif.se/ipt/resource?r=fishbase), [API licence](https://fishbaseapi.readme.io/docs/license)) | Finding the primary reference for a value | CC BY-NC 4.0 per GBIF and OBIS listings; commercial users are asked to contact the maintainers | S | **Do not import or copy.** Mera plans a paid release, so non-commercial terms do not fit. Use it to find the paper, then cite the paper; or ask FishBase for permission |
| WoRMS ([terms](https://marinespecies.org/usersrequest.php)) | Valid scientific names | Own terms of use; site text CC BY | S | Check names by hand and cite; no bulk copy |
| GBIF ([terms](https://www.gbif.org/terms)) | Confirming a species occurs in the region | Per dataset: CC0, CC BY or CC BY-NC | S | Use only CC0 and CC BY datasets, cite the dataset |
| Amateur fishing communique no. 6/2 (2024/21), Official Gazette 32629 of 11 August 2024, in force 1 September 2024 to 31 August 2028, amended 16 April 2025 ([Official Gazette](https://resmigazete.gov.tr/eskiler/2024/08/20240811-3.htm), [amendment](https://www.resmigazete.gov.tr/eskiler/2025/04/20250416-4.htm)) | Minimum legal sizes, daily limits, closed seasons | Official legislation; officially published laws and communiques may be reproduced under article 31 of Law 5846, per a search summary | S | Read the current text and amendments, enter values by hand with article and date; show "check the official text" in game. Confirm the article 31 reading in the same legal consultation as OpenStreetMap |
| IUCN Red List | Conservation status | Restrictive terms for commercial use | M | Do not use without permission |

### Spots

| Source | Use for | Licence or terms | Check | Recommendation |
| --- | --- | --- | --- | --- |
| Owner's visit: dated notes, own photos, depths measured by counting a lure down | Positions, depth profiles, structure, bottom, landing height, pressure | Own work | n/a | **Primary source for the first spot** (owner decision) |
| Sentinel-2 imagery ([legal notice](https://sentinel.esa.int/documents/247904/690755/Sentinel_Data_Legal_Notice)) | Tracing the outline of the top-down map | "Free, full and open" access; credit "Contains modified Copernicus Sentinel data [year]"; commercial use not confirmed in the summaries | S | Good candidate for the map outline (10 m pixels: fine for a breakwater, coarse for a small pier). Read the notice first |
| EMODnet Bathymetry ([terms](https://emodnet.ec.europa.eu/en/terms-use-emodnet-online-services-data-and-data-products)) | General depth context | CC BY 4.0 with a set acknowledgement; grid about 115 m | S | Too coarse for standing positions; context only |
| Copernicus Marine Service ([licence](https://marine.copernicus.eu/user-corner/service-commitments-and-licence)) | Monthly water temperature and clarity climatology | Own licence; commercial terms not confirmed in the summaries | S | Candidate for `water_temp_by_month_c`; read the licence first |
| Turkish State Meteorological Service sea-water temperature statistics ([Marmara 2025](https://mgm.gov.tr/FILES/resmi-istatistikler/denizSuyu/2025-Marmara.pdf)) | Monthly water temperature | Terms of use not found | S | Cite single values as facts with the source; ask before copying tables |
| Turkish Navy hydrographic office (SHODB) charts | Depths | Terms not found; treat as protected | S | Do not copy. Ask SHODB if chart depths are ever needed |
| Commercial map and satellite services | Tracing | Terms generally forbid derived works | M | Do not trace or copy |
| OpenStreetMap | Coastline, names | ODbL, share-alike | first pass | Not used until legal advice (owner decision) |
| Natural Earth | Country-scale coast | Public domain | M | Too coarse; not needed |

Wind in 0.1 comes from the date seed and a design-fill distribution per spot, so no weather service is needed. Art and audio sources are in spec 7.8 and are out of scope here.

## 8. Where this narrows or adds to the spec (needs the owner's approval)

1. **Activity by time slot, not by hour.** The spec lists "activity by hour"; the PRD has four slots, so the schema stores four values. Hours can replace them later without changing the formulas.
2. **Depth range means feeding depth.** The spec's "preferred depth range" is defined here as the depth band below the surface where the species feeds.
3. **Fields added to the spec's lists:** `lw_a`, `lw_b`, `regulation`, `teeth` (species); `water_class`, `water_temp_by_month_c`, `wind_by_month`, `landing_difficulty`, `facing` (spot and positions); `retrieve_m_per_s` instead of a retrieve ratio (reel); a separate **leader** record; `imitates`, running depths, `sink_rate_m_per_s`, `hook_gape_mm` (lure). Hook size is stored as gape in mm because hook size numbers are not linear.
4. **Spec attributes stored but not used by the 0.1 formulas:** species `rarity`, `activity_by_month`; spot `access_difficulty`, position `current`, `bottom_type`; rod `action`, `durability`; reel `size`, `line_capacity_m`; line `diameter_mm`, `visibility`, `abrasion_resistance` (the leader's values are used instead); lure `scent`, `durability`; angler `strike_timing`, `fight_control`, `patience`, `species_knowledge`, `spot_knowledge`. They are kept so the MVP does not need a schema change.
5. **The 90 s rule** resolves a fight by a game rule (5.5). It follows the PRD's cap and is not realistic for very large fish.

## 9. Open questions

| Question | Who | Blocking? |
| --- | --- | --- |
| Do the formulas match an angler's judgement (drag at a third of the weakest link, flash in murky water, cautious fish and visible leaders)? | Owner | Blocks tuning, not the build |
| Species and spot are provisional (horse mackerel, bluefish, sea bass; a Kadıköy/Moda breakwater or pier area, chosen by Claude on 2026-11-11); sources for every value still needed | Owner (visit, citations) | Blocks real data |
| ~~Should toothy species cut leaders?~~ **Decided yes (2026-11-11)**: `teeth` attribute, section 5.5 | Owner | Done |
| ~~90 s rule~~ **Decided (2026-11-11)**: the cap stays; the game shows a hint when the capped fight is likely (PRD F19) | Owner | Done |
| Licence reads: Sentinel-2 notice, Copernicus Marine licence, the communique text, article 31 | Owner with legal advice | Blocks only the data that uses them |
| Is the top-down map traced from Sentinel-2 or drawn from the owner's photos? | Owner, art direction | Blocks the map art |
| Tick rate and state machine details of the fight (run, rest, thrash) | Engineering, with the architecture | Blocks the fight build |

## 10. Action items

1. [ ] Owner reviews sections 5, 6 and 8 and approves or corrects them.
2. [ ] Write `schema.json` and the validator with tests (first build task after approval).
3. [ ] Port the formulas to `game/sim/` as pure functions; the worked examples become unit tests with these exact numbers.
4. [ ] Owner picks the first spot and three species; values entered by hand with provenance.
5. [ ] Read each licence in section 7 before its data is committed; record it in `reference_docs.md`.

## 11. Implementation status

| Part | File | State |
| --- | --- | --- |
| Schema (all entities of section 3 except float and sinker) | `game/data/schema.json` | Done |
| Constants (section 5.8, all design fills) | `game/data/constants.json` | Done |
| Validator (sections 2 and 4) | `game/sim/data_validator.gd` | Done; negative tests for each rule |
| Loader | `game/sim/data_store.gd` | Done; returns errors, the caller decides how loudly to fail; not yet wired into start-up because no real data exists |
| Stages 0-4 and 6, cast distance (5.0), closed-form fight (5.5 estimate) including teeth and the 90 s cap flag | `game/sim/catch_model.gd` | Done; the three worked examples (four runs) are unit tests and agree with this document and the workbook |
| Real-time fight (5.5): fixed 30 Hz step, seeded, run / rest / thrash states, drag slip, line break and strain, teeth, slack hook pull-out, landing phase, 90 s rule, species dives and head shakes (2026-12-19) | `game/sim/fight_sim.gd` | Done; tested against the closed-form estimate over 200 seeds per example. Takes `reel`, `rod`, `drag_kg` per tick; driven by the fishing screen |
| Real-time wait, bite and strike (5.3, 5.4): interest events as a Poisson process per species, nibble or take, strike window and timing quality, hook roll, shoal follow-up, slow retrieve, attempt log | `game/sim/wait_sim.gd` | Done; seeded, 30 Hz; best-case median wait over repeated casts 27 s and worst case 714 s (PRD F6 test). The window does not shrink on a slow frame: during a take at most two ticks run per frame |
| Fight on screen | `game/sim/fight_controller.gd`, `game/scenes/fishing/` | Done; overmatched-tackle flag (PRD F19) from the closed-form estimate |
| Fixtures (illustrative design fills, not real data) | `game/tests/fixtures/` | Excluded from the export |
| Real species and spot data | `game/data/species.json`, `spots.json`, `tackle/` | Galata Bridge and three species written 2026-11-13; sources per field in each record's provenance and in `reference_docs.md`; tackle and angler are design fills |

## 20. Homes: the first shore (Implemented 2026-12-19, design fill)
The game opens to the world in English (owner, 2026-12-19), so a newcomer does not always start at the Galata Bridge. Since 2026-12-25 the first launch asks only for the language (owner) and the home follows from it; it can be changed on the title at any time. `HOMES` in `constants.json` lists the shores a newcomer can start from, in order, the first being the default: `{id, spot_id, area_id, look, languages, events, name_key, blurb_key, fish_key, intro}`. `spot_id` is where the title's large key goes (a visit starts at the spot's first position, never a boat), `area_id` the street the round "Walk" key opens, `look` the title's skyline (`istanbul` or `sesimbra`, `TitleScene`), `events` the spots whose calendar news the title tells (`CalendarEvents`), `intro` the newcomer's pages, `languages` the phone languages (ISO 639-1) it is suggested to. Rules (`Homes`, `game/sim/homes.gd`, pure): `suggested(k, language)` = the first home listing the language, else the first home (Turkish → Istanbul; Portuguese, English and Spanish → Sesimbra), which `Main._settle_home` takes for a newcomer without asking; `needs_choice(save, k)` = the save's `settings.home` names no home and the catch log is empty, so a player who fished before homes keeps the first home (`chosen`); `elsewhere(db, k)` = [spots that are not homes, countries with spots] for the picker's last line. The home is a setting (`settings.home`, a String, "" until chosen; section 12), so no save version changes. Which shores are homes is measured, not assumed: a newcomer's first trip by day with the sabiki at the home's first position hooks a horse mackerel within five minutes in 9 to 13 of 20 seeded runs at Karaköy and at Sesimbra's breakwater, in February and August (`test_homes.gd`); the Naples, Almería and Thessaloniki positions gave 0 to 4 of 10 in the same probe, so they open by travelling until their content deepens. Today's water draws a home shore first, then one of its positions (`DAILY_SPOTS`: Istanbul's three and Sesimbra), so every home has its days whatever its number of positions.

## 19. Jurisdictions (Partial 2026-11-20, R17)
`game/data/jurisdictions.json` (schema entity `jurisdiction`, optional file): `id`, `name_key`, `country` (ISO 3166 alpha-2; `IC`, reserved for the Canary Islands, gives them their own chart), optional `part_of` (the country such a region belongs to, for counting countries), `utc_offset_h` and `summer_time` (`none` or `eu`; the place's legal time, 3.5, added 2026-12-05), `scope`, `official` (bool), optional `day_limits` (19.1), and `rules`, a list of `{species_id, min_length_cm | no_minimum, closed_season?, status, note?}`; `status` is `read` (from the official text), `applied_by_design` (the text is silent and the stricter EU size is used, owner decision D11) or `unofficial` (only guides could be read; then `official` is false). A species is undersize in a jurisdiction when its rule has `min_length_cm` and the fish is shorter (`Regulations.is_undersize`). The game still checks legality with `species.regulation` (Turkey; a test keeps the two equal) until spots name their jurisdiction with the map (R17).

### 19.1 The day's limits (Implemented 2026-12-24)
`day_limits` is a list. An entry is a weight, `{kg, beside_largest_kg?}`, over every fish kept, or a number, `{count, species}`, over the named species together; each has `status` (`read` or `unofficial`), `note` and optional `no_release`. `DayLimits` (`game/sim/day_limits.gd`, pure) applies only `read` ones. A set of fish kept in a day is allowed when, for each limit:
- `count`: the number of its species in the set is at most `count`;
- `kg`: the set is a single fish, or its weight `W <= kg`, or, with `beside_largest_kg`, `W - (the heaviest fish) <= beside_largest_kg`.

| Jurisdiction | Applied | From |
| --- | --- | --- |
| `tr_national` | 5 kg, or 4 kg beside the largest; brown meagre 3. The text weighs only the species it counts in kilos; the game weighs the brown meagre too | Tebliğ 6/2, Article 15 |
| `es_andalusia` | 5 kg beside the largest | Decreto 205/2023, Article 9(1) |
| `it_national` | 5 kg, or one heavier fish | DPR 1639/1968, Article 142 |
| `pt_national` | 10 kg beside the largest | Portaria 14/2014, Article 12 |
| `fr_atlantic` | bass 3, pollack 2, mackerel 10; bass closed 1 February to 31 March, pollack 1 January to 30 April | DIRM NAMO, 2026 |
| `fr_martinique` | the two snappers 3 together; the horse-eye jack and the barracuda 3 together | the Direction de la Mer's leaflet |
| `gr_national` | none: 5 kg is from a guide, told but not applied | unofficial |
| `es_canarias` | none: the rule was not read, and the guide says so | - |

**At a landing** (`FishingSession.record_outcome`) each fish is weighed against `kept_today`: the trip's kept fish and those of earlier trips (`carried`, from the save's `day_catch`) whose moment falls on the same local date at the place (`WorldClock.same_day`), so waiting into the next day opens a new limit. Fish kept at another shore on the same day count as well. One that does not fit, or is in its `closed_season`, goes back at once: `kept` false, `over` "count", "kg" or "closed", and `small` when it was undersize as well. It still counts for the log, the records, the experience and a link challenge, like every fish put back. A legal fish may be let go by hand (`release_landing`: `let_go`), which frees its place; not where the limit says `no_release` (pollack: fishing for it to let it go is forbidden). The deed `release_undersize` counts only undersize fish.

**On the card** a number is always told and a weight from `LIMIT_TELL_SHARE` (0.5, design fill) of the limit on; the key to let a fish go shows with it.

**In the save (v7, section 12).** `day_catch` holds the fish kept today, sold or not, so the count goes on when the page is opened again. When a save is opened, a fish stays in the list if its date, by the clock of the place it was caught at, is the date the game's clock shows or the date it really is. Both, because the player may wait into the next day: today's fish must still count when the page is opened again and the clock is back at today, while those of the day that was only waited for are dropped then, so that day starts from none when it really comes.

A quest for a fish in its closed season steps aside like one out of season (`Almanac.not_to_bring`). No quest asks for more than a day allows (a test).

## 18. Mastery: goals, badges and the angler level (Partial 2026-11-20, R22 part 1; level 2026-12-18; design fill)
`game/data/goals.json` lists the goals in order (`id`, `title_key`, `kind`, `target`, and `species` or `skill` where the kind needs one); the file is a design fill and `Mastery.validate` refuses a record target above the species' sourced `length_max_cm`. Kinds and the value they read, all from what the save already keeps (no new save data): `fish_landed` = `stats.fish_landed`; `species_caught` = species in the catch log; `species_count` = the log's `count` for the species; `record_length` = the log's `best_length_cm`; `skill_level` = `Progress.level` of the skill; `quests_done` = the size of `quests.done`; since 2026-12-24 also `spot_species` (with `spot`) = how many of that place's species are in the log, wherever they were caught, `days_fished` = `days.total`, `lessons_done` = the months of the angler's year learnt, `legends_landed` = the named big fish landed. There are 54 goals: 38 general ones and one for each of the 16 shores, whose target is every species found there up to nine and 10 above that; `Mastery.validate` refuses a shore target above the species found there. The targets are written out, so a species added to a shore later takes no badge away. A goal is done when value >= target; the done goals are the badges. The next goal is the one not done with the highest share, `share = value / target` (a skill goal counts from level 1: `(level - 1) / (target - 1)`), the earlier one on a tie. In the street a goal counts below all the others when it belongs to another shore, or asks for a fish that does not live at this place or is out of season there (`Almanac.away`). (Until 2026-12-18 a rank came from the badge count, `RANK_STEPS` [0, 3, 7, 11]; the angler level below replaced it.) A badge is announced when it is in the badges after a fishing trip is applied and was not before. **Angler level (Implemented 2026-12-18, design fill).** `AnglerLevel` (`game/sim/angler_level.gd`) derives one experience total from what the save already keeps, so it needs no save field and never goes down: `xp = fish_landed x LEVEL_XP_FISH (10) + species in the log x LEVEL_XP_SPECIES (60) + round(sum of best_length_cm x LEVEL_XP_RECORD_CM (2)) + badges x LEVEL_XP_BADGE (50) + quests done x LEVEL_XP_QUEST (80) + round(skill experience x LEVEL_XP_SKILL (1)) + days fished x LEVEL_XP_DAY (25)` (the days part since 2026-12-19, `Streak` in 12). Level n starts at `LEVEL_XP_BASE (40) x (n - 1)^LEVEL_XP_EXP (1.6)`, rounded, up to `LEVEL_MAX` 50 (level 2 at 40, 5 at 368, 10 at 1,345, 20 at 4,447, 50 at 20,248). The bounded sources (22 species, 14 badges, 15 quests, records; counts of 2026-12-18) give about 5,000, near level 20; beyond that the level grows with fish and skill, about 30 experience a fish (level 50 is several hundred fish further). A newcomer's first horse mackerel of 15 cm is about 220: level 3 at once. `game/data/levels.json` (design fill): every level n pays `money_base (20) + money_per_level (5) x n` TL, the levels in `gifts` also hand over tackle (level 2: 10 shrimp, level 6: an egi, level 50: 26 lures), and `titles` [1, 5, 10, 18, 28, 40] give the title `RANK_<i>` (Newcomer, Bridge regular, Shore angler, Master of the bridge, Old hand of the strait, Legend of the shore). The rewards of levels from+1..to are paid in the same write as what raised the level (`Profile.apply` at a trip's end with the level the trip began at, `Profile.pay_levels` after a quest or a weekly task), so none is paid twice or lost; a save that was already above level 1 before this change gets no back pay. The trip summary lists the experience by part (`AnglerLevel.gained`), and the result card of a landed fish says what that fish added (the parts that changed, plus `LEVEL_XP_FISH` per fish, because the fish count enters the save at the trip's end). **Album medals (Implemented 2026-12-18, design fill).** `Album` (`game/sim/album.gd`) gives every species a medal from the catch log's `best_length_cm`, so it needs no save field: none before a catch, bronze for any fish, silver once `share = (best - length_min_cm) / (length_max_cm - length_min_cm)` reaches `ALBUM_SILVER_SHARE` (0.5), gold at `ALBUM_GOLD_SHARE` (0.85). Because a fish's length is `lo + (hi - lo) x u^2` (5.5), a fish reaches share s with chance `1 - sqrt(s)`: about 29% of fish are silver or better and 8% gold. The next medal's length is the threshold rounded up to a whole centimetre. The album's completion weighs bronze 1, silver 2 and gold 3 of 3 per species over all species in the game: `floor(100 x points / (3 x species))`. A landed fish that raises a species' medal says so in its result (`Album.raised`), with a toast for silver and gold. Medals add no experience of their own; the records part of the level already pays for a longer best. **Weekly tasks (Implemented 2026-11-20; save change approved by the owner the same day).** `game/data/weekly.json` holds the same four tasks every week (design fills; kinds `fish_landed`, `species_count`, `casts`, `quests_done`, each with a reward of money, items or experience). Optional save key `weekly` = `{week: "YYYY-Www" (ISO 8601), start: {task id: value at the week's start}, claimed: [task ids]}`; the save version stays 2. `Weekly.refresh(save, tasks, k, date)` starts a new week when the stored week is not the date's (the date comes from the caller), `progress = max(value now - start, 0)`, a task is done at `progress >= target`, `claim` pays its reward once (`Quests.give_reward`). A missed task costs nothing; next week it starts again from zero. **Unlocks (Implemented 2026-11-20).** `game/data/unlocks.json` (design fill) lists `{id, kind (rig, bait or boat), target, level, name_key}`; a target not listed is open from the start. `Mastery.is_open` is true when the angler level >= `level` (spinning rod 2, float rod 3, egi 4, bottom rod 5, live bait 8, boat 10; chosen so that an angler with the badges of the old ranks 1, 2 and 3, 3, 7 and 11 badges, already has the levels of what those ranks opened). The next unlock is the one with the lowest level above the current one; `Mastery.opened_between(from, to)` lists what a level-up opens. The saved rig falls back to the light rod when it is not open (`FishingScreen.pick_rig`); spots are not gated yet (one is reachable in the world; R17 brings the map).

The story (Implemented 2026-12-24, design fill, `Story`): three steps, read from what the save already keeps. `year` = months learnt in the boat of 12 (`YearLessons.done_count`); `shores` = named fish landed other than the home's own, up to `STORY_SHORES` (4); `own` = the home's own named fish (`HOMES[].story.legend`: Istanbul's `galata_sultan`, Sesimbra's `sesimbra_master`). The end can be told when all three are done, and that it was told is `"story"` in `quests.done`. After a move the end told is that of the home whose fish was landed (`Story.home_of`). The goal kind `story_steps` counts the steps done. The end's numbers: `stats.fish_landed`, the species in the catch log, the streak's total days, and the heaviest `best_weight_kg` in the log.

## 17. Quests (Implemented 2026-11-18, R11, design fill)
`game/data/quests.json`, read and validated by `Quests.load_quests` against the roster, species and shop: `quests` with `id`, `giver` (an NPC id), `title_key`, `ask_key`, `thanks_key`, `need` `{species, count, min_length_cm?}`, `reward` `{money, items: {lure_id: count}, xp: {skill: points}}`. A fish counts when its length is at least the larger of `min_length_cm` and the species' legal minimum (`regulation.min_length_cm`), so a quest never asks for an undersize fish. A giver offers their quests in file order. `Quests.current` picks, of those not done: one whose fish are in the bag now, else one already promised, else the next (2026-12-24). A quest for a fish that is out of season at the place steps aside while the giver has another one, and comes back with the fish; if it is all they have, they ask for it and say when the fish comes. Out of season (`Almanac.away`) means that `Almanac.level` is "out" at every time of day of the month under a clear sky; `Almanac.runs` gives the months it comes as spans. `Quests.mark` is the sign over a person in the street: "offer" (something new to ask), "ready" (their fish are in the bag) or none. Accepting puts the id in `save.quests.active`; handing over removes the matching fish from the bag (first ones in bag order), pays money and items, adds experience as Progress does, and moves the id to `done`. The save key is optional (created on first use); no save version change.

Deed quests (Implemented 2026-12-20, design fill): `need` `{event, species?, within_s?, count?}` asks for a deed in one trip instead of fish. `event` is one of `Quests.EVENTS`: `dawn_catch` and `night_catch` (a fish landed in that time slot), `clean_unhook` (a fish unhooked with no mistake in at most `within_s` seconds, `Unhook.result`), `turned_dive` (a fish landed that dived at least once), `release_undersize` (a fish put back undersize: `kept` false, and not `let_go`, `over` without `small`, or a `legend`), `species_variety` (`count` different species landed, at least 2). `species` narrows the deed to that species. Each landed catch in a `FishingResult` carries `slot`, `dives` and, once unhooked, `unhook {clean, time_s, cut}` (`FishingSession.record_outcome`, `note_unhook`); a sabiki's extra fish are never unhooked one by one, so they never count for `clean_unhook`. There is nothing to hand over: `Profile.apply` calls `Quests.complete_events` when the trip ends, and every active deed the trip did is paid (`give_reward`) and moved to `done`, once. A deed may be asked more than once (`times`, at least 2; never with `species_variety`, which is already a count): every catch of a trip that does the deed adds one to `save.quests.progress[id]`, and the quest pays and moves to `done` when the count reaches `times`, with the count erased (owner approved the save field 2026-12-20). The count runs over any trips, with no time window. A trip that adds to a count without finishing it reports `{quest, done: false, progress, times}`, so the street summary says "Quest Steady hand: 2 of 5". `quests.progress` is an optional key: an older save without it starts every count at none (`Quests.state`), so the save version does not change.

## 16. People (Implemented 2026-11-17, design fill)
The crowd (2026-11-18): `Crowd` places passers-by, trams, cars and ferries as pure functions of time; constants `CROWD_COUNT` (by slot: dawn 8, day 26, evening 20, night 6), `CROWD_WALK_M_PER_S` (0.9 to 1.5), `TRAM_M_PER_S` 7, `TRAM_PERIOD_S` 70, `CAR_M_PER_S` 9, `CARS_PER_LANE` (by slot), `FERRY_M_PER_S` 2.5, all design fills. Passers-by walk back and forth along a line (`walker_at`: position and facing from the time and an offset). Anglers who were away now enter in front of the buildings (`NpcRoster.ENTRY_M` 6 m from the end), and a blocked step slides along one axis or waits instead of stepping onto blocked ground.

Street life (Implemented 2026-12-23, design fill, `StreetLife`): `PIGEONS` (9, none at night) stand in the area's `pigeons_m`; when the player walks within `PIGEON_SCARE_M` (2.3) of one, those within three times that go up and settle 9 to 18 m from the player. `CATS` (2) walk at `CAT_WALK_M_PER_S` (0.9) between spots of open ground and sit down when the player is within 2.2 m; a stroked cat follows for `CAT_FOLLOW_S` (45 s) at up to `CAT_FOLLOW_M_PER_S` (3.4). A fish leaps in open water near the player every 2 to 5.5 s. None of this changes the fishing.

Small finds (Implemented 2026-12-23, design fill, `ShoreFinds`): every area has `FINDS_PER_DAY` (3) finds, at least `FINDS_APART_M` (12) apart, on open ground with water within 2.4 m and 2.5 m clear of fishing places, shops and ways; places and kinds are seeded by the area's id and the date. Walking within `FIND_REACH_M` (0.9) picks one up for `FIND_COINS` (sea glass 4, shell 3, float 8, coin 5); a bottle pays nothing and names the species and time of day that lead the place's almanac now. At most 24 coins a day in one street, less than the cheapest lure costs (30). Which are taken is kept in the save for the day (`finds`, version 6, section 12), and each kind ever picked up is counted for the shelf in the hut (section 5.7.7).

`game/data/npcs.json`, read by `NpcRoster.load_roster` (checked against the area: every fishing position and kiosk must exist): `npcs` with `id`, `name_key`, `role` (angler, vendor), `jacket` (RGB), optional `figure` (one of `PixelArt.FIGURES`; none lets the roster choose), for an angler a `schedule` per slot (dawn, day, evening, night) of `{activity: fish, position_id, offset_m}` or `{activity: away}`, for a vendor its `shop`. All fictional and labelled design fill. Walking speed `NPC_WALK_M_PER_S` (1.3). A FishingRequest from the world carries `neighbours` [{id, jacket}]: the anglers that have arrived at a spot on the same side (same facing) as the player's marker.

## 15. Progression (Implemented 2026-11-17, design fill)
`game/sim/progress.gd`. Experience per skill in the save's optional `angler_xp` {cast, strike, knots}. Level = min(10, 1 + floor(sqrt(xp / XP_LEVEL_BASE))) with `XP_LEVEL_BASE` 20 (level 2 at 20, 3 at 80, 5 at 320, 10 at 1620). Points: a cast `XP_CAST` (2) plus `XP_CAST_GOOD` (3) when the release power is at least `XP_CAST_GOOD_POWER` (0.85); a hooked fish `XP_STRIKE` (4) plus `XP_STRIKE_TIMING` (6) x timing quality; a landed fish `XP_KNOTS` (2) plus `XP_KNOTS_LOADED` (6) when the peak tension reached `STRAIN_SHARE` of the line strength. Each level above 1 adds one point (up to 20) to the angler attributes: cast to `casting_distance` and `casting_accuracy` (5.0), strike to `strike_timing`, knots to `knot_strength` (5.5). The strike window of 5.3 is multiplied by 1 + `STRIKE_SKILL_WINDOW` (0.8) x (n(strike_timing) - n(10)), so the default angler (10) keeps the model's window.

## 14. Shop and economy data (Implemented 2026-11-17, design fill)
`game/data/shop.json`, read by `Economy.load_catalog` (checked against the database: every species and lure id must exist): `price_per_kg` per species id, `default_price_per_kg`, `lures` (`id`, `price`; lures, baits and the wire leader), `gear` (`id` of a graded rod, sold once with its reel, `price`) and `starting_stock` (lure id to count). All values are design fills; the file says so. The unit is a neutral coin, not a real currency (`MONEY_FMT`: "coins", "jeton", "monedas"; Turkish lira until 2026-12-19, changed when the game opened to the world with a home outside Turkey). Rules, all in `game/sim/economy.gd`: a fish brings `round(weight_kg x price_per_kg)`, at least 1, and **0 if it is shorter than `species.regulation.min_length_cm`** (such a fish cannot be sold, only released); selling and buying change `save.money` and the bag; `buy` fails without enough money; `give_starting_stock` runs once per save (flag `welcome_stock` in the save, so a lost lure is not given back); `lose_lure` takes one lure on a line break or a leader cut. Fishing refuses to start a cast without a lure for the current rig. The save stays version 2: `welcome_stock` is an optional extra key.

## 13. World area data (Implemented 2026-11-17, design fill)
`game/data/areas/<id>.json`, read by `WorldArea` (not by the schema validator; the checks are in `WorldArea.load_area` and `test_world.gd`): `id` (equals the file name), `spot_id` (an existing spot), `design_fill: true` or a `source`, `size_m`, `px_per_m`, `start_m`, `rects` (`kind` plaza, walkway, road, water, building or crossing; a crossing opens the blocked ground under it, so the road is crossed only at the zebra crossings; `rect` as x, y, width, height in metres; `blocked`), `rails`, `lamps_m` (drawing only) and `markers` (`position_id` of the spot, `pos_m`, `facing`) and optional `shops` (`id` fishmonger or tackle, `pos_m`). Every marker must stand on open ground; on the Galata Bridge its facing matches the spot's position (test), on a layout drawn turned (Naples) `facing` is the side of the screen the rod points to. Optional, for what makes an area look like its place (2026-11-25): a building's `look` (houses, galata_tower, mosque, bazaar, castle, lighthouse, hill_fort, ore_loader, armour_blocks, white_tower, arcades, port_cranes, sea_fort, moored_boats, palace, striped_lighthouse, citadel, clock_tower, yali_mosque, pier_hall, white_village, rhino_statue, aqueduct, eagle_aqueduct, watchtower, cliff, canal_grande, piazza_unita, wind_rose, palazzi, coast_fort, boccadasse, sea_wall, lido, gozzi, castle_stairs, st_andrew, faros, torre_conde, canary_town, lava_cliff, malo_houses, malo_castle, malo_walls, fort_national, oak_posts, creole_houses, arlet_church, coconut_palm or palm_islet; ore_loader, armour_blocks and moored_boats stand in the sea, sea_fort on the sand and pier_hall on the water, so no ground tile is drawn under them, nor under lighthouse, striped_lighthouse, clock_tower, yali_mosque, wind_rose, lido, gozzi, sea_wall and faros, which are narrower than a tile; a building blocks wherever it stands, on a pier too), `sign_key` and `seed`; a `pier`, `beach` or `rocks` ground kind (`WorldArea.OVER_WATER`: open over the water, keeping off its edges; it starts a little inside the promenade so the two join; a beach is drawn as sand with small waves lapping at it, rocks as boulders with a broken edge; a beach's `look` may be gravel, a pier's `steps`: drawing only); `backdrop` (city, the default, mountains or hills: the skyline behind the area); `traffic` (`axis` x or y, `trams`, `car_lanes` as [across-road coordinate, direction]); `ferry_lanes` ([y, direction], else one ferry per water rect); `carts_m`, `signs` ({`pos_m`, `key`}), `pigeons_m`, `gulls_m`; `entries_m` (where anglers walk in, else the end plazas) and `lanes_y` (open lines they walk along to get round blocked ground, else 10 m from each end); `bends_m` (where a breakwater turns: someone bound for its far side, or coming back from it, goes by the bend, because no lane runs straight to it; none by default); `look_ahead_m` (how far the camera looks above the top of the walkable ground, 4 by default); `props` (street furniture, 2026-12-18: `kind` bench, planter, bin, crates, bollard, tea_table or bike and `pos_m`, the middle of its foot; its footprint is `WorldArea.PROPS`, it blocks the player only, never the people or the crowd, and it must stand on open ground, a metre clear of every marker and off the people's lanes (test)); `ways` (2026-12-19: `id`, `to` the area it leads to, `arrive` the id of the way in that area the player comes out at, `pos_m` on open ground, `kind` walk, ferry or coach (2026-12-18), `sign_key` the place it names, `minutes` the trip's length, added to the game's clock when it is taken (0 when absent; design fills: 15 on foot Eminönü to Sarayburnu, 20 on the Karaköy to Kadıköy ferry, 90 by coach Cascais to Sesimbra, 180 Sesimbra to Lagos, 210 Cascais to Lagos and 360 Sarayburnu to İzmir, which are shorter than real coach journeys between them and not a timetable); every way's far end must lead back to it by the same kind and in the same time, and stand more than twice `INTERACT_M` from every marker and shop (test)). People name their area in `npcs.json` (`area`, the Galata Bridge when absent), and an area's quests are those whose giver is one of its people. Walking constants, all design fills in `constants.json`: `WALK_M_PER_S` (3.0), `WALK_RADIUS_M` (0.35), `INTERACT_M` (2.2, how near a marker the action button shows). A real survey of the bridge decks would replace the compressed layout; until then the file says it is not to scale.

## 12. Player data and save (v2 Implemented 2026-11-17; v7 2026-12-24)
The only home of the save format. Code: `game/sim/save_game.gd` (pure: defaults, validation, migration, records), `game/save/save_file.gd` (writes `user://save.json` through a temporary file; IndexedDB on the web). Nothing leaves the device; anything else needs the owner's approval (`security.md`).

**v1 (until 2026-11-17)**: `{version: 1, log: {species_id: {count, best_length_cm, best_weight_kg, first_seen}}, last_rig, last_position, settings: {volume, motion_sens, motion_flip}}`. Version 0 (a bare log) migrates; an unreadable or newer file resets with a notice.

**v2 (Implemented 2026-11-17)**:
```
{ version: 2, revision: int,                       # revision rises on every write
  settings: {...v1...}, log: {...v1...}, last_rig, last_position,
  inventory: { items: [{ id: String, count: int, meta: {} }] },   # a fish is "fish:<species_id>" with meta {length_cm, weight_kg, caught_at}
  money: int,                                      # 0 until the economy (R8)
  stats: { casts, fish_landed, fish_lost, lures_lost, play_s } }
```
`SaveGame.apply_result(save, result, date)` moves a `FishingResult` into it; `Inventory` holds the bag's rules. Version 1 files migrate (the bag empty, money 0, counters 0) and the old file is copied to `save.json.bak` first.

**v3 (Implemented 2026-12-13, approved by the owner that day)**: v2 plus `daily: {date: "YYYY-MM-DD", score_g, best_mm}`, the best score of today's water (`Challenge.score`). `SaveGame.record_daily` keeps it for its date only (another date replaces it), counts a heavier bag, or the same weight with a longer fish, as a new best, and never an empty bag; `daily_best` reads it for a date. Version 2 files migrate with an empty `daily`.

**v4 (Implemented 2026-12-19, approved by the owner that day)**: v3 plus `days: {last: "YYYY-MM-DD", streak: int, best: int, total: int}`, the days fished (`Streak`, `game/sim/streak.gd`). A day counts when a trip with at least one cast ends on it (`Profile.apply`); a second trip the same day changes nothing; the next calendar day adds one to `streak`, any later day starts it again at 1; `best` is the longest streak and `total` every day fished, which never goes down. `Streak.current(save, date)` reads the streak as it stands that day: kept while `last` is that day or the day before (then `at_risk`, the title says what fishing today makes of it), else 0. Reaching a day of `STREAK_MILESTONES` [3, 7, 14, 30, 60, 100] pays `STREAK_MONEY_PER_DAY` (10) money and `STREAK_SHRIMP_PER_DAY` (2) shrimp times that day, in the same write, each time the streak reaches it (design fills). A missed day costs nothing but the streak: no energy, no lost rewards. Version 3 files migrate with no days fished.

**v5 (Implemented 2026-12-23, approved by the owner that day as part of the angler's hut: "records hang on the wall")**: v4 plus `wall: {legends: {id: {heard: [String], met: int, last: "YYYY-MM-DD", caught: {} or {length_cm, weight_kg, date}}}}`, what the player knows about each named big fish (section 5.7.6), how often it got away, the last day it was met, and the catch. Version 4 files migrate with an empty wall; the hut's other fields (aquarium fish, finds) come with it.

**v6 (Implemented 2026-12-23, the new fields approved by the owner that day)**: v5 plus `hut: {tank: [{species_id, length_cm, date}]}` (section 5.7.7) and `finds: {day: "YYYY-MM-DD", taken: {area_id: [int]}, counts: {kind: int}}`, the finds taken today by their index in each area, and how many of each kind were ever picked up. Version 5 files migrate with an empty tank and nothing counted. The records on the wall need no field: they come from `log`.

**v7 (Implemented 2026-12-24, the new field approved by the owner that day)**: v6 plus `day_catch: [{species_id, weight_kg, at_s, position_id}]`, the fish kept today, for the day's limit (19.1): what each was, when it came (UTC seconds on the game's clock) and where. `SaveGame.apply_result` adds the kept fish of a trip, and a fish sold, given or eaten stays in the list. `Profile` drops the fish of past dates each time it opens a save (`DayLimits.forget_past`). Version 6 files migrate with an empty list.

**Quest counts (2026-12-20, approved by the owner that day)**: the optional `quests` key (`active`, `done`, section 17) gains `progress: {quest_id: int}`, how many times a deed asked more than once has been done so far. `Quests.state` adds it when missing, so an older save reads every count as none and the version stays 4.

**The save as a code (2026-12-24)**: `MERA1.<body>.<seal>`, `game/sim/save_code.gd`. The body is the save's JSON, deflated, in web-safe base64 without padding; the seal is the first eight signs of the SHA-256 of `MERA1.<body>`, which tells a code that was cut or changed from a whole one (it is no protection against a player who writes their own). White space in a code and words around it do not matter. `SaveCode.decode` returns `whole` with the save (migrated like one read from the phone), `damaged`, or `newer` for a version above this game's; a text over 400,000 signs or one that unpacks to more than 8 MB is refused. `Profile.replace` writes the old save to `user://save.json.before` first, and `Profile.before` reads it for the way back.

**Settings (since v1, home 2026-12-19, language and angler 2026-12-24)**: `settings: {volume, motion_sens, motion_flip, home, language, angler}` (language: a key of `SaveGame.LANGUAGES`, "" for the phone's own; angler: a figure of `AnglerLook.LOOKS`, "" or an unknown one for the first); `SaveGame.settings_of` fills defaults and drops a value of the wrong type, so adding `home` (a String, "" until the player chooses a first shore, section 20) needed no new version.

**Later slices (Designed; each arrives with its system as its own version and migration)**: `updated_at`; `inventory.capacity`; `equipped {rod, reel, line, leader, lure}` replacing `last_rig`; `angler {xp, skills {cast, strike, fight, knots}}` (R9); `quests {active [{id, progress}], done [id]}` (R11); `world {area_id, x, y, day, minute}` (R4).

Rules: every id must exist in the static data (validated at load, unknown ids dropped with a notice, never a crash); migration is one function with a step per version, each with a test that feeds an old file. Not yet enforced: the check of ids against the static data (R8, when items come from `items.json`). Writers: only `Profile` (architecture 3). A cloud backend, if the owner ever approves one, is a second implementation of the same two calls (`load_save`, `store`) and resolves conflicts by the higher `revision`, merging `log` by best values; no account data is designed here.

**The almanac (Implemented 2026-11-28, design fill).** `Almanac.today(db, k, spot, month, slot)`: for each species of the spot, `chance = abundance_by_month[month] * activity_by_slot[slot]`, shown as likely (`chance >= ALMANAC_GOOD`, 0.45), possible (`>= ALMANAC_SOME`, 0.15), rare (`>= ALMANAC_FEW`, 0.03) or out of season; the best slot is the species' highest `activity_by_slot`. Both inputs are design fills, and the screen says so. `Almanac.year(db, k, spot, slot, species)` is the same chance for each of the twelve months, with `closed` when the fifteenth of the month is in the closed season; `Almanac.day(...)` is the same for the four times of day. Without a species both give the share of the place's kinds that are at least possible (2026-12-24). The three ways to fish shown on a fish's page come from `Baiting.best_for`: `rank = fit * lerp(BAIT_RANK_SHALLOW, 1, reach)` with `BAIT_RANK_SHALLOW` 0.7 (design fill) and `reach = clamp((deepest run + call_m - shallowest feeding depth) / half the feeding range, 0, 1)`, so a bait that only touches the top of the fish's water comes after one that gets down to the middle; one way per rig, the best first. The legal size, closed season and day limit come from the jurisdiction (`Regulations`), the sea temperature from the spot's sourced `water_temp_by_month_c`.

**The angler's year (Implemented 2026-12-24, design fill).** `game/data/year.json` has one lesson per month, `{month, spot_id, species_id}`, with `reward_money` (60) and `year_money` (500). `YearLessons.validate` (part of `Db.ok()`) checks that every month has one, that the fish is on the place's list, and that its `abundance_by_month` there is at least 0.7 of its best month. A learnt lesson is the id `year_01` to `year_12` among the save's done quests, so it counts towards the level as a quest does and the save has no new field. `offer` puts four of the game's own baits on the board, one or two that the fish takes and the rest that it refuses. In `BoatWater` a fish minds only a bait within `notice_m` of the depth it keeps to (its `home`), also while it comes and looks, so it never takes one in water that is not its own. A fish lost in the fight, or of another kind and put back, swims off and stays in the water. The depth answer belongs to the depth where it was given and is forgotten more than 0.4 m from there.

What a fish thinks of a bait (`BoatWater.dislikes`) comes from the same functions and constants as section 5: `"food"` when `CatchModel.diet_fit` is no better than `DIET_MISS`, or a squid jig meets a fish that is no squid (and the other way round); `"size"` when the lower of the length band (`SIZE_LO`, `SIZE_HI`, `SIZE_M`) and the hook band (`GAPE_LO`, `GAPE_HI`, `GAPE_M`) is under `YEAR_FITS` (0.4). It is hungry when `activity_by_slot[slot] >= YEAR_HUNGRY` (0.6). It sees a bait within `max(YEAR_NOTICE_M, YEAR_NOTICE_SHARE * deepest)` metres of its own depth (1.6 m, 0.09) and `YEAR_NOTICE_SIDE_M` (5 m) to the side, comes, looks for `YEAR_LOOK_S` (1.1 s), then takes it or turns away for `YEAR_LEAVE_S` (1.8 s) and stays shy for `YEAR_SHY_S` (5 s). A fish of another species that would take it does so with the chance `YEAR_OTHERS` (0.25). A line that has hung still for `YEAR_STILL_S` (5 s) out of sight of the month's fish marks the depth as wrong and says which way the nearest one lies. A take lasts `YEAR_WINDOW_S` (1.6 s), and the strike's timing quality falls from 1.0 to 0.6 over it. The line moves at `YEAR_LINE_MS` (5 m/s).

The fight is the game's own, from at least `YEAR_FIGHT_FROM_M` (8 m), with one key: held, rod and reel pull at `YEAR_PULL` (0.85) of the drag, and the drag is set at `YEAR_DRAG` (0.6) of what the line bears. `test_year.gd` lands at least 12 of 20 fish in every month with that key alone.

**The cast card (Implemented 2026-12-24, design fill).** `CastCheck.pick` asks the same three questions of a real cast. Of the place's species that can feed in its deepest water and are not in a closed season it names the likeliest one with `Almanac` chance `>= ALMANAC_SOME` now that the bait suits (`Baiting.fit_of >= 0.3`, a float taken at any depth). Is there none, it names the one the bait would suit at a better hour, because the bait says what the angler is after, and the hour is wrong. Is there none either, it names the likeliest one now that something the player's level has opened suits, and the bait is wrong. The bait it advises is the best of `Baiting.best_for` that is open (`Db.opens_at` = 0), one in the bag before one in the shop. For a right bait on the bottom rig whose fish feeds above the bed the advice is the best open one on another rig, and the words are about the depth, not the bait. `CastCheck.depth` is right when the reach `G` of 5.2 is at least 0.5 at the bait's depth; else it says deeper or higher, or farther when the presence factor `D` is 0 in the water under the bait. The layer drawn on the card is where that answer is "right", sampled at 41 depths. While the bait is fished `CastCheck.fished` gives the answer (2026-12-31): a lure that does not sink is judged at the depth it heads for at this reel speed (`WaitSim.dive_depth`) and is "still" while the reel is; a sinking lure that was too deep is "lifting" until it is 30 % of the layer (0.5 to 3 m) above its lower edge. A test plays every lure at every place by doing what the card says: at most 12 changes in 60 s, and right for more than half of the cast.
