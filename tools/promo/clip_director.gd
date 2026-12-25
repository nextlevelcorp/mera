extends SceneTree
## Scripted play for a promo clip (founder/launch/README.md): Godot's Movie
## Maker mode records it at a fixed frame rate, so the clip is smooth however
## slow the machine. Not part of the game or its exports. The settings come
## from the environment: SPECIES, U (size draw 0..1), RIG, SPOT, SLOT, LOC.
## Every run starts from the same made-up save, which holds a fish already, so
## the newcomer's hints stay away; the player's own save is not touched.
var screen: FishingScreen
var t := 0.0         # seconds of the clip
var step := -1
var struck_at := -1.0
var landed_at := -1.0
var gripped_at := -1.0
var species := OS.get_environment("SPECIES") if OS.get_environment("SPECIES") != "" else "lufer"
var rig := OS.get_environment("RIG") if OS.get_environment("RIG") != "" else "spin"
var spot := OS.get_environment("SPOT") if OS.get_environment("SPOT") != "" else "galata_bridge"
var slot := OS.get_environment("SLOT") if OS.get_environment("SLOT") != "" else "evening"

func _initialize() -> void:
	TranslationServer.set_locale(OS.get_environment("LOC") if OS.get_environment("LOC") != "" else "tr")
	UiTheme.install()
	var save := SaveGame.fresh()
	save["log"] = {"istavrit": {"count": 3, "best_length_cm": 15.0, "best_weight_kg": 0.03, "first_seen": "2026-10-01"}}
	SaveFile.store(save, "user://clip.json")
	screen = (load("res://scenes/fishing/fishing_screen.tscn") as PackedScene).instantiate()
	screen.in_steps = true
	screen.request = Game.fishing_request(spot, "", rig, {"slot": slot, "month": 10, "wind_dir": "NE", "wind_ms": 3})
	root.add_child(screen)

func _hide_debug(n: Node) -> void:
	for c in n.get_children():
		if c is Button and (c as Button).text == "Debug":
			(c as Button).visible = false
		_hide_debug(c)

func _process(delta: float) -> bool:
	t += delta
	_hide_debug(screen)
	match step:
		-1:   # the screen is in the tree by now and has waited (in_steps)
			screen.setup("user://clip.json")
			screen.begin(); step = 0
		0:
			if t > 3.0:
				screen.aim_at(0.15)
				screen.begin_charge(); step = 1
		1:
			if t > 4.0:
				screen.release_cast(); step = 2
		2:
			if t > 10.0:
				screen.force_bite(species, float(OS.get_environment("U")) if OS.get_environment("U") != "" else 0.85); step = 3; struck_at = t + 0.45
		3:
			if t > struck_at:
				screen.strike(); step = 4
		4:
			if screen.phase == FishingScreen.Phase.FIGHT:
				var hud: Dictionary = screen._hud
				var kicking: bool = hud.get("in_landing", false) and hud.get("kicking", false)
				var tension := float(hud.get("tension_ratio", 0.5))
				screen.set_fight_input(not kicking and tension < 0.85, 0.15, fmod(t, 3.0) < 1.2, 0.45)
			elif screen.phase == FishingScreen.Phase.LIFT and screen._unhook_view.is_open():
				_unhook()
			elif screen.phase == FishingScreen.Phase.RESULT and landed_at < 0.0:
				landed_at = t
			if landed_at > 0.0 and t > landed_at + 6.0:
				return true
	return t > 90.0


## The hook comes out as a careful hand does it: grip the fish once it lies
## still, wait a moment, use the tool the hook's place needs.
func _unhook() -> void:
	var u := screen._unhook
	if u.kicking or u.time_s < 2.0:
		return
	if u.stage == Unhook.STAGE_GRIP:
		screen._unhook_view.press_grip()
		gripped_at = t
	elif u.stage == Unhook.STAGE_HOOK and t > gripped_at + 1.5:
		screen._unhook_view.press_tool("cut" if u.site == "deep" else "pliers")   # pliers: a bluefish bites
