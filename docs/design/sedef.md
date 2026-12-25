# Sedef

*The interface as mother-of-pearl (sedef): quiet, light and a little iridescent. Owner, 2026-12-22: "a stylish interface in pastel colours, inspired by shadcn/ui, that suits the game". Supersedes the colours of Tide Instruments (`tide_instruments.md`); its idea that a control takes the shape of its motion stays.*

## The idea

A few parts, used everywhere, that hardly speak: a card, a key, a tile, a tag, a switch, a slider, a bar. They are pearl with a thin edge and dark ink. Colour is not decoration: each pastel says one thing, and only one key on a screen is apricot. What is memorable is the shell: the Cast key is a scallop whose rim fills with light as the cast loads.

What is taken from shadcn/ui is its discipline (one small set of parts, thin borders, colour by role, a title row with a close key), not its code, its colours or its look.

## Colours (`UiTheme`, `game/ui/ui_theme.gd`)

| Token | Hex | What it says |
| --- | --- | --- |
| `PEARL` | #fbfcfd | the surface of cards, keys and tags |
| `MIST` | #eaf1f5 | the ground of a full screen, a resting track, a disabled key |
| `LINE` | #cfdce4 | edges |
| `INK` | #23384a | words and marks |
| `INK_SOFT` | #546a7a | second words, on pearl and mist only |
| `APRICOT` | #ffc79f | the one main action; the thing you hold |
| `SEA_GLASS` | #a9dccb | safe, good, the sea's side (boat, reel in, progress to a goal) |
| `SKY` | #bcd9f1 | tackle, news, water |
| `LILAC` | #d4cbf1 | time |
| `BUTTER` | #fae29f | money, a book, a hint, "some" |
| `CORAL` | #f5a99e | now: a fish has taken; a mistake |
| `CORAL_INK` | #ad3d2d | danger in words and marks: the line breaks, a closed season |

Words always stand on pearl, mist or a pastel in `INK`: at least 7:1 on pearl and mist, at least 4.5:1 on every pastel (`test_ui_theme.gd` measures it with `UiTheme.contrast`). Colour never carries a meaning alone: the tension bar keeps its tick, block and notch, a level in the almanac is a word on its tint, a medal has its name beside it.

At night the whole interface dims to `NIGHT_DIM`, so pearl does not glare over a dark sea; the fishing line and the scene keep their light.

## Parts

- **Card** (`panel_box`): 22 px corners, a 2 px edge, a soft ink shadow. A sheet's first row is `UiTheme.header`: its title at the left, a close key at the right (88 x 80 px), always in the same place.
- **Key** (`Button`): pearl, a lip under it that sinks when pressed. `PRIMARY` is the same key in apricot, one per screen. `QUIET` has no box, for the least of the choices.
- **Tile** (`HUD_TILE`, dressed by `Instrument.dress`): over the picture, a tinted disc with a glyph above one word. The word shrinks to fit (`UiTheme.fit_size`), checked in all four languages.
- **Dock key** (`DOCK`, made by `Instrument.dock`): the title's round keys, a 64 px disc with a glyph and one word under it on the picture, no box. The whole of it is the key.
- **Row key** (`HUD_KEY`): the same disc, with words beside it (the clock, the boat).
- **Tag** (`UiTheme.chip`): one short line over the picture, instead of outlined text.
- **Instruments** (`Instrument`): the shell dial, the reel, the drag lever with its kilograms on the knob, the pull well.

## Layout

The corners belong to the thumbs, the middle to the water. Left column: Back, then what you prepare. Top middle: one column of tags, in the order you need them. Right: settings, and what you do. A sheet never grows past the screen: what does not fit scrolls, and its keys stay in sight.

## Type

The engine's default face (Open Sans SemiBold) stays; another one is a licence decision for the owner. It has no star, tick or arrow, and the web build has no system font to fall back on, so a test checks that the font has every character in the string table.
