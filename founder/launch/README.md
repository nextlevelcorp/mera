# Launch kit (owner decision 2026-12-11, brought up to date 2026-12-25)

The owner approved the recommendations in `founder/demand_2026-12.md`: reach players first through Turkish angling groups, then through a web game portal, and say on the title what Mera is not. On 2026-12-25 the order became: the owner's ten minutes with a phone (`docs/release_checklist.md`), five anglers and five others (`docs/tester_kit.md`), then itch.io and the groups in the same week. CrazyGames waits for a lawyer and for their answer about a game without ads (`crazygames.md`). This folder holds what the owner needs to do it. Nothing here is posted or submitted by Claude: both need the owner's own accounts.

| File | For |
| --- | --- |
| `itch.md` | The itch.io page: every field, the words, the AI disclosure, the pictures |
| `groups_tr.md` | Posts for Turkish angling groups (WhatsApp, Facebook, Instagram), in Turkish, with what to ask the players |
| `pictures/` | The cover (630 x 500) and six screenshots (1280 x 720) for the itch.io page |
| `crazygames.md` | The CrazyGames submission sheet: fields, the build, what was checked, what the owner must do |

## The clip

A 52 s clip of the Galata Bridge at evening: aim, cast, a take, the strike, a bluefish that runs and jumps, the landing up the bridge's wall, the hook taken out with pliers and the catch card. Made again on 2026-12-25 with today's hands, people and interface, in Turkish and in English (`LOC=en`). It is scripted (`tools/promo/clip_director.gd`) and recorded with Godot's Movie Maker mode, so it plays at a steady 30 fps whatever the machine. The video file is not kept in the repository (size); make it again with:

```
# Linux, from the repository root; xvfb and ffmpeg installed.
SPECIES=lufer U=0.97 LOC=tr xvfb-run -a -s "-screen 0 1280x720x24" godot --path game \
  --rendering-driver opengl3 --resolution 1280x720 --write-movie clip.avi \
  --fixed-fps 30 --script "$PWD/tools/promo/clip_director.gd"
ffmpeg -i clip.avi -c:v libx264 -crf 22 -pix_fmt yuv420p -c:a aac -b:a 128k -movflags +faststart mera_galata.mp4
```

Every run starts from the same made-up save (`user://clip.json`), not the player's. The bite is forced, as with the debug menu's "Force a bite"; the fight, the jump and the landing are the game's own.
