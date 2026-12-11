# Launch kit (owner decision 2026-12-11)

The owner approved the recommendations in `founder/demand_2026-12.md`: reach players first through Turkish angling groups, then through a web game portal, and say on the title what Mera is not. This folder holds what the owner needs to do the first two. Nothing here is posted or submitted by Claude: both need the owner's own accounts.

| File | For |
| --- | --- |
| `groups_tr.md` | Posts for Turkish angling groups (WhatsApp, Facebook, Instagram), in Turkish, with what to ask the players |
| `crazygames.md` | The CrazyGames submission sheet: fields, the build, what was checked, what the owner must do |

## The clip

A 45 s clip of the Galata Bridge at evening: aim, cast, a take, the strike, a bluefish that runs and jumps, the landing up the bridge's wall and "Karaya alındı! Lüfer · 41.8 cm". It is scripted (`tools/promo/clip_director.gd`) and recorded with Godot's Movie Maker mode, so it plays at a steady 30 fps whatever the machine. The video file is not kept in the repository (size); make it again with:

```
# Linux, from the repository root; xvfb and ffmpeg installed. Run once first:
# the first run lands the save's first fish and shows the newcomer's hints.
SPECIES=lufer U=0.97 xvfb-run -a -s "-screen 0 1280x720x24" godot --path game \
  --rendering-driver opengl3 --resolution 1280x720 --write-movie clip.avi \
  --fixed-fps 30 --script ../tools/promo/clip_director.gd
ffmpeg -i clip.avi -c:v libx264 -crf 22 -pix_fmt yuv420p -c:a aac -b:a 128k -movflags +faststart mera_galata.mp4
```

The run uses the desktop save in Godot's user folder, not the player's. The bite is forced, as with the debug menu's "Force a bite"; the fight, the jump and the landing are the game's own.
