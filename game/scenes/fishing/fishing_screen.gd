class_name FishingScreen
extends Control
## The fishing loop of the 0.1 slice at the first real spot, the Galata Bridge
## (PRD F4-F11, F14): rig,
## cast, wait and read, bite and strike, fight, land, log, cast again. A thin
## view: CatchModel, WaitSim and FightController own every rule; this scene
## reads their state, draws it and sends input. Data in res://data: sourced
## values carry their source, the rest is labelled design fill.
##
## Controls, landscape, thumbs on the corners (spec 6.1):
##   ready   right: hold Cast, let go at the top of the power swing
##   wait    right: Strike; left: reel in, faster waiting
##   fight   left pad: reel (higher thumb = more effort); right: drag slider
##           (up = more drag) and Pull (rod against the fish's run)

const MAIN_SCENE := "res://scenes/main.tscn"
const DEBUG_MENU := "res://debug/debug_menu.gd"
const BOIL_SHOWS_S := 6.0  ## how long the water is seen to boil after a strike
const NEAR_DRAW_M := FishingSession.NEAR_M  ## drawing depth of the angler's feet; the camera cannot see nearer
## The fish body is drawn this many times its size: at true scale a 20 cm fish
## seen head-on from the shore is a few pixels across and cannot be read.
const JUMP_VIEW_SHARE := 0.17   ## how much of the picture's width a jumping fish takes
const FISH_DRAW_SCALE := 2.0
const POWER_PERIOD_S := 1.4
const SPEED_UP := 4.0

enum Phase { READY, CHARGE, FLIGHT, WAIT, FIGHT, LIFT, RESULT }


## Emitted by leave() with the FishingResult.
signal finished(result: Dictionary)

## The FishingRequest (Game.fishing_request) this session was started with; set before setup().
var request := {}
var _session: FishingSession
## Experience earned since the last cast, for the result panel (Progress).
var _xp := {"gained": {}, "level_ups": []}

var phase: int = Phase.READY
var conditions := {"slot": "evening", "month": 10, "wind_dir": "SW", "wind_ms": 3}
var clarity_override := -1.0
var rig := "lrf"
const FIRST_TRIP_RIG := "capari"
var _take_hint_shown := false
var position_id := ""
var save: Dictionary
var save_status := ""
var save_enabled := true
## Set by the debug menu: the species and size draw of the next forced bite.
var forced_u := -1.0

var _db: Dictionary
var _k: Dictionary
var _env: Dictionary
var _ctx: Dictionary
var _wait: WaitSim
var _wait_state := {}
var _controller: FightController
var _hud := {}
var _fight_ctx: Dictionary
var _fish: FishBody
var _water: WaterView
var _overlay: FishingOverlay
var _ui: FishingHud
var _arrival: Arrival            # the camera on its way down to the angler
## Widgets the tests and the debug menu read; they live on the HUD.
var _reel_pad: Control:
	get: return _ui.reel_pad
var _vol_slider: HSlider:
	get: return _ui.settings_panel.volume
var _why_panel: Control:
	get: return _ui.why_panel
var _why_text: Label:
	get: return _ui.why_text
var _result_panel: Control:
	get: return _ui.result_panel
var _result_label: Label:
	get: return _ui.result_label
var _fx := SplashFx.new(9)
var _rng := RandomNumberGenerator.new()
var _time := 0.0
## In the real game the conditions follow Game's clock at the spot: time
## passes here as it does in the world. A change waits for the next cast.
var _clock_driven := false
var _clock_applied := {}
var _clock_check_s := 0.0
## The browser can hand the catch card to other apps (CardShare).
var _can_share := false
var _splash_clock := 0.0
var _pop_clock := 0.0        ## until a wound popper spits again
var _last_state := ""
var _last_event_count := 0
var _cast := {}
var _aim_x := 0.0
var _charge_s := 0.0
var _flight_s := 0.0
var _flight_total_s := 1.0
var _tip_kick := 0.0
var _tip_vel := 0.0
var _rod := RodSpring.new()
var _rope: VerletRope
var _end_pos := Vector2.ZERO
var _has_line := false
var _rod_back := 0.0
var _cast_motion := CastMotion.new()
var _rig := AnglerRig.new()
var _aim := 0.0
var _aim_base := 0.0
var _aim_hint_shown := false
var _reel_hint_shown := false
var _reel_idle_s := 0.0
var _press_x := 0.0
var _cast_pose := 0.0
var _dangle := Vector2.ZERO
var _dangle_vel := Vector2.ZERO
var _line_rate := 0.0
var _paid_m := 0.0
## A new arrangement and new doings every session (visual only, so not seeded from the save).
var _session_seed := int(Time.get_unix_time_from_system()) ^ Time.get_ticks_usec()
var _neighbours := NeighborAnglers.new(_session_seed)
var _shoals: ShoalField
var _gulls: GullFlock
var _traffic: SeaTraffic
var _traffic_key := ""
var _boil_clock := 0.0
var _shoal_hint_shown := false
const LOOK := Vector2(-1.35, 1.35)  ## how far the head turns: along the edge to the right, and to the left
const LOOK_DRAG_PX := 14.0   ## a shorter move of the finger is a tap
const LOOK_GAIN := 2.5       ## how much further the view turns than the finger goes: half a screen to the neighbours
const LOOK_BESIDE := 0.2     ## a neighbour looked at stands this far left of the middle
const TOLD_EVERY_S := 25.0   ## between two lines about a neighbour's fish
var _told_s := 0.0
## A trip that began with an empty log; its first landed fish is the
## game's first moment of joy, said louder than any later one (2026-12-13).
var _level_from := 1           ## the level and experience the trip began with (_store)
var _parts_from := {}
var _began_newcomer := false
var _first_fish_shown := false
var _view_yaw := WaterView.BRIDGE_YAW
## Looking around (owner, 2027-01-01): a drag over the view turns the head.
## The yaw the player turned to; NAN looks where the phase looks.
var _look := NAN
var _look_from := Vector2.INF   ## where the finger went down: screen x, and the yaw then; INF when it is up
var _looked := false            ## this touch has turned the view, so it is not a tap
## Debug menu: a stage kind that replaces the position's own ("" = the position's).
var stage_override := ""
var _last_contact_s := -99.0   ## when a fish last touched the lure (_time)
var _strike_flash := 0.0
var _signs_seen := 0            ## how often the big fish here showed itself this visit (Legends)
var _motion: DeviceMotion
var _gesture := MotionGesture.new()
var _motion_state := {}
var _tap_jig := 0.0
var _speed_on := false
## A float rig's line given out, so the current carries the float (FloatDrift).
var _give_line := false
var _drift_hint_shown := false
## Where the hooked fish was along the edge when struck (a drifted float), and
## how far out: the offset closes as the fish comes in.
var _hook_drift_m := 0.0
var _hook_distance_m := 0.0
var _toast_s := 0.0
var _swing := 0.0
var _swing_v := 0.0
var _result := {}
## A link challenge being fished (Challenge), from the request; empty otherwise.
var challenge := {}
## The score the challenge's link came with, to beat ({score_g, best_mm}).
var _rival := {}
var _audio: Dictionary = {}
var _sound: SoundDirector
var _buzz_clock := 0.0     # countdown to the next tension pulse (FightFeel)
var _moment := ""          # the moment the clock slows for (FightFeel.moment_scale), "" when none
var _moment_t := 0.0       # real seconds into it
var feel := ViewFeel.new() ## how the picture leans in, jolts and trembles
var word := ""             ## the big word over the water (the strike), and its age in real seconds
var word_t := 0.0
var _stats := FrameStats.new(60.0)

var _was_jumping := false
var _was_loose := false
var _was_flat := false
var _was_landing := false
var _follow_told := {}          ## how often this visit said what a follower wants, by its want
var _follow_says := ""          ## the callout while a fish follows the lure
var _follow_ring_s := 0.0       ## until the next ring of its wake
var _was_diving := false
var _pulse := LinePulse.new(0.3)        ## the fish felt on the line
var _flap := FishFlap.new(0.3, 0.5)     ## and how it beats in the air and at the surface
var _shake_t := 0.0
var _steer_hint_shown := false
var _first_reel_s := 0.0   # how long a newcomer has held the reel on a fish
var _strike_queued := false
## The float on the water (R12), in screen pixels below its resting line:
## nibbles bob it, a take pulls it under. A damped spring, view only.
var _bait_screen: BaitScreen
var _landing_view: LandingView
var _unhook_view: UnhookView
var _unhook: Unhook
var _unhooked := false
var _debug_site := -1
var _photo_view: PhotoView
var _photo: PhotoShot         ## the photo mode's scene while it is open
var _bucket_view: BucketView
var _bites := {}              ## "rig/item": its level, and "": what they hold for
var _quiet_casts := 0         ## casts in a row without a fish
var _mouth_told := false      ## the small mouths were explained
var _bitten := false          ## a fish mouthed the live bait this cast
var float_dip := 0.0
var _float_vel := 0.0

var _debug_menu: Control
var _why_notes: Array[Dictionary] = []   ## WhyReport's lines that have no picture
var in_steps := false         ## set before it enters the tree: made by build_steps, not at once
var _governor: QualityGovernor


func _ready() -> void:
	if in_steps:
		# Main makes it step by step behind the passage view (begin_steps).
		process_mode = Node.PROCESS_MODE_DISABLED
		visible = false   # the 3D view is no canvas item: it is drawn meanwhile
		return
	setup()
	add_child(DeviceGuard.new())


## The setup as steps with a frame between them, then the 3D view part by
## part, so that no one frame has every shader to compile (2026-12-24).
func build_steps(save_path: String = SaveFile.DEFAULT_PATH) -> Array[Callable]:
	return [_set_rules.bind(save_path), _make_water, _make_controls, _make_views, _set_ready]


## After build_steps: what is in view is hidden and shown again a part a frame.
func unveil_steps() -> Array[Callable]:
	var out: Array[Callable] = []
	for part: Node3D in _water.parts_in_view():
		part.visible = false
		out.append(func() -> void: part.visible = true)
	out.append(func() -> void: visible = true)   # the keys and words
	return out


## The end of the steps: from here it runs.
func begin() -> void:
	in_steps = false
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	add_child(DeviceGuard.new())


## Everything except the portrait guard, so tests can run it without a viewport.
## save_path empty: do not read or write a save (tests).
func setup(save_path: String = SaveFile.DEFAULT_PATH) -> void:
	if not Db.ok():
		push_error("Game data failed to load: %s" % str(Db.errors))
		return
	for step: Callable in build_steps(save_path):
		step.call()


func _set_rules(save_path: String) -> void:
	_db = Db.database()
	_k = Db.constants()
	Profile.open(save_path)
	save = Profile.save
	_level_from = Profile.level()
	_parts_from = Profile.level_parts()
	_began_newcomer = first_trip()
	save_status = Profile.status
	save_enabled = Profile.persistent()
	_can_share = CardShare.can_share()
	# The request's spot (the first one if it names none), then its position,
	# else the last one used if it is at this spot, else the spot's first.
	var want: Dictionary = _db["spot"][0]
	for s: Dictionary in _db["spot"]:
		if s["id"] == String(request.get("spot_id", "")):
			want = s
	# Real place, real time: the slot from the sun there, the month and the
	# wind. A request's conditions with a time are the clock's (the world's)
	# and keep following it; without one they are fixed (tests, the debug menu).
	challenge = request.get("challenge", {})
	var asked: Dictionary = request.get("conditions", {})
	if not challenge.is_empty():
		challenge = challenge.duplicate()
		if Challenge.has_rival(challenge):
			_rival = {"score_g": challenge["score_g"], "best_mm": challenge["best_mm"]}
		asked = Challenge.conditions_of(challenge)   # fixed: the same water for both anglers
	if save_enabled and (asked.is_empty() or asked.has("minute")):
		_clock_driven = true
		_clock_applied = Profile.clock_at(want)
	if not asked.is_empty():
		conditions = asked
		if _clock_driven:
			conditions.merge(_clock_applied, true)   # the clock now, not when it was asked
	elif save_enabled:
		conditions = _clock_applied.duplicate()
	rig = pick_rig(String(request.get("rig", "")), save, rig)
	position_id = want["positions"][0]["id"]
	for candidate: String in [String(request.get("position_id", "")), String(save["last_position"])]:
		# A boat is rented each time, never where a visit starts (R23).
		if _spot_has(want, candidate) and not BoatDrift.is_boat(_position_record(want, candidate)):
			position_id = candidate
			break
	_rng.seed = 7
	# Shoals of the hour: the same for everyone at the same place and time.
	_shoals = ShoalField.new(_k, int(conditions["month"]) * 1000 + int(conditions.get("hour", 0)) if save_enabled else 77)
	_gulls = GullFlock.new()
	if request.has("neighbours"):
		# The anglers beside this spot in the world on the left, and on the
		# right the two who are always there (owner, 2027-01-01).
		_neighbours.people.resize(mini((request["neighbours"] as Array).size() + NeighborAnglers.RIGHT, NeighborAnglers.COUNT))
	_session = FishingSession.new(_db, _k, rig, position_id, conditions, _shoals)
	_session.save = save
	_session.carried = (save["day_catch"] as Array).duplicate()
	if save_enabled and challenge.is_empty():
		_session.lures = Game.lures
		_session.wired = Game.wired
		_session.own_gear = true
		_session.rigged = _session.lure_id()
		_session.legends = Db.legends()
		_session.date = Time.get_date_string_from_system()


func _make_water() -> void:
	_water = WaterView.new()
	add_child(_water)


func _make_controls() -> void:
	_overlay = FishingOverlay.new(self)
	add_child(_overlay)
	_ui = FishingHud.new(self)
	add_child(_ui)
	_bait_screen = BaitScreen.new()
	_bait_screen.chosen.connect(_on_bait_chosen)
	_bait_screen.leader_pressed.connect(switch_leader)
	_bait_screen.done.connect(_on_baited)
	# It covers everything, so the 3D water behind it rests meanwhile.
	_bait_screen.visibility_changed.connect(func() -> void: _water.visible = not _bait_screen.visible)
	_ui.add_child(_bait_screen)


func _make_views() -> void:
	# Under every control: the close-up landing, then the bucket.
	_landing_view = LandingView.new()
	_landing_view.shot = _water.shot
	_ui.add_child(_landing_view)
	_ui.move_child(_landing_view, 0)
	_unhook_view = UnhookView.new()
	_unhook_view.shot = _water.shot
	_ui.add_child(_unhook_view)   # over the keys: it has its own
	_unhook_view.finished.connect(_on_unhooked)
	_unhook_view.flapped.connect(_slap.bind(-5.0))
	_photo_view = PhotoView.new()
	_photo_view.closed.connect(_close_photo)
	_photo_view.shutter.connect(func() -> void:
		_play("shutter")
		Input.vibrate_handheld(20))
	add_child(_photo_view)
	_bucket_view = BucketView.new()
	_ui.add_child(_bucket_view)
	_ui.move_child(_bucket_view, 1)
	_build_audio()
	_sound = SoundDirector.new()
	add_child(_sound)
	_motion = DeviceMotion.new()
	add_child(_motion)


func _set_ready() -> void:
	apply_conditions()
	_water.shot.warm()
	feel.calm = ViewFeel.asked_for_calm()
	_apply_settings()
	_build_debug()
	_set_phase(Phase.READY)
	if save_status == SaveGame.STATUS_RESET:
		_toast(tr("SAVE_RESET"), 5.0)
	elif save_status == SaveGame.STATUS_MIGRATED:
		_toast(tr("SAVE_MIGRATED"), 4.0)


# ------------------------------------------------------------------ state

## The living water: bait fish dimple the surface, hunters strike among them,
## the neighbours who see it cast there and the gulls come. At night the birds
## roost and the splashes tell.
func _step_shoals(delta: float) -> void:
	_shoals.advance(delta)
	for at: Vector2 in _shoals.take_strikes():
		_fx.add_ring(at, 0.5, 1.8, 0.9)
		_splash(at, 0.7)
		_snd("splash", -16.0 - 0.25 * at.length())
		if _has_stage():
			for i in mini(_neighbours.people.size(), _water.stage.people_count()):
				_neighbours.see_boil(i, _water.stage.aim_for(i, at))
	_boil_clock -= delta
	if _boil_clock <= 0.0:
		_boil_clock = 0.12
		_fx.add_ring(_shoals.bait[_rng.randi() % _shoals.bait.size()], 0.1, 0.35 + 0.35 * _rng.randf(), 0.45)
		# The water goes on boiling for a while where they struck: bait fish skipping.
		var fresh := _shoals.boils.filter(func(b: Vector3) -> bool: return b.z < BOIL_SHOWS_S)
		if not fresh.is_empty() and _rng.randf() < 0.4:
			var b: Vector3 = fresh[_rng.randi() % fresh.size()]
			_splash(Vector2(b.x, b.y) + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.3, 1.8), _rng.randf_range(0.25, 0.45))
	if not GullFlock.flies_at(String(conditions.get("slot", "day"))):
		return   # gulls roost at night: no birds and no dives (owner, 2026-11-21)
	_gulls.update(delta, _shoals)
	for hit: Vector2 in _gulls.take_dives():
		_fx.add_ring(hit, 0.3, 1.2, 0.7)
		_splash(hit, 0.25)
	# The first trip's hints only (2026-12-12): after the first fish the screen stays quiet.
	if phase == Phase.READY and first_trip() and not _shoal_hint_shown and not _shoals.boils.is_empty() and _time > 6.0 and _toast_s <= 0.0 and not challenge_over():
		_shoal_hint_shown = true
		_toast(tr("FISH_SHOAL_HINT"), 5.0)


## The time of day, the weather when there is any to speak of, and the wind.
func sky_text() -> String:
	var now := tr("SLOT_%s" % String(conditions["slot"]).to_upper())
	var weather := String(conditions.get("weather", "clear"))
	if weather != "clear":
		now += " · " + tr(Weather.name_key(weather, Weather.climate(_db, spot())))
	if conditions.has("tide"):
		now += " · " + Tide.words(conditions)
	return tr("FISH_STATUS") % [now, conditions["wind_dir"], int(conditions["wind_ms"])]


## Recomputes the environment from the conditions and updates the water.
func apply_conditions() -> void:
	_ctx = _base_context(spot()["species"][0]["species_id"])
	apply_stage()
	apply_rig_look()
	_env = CatchModel.environment(_k, _ctx["spot"], _ctx["position"], conditions)
	_shoals.flow_ms = FloatDrift.speed_ms(_k, _ctx["position"])
	# Neighbours get bites by how often a bite comes here and now.
	_neighbours.set_pace(WaitSim.new(_ctx, _k, _db["species"], 15.0, 1).median_wait_s())
	_neighbours.local = NeighborAnglers.catches(_db, _k, _ctx["spot"], conditions)
	if _has_stage():
		_water.stage.stock(_neighbours.local.map(func(f: Dictionary) -> String: return f["id"]))
	if _water:
		_water.set_drop(float(_ctx["position"].get("drop_m", 0.0)))
		_water.sea_look = String(_ctx["spot"].get("sea_look", ""))
		_water.set_water(_ctx["position"]["depth_profile"], float(_env["clarity_eff"]))
		if _sound:
			_sound.set_conditions(float(conditions["wind_ms"]), float(_env["chop"]), String(conditions.get("weather", "clear")))
			_sound.set_shore(conditions, stage_kind())
		_water.set_conditions(conditions["slot"], clampf(float(_env["chop"]), 0.05, 1.0), float(_env["visibility"]), float(_env["light"]),
			String(conditions.get("weather", "clear")), wind_lean())
		_send_boats()
	_ui.modulate = UiTheme.NIGHT_DIM if conditions["slot"] == "night" else Color.WHITE
	_overlay.marks.modulate = _ui.modulate
	_update_texts()


## How long the rod looks on screen, from its real length (R18): the spin rod
## (2.7 m) is the reference; a 4 m float rod reaches further up the screen.
func rod_length_factor() -> float:
	if _ctx.is_empty():
		return 1.0
	return clampf(float(_ctx["rod"]["length_m"]) / 2.7, 0.8, 1.18)


## The rod, reel and blank of the rig in hand, for the 3D rig.
func apply_rig_look() -> void:
	if _water == null or _water.rig3d == null or _ctx.is_empty():
		return
	var rod: Dictionary = _ctx["rod"]
	_water.rig3d.set_look(Color.html(String(rod.get("blank_colour", "#121214"))), int(rod["power"]), int(_ctx["reel"]["size"]), int(rod.get("grade", 1)))


## A damped spring (stiffness k, damping c) moved towards target over delta
## seconds, in steps of at most 1/60 s: one long frame (a slow phone) would
## otherwise throw a stiff spring into growing swings. Returns (x, v).
static func spring_step(x: float, v: float, target: float, k: float, c: float, delta: float) -> Vector2:
	var steps := maxi(ceili(delta * 60.0), 1)
	var h := delta / float(steps)
	for i in steps:
		v += ((target - x) * k - v * c) * h
		x += v * h
	return Vector2(x, v)


## Nothing is in the log yet: the angler has not landed a first fish.
static func first_fish_moment(began_newcomer: bool, shown: bool, outcome: String) -> bool:
	return began_newcomer and not shown and outcome == FightSim.OUTCOME_LANDED


func first_trip() -> bool:
	return (save.get("log", {}) as Dictionary).is_empty()


## The rig to fish: the request's when it names one (tests and the debug
## menu); on the first trip (nothing in the log, the fresh save's rig) the
## sabiki, the bridge's own rig for horse mackerel and the quickest first fish
## (proof sprint, 2026-11-28); else the saved one if the angler's level opens
## it (R22), else the light rod.
static func pick_rig(requested: String, save: Dictionary, fallback: String) -> String:
	if requested in FightSetup.TACKLES:
		return requested
	var saved := String(save.get("last_rig", ""))
	if (save.get("log", {}) as Dictionary).is_empty() and saved == SaveGame.fresh()["last_rig"]:
		return FIRST_TRIP_RIG
	if saved in FightSetup.TACKLES:
		return saved if Db.is_open(save, "rig", saved) else "lrf"
	return fallback


## The rig panel's next rig that the angler's level opens (R22); a locked
## one is skipped and named in a toast.
func next_open_rig() -> void:
	var t := FightSetup.TACKLES
	var i := t.find(rig)
	for step in range(1, t.size() + 1):
		var cand: String = t[(i + step) % t.size()]
		if Db.is_open(save, "rig", cand):
			set_rig(cand, position_id)
			return
		_toast(lock_text("rig", cand), 2.5)


## "Float rod (4 m) opens at Bridge regular", for a locked rig or bait.
func lock_text(kind: String, target: String) -> String:
	var u := Mastery.unlock_for(Db.unlocks(), kind, target)
	if u.is_empty():
		return ""
	return tr("UNLOCK_AT") % [tr(u["name_key"]), int(u["level"])]


func set_rig(new_rig: String, new_position: String) -> void:
	if new_rig != rig and _session:
		_session.rig = new_rig
		_session.rig_changed()   # a new rig is baited or rigged by hand first (R20)
	rig = new_rig
	position_id = new_position
	SaveGame.set_rig(save, rig, position_id)
	_store()
	apply_conditions()
	if _ui:
		_update_boat_button()


func _base_context(species_id: String, overrides: Dictionary = {}) -> Dictionary:
	_session.rig = rig
	_session.position_id = position_id
	_session.clarity_override = clarity_override
	return _session.context(species_id, overrides)


func _set_phase(p: int) -> void:
	phase = p
	_look = NAN
	_look_from = Vector2.INF
	var fight := p == Phase.FIGHT
	if is_inside_tree():
		get_tree().call_group(Music.GROUP, "duck", fight)   # the score steps back while a fish is on
	_ui.reel_pad.visible = fight or p == Phase.WAIT   # in the wait the left thumb sets the retrieve
	_ui.drag_slider.visible = fight
	_ui.pull_button.visible = fight
	_ui.tension_label.visible = fight
	_ui.status_label.visible = p in [Phase.READY, Phase.CHARGE, Phase.FLIGHT, Phase.WAIT]
	_ui.hint_label.visible = fight and _controller != null and _controller.overmatched
	_ui.move_label.visible = false
	_ui.follow_view.visible = false
	_ui.main_button.visible = p in [Phase.READY, Phase.CHARGE, Phase.WAIT]
	_ui.main_button.text = tr("FISH_STRIKE") if p == Phase.WAIT else tr("FISH_CAST")
	_ui.reel_in_button.visible = p == Phase.WAIT
	_ui.drift_button.visible = p == Phase.WAIT and is_float() and not in_boat()
	_ui.speed_button.visible = p == Phase.WAIT
	# Before the first fish only cast and strike: the tackle, the bait and
	# an empty log come in once one is landed (proof sprint, 2026-11-28).
	var newcomer := first_trip()
	_ui.rig_button.visible = p == Phase.READY and not newcomer and challenge.is_empty()
	_ui.log_button.visible = p in [Phase.READY, Phase.RESULT] and not newcomer
	_ui.bait_button.visible = p == Phase.READY and not newcomer
	_ui.stack_ready_keys()
	_update_boat_button()
	_ui.distance_label.visible = p in [Phase.WAIT, Phase.FIGHT]
	_ui.depth_label.visible = p == Phase.WAIT
	_ui.cast_card.visible = p == Phase.WAIT and not newcomer and challenge.is_empty() and not _ui.cast_card.check.is_empty()
	_ui.result_panel.visible = p == Phase.RESULT
	if p != Phase.RESULT:
		_bucket_view.visible = false
		_ui.result_panel.anchor_left = 0.5
		_ui.result_panel.anchor_right = 0.5
	_ui.settings_button.visible = p in [Phase.READY, Phase.WAIT]
	if p != Phase.RESULT:
		_ui.why_panel.visible = false
	if p != Phase.READY and p != Phase.WAIT:
		_ui.settings_panel.visible = false
	if p != Phase.READY:
		_ui.rig_panel.visible = false
		_ui.log_panel.visible = false
	if p != Phase.WAIT:
		_speed_on = false
	if p == Phase.WAIT:
		_ui.reel_pressed = false
	if p == Phase.WAIT or p == Phase.FIGHT:
		_gesture.calibrated = false
	_rope = null
	_update_texts()
	if p == Phase.READY and challenge_over():
		_show_challenge_end()


# ------------------------------------------------------------------ challenge

## Whether a challenge is being fished and its casts are all used.
func challenge_over() -> bool:
	return not challenge.is_empty() and Challenge.casts_left(int(_k["CHALLENGE_CASTS"]), int(_session.trip["casts"])) == 0


## The challenge's end: my score, the rival's if the link had one, and the
## key to send my own link on.
func _show_challenge_end() -> void:
	var mine := Challenge.score(_session.trip)
	challenge.merge(mine, true)
	_ui.main_button.visible = false
	_ui.status_label.visible = false
	_ui.bait_button.visible = false
	_ui.toast_label.visible = false
	_toast_s = 0.0
	_ui.challenge_label.text = tr("DAILY_DONE") if challenge.has("daily") else tr("CHALLENGE_DONE")
	var lines: Array[String] = [tr("CHALLENGE_SCORE") % [mine["score_g"], mine["best_mm"] / 10.0, (_session.trip["catches"] as Array).size()]]
	if _rival.has("score_g"):
		lines.append(tr("CHALLENGE_RIVAL") % [_rival["score_g"], int(_rival["best_mm"]) / 10.0])
		lines.append(tr("CHALLENGE_" + Challenge.verdict(mine, _rival).to_upper()))
	if challenge.has("daily") and save_enabled:
		var date := String(challenge["daily"])
		if SaveGame.record_daily(save, date, mine):
			lines.append(tr("DAILY_NEW_BEST"))
			_store()
		elif not SaveGame.daily_best(save, date).is_empty():
			lines.append(tr("DAILY_BEST") % int(SaveGame.daily_best(save, date)["score_g"]))
	_ui.challenge_detail.text = "\n".join(lines)
	_ui.challenge_panel.visible = true


## Debug menu: ends a challenge now (one made here if none was asked), so
## its end and its link can be seen without ten casts.
func debug_end_challenge() -> void:
	if challenge.is_empty():
		challenge = Challenge.make(spot()["id"], position_id, rig, conditions)
		stop_clock()
	_session.trip["casts"] = int(_k["CHALLENGE_CASTS"])
	if phase == Phase.READY:
		_show_challenge_end()
	_update_texts()


## Sends the challenge with my score: the phone's share sheet, else the
## clipboard; the game itself sends nothing.
func share_challenge() -> void:
	var code := Challenge.encode(challenge, true)
	var text := tr("CHALLENGE_SHARE_TEXT") % [tr(spot()["name_key"]), int(_k["CHALLENGE_CASTS"]), int(challenge["score_g"])]
	if challenge.has("daily"):
		# Like a daily puzzle's result: the date, the place, a fish for each one landed.
		var n := (_session.trip["catches"] as Array).size()
		text = tr("DAILY_SHARE_TEXT") % [String(challenge["daily"]), tr(spot()["name_key"]), "🐟".repeat(mini(n, 10)) if n > 0 else "—", int(challenge["score_g"])]
	var how := ChallengeLink.share(text, code)
	_toast(tr("CHALLENGE_COPIED") if how == "copied" else (tr("CHALLENGE_LINK") % code if how == "none" else ""), 4.0)


# ------------------------------------------------------------------ cast

## Experience for what the player just did; kept for the result panel and
## saved at once. A level up is announced.
func _award(event: Dictionary) -> void:
	var r := Progress.award(save, _k, event)
	for skill: String in r["gained"]:
		_xp["gained"][skill] = int(_xp["gained"].get(skill, 0)) + int(r["gained"][skill])
	for skill: String in r["level_ups"]:
		_xp["level_ups"].append(skill)
		_toast(tr("LEVEL_UP") % [tr("SKILL_%s" % skill.to_upper()), Progress.level(_k, Progress.xp(save, skill))], 3.0)
	_store()


## The skills as one line: name, level and experience.
func skills_text() -> String:
	var parts: Array[String] = []
	for skill: String in Progress.SKILLS:
		parts.append(tr("SKILL_LINE") % [tr("SKILL_%s" % skill.to_upper()), Progress.level(_k, Progress.xp(save, skill)), Progress.xp(save, skill)])
	return " · ".join(parts)


func is_float() -> bool:
	return not _ctx.is_empty() and Presentation.is_float(_ctx["lure"])


## A natural bait on the hook: under a float or on the bottom.
func is_bait() -> bool:
	return not _ctx.is_empty() and Presentation.is_bait(_ctx["lure"])


## The float rig's depth, after the float's limits.
func float_depth() -> float:
	return float(_ctx["lure"]["run_depth_max_m"]) if is_float() else 0.0


## Moves the float stop by step_m (rig panel); the next cast fishes there.
func change_float_depth(step_m: float) -> void:
	if not is_float():
		return
	_session.float_depth_m = Presentation.clamp_depth(Db.record("float", FightSetup.FLOAT_RIG), float_depth() + step_m)
	apply_conditions()


## How many of the lure or bait in hand are left in the bag.
func lure_stock() -> int:
	return _session.stock(_ctx)


func begin_charge() -> void:
	if phase != Phase.READY or challenge_over():
		return
	if lure_stock() <= 0:
		if bait_options().any(func(o: Dictionary) -> bool: return o["rig"] == rig and int(o["stock"]) > 0 and not o.has("locked")):
			open_baiting()   # this one is used up, but the tray holds others
			return
		var key := "NO_LURES"
		if is_bait():
			key = "NO_LIVE_BAIT" if String(_ctx["lure"]["id"]) != FightSetup.FLOAT_BAIT else "NO_BAIT"
		_toast(tr(key), 3.5)
		return
	if _session.needs_baiting(_ctx):
		open_baiting()
		return
	_charge_s = 0.0
	_aim_base = _aim   # the aim taken on the water stays; the thumb swipe adds to it
	_set_phase(Phase.CHARGE)


## Puts a steel leader on, or the rig's own back.
func switch_leader() -> void:
	if not _session.switch_leader():
		_toast(tr("LEADER_NONE"), 2.6)
		return
	apply_conditions()
	_show_leader()
	if _session.has_wire():
		_toast(tr("TACKLE_TIP_WIRE_LEADER"), 3.2)


## The leader's key, in the rig panel and by the bait board.
func _show_leader() -> void:
	var on := _session.has_wire()
	var text := ""
	if _session.own_gear and Gear.takes_wire(_db, rig):
		text = tr("GEAR_LEADER") % tr(_ctx["leader"]["name_key"]) + (" (%d)" % Inventory.count(save, Gear.LEADER) if on else "")
	_ui.leader_key.text = text
	_ui.leader_key.visible = text != ""
	_bait_screen.show_leader(text, on)


func leader_lost_text() -> String:
	return tr("LEADER_LOST") % Inventory.count(save, Gear.LEADER)


## What can go on the hook (Baiting.options), the ones a level still closes marked.
func bait_options() -> Array[Dictionary]:
	var options := Baiting.options(_db, save)
	for o: Dictionary in options:
		var level := Db.opens_at(save, o["rig"], o["item_id"])
		if level > 0:
			o["locked"] = tr("UNLOCK_SHORT") % level
		o["bites"] = _bites_of(o)
	return options


## BiteForecast's level, worked out once for each place, hour and weather.
func _bites_of(o: Dictionary) -> int:
	var now := str(position_id, conditions)
	if _bites.get("", "") != now:
		_bites = {"": now}
	var id := "%s/%s" % [o["rig"], o["item_id"]]
	if not _bites.has(id):
		_bites[id] = BiteForecast.of(_db, _k, o, position_id, conditions)["level"]
	return _bites[id]


## The baiting screen (R20): choose what goes on, then put it on by hand.
func open_baiting() -> void:
	_ui.toast_label.visible = false
	_toast_s = 0.0
	var here: Array = (spot()["species"] as Array).map(func(s: Dictionary) -> String: return s["species_id"])
	_bait_screen.open_choose(bait_options(), rig, _ctx["lure"]["id"], here)


## A bait or lure was picked: switch to its rig (and bait or lure), then the hook.
func _on_bait_chosen(option: Dictionary) -> void:
	if String(option["rig"]) != rig:
		set_rig(String(option["rig"]), position_id)
	if is_bait() and String(option["float_bait"]) != _session.float_bait:
		_session.float_bait = String(option["float_bait"])
		_session.rig_changed()
		apply_conditions()
	if not is_bait() and String(option["item_id"]) != _session.lure_id():
		_session.lures[rig] = String(option["item_id"])
		_session.rig_changed()
		apply_conditions()
	_bait_screen.open_rig(String(option["kind"]), tr("BAIT_TITLE") % tr(option["name_key"]), String(option["item_id"]))
	_show_leader()


func _on_baited(quality: float) -> void:
	if _session.bait_hook(_ctx, quality):
		_toast(tr("BAIT_DONE") % tr(Baiting.rating_key(quality)), 2.5)
	apply_conditions()   # the bait's quality changes how it draws fish


## How far back the rod is drawn while Cast is held: up to the top of the
## first power swing, then held there (the dial keeps swinging; owner 2026-11-21).
static func windup_target(charge_s: float) -> float:
	return minf(charge_s / (POWER_PERIOD_S * 0.5), 1.0)


## The power swing: rises to 1 and falls back, so letting go at the top is the skill.
static func power_at(charge_s: float) -> float:
	var t := fmod(charge_s / POWER_PERIOD_S, 1.0)
	return 1.0 - absf(1.0 - 2.0 * t)


func release_cast() -> void:
	if phase != Phase.CHARGE:
		return
	cast_with_power(maxf(power_at(_charge_s), 0.15), _aim)


## aim: radians from the thumb swipe (CastMotion.aim_from_drag); the skill
## error of CatchModel.cast is added on top.
func cast_with_power(power: float, aim: float = 0.0) -> void:
	_snd("cast_swish", -3.0)
	_cast_motion.release(power)
	_rod.kick(-6.0)
	_cast = _session.cast(_ctx, power)
	if _cast.get("bait_lost", false):
		_toast(tr("BAIT_FLEW_OFF"), 2.5)
	_xp = {"gained": {}, "level_ups": []}
	_award({"type": "cast", "power": power})
	_aim_x = clampf(aim + _rng.randfn(0.0, float(_cast["aim_sigma_rad"])), -0.5, 0.5)
	_paid_m = 0.0
	_flight_s = 0.0
	_flight_total_s = 0.6 + float(_cast["cast_m"]) / 30.0
	_set_phase(Phase.FLIGHT)


func _land_lure() -> void:
	var cast_m: float = _cast["cast_m"]
	_session.beginner = first_trip() and challenge.is_empty()
	_wait = _session.start_wait(_ctx, cast_m, _aim_x)
	_wait_state = _wait.snapshot()
	_ui.cast_card.set_cast(_ctx, save)
	_last_event_count = 0
	_give_line = false
	if is_float() and not in_boat() and not _drift_hint_shown and not first_trip():
		_drift_hint_shown = true
		_toast(tr("FISH_DRIFT_HINT"), 4.0)
	var world := Vector2(_lure_x(cast_m), NEAR_DRAW_M + cast_m)
	_splash(world, 0.4)
	_shoals.scare(world, float(_k["SHOAL_FIELD_LURE_SCARE_M"]))   # on their heads they scatter: better just past them
	_fx.add_ring(world, 0.6, 1.4, 0.6)
	_snd("lure_drop", -4.0)
	_snd("drag_click", -18.0)   # the bail snaps shut
	_set_phase(Phase.WAIT)


func _lure_x(distance_m: float) -> float:
	return -0.3 + tan(_aim_x) * distance_m


## Where the lure is on the water while waiting, a drifted float included.
func _wait_lure_world() -> Vector2:
	var dw := float(_wait_state.get("lure_distance_m", 0.0))
	return Vector2(_lure_x(dw) + float(_wait_state.get("float_drift_m", 0.0)), NEAR_DRAW_M + dw)


# ------------------------------------------------------------------ wait and bite

func strike() -> void:
	if phase == Phase.WAIT:
		_strike_queued = true


## The "Give line" key: the current carries a float while it is on.
func toggle_give_line() -> void:
	if phase == Phase.WAIT and is_float():
		_give_line = not _give_line


func reel_in() -> void:
	if phase == Phase.WAIT:
		_quiet_cast()
		_end_cast_live()
		_set_phase(Phase.READY)


## A cast came back without a fish on: after QUIET_CASTS in a row that met
## none, once a visit, the angler hears that another bait bites better here.
func _quiet_cast() -> bool:
	if _wait.events.any(func(e: Dictionary) -> bool: return e["event"] in ["take", "follow"] and String(e.get("kind", "")) == ""):
		_quiet_casts = 0
	elif _wait.time_s >= float(_k["QUIET_CAST_S"]):
		_quiet_casts += 1
	if _quiet_casts < int(_k["QUIET_CASTS"]) or not challenge.is_empty() or first_trip() or not _bites_better():
		return false
	_quiet_casts = -1000
	_toast(tr("FISH_QUIET_HINT"), 4.5)
	return true


## A cast ended without a fish on: a live bait tires and may be spent.
func _end_cast_live() -> void:
	if _session.live.is_empty():
		return
	var alive := _session.wear_live(float(_wait_state.get("time_s", 0.0)), _bitten)
	_bitten = false
	if not alive:
		_toast(tr("LIVE_BAIT_SPENT"), 3.0)
	apply_conditions()   # the bait's vigor changes how it draws fish


## Debug menu: a committed take by this species; u < 0 draws the size.
func force_bite(species_id: String, u: float = -1.0) -> void:
	forced_u = u
	if phase in [Phase.READY, Phase.CHARGE]:
		cast_with_power(0.7)
		_flight_s = _flight_total_s
		_land_lure()
	if phase == Phase.WAIT:
		_wait.force_take(species_id)


## Debug menu: a fish of this species follows the lure, after a cast if needed.
func force_follow(species_id: String) -> void:
	if phase in [Phase.READY, Phase.CHARGE]:
		if not rig in ["lrf", "spin", "egi"]:
			set_rig("spin", position_id)   # only a lure is followed
		cast_with_power(0.7)
		_flight_s = _flight_total_s
		_land_lure()
	if phase == Phase.WAIT:
		_wait.force_follow(species_id)


## Debug menu: a pull that is not a fish ("weed" or "snag"), after a cast if needed.
func force_foul(kind: String) -> void:
	if phase in [Phase.READY, Phase.CHARGE]:
		cast_with_power(0.7)
		_flight_s = _flight_total_s
		_land_lure()
	if phase == Phase.WAIT:
		_wait.force_foul(kind)


func _step_wait(delta: float) -> void:
	var input := {"strike": _strike_queued, "jig": jig_amount(), "drift": _give_line,
		"reel": FightController.reel_from_pad(_ui.reel_pressed, _ui.reel_y, _ui.reel_pad.size.y)}
	_strike_queued = false
	_wait_state = _wait.advance(delta, input, SPEED_UP if _speed_on else 1.0)
	_reel_idle_s = 0.0 if float(input["reel"]) > 0.0 else _reel_idle_s + delta
	if _ui.cast_card.visible:
		_ui.cast_card.follow(float(_wait_state["depth_m"]), float(_wait_state["water_depth_m"]), float(input["reel"]))
	_work_popper(delta, float(input["reel"]) > 0.0)
	_follow_wake(delta)
	_ui.follow_view.show_follow(_wait.follow, _ctx["lure"]["id"], String(conditions["slot"]), float(input["reel"]), float(_k["FOLLOW_S"]), delta)
	if not _reel_hint_shown and (_toast_s <= 0.0 or _toast_s == INF) and needs_reel_hint(first_trip(), float(_wait_state["depth_m"]), float(_wait_state["water_depth_m"]), _reel_idle_s):
		_reel_hint_shown = true
		_toast(tr("FISH_FIRST_REEL_HINT"), 4.0)
	for i in range(_last_event_count, _wait.events.size()):
		_on_wait_event(_wait.events[i])
	_last_event_count = _wait.events.size()
	if _wait_state["phase"] == WaitSim.PHASE_HOOKED:
		if bool((_wait_state["hooked"] as Dictionary).get("self_hooked", false)):
			_toast(tr("FISH_SELF_HOOKED"), 2.5)   # it hooked itself on the sabiki
		_start_fight(_wait_state["hooked"])
	elif _wait_state["phase"] == WaitSim.PHASE_RETRIEVED:
		if not _quiet_cast() and String(_wait_state.get("fouled", "")) == "":
			_toast(tr("FISH_RETRIEVED"), 2.5)
		_end_cast_live()
		_set_phase(Phase.READY)


## Whether the bag holds something that bites better here now than what is on.
func _bites_better() -> bool:
	var now := 0
	var best := 0
	for o: Dictionary in bait_options():
		if o["rig"] == rig and o["item_id"] == _ctx["lure"]["id"]:
			now = o["bites"]
		elif int(o["stock"]) > 0 and not o.has("locked"):
			best = maxi(best, o["bites"])
	return best > now


## A popper that is wound in spits water at every pull.
func _work_popper(delta: float, moving: bool) -> void:
	_pop_clock -= delta
	if moving and _pop_clock <= 0.0 and _ctx["lure"]["id"] == "spin_popper":
		_pop_clock = 0.9
		var at := _wait_lure_world()
		_splash(at, 0.16)
		_fx.add_ring(at, 0.25, 0.7, 0.6)
		_snd("lure_drop", -16.0)


## A newcomer who never turns the reel lets the lure sink to the bottom,
## below where most fish feed (seen 2026-12-11: a sabiki at 17 m of 19 m for
## three minutes without a take). On the first trip, once the lure is in the
## lower REEL_HINT_DEPTH share of the water and the reel has been still for
## REEL_HINT_IDLE_S, say to turn it.
const REEL_HINT_DEPTH := 0.75
const REEL_HINT_IDLE_S := 8.0
static func needs_reel_hint(newcomer: bool, depth_m: float, water_depth_m: float, idle_s: float) -> bool:
	return newcomer and water_depth_m > 0.0 and depth_m >= REEL_HINT_DEPTH * water_depth_m and idle_s >= REEL_HINT_IDLE_S


## How hard the lure is being worked: phone twitches, or taps on the water
## for players without motion sensors.
func jig_amount() -> float:
	return maxf(float(_motion_state.get("jig", 0.0)), _tap_jig)


## Where a fish swimming after the lure is (WaitSim.follow), head first: a
## chaser closes in, weaving; a stalker hangs back and sways.
func _follower_spine() -> PackedVector2Array:
	var f: Dictionary = _wait.follow
	var lure := _wait_lure_world()
	var t := float(f["elapsed_s"])
	var chases := String(f["want"]) == "faster"
	var gap := lerpf(6.0, 1.2, t / float(_k["FOLLOW_S"])) if chases else 2.4 + 0.3 * sin(t * 2.2)
	var weave := (0.5 * sin(t * 7.0)) if chases else 0.25 * sin(t * 1.6)
	var length := float(Db.record("species", f["species_id"])["length_max_cm"]) * 0.006 * FISH_DRAW_SCALE * Splash3D.scale_at(lure.length())
	var out := PackedVector2Array()
	for i in 8:
		var s := float(i) / 7.0
		out.append(lure + Vector2(weave + 0.16 * length * s * sin(t * (11.0 if chases else 5.0) - s * 4.0), gap + s * length))
	return out


## Its wake: rings that run up behind the lure, quick for a chaser.
func _follow_wake(delta: float) -> void:
	_follow_ring_s -= delta
	if _wait.follow.is_empty() or _follow_ring_s > 0.0:
		return
	var chases := String(_wait.follow["want"]) == "faster"
	_follow_ring_s = 0.22 if chases else 0.7
	var at := _follower_spine()[0]
	_fx.add_ring(at, 0.2, 1.1 if chases else 0.7, 0.7 if chases else 0.4)
	if chases:
		_splash(at, 0.22)


## A fish comes after the lure. The first FOLLOW_TELLS times this visit says
## what each kind wants; later the player reads it from the wake.
const FOLLOW_TELLS := 2
func _on_follow(want: String) -> void:
	_look = NAN
	_last_contact_s = _time
	_speed_on = false
	_follow_ring_s = 0.0
	var told := int(_follow_told.get(want, 0))
	_follow_told[want] = told + 1
	_follow_says = tr("FOLLOW_" + want.to_upper()) if told < FOLLOW_TELLS else tr("FOLLOW_SEEN")
	Input.vibrate_handheld(30)
	_play("nibble")


func _on_follow_gone(want: String, why: String) -> void:
	if why == "struck":
		return   # the empty strike says it
	var lesson := "FOLLOW_LOST_CHASER" if want == "faster" else "FOLLOW_LOST_STALKER"
	_toast(tr(lesson) if why == "wrong" else tr("FOLLOW_GONE"), 3.0 if why == "wrong" else 1.6)


func _on_wait_event(e: Dictionary) -> void:
	var world := Vector2(_lure_x(float(e["lure_distance_m"])) + float(e.get("float_drift_m", 0.0)), NEAR_DRAW_M + float(e["lure_distance_m"]))
	match e["event"]:
		"nibble":
			_look = NAN   # back to the water
			_last_contact_s = _time
			_float_vel += 90.0
			_tip_vel -= 6.0
			_rod.kick(1.5)
			_fx.add_ring(world, 0.35, 0.8, 0.35)
			_play("nibble")
			if e.get("mouth", false) and is_bait() and not _mouth_told:
				_mouth_told = true
				_toast(tr("FISH_SMALL_MOUTH"), 3.0)
		"take":
			_look = NAN
			_last_contact_s = _time
			_tip_vel -= 22.0
			_rod.kick(6.0)
			_fx.add_ring(world, 0.7, 1.2, 0.9)
			if _ctx["lure"]["id"] == "spin_popper":   # taken on top: the water opens
				_fx.add_ring(world, 0.4, 2.2, 1.0)
				_splash(world, 1.1)
				_snd("splash", -4.0)
			else:
				_splash(world, 0.35)
			feel.jolt(0.35)
			_play("take")
			Input.vibrate_handheld(60)
			_speed_on = false
			if first_trip() and not _take_hint_shown:
				_take_hint_shown = true
				_toast(tr("FISH_FIRST_TAKE_HINT"), 2.5)   # a newcomer does not know the red key yet
		"follow":
			_on_follow(e["want"])
		"follow_gone":
			_on_follow_gone(e["want"], e["why"])
		"take_missed":
			if String(e.get("kind", "")) != "":
				_toast(tr("FISH_TAKE_MISSED"), 1.8)   # it was not a fish; nothing is lost
				return
			_bitten = true
			if _session.bait_mouthed():
				_toast(tr("BAIT_STOLEN"), 2.2)
				return
			_toast(tr("FISH_FIRST_MISS_HINT") if first_trip() else tr("FISH_TAKE_MISSED"), 3.5 if first_trip() else 1.8)
		"hook_failed":
			_bitten = true
			if _session.lure_torn(_ctx) and Economy.lose_lure(save, _ctx["lure"]["id"]):
				_session.rigged = ""   # put a new one on by hand
				_store()
				_toast(tr("LURE_TORN"), 2.6)
				return
			var why := "FISH_HOOK_FAILED"
			if float(e["timing_quality"]) < 0.5:
				why = "FISH_HOOK_EARLY" if e["early"] else "FISH_HOOK_LATE"
			_toast(tr(why), 1.8)
		"weed":
			_toast(tr("FOUL_WEED"), 2.8)
		"snag_freed":
			_rod.kick(-3.0)
			_toast(tr("FOUL_SNAG_FREED"), 2.2)
		"snag_break":
			_session.lose_to_snag(_ctx)
			var lost_leader := _session.lose_leader()
			if (not Presentation.is_bait(_ctx["lure"]) and Economy.lose_lure(save, _ctx["lure"]["id"])) or lost_leader:
				_store()
			_play("line_break")
			_toast(tr("FOUL_SNAG_BREAK") + (" " + leader_lost_text() if lost_leader else ""), 3.0)
			if lost_leader:
				apply_conditions()   # it may have been the last one
		"legend_sign":
			_show_sign(world + Vector2(float(e["beside_m"]), float(e["beyond_m"])), bool(e["shy"]))
		"legend_gone":
			_bitten = true
			Legends.lost(save, e["id"], _session.date)
			_store()
			_toast(tr("LEGEND_SPOOKED"), 3.5)
		"strike_empty":
			_tip_vel += 10.0
			_fx.add_ring(world, 0.3, 1.4, 0.6)   # the lure jerks: this is what frightens them
			if not _wait.beginner:
				_toast(tr("FISH_STRIKE_EMPTY"), 2.0)


## The big fish turns over near the lure: a boil no other fish makes. The
## first one is put in words; with the wrong rig so is the second.
func _show_sign(at: Vector2, shy: bool) -> void:
	_signs_seen += 1
	_fx.add_ring(at, 0.9, 2.8, 1.0)
	_fx.add_ring(at, 0.4, 1.7, 0.9)
	_splash(at, 0.6)
	_snd("splash", -7.0)
	if _signs_seen == 1:
		_toast(tr("LEGEND_SIGN"), 3.5)
	elif _signs_seen == 2 and shy:
		_toast(tr("LEGEND_SHY"), 4.0)


## Debug menu: the big fish of this place takes now, whatever the day, the
## place, the hour and the rig.
func force_legend() -> void:
	if phase in [Phase.READY, Phase.CHARGE]:
		cast_with_power(0.7)
		_flight_s = _flight_total_s
		_land_lure()
	var l := Legends.of_spot(Db.legends(), String(spot()["id"]))
	if phase == Phase.WAIT and not l.is_empty():
		_wait.force_legend(l)


# ------------------------------------------------------------------ fight

func _start_fight(hooked: Dictionary) -> void:
	# The hook goes home: felt in the hand, seen in the rod.
	Input.vibrate_handheld(45)
	_rod.kick(7.0)
	_buzz_clock = 0.0
	_toast_s = 0.0   # the call to strike is over
	_begin_moment("strike")
	feel.jolt(1.0)
	if not bool(hooked.get("self_hooked", false)):
		word = tr(FightFeel.strike_word(float(hooked["timing_quality"]), _k))
		word_t = 0.0
		_snd("cast_swish", -8.0)
	_award({"type": "hooked", "timing": float(hooked["timing_quality"])})
	_hook_drift_m = float(hooked.get("float_drift_m", 0.0))
	_hook_distance_m = float(hooked.get("distance_m", 0.0))
	_fight_ctx = _session.fight_context(hooked, forced_u)
	_session.lose_live()   # the fish that took it has the bait
	_bitten = false
	forced_u = -1.0
	_ui.drag_ratio = clampf(float(_fight_ctx["play"]["drag_kg"]) / float(_fight_ctx["reel"]["drag_max_kg"]), 0.0, 1.0)
	_controller = _session.start_fight(_fight_ctx)
	_hud = _controller.hud()
	var long := float(_fight_ctx["play"]["fish_length_cm"]) / 100.0
	_fish = FishBody.new(long, _fish_world())
	_pulse = LinePulse.new(long)
	_flap = FishFlap.new(long, CatchModel.n(float(_fight_ctx["species"]["surface_thrash"])), _session.seed_counter)
	if _water:
		_water.fish_world.set_species(String(_fight_ctx["species"]["id"]))
	_fx = SplashFx.new(_session.seed_counter)
	_last_state = ""
	_ui.reel_pressed = false
	_ui.pull_pressed = false
	_ui.steer = 0.0
	_was_jumping = false
	_was_loose = false
	_was_flat = false
	_was_landing = false
	_was_diving = false
	_shake_t = 0.0
	_unhooked = false
	_snd("splash", -6.0)
	if _fight_ctx.has("legend"):
		word = ""   # the name says it all
		_ui.show_name(tr(_fight_ctx["legend"]["name_key"]), tr(_fight_ctx["species"]["name_key"]))
		Input.vibrate_handheld(260)
	_set_phase(Phase.FIGHT)


func current_input() -> Dictionary:
	return {
		"reel": FightController.reel_from_pad(_ui.reel_pressed, _ui.reel_y, _ui.reel_pad.size.y),
		"rod": maxf(FightController.rod_from_button(_ui.pull_pressed), float(_motion_state.get("pull", 0.0))),
		"drag_kg": FightController.drag_from_slider(_ui.drag_ratio, _controller.drag_max_kg),
		"steer": _ui.steer if _ui.pull_pressed else 0.0,
	}


## For tests and the debug menu: hold or release the two thumbs.
func set_fight_input(reel_pressed: bool, reel_y: float, pull_pressed: bool, drag_ratio: float) -> void:
	_ui.reel_pressed = reel_pressed
	_ui.reel_y = reel_y
	_ui.pull_pressed = pull_pressed
	_ui.drag_ratio = drag_ratio


func _step_fight(delta: float) -> void:
	_hud = _controller.advance(delta, current_input())
	_line_rate = float(_hud["line_rate_m_s"])
	_first_reel_s += delta if _ui.reel_pressed else 0.0
	# The line near its limit is felt in the hand: faster, longer pulses.
	var buzz := FightFeel.step(_buzz_clock, float(_hud["tension_ratio"]), delta, _k)
	_buzz_clock = float(buzz["clock"])
	if int(buzz["ms"]) > 0:
		Input.vibrate_handheld(int(buzz["ms"]))
	_fight_effects(delta)
	if _hud["outcome"] != "":
		_finish_fight()


func _finish_fight() -> void:
	if _sound:
		_sound.set_line_out(0.0)
		_sound.set_tension(0.0, 0.0)
	var outcome: String = _hud["outcome"]
	if outcome != FightSim.OUTCOME_LANDED:
		_shoals.scare(_fish_world(), float(_k["SHOAL_FIELD_LOST_SCARE_M"]))   # a fish that gets away takes fright with it
	var sp: Dictionary = _fight_ctx["species"]
	_result = {"outcome": outcome, "species_id": sp["id"], "length_cm": float(_fight_ctx["play"]["fish_length_cm"]), "weight_kg": _controller.sim.weight_kg}
	# What the catch adds to the angler's level (AnglerLevel): the fish count
	# itself only enters the save when the trip ends, so it is added here.
	var parts_before := AnglerLevel.parts(save, Db.goals(), _k)
	var best_before := float((save["log"] as Dictionary).get(sp["id"], {}).get("best_length_cm", 0.0))
	var dives := 0
	for e: Dictionary in _controller.sim.events:
		if e["event"] == "dive":
			dives += 1
	var extra := _session.record_outcome(outcome, _fight_ctx, _controller.sim.weight_kg, dives, Game.now_utc())
	_result["extra"] = extra
	for x: Dictionary in extra:
		SaveGame.record_catch(save, x["species_id"], x["length_cm"], x["weight_kg"], Time.get_date_string_from_system())
	if _fight_ctx.has("legend"):
		_result["legend"] = _fight_ctx["legend"]
		if outcome == FightSim.OUTCOME_LANDED:
			Legends.land(save, _result["legend"], _controller.sim.weight_kg, Time.get_date_string_from_system())
		else:
			Legends.lost(save, _result["legend"]["id"], Time.get_date_string_from_system())
		_store()
	# A broken line or a bitten-through leader takes the lure with it, now, so
	# closing the tab does not bring it back.
	# A bait was used on the cast already; a lure goes with the line.
	_result["lure_lost"] = outcome in [FightSim.OUTCOME_LINE_BREAK, FightSim.OUTCOME_LEADER_CUT] and not Presentation.is_bait(_fight_ctx["lure"]) and Economy.lose_lure(save, _fight_ctx["lure"]["id"])
	_result["leader_lost"] = outcome == FightSim.OUTCOME_LINE_BREAK and _session.lose_leader()
	if _result["lure_lost"] or _result["leader_lost"]:
		_store()
	if _result["leader_lost"]:
		apply_conditions()   # it may have been the last one
	if outcome == FightSim.OUTCOME_LANDED:
		_award({"type": "landed", "peak_ratio": _controller.max_tension_kg / maxf(_controller.sim.b_eff, 0.001)})
		_result.merge(SaveGame.record_catch(save, sp["id"], _result["length_cm"], _result["weight_kg"], Time.get_date_string_from_system()))
		_result["medal"] = Album.raised(sp, best_before, float(save["log"][sp["id"]]["best_length_cm"]), _k)
		_result["level_xp"] = AnglerLevel.total(AnglerLevel.gained(parts_before, AnglerLevel.parts(save, Db.goals(), _k))) + int(_k["LEVEL_XP_FISH"]) * (1 + extra.size())
		_store()
		_play("landed")
		if _result.has("legend"):
			pass   # the result says it
		elif Almanac.is_rare(_k, sp):
			_toast(tr("FISH_RARE_CATCH") % tr(sp["name_key"]), 3.0)
		elif String(_result["medal"]) in ["silver", "gold"]:
			_toast(tr("ALBUM_MEDAL_TOAST") % [tr("ALBUM_MEDAL_%s" % String(_result["medal"]).to_upper()), tr(sp["name_key"])], 3.0)
		# The catch: a firm buzz and a moment of slow motion.
		Input.vibrate_handheld(90)
		_begin_moment("land")
		if not _landing_view.visible:
			_open_landing()   # the debug menu lands a fish that is still in the water
			_landing_view.lift = 1.0
		_landing_view.finish("over")
		_set_phase(Phase.LIFT)
		return
	if outcome in [FightSim.OUTCOME_LINE_BREAK, FightSim.OUTCOME_LEADER_CUT]:
		feel.jolt(0.8)
		# Felt as well as read: the crack, the rod springing back, a buzz.
		_play("line_break")
		_rod.kick(-9.0)
		Input.vibrate_handheld(150)
	_landing_view.finish("fall")   # lost on the wall: it falls back
	if outcome == FightSim.OUTCOME_LOST_AT_EDGE:
		# It drops back into the water.
		_snd("splash", -2.0)
	_show_result()
	_set_phase(Phase.RESULT)


## The fish out of the water hangs from the line: a damped pendulum (pillar
## 3: oscillation) kicked by the fish's own flapping.
func _step_lift(delta: float) -> void:
	_swing_v += (-12.0 * sin(_swing) - 1.6 * _swing_v) * delta
	_swing += _swing_v * delta
	# Every flip of the fish throws it about, knocks the rod and the hand.
	for how: float in _landing_view.flap.take_hits() if _landing_view.visible else []:
		_swing_v += 1.5 * how * signf(_landing_view.flap.front)
		_landing_view.burst_t = 0.0
		_rod.kick(5.0 * how)
		Input.vibrate_handheld(int(12.0 + 22.0 * how))
		if _landing_view.beach or (_hud and float(_hud["lift"]) > 0.2):
			_slap(-16.0 + 8.0 * how)   # on the sand, or against the wall
		else:
			_splash(Vector2(_water.shot.ring.x, -_water.shot.ring.y), 0.12 + 0.3 * how)
			_snd("splash", -14.0 + 6.0 * how)
	if _landing_view.visible:
		_landing_view.swing = _swing
		if _landing_now():
			_landing_view.lift = float(_hud["lift"])
			_landing_view.kicking = bool(_hud["kicking"])
			_landing_view.tension_share = float(_hud["tension_ratio"])
	# The result waits for the swing over the rail, and a landed fish is
	# unhooked first (2026-12-19).
	if phase == Phase.LIFT and _landing_view.is_done():
		if _result.get("outcome", "") == FightSim.OUTCOME_LANDED and not _unhooked:
			if not _unhook_view.visible:
				_open_unhook()
			_unhook_view.advance(delta)
			return
		_show_result()
		_set_phase(Phase.RESULT)


func _open_landing() -> void:
	_toast_s = 0.0   # a tip of the fight has nothing to say here
	_swing = 0.5
	_swing_v = 0.0
	_landing_view.open(String(_fight_ctx["species"]["id"]), float(_fight_ctx["play"]["fish_length_cm"]), FightSim.lift_height(_k, _fight_ctx["position"]), String(_fight_ctx["position"].get("stage", "bridge")),
			CatchModel.n(float(_fight_ctx["species"]["surface_thrash"])))
	_landing_view.net = bool(_fight_ctx["play"].get("net", false))
	_ui.name_card.visible = false
	if _landing_view.net:
		_toast(tr("LEGEND_NET"), 3.0)


func _open_unhook() -> void:
	var sp: Dictionary = _fight_ctx["species"]
	_unhook = _session.start_unhook(_fight_ctx)
	_unhook_view.open(_unhook, sp, float(_fight_ctx["play"]["fish_length_cm"]), tr("FISH_CATCH_SHORT") % [tr(sp["name_key"]), float(_fight_ctx["play"]["fish_length_cm"])])


func _on_unhooked() -> void:
	if phase == Phase.LIFT:
		_result["unhook"] = _unhook.result()
		_session.note_unhook(_result["unhook"])
		_store()
	_unhooked = true


## Debug menu: the fish on the line is landed now; the fight ends on its next
## step as if it had been reeled in.
func debug_land() -> void:
	if phase == Phase.FIGHT and _controller != null and not _controller.sim.is_over():
		_controller.sim.outcome = FightSim.OUTCOME_LANDED


## Debug menu: the fish on the line jumps.
func debug_jump() -> void:
	if phase == Phase.FIGHT and _controller != null and not _controller.sim.is_over():
		_controller.sim.jumping = true
		_controller.sim.jump_left_s = float(_k["JUMP_S"])


## Debug menu: the fish on the line, fresh, runs for five seconds hard enough
## to pull the rod flat and not hard enough to make the drag slip.
func debug_run() -> void:
	if phase == Phase.FIGHT and _controller != null and not _controller.sim.is_over():
		var sim := _controller.sim
		var strong := 0.9 * minf(sim.angler_pull_max, float(current_input()["drag_kg"]))
		sim.e0 *= strong / sim.f_max   # the breath that goes with the strength
		sim.f_max = strong
		sim.energy = sim.e0
		sim.fish_state = FightSim.FishState.RUN
		sim.state_left_s = 5.0
		sim.diving = false


## Debug menu: the unhooking screen for a species without landing one; the
## hook's place goes lip, mouth, deep on each press. Nothing is saved.
func debug_unhook(species_id: String) -> void:
	if phase != Phase.READY:
		return
	var sites: Array[String] = ["lip", "mouth", "deep"]
	_debug_site = (_debug_site + 1) % sites.size()
	var sp := _species_by_id(species_id)
	var cm := 0.5 * (float(sp["length_min_cm"]) + float(sp["length_max_cm"]))
	_unhook = Unhook.new(_k, sp, sites[_debug_site], _rng.randi())
	_unhook_view.open(_unhook, sp, cm, tr("FISH_CATCH_SHORT") % [tr(sp["name_key"]), cm])


## The fight's landing: the fish hangs on the line and the player reels it up.
func _landing_now() -> bool:
	return phase == Phase.FIGHT and not _hud.is_empty() and bool(_hud["in_landing"])


## The camera's close shots: to the fish while it is lifted out and unhooked,
## back to the angler's eye after.
func _step_shot(delta: float) -> void:
	if _photo != null:
		_photo_view.step(delta)
		return
	var shot := _water.shot
	if _unhook_view.is_open():
		shot.pose_unhook(_unhook_view, delta)
	elif _landing_view.visible:
		shot.pose_landing(_landing_view)
	elif shot.shot != CloseShot.NONE:
		shot.release()
	shot.step(delta)


## The camera comes down to the water from above (Arrival), with nothing but
## the place in view; a tap goes straight to the end. Not for a player whose
## device asks for less motion.
func arrive() -> void:
	if get_window():
		_governor = QualityGovernor.new(Vector2(get_window().size))
		_apply_quality()
	if _water == null or feel.calm:
		return
	_view_yaw = _ready_yaw()
	_water.set_view_yaw(_view_yaw)
	_arrival = Arrival.new(_water)
	_water.add_to_scene(_arrival)
	_ui.visible = false
	_overlay.marks.visible = false


func arriving() -> bool:
	return _arrival != null


func _step_arrival(delta: float) -> void:
	if _arrival == null or not _arrival.step(minf(delta, 0.1)):   # a load's long frame does not eat the way down
		return
	_arrival.queue_free()
	_arrival = null
	_ui.visible = true
	_ui.modulate.a = 0.0
	_overlay.marks.visible = true
	create_tween().tween_property(_ui, "modulate:a", 1.0, 0.35)


## Fish and water effects in the 3D scene this frame (roadmap R6): a fish
## under the water is a shadow in the sea shader, one in the air (a jump) is
## a lit mesh, and the rings and boils are drawn by the sea itself. A fish on
## the line and in the hand is the close shot's (_step_shot).
func _update_scene_effects() -> void:
	var size := _overlay.size
	if size.x < 2.0 or _water == null:
		return
	_water.fish_world.hide_fish()
	var shadow := PackedVector2Array()
	var shadow_strength := 0.0
	var shadow_radius := 0.1
	var extra: Array[Vector4] = []
	if _water.shot.is_on():
		if _water.shot.ring.w > 0.0:
			extra.append(_water.shot.ring)
	elif phase == Phase.FIGHT and not _hud.is_empty() and _fish != null:
		var outcome: String = _hud["outcome"]
		var line_gone := outcome == FightSim.OUTCOME_LINE_BREAK or outcome == FightSim.OUTCOME_LEADER_CUT
		if not line_gone:
			var spine := _fish_spine()
			if bool(_hud["jumping"]):
				_show_jumping_fish()
			elif _surfaced():
				_show_surfaced_fish()
			elif _hud["fish_visible"]:
				shadow = spine
				shadow_strength = 0.5 + 0.4 * float(_env.get("visibility", 0.5))
				shadow_radius = 0.16 * _fish.length_m * FISH_DRAW_SCALE
			var at := _fish_world()
			extra.append(Vector4(at.x, -at.y, 0.2 + 0.04 * sin(_time * 3.1), 0.25))
	elif phase == Phase.WAIT and _has_line:
		var lw := _wait_lure_world()
		extra.append(Vector4(lw.x, -lw.y, 0.2 + 0.04 * sin(_time * 3.1), 0.35))
		if not (_wait_state.get("follow", {}) as Dictionary).is_empty() and not _wait.follow.is_empty():
			shadow = _follower_spine()
			shadow_strength = 0.75
			shadow_radius = 0.16 * shadow[0].distance_to(shadow[-1])
	_water.set_fish_shadow(shadow, shadow_radius, shadow_strength)
	_water.set_rings(_fx.rings, extra)
	if GullFlock.flies_at(String(conditions.get("slot", "day"))):
		_gulls.pose(_water.gulls_mm.multimesh)
	else:
		_water.gulls_mm.multimesh.instance_count = 0


## The fish's spine on the water, head first, scaled up for readability.
func _fish_spine() -> PackedVector2Array:
	var out := PackedVector2Array()
	for w: Vector2 in _fish.spine():
		out.append(_fish.head + (w - _fish.head) * FISH_DRAW_SCALE)
	return out


## A jump: the fish clears the water side on, nose up as it leaves and down as
## it falls back, rolling a little and bending from side to side to throw the
## hook. The line holds its mouth, so the body swings from there.
func _show_jumping_fish() -> void:
	var length := _jump_length()
	var left := clampf(1.0 - float(_hud["jump_left_s"]) / float(_k["JUMP_S"]), 0.0, 1.0)
	var pitch := cos(PI * left) * 1.05
	var side := -1.0 if _fish.heading.x < 0.0 else 1.0
	var ahead := Vector3(side * cos(pitch), sin(pitch), 0.0)
	var up := ahead.cross(Vector3(0.0, 0.0, -side)).rotated(ahead, 0.5 * sin(left * 5.0))
	var at := _fish_world()
	_water.fish_world.show_along(_flap.spine(Vector3(at.x, _jump_height(), -at.y), -ahead, up, length), _flap.back(-ahead, up), length, 0.35)


## A jumping fish is drawn larger the farther out it is, like the splash it
## makes (Splash3D.scale_at), so that a jump at 30 m can be read on a phone.
func _jump_length() -> float:
	return _fish.length_m * FISH_DRAW_SCALE * Splash3D.scale_at(_fish_world().length())


func _begin_moment(moment: String) -> void:
	_moment = moment
	_moment_t = 0.0


## Water thrown up at a place on the sea, with its rings.
func _splash(world: Vector2, strength: float) -> void:
	_water.splash.burst(Vector3(world.x, 0.0, -world.y), strength)
	_fx.surface(world, strength)


## How near the line is to its limit, 0..1, from where the phone starts to buzz.
func danger() -> float:
	if phase != Phase.FIGHT or _hud.is_empty() or _hud["outcome"] != "":
		return 0.0
	var from := float(_k["FEEL_BUZZ_FROM"])
	return clampf((float(_hud["tension_ratio"]) - from) / (1.0 - from), 0.0, 1.0)


## Where the picture leans this frame: to the flying lure, to a take, to the
## fish, close in on a jump. Nowhere while the camera is at the fish.
func _step_feel(dt: float) -> void:
	var size := _overlay.size
	if size.x < 2.0:
		return
	var zoom := 1.0
	var at := size * 0.5
	if not _water.shot.is_on():
		match phase:
			Phase.CHARGE:
				zoom = 1.0 + 0.05 * power_at(_charge_s)
			Phase.FLIGHT:
				zoom = 1.10
				at = at.lerp(_end_pos, 0.6)
			Phase.WAIT:
				if _wait_state.get("phase", "") == WaitSim.PHASE_TAKE:
					zoom = 1.16
					at = _end_pos
			Phase.FIGHT:
				at = WaterView.project(_fish_world(), _jump_height(), size)
				zoom = 1.08 + 0.06 * danger()
				if _hud["jumping"]:   # until the fish is JUMP_VIEW_SHARE of the picture's width
					var wide := (_fish_world().y * WaterView.FOV) * size.x / size.y
					zoom = clampf(JUMP_VIEW_SHARE * wide / _jump_length(), 1.5, 3.0)
				feel.shake(0.6 * danger())
	feel.step(dt, zoom, at / size)
	_water.set_crop(feel.zoom, feel.looked_at())


func _fight_effects(delta: float) -> void:
	var pos := _fish_world()
	var state: String = _hud["fish_state"]
	if _fish:
		_fish.step(delta, pos, "landing" if _hud["in_landing"] else ("thrash" if _hud["shaking"] else state))
	var jumping: bool = _hud["jumping"]
	# The fish's beats on the line: in the rod, the arms and the phone.
	_pulse.step(delta, state, float(_k["SHAKE_HZ"]) if _hud["shaking"] else 0.0)
	if _sound:
		var load := 1.0 if _hud["in_landing"] else _pulse.load
		_sound.set_line_out(_line_rate * load)
		_sound.set_tension(float(_hud["tension_ratio"]) * load, float(_hud["rod_load"]) * load)
	if _pulse.beat > 0.0 and float(_hud["rod_load"]) > 0.15 and not _hud["in_landing"]:
		var hard := clampf(_pulse.beat * 2.2 * float(_hud["rod_load"]), 0.0, 1.0)
		_rod.kick(6.0 * hard)
		Input.vibrate_handheld(int(8.0 + 30.0 * hard))
	# Loose line drawn tight again comes up with a knock.
	if float(_hud["loose_m"]) > LOOSE_SAY_M:
		_was_loose = true
	elif _was_loose and float(_hud["loose_m"]) <= 0.0:
		_was_loose = false
		_rod.kick(6.0)
		_snd("rod_creak", -10.0)
		Input.vibrate_handheld(35)
	# A run has pulled the rod flat: a hard stop in the hands.
	var flat := float(_hud["flat_s"]) > 0.0
	if flat and not _was_flat:
		_toast_s = 0.0   # one thing to do at a time
		_rod.kick(7.0)
		feel.jolt(0.35)
		_snd("rod_creak", -4.0)
		Input.vibrate_handheld(45)
	_was_flat = flat
	# At the surface it beats the water with its tail.
	_flap.step(delta, state == "thrash" or jumping or _hud["shaking"])
	for how: float in _flap.take_hits():
		if _surfaced() and not jumping:
			_splash(pos + Vector2(0.9 if pos.x < 0.0 else -0.9, -0.2) * 1.3 * _jump_length(), 0.15 + 0.45 * how)
			_snd("splash_heavy" if how > 0.6 else "splash", -14.0 + 6.0 * how)
	# A jump: the fish leaves the water; the player should ease the rod.
	if jumping != _was_jumping:
		_splash(pos, 0.9 if jumping else 1.2)   # it falls back harder than it leaves
		_fx.add_ring(pos, 0.6, 2.0, 0.8)
		feel.jolt(0.5)
		_snd("splash_heavy", -3.0)
		if jumping:
			Input.vibrate_handheld(40)
			_rod.kick(5.0)
			_begin_moment("jump")
		_was_jumping = jumping
	# A dive (owner 2026-12-19: each species reacts its own way): the rod
	# slams over and the drag gives line as the fish bores for the rocks.
	var diving: bool = _hud["diving"]
	if diving and not _was_diving:
		_rod.kick(6.0)
		feel.jolt(0.4)
		_snd("drag_click", -2.0)
		Input.vibrate_handheld(70)
	_was_diving = diving
	# A head shake: the rod tip knocks with every shake of the head.
	if _hud["shaking"]:
		_shake_t -= delta
		if _shake_t <= 0.0:
			_shake_t = 1.0 / float(_k["SHAKE_HZ"])
			_rod.kick(2.5)
			Input.vibrate_handheld(20)
			if _hud["fish_visible"]:
				_fx.add_ring(pos, 0.3, 1.0, 0.5)
	else:
		_shake_t = 0.0
	# The landing begins: the fish comes out of the water on the line.
	if _hud["in_landing"] and not _was_landing:
		_was_landing = true
		_snd("splash", -3.0)
		_open_landing()
		_ui.distance_label.visible = false   # the wall's ruler gives the height now
	if _hud["in_landing"]:
		_step_lift(delta)
		return
	if state == "run" and not _steer_hint_shown and float(_hud["time_s"]) > 1.0 and standing_hint() == "":   # the reel first
		_steer_hint_shown = true
		_toast(tr("FIGHT_STEER_HINT"), 4.0)
	if state != _last_state:
		if state == "run":
			_fx.add_ring(pos, 0.5, 1.6, 0.5)
			_rod.kick(4.0)
			# It tears away: the picture goes with it for a moment.
			feel.tug((_end_pos / _overlay.size - feel.centre) * 2.5 * clampf(float(_hud["rod_load"]), 0.2, 1.0))
		_last_state = state
	# Running, the line cuts the water.
	_splash_clock -= delta
	if _splash_clock <= 0.0 and state == "run" and _line_rate > 0.2:
		_splash_clock = 0.3
		_splash(pos, 0.12)


const SURFACED_M := 14.0      ## nearer than this, a fish at the surface is drawn as itself and not as a shadow


## The fish shows itself: it thrashes near the shore, or is spent and comes up
## on its side.
func _surfaced() -> bool:
	return not _hud["in_landing"] and float(_hud["distance_m"]) < SURFACED_M and not _hud["diving"] and (_hud["fish_state"] == "thrash" or _hud["shaking"] or (_hud["spent"] and _hud["fish_state"] == "rest"))


## At the surface the line holds its mouth up and towards the angler; the body
## beats half out of the water, rolling, or lies on its side when it is spent.
func _show_surfaced_fish() -> void:
	var length := 1.3 * _jump_length()
	var at := _fish_world()
	var out := Vector3(at.x, 0.0, -at.y).normalized()
	var wild: bool = _hud["fish_state"] == "thrash" or _hud["shaking"]
	var along := (out.rotated(Vector3.UP, _flap.turn * 0.6) + Vector3(0.9 if at.x < 0.0 else -0.9, -0.15 if wild else -0.03, 0.0)).normalized()
	var up := Vector3.UP.rotated(along, 0.9 * sin(_time * 5.3) if wild else 1.25)
	var high := _water.wave_m() * (1.0 if wild else 0.7)
	var mouth := Vector3(at.x, high + length * (0.10 + 0.12 * absf(_flap.front) if wild else 0.05), -at.y)
	_water.fish_world.show_along(_flap.spine(mouth, along, up, length), _flap.back(along, up), length, 0.2)


## Where the fish is on the water: out along the line by the simulation's
## distance (plus the drawing offset), drifting sideways with its state.
func _fish_world() -> Vector2:
	var d := float(_hud.get("distance_m", 0.0))
	var side := float(_hud.get("side_m", 0.0)) + sin(_time * 0.7) * 0.04 * d
	side += _hook_drift_m * clampf(d / maxf(_hook_distance_m, 0.1), 0.0, 1.0)   # struck on a drifted float
	return Vector2(_lure_x(d) + side, NEAR_DRAW_M + d)


## Height of the fish above the water during a jump, in metres.
func _jump_height() -> float:
	if _hud.is_empty() or not _hud["jumping"]:
		return 0.0
	var total := float(_k["JUMP_S"])
	return 0.9 * sin(PI * clampf(1.0 - float(_hud["jump_left_s"]) / total, 0.0, 1.0))


# ------------------------------------------------------------------ physics of the view

## Phone motion (owner request 2026-11-14): a flick back strikes in the wait,
## tilting back pulls the rod in the fight, small twitches work the lure.
func _update_motion(delta: float) -> void:
	_motion_state = {}
	if _motion == null or not _motion.available:
		return
	_motion_state = _gesture.add_sample(delta, _motion.pitch_rate, _motion.pitch)
	if _motion_state["strike"]:
		_strike_flash = 0.6
	if phase == Phase.WAIT and _motion_state["strike"]:
		# A flick strikes when a fish is on or just touched the lure; with
		# nothing there it just twitches the lure (no 'nothing there' penalty).
		var contact: bool = _wait_state.get("phase", "") == WaitSim.PHASE_TAKE or _time - _last_contact_s < 1.2
		if contact:
			strike()
		else:
			_tap_jig = minf(_tap_jig + 0.6, 1.0)
			_rod.kick(-2.0)
	if phase == Phase.FIGHT and _motion_state["strike"]:
		_rod.kick(-5.0)


## Taps on the water during the wait twitch the lure: the touch version of
## working it with the phone.
## Touches on the water reach this full-screen control (its mouse filter is
## Stop): a touch that no button took lands here, and it must, because the
## title's root control behind it would also stop it before any unhandled
## input (found on 2026-11-20: the two-thumb aim did not work in the browser).
func _gui_input(event: InputEvent) -> void:
	if _arrival != null:
		if (event is InputEventScreenTouch or event is InputEventMouseButton) and event.is_pressed():
			_arrival.finish()
		return
	# The left thumb aims on the gauge at the bottom left, before and while
	# Cast is held (R19; moved to the left 2026-11-21). The aim stays for the
	# next cast. Mouse drags count too, for desktop testing.
	# While getting ready the gauge's own half of the height aims, and the rest looks around.
	var touch: bool = event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT)
	var drag: bool = event is InputEventScreenDrag or (event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
	var view := _overlay.size if _overlay and _overlay.size.x > 2.0 else Vector2(1280.0, 720.0)
	if phase == Phase.CHARGE or phase == Phase.READY:
		var aims: bool = (touch or drag) and event.position.x < view.x * 0.45 and (phase == Phase.CHARGE or event.position.y > view.y * 0.5)
		if aims and _look_from == Vector2.INF:
			if drag or event.is_pressed():
				aim_at(event.position.x)
			return
	if phase != Phase.WAIT and phase != Phase.READY:
		_look_from = Vector2.INF
		return
	if touch and event.is_pressed():
		_look_from = Vector2(event.position.x, _view_yaw)
		_looked = false
	elif drag and _look_from != Vector2.INF:
		var dx: float = event.position.x - _look_from.x
		if _looked or absf(dx) > LOOK_DRAG_PX:
			_looked = true
			_look = clampf(_look_from.y + LOOK_GAIN * 2.0 * atan(0.5 * view.x / view.y * WaterView.FOV) * dx / view.x, LOOK.x, LOOK.y)
	elif touch:
		_look_from = Vector2.INF
		if phase == Phase.WAIT and not _looked:
			_tap_jig = minf(_tap_jig + 0.35, 1.0)
			_rod.kick(-1.2)


## The neighbour on this shore who has a fish on now; -1 for none.
func _fighter() -> int:
	return _neighbours.fighting() if _has_stage() and _water.stage.people_count() > 0 else -1


## The look key: to the neighbour who has a fish on, and back to the water.
func look_beside() -> void:
	var i := _fighter()
	if not is_nan(_look) or i < 0:
		_look = NAN
	else:
		var p: Dictionary = _neighbours.people[i]
		_look = float(p["way"]) * minf(atan2(float(p["at"]), _water.stage.edge_z) - LOOK_BESIDE, LOOK.y)


## The boats that pass here in this hour and weather. They sail on while
## nothing of that changes.
func _send_boats() -> void:
	var key := "%s %s %s" % [_ctx["position"]["id"], conditions["slot"], conditions.get("weather", "clear")]
	if _traffic != null and key == _traffic_key:
		return
	_traffic_key = key
	var across := Horizon.ahead(Horizon.profile(String(_ctx["position"]["id"])), String(_ctx["position"]["facing"]))
	_traffic = SeaTraffic.new(_session_seed if save_enabled else 7, conditions["slot"], String(conditions.get("weather", "clear")), across.x, across.y)


## How the rain leans in the wind: metres sideways for each metre it falls, x
## to the right of where the angler faces, y towards the angler.
func wind_lean() -> Vector2:
	var dirs := CatchModel.WIND_DIRECTIONS
	var from := deg_to_rad((dirs.find(String(conditions["wind_dir"])) - dirs.find(String(_ctx["position"]["facing"]))) * 45.0)
	return Vector2(-sin(from), cos(from)) * float(conditions["wind_ms"]) / 14.0


## Wind across the screen in px/s^2: the part of the wind blowing from the
## left or right of where the angler faces, with gusts (pillar 3: noise).
func wind_accel() -> float:
	if _ctx.is_empty():
		return 0.0
	var dirs := CatchModel.WIND_DIRECTIONS
	var from_deg := dirs.find(String(conditions["wind_dir"])) * 45.0
	var facing_deg := dirs.find(String(_ctx["position"]["facing"])) * 45.0
	var to_rad := deg_to_rad(from_deg + 180.0)
	var right_rad := deg_to_rad(facing_deg + 90.0)
	var lateral := cos(to_rad - right_rad)
	var gust := 0.75 + 0.2 * sin(_time * 0.83) + 0.15 * sin(_time * 2.31 + 1.7) + 0.08 * sin(_time * 5.7)
	return lateral * float(conditions["wind_ms"]) * 22.0 * gust


## Where the line ends on screen for the current phase.
func _line_end(size: Vector2) -> Vector2:
	match phase:
		Phase.READY, Phase.CHARGE:
			return _dangle
		Phase.FLIGHT:
			var s := clampf(_flight_s / _flight_total_s, 0.0, 1.0)
			var d := float(_cast["cast_m"]) * s
			var h := 4.0 * float(_cast["cast_m"]) * 0.25 * s * (1.0 - s) + 2.0 * (1.0 - s)
			return WaterView.project(Vector2(_lure_x(d), NEAR_DRAW_M + d), h, size)
		Phase.WAIT:
			return WaterView.project(_wait_lure_world(), 0.03 * sin(_time * 2.1), size)
		Phase.FIGHT:
			if _landing_now():
				return _dangle
			return WaterView.project(_fish_world(), _jump_height(), size)
		Phase.LIFT, Phase.RESULT:
			if _lifted():
				return _dangle
			if not _hud.is_empty():
				return WaterView.project(_fish_world(), 0.0, size)
	return Vector2.ZERO


func _lifted() -> bool:
	return phase == Phase.LIFT or (phase == Phase.RESULT and _result.get("outcome", "") == FightSim.OUTCOME_LANDED)


func _line_present() -> bool:
	match phase:
		Phase.READY, Phase.CHARGE, Phase.FLIGHT, Phase.WAIT, Phase.FIGHT, Phase.LIFT:
			return true
		Phase.RESULT:
			var o: String = _result.get("outcome", "")
			return o == FightSim.OUTCOME_LANDED
	return false


## Steps the spring rod and the Verlet line once per frame. The load on the
## rod tip points along the line; its size comes from the simulation (fight
## tension, a take, a hanging fish); wind pushes the line sideways.
func _step_rod_and_line(delta: float) -> void:
	if _overlay == null:
		return
	var size := _overlay.size
	if size.x < 2.0:
		return
	# Breathing: the whole rig rises and falls slowly (pillar 3: oscillation).
	var breath := Vector2(sin(_time * 0.9) * 1.5, sin(_time * TAU * 0.25) * 3.0)
	# The rod in the right hand points out over the water, so from the eye it
	# leans in from the lower right towards the middle.
	# On top of it the held wrist gives a little (AnglerRig.wrist_sway).
	var sway := AnglerRig.wrist_sway(_time)
	var held := float(_hud.get("rod_load", 0.0)) * _pulse.load if phase == Phase.FIGHT and not _landing_now() else 0.0
	var lifted := float(_hud.get("rod_up", 0.0)) if phase == Phase.FIGHT else 0.0
	_rig.strain(delta, held, (_end_pos - _rod.points()[0]).normalized() if held > 0.0 else Vector2.ZERO, lifted)
	var arms := (_rig.give + AnglerRig.tremor(_time, float(_hud.get("tension_ratio", 0.0)) if held > 0.0 else 0.0)) * size.y / 720.0
	var butt := Vector2(size.x * 0.72, size.y * 0.88) + breath + Vector2(sway.x, sway.y) + arms
	var rest_tip := Vector2(size.x * (0.56 + 0.07 * (_ui.steer if phase == Phase.FIGHT and _ui.pull_pressed else 0.0)), size.y * 0.30)
	var base := (rest_tip - butt).angle()
	var length := butt.distance_to(rest_tip) * rod_length_factor()
	# The cast swing: back over the shoulder while charging, a forward snap on release.
	if phase == Phase.CHARGE:
		# The rod goes back once, to the top of the first swing, and stays there;
		# only the dial keeps swinging (owner, 2026-11-21).
		_cast_motion.charge(delta, windup_target(_charge_s))
	else:
		_cast_motion.settle(delta)
	# Seen from the angler: winding up turns the rod upright and past the
	# head, so the tip leaves the top of the screen; the forward snap points
	# it away over the water, so it looks shorter and drops towards the horizon.
	var back_share := clampf(_cast_motion.angle / CastMotion.WINDUP_MAX, 0.0, 1.0)
	var fwd_share := clampf(-_cast_motion.angle / 0.6, 0.0, 1.0)
	base = lerpf(base, -PI * 0.5 - 0.08, back_share) + 0.18 * fwd_share
	length *= (1.0 + 0.4 * back_share) * (1.0 - 0.3 * fwd_share)
	# Pulling the rod back (button or phone) raises it towards upright.
	var back := 0.0
	match phase:
		Phase.FIGHT:
			# The stroke as the rules have it: down to the fish, and heaved up.
			# Held against a run it is dragged down along the line; let go, it springs again.
			var resists: bool = _hud["dragged"] and not _landing_now() and float(current_input()["rod"]) > 0.5
			back = lerpf(RodSpring.DRAGGED if resists else RodSpring.LOWERED, RodSpring.LIFTED, lifted)
		Phase.READY, Phase.WAIT:
			# The rod follows the phone's tilt, so the mapping is visible at once.
			back = 0.8 * float(_motion_state.get("pull", 0.0))
	_rod_back = lerpf(_rod_back, back, minf(delta * 10.0, 1.0))
	base = RodSpring.raised(base, _rod_back)
	base += sway.z
	var tip := _rod.tip() if _rod.tip() != Vector2.ZERO else rest_tip
	# Before the cast the lure hangs from the tip and swings like a pendulum.
	var hang := tip + Vector2(0.0, 52.0)
	if _dangle == Vector2.ZERO:
		_dangle = hang
	_dangle_vel += ((hang - _dangle) * 45.0 - _dangle_vel * 3.5 + Vector2(wind_accel() * 0.3, 0.0)) * minf(delta, 0.1)
	_dangle += _dangle_vel * minf(delta, 0.1)
	_has_line = _line_present()
	_end_pos = _line_end(size) if _has_line else Vector2.ZERO
	var dir := (_end_pos - tip).normalized() if _has_line else Vector2.DOWN
	var amount := 0.03
	var fish_pull := 0.0
	match phase:
		Phase.READY, Phase.CHARGE:
			amount = 0.04
		Phase.WAIT:
			# A taking fish pulls like one that is on: less as the tip nears it.
			amount = 0.06
			fish_pull = 0.4 * clampf(_tip_kick, 0.0, 1.2)
		Phase.FIGHT:
			var ratio := clampf(float(_hud.get("rod_load", 0.0)), 0.0, 1.0)
			# Out of the water it hangs straight from the tip.
			amount = ratio if _landing_now() else 0.0
			fish_pull = 0.0 if _landing_now() else held
		Phase.LIFT, Phase.RESULT:
			amount = 0.7 if _lifted() else 0.03
		Phase.FLIGHT:
			amount = 0.05
	var load := dir * amount + Vector2(wind_accel() * 0.0004, 0.0)
	_rod.step(delta, butt, base, length, load, _end_pos, fish_pull)
	tip = _rod.tip()
	# Line paid out from the open spool during the flight.
	var line_out := 0.0
	if phase == Phase.FLIGHT:
		var paid := CastMotion.paid_out(_flight_s, _flight_total_s, float(_cast["cast_m"]))
		line_out = (paid - _paid_m) / maxf(delta, 0.001)
		_paid_m = paid
	elif phase == Phase.FIGHT:
		line_out = maxf(_line_rate, 0.0)
	var crank_target := 0.0
	if phase == Phase.FIGHT:
		crank_target = 14.0 * float(current_input()["reel"])
	elif phase == Phase.WAIT and _wait_state.get("phase", "") == WaitSim.PHASE_FISHING:
		crank_target = 14.0 * float(_wait_state.get("retrieve_ms", 0.0)) / maxf(float(_ctx["reel"]["retrieve_m_per_s"]), 0.1)
	_cast_pose = lerpf(_cast_pose, 1.0 if phase in [Phase.CHARGE, Phase.FLIGHT] else 0.0, minf(delta * 6.0, 1.0))
	_rig.light = float(_env.get("light", 0.6))
	_rig.tension = clampf(float(_hud.get("rod_load", 0.0)), 0.0, 1.2) if phase == Phase.FIGHT else 0.0
	_rig.bail_open = phase == Phase.FLIGHT or phase == Phase.CHARGE
	_rig.cast_pose = _cast_pose
	_rig.charging = phase == Phase.CHARGE
	_rig.flying = phase == Phase.FLIGHT
	_rig.update(delta, crank_target, line_out)
	if _sound:
		_sound.set_reel(_rig.crank_speed / 14.0, held)
	# Line: taut when tension is high, sagging and wind-blown when slack.
	if not _has_line:
		_rope = null
		return
	var dist := tip.distance_to(_end_pos)
	var slack := 1.02
	var taut := 0.0
	match phase:
		Phase.READY, Phase.CHARGE:
			slack = 1.0
		Phase.WAIT:
			# An angler keeps the line nearly tight; wind gives it a slight belly.
			# A fish that has it pulls it straight.
			taut = clampf(_tip_kick, 0.0, 1.0)
			slack = lerpf(1.006 + 0.00015 * absf(wind_accel()), 1.0, taut)
		Phase.FIGHT:
			taut = smoothstep(0.01, 0.12, float(_hud.get("tension_ratio", 0.0)))
			slack = lerpf(1.015, 1.0, taut) + 0.12 * clampf(float(_hud.get("loose_m", 0.0)), 0.0, 1.0)
		Phase.FLIGHT:
			# Line leaves the spool faster than the lure pulls it straight: a loose belly early on.
			slack = 1.0 + 0.03 * (1.0 - clampf(_flight_s / maxf(_flight_total_s, 0.001), 0.0, 1.0))
		Phase.LIFT, Phase.RESULT:
			slack = 1.004
	if _rope == null:
		_rope = VerletRope.new(tip, _end_pos, 18, slack)
	_rope.set_total_length(dist * slack)
	_rope.step(delta, tip, _end_pos, Vector2(wind_accel(), 160.0), taut)


# ------------------------------------------------------------------ frame

func _process(delta: float) -> void:
	var real_delta := delta / maxf(Engine.time_scale, 0.01)
	if _moment != "":
		_moment_t += real_delta
		Engine.time_scale = FightFeel.moment_scale(_moment, _moment_t, _k)
		if Engine.time_scale >= 1.0:
			_moment = ""
	word_t += real_delta
	_time += delta
	_session.add_time(delta)
	_clock_check_s -= delta
	if _clock_check_s <= 0.0:
		_clock_check_s = 1.0
		follow_clock()
	_stats.add(real_delta)
	if _governor and _governor.frame(real_delta):
		_apply_quality()
	_update_motion(delta)
	_landing_view.advance(delta)
	if _has_stage() and _water.stage is Boat3D:
		(_water.stage as Boat3D).sway(_time, clampf(float(_env.get("chop", 0.3)), 0.0, 1.0))
	match phase:
		Phase.CHARGE:
			_charge_s += delta
			# Keyboard aim for desktop testing: left and right while charging.
			var steer := Input.get_axis("ui_left", "ui_right")
			if steer != 0.0:
				_aim = clampf(_aim + steer * delta * 0.8, -CastMotion.AIM_MAX, CastMotion.AIM_MAX)
				_aim_base = _aim
		Phase.FLIGHT:
			_flight_s += delta
			if _flight_s >= _flight_total_s:
				_land_lure()
		Phase.WAIT:
			_step_wait(delta)
		Phase.FIGHT:
			_step_fight(delta)
		Phase.LIFT:
			_step_lift(delta)
		Phase.READY:
			if _unhook_view.visible:
				_unhook_view.advance(delta)   # the debug menu's preview
		Phase.RESULT:
			if _result.get("outcome", "") == FightSim.OUTCOME_LANDED:
				_step_lift(delta)
	# Rod tip as a damped spring: kicks from nibbles and takes settle by themselves.
	var target := 0.0
	if phase == Phase.WAIT and _wait_state.get("phase", "") == WaitSim.PHASE_TAKE:
		target = 0.9
	_tap_jig = maxf(_tap_jig - delta * 0.8, 0.0)
	var under := 18.0 if phase == Phase.WAIT and _wait_state.get("phase", "") == WaitSim.PHASE_TAKE else 0.0
	var tip := spring_step(_tip_kick, _tip_vel, target, 60.0, 9.0, delta)
	_tip_kick = tip.x
	_tip_vel = tip.y
	var bob := spring_step(float_dip, _float_vel, under, 80.0, 10.0, delta)
	float_dip = bob.x
	_float_vel = bob.y
	_step_rod_and_line(delta)
	# Getting ready the angler looks along the bridge; to cast and fish they
	# turn to the water (owner, 2026-11-16).
	var ahead := _ready_yaw() if phase == Phase.READY else 0.0
	_view_yaw = lerpf(_view_yaw, ahead if is_nan(_look) else _look, minf(real_delta * (16.0 if _looked and _look_from != Vector2.INF else 5.0), 1.0))
	_water.set_view_yaw(_view_yaw)
	_step_shoals(delta)
	if _traffic != null:
		_traffic.update(delta)
		_water.traffic.pose(_traffic.boats, clampf(float(_env["chop"]), 0.05, 1.0))
	if _has_stage():
		_neighbours.update(delta)
		_told_s = maxf(_told_s - delta, 0.0)
		for e: Dictionary in _neighbours.take_events():
			if e["type"] == "splash":
				var p: Dictionary = _neighbours.people[e["i"]]
				var line := NeighborAnglers.line_at(p)
				var at := _water.stage.lure_water(e["i"], line.x, line.y)
				_splash(at, 0.25 + 0.5 * float(e["strong"]))
				_snd("splash", -18.0 - 0.25 * at.length())
				continue
			if e["type"] != "lift":
				continue
			# The eyes are on the water while the bait is out, so it is said
			# too: it tells what bites here now.
			if phase == Phase.WAIT and _told_s <= 0.0 and _toast_s <= 0.0 and e["species"] != "" and _wait_state.get("phase", "") != WaitSim.PHASE_TAKE:
				_told_s = TOLD_EVERY_S
				var with := Baiting.best_for(_db, _k, Db.record("species", e["species"]))
				_toast(tr("NEIGHBOUR_CAUGHT") % [tr(Db.record("species", e["species"])["name_key"]), roundi(float(e["length_m"]) * 100.0)] + ("" if with.is_empty() else ", " + tr(with[0]["name_key"]).get_slice(",", 0)), 3.0)
	_step_hints()
	_toast_s = maxf(_toast_s - delta, 0.0)
	# Nothing but the jump's own call while a fish is in the air.
	_ui.toast_label.visible = _toast_s > 0.0 and not (phase == Phase.FIGHT and bool(_hud.get("jumping", false)))
	_fx.step(delta)
	_water.splash.step(delta)
	_step_shot(delta)
	_step_arrival(real_delta)
	_step_feel(real_delta)
	_update_scene_effects()
	_update_texts()
	var striking: bool = phase == Phase.WAIT and _wait_state.get("phase", "") == WaitSim.PHASE_TAKE
	_ui.pull_well.flat = phase == Phase.FIGHT and float(_hud["flat_s"]) > 0.0
	_ui.refresh_instruments(delta, power_at(_charge_s) if phase == Phase.CHARGE else 0.0, striking, float(_hud.get("rod_up", 0.0)) if phase == Phase.FIGHT else 0.0)
	_overlay.queue_redraw()


## What a newcomer is to do now, until they have done it ("" for nothing):
## one thing at a time, by day and by night (2027-01-02).
func standing_hint() -> String:
	if not first_trip() or not challenge.is_empty():
		return ""
	if phase == Phase.READY and int(_session.trip["casts"]) == 0 and _time > 1.0:
		return "FISH_CAST_HINT"
	if phase == Phase.WAIT and _wait_state.get("phase", "") == WaitSim.PHASE_FISHING:
		return "FISH_WAIT_HINT"
	if phase == Phase.FIGHT and _first_reel_s < FIRST_REEL_S and not _was_landing:
		return "FIGHT_REEL_HINT"
	return ""


## The first trip's hints: a standing one gives way to anything else said.
func _step_hints() -> void:
	var hint := standing_hint()
	if _toast_s == INF and (hint == "" or _ui.toast_label.text != tr(hint)):
		_toast_s = 0.0
	if _toast_s > 0.0:
		return
	if hint != "":
		_toast(tr(hint), INF)
	elif phase == Phase.READY and first_trip() and not _aim_hint_shown and _time > 1.0 and not challenge_over():   # never over an outcome
		_aim_hint_shown = true
		_toast(tr("FISH_AIM_HINT"), 4.0)


## The kind of standing place scene for this position: the debug override,
## else the position's own `stage` in the data, else none (the sea only).
func stage_kind() -> String:
	if stage_override != "":
		return stage_override
	return String(_ctx["position"].get("stage", "")) if not _ctx.is_empty() else ""


func _has_stage() -> bool:
	return _water != null and _water.stage != null


## How far the view turns along the place's edge while getting ready.
func _ready_yaw() -> float:
	return _water.stage.ready_yaw if _has_stage() else 0.0


## Puts the scene of the current position's stage in the 3D view.
func apply_stage() -> void:
	if _water:
		var tags: Array = _ctx["position"].get("structure_tags", []) if not _ctx.is_empty() else []
		_water.set_stage(stage_kind(), Stage3D.look_of(stage_kind(), tags))
		if not _ctx.is_empty():
			_water.set_horizon(Horizon.profile(String(_ctx["position"]["id"])), String(_ctx["position"]["facing"]))
		if _water.stage and _water.stage.people_count() > 0:   # a boat has no neighbours
			var places: Array[float] = _water.stage.people_at
			# On the right only the nearer half of the stretch: two stand there.
			var left := Vector2(places[0], places[places.size() - 1] + 2.0)
			var right := Vector2(places[0], places[2])
			var spots := NeighborAnglers.places(_session_seed, _neighbours.people.size(), left, right)
			_water.stage.arrange(spots)
			_neighbours.stand(spots, left + Vector2(0.0, NeighborAnglers.ROAM_M - 2.0), right + Vector2(0.0, NeighborAnglers.ROAM_M))
		if _water.stage and request.has("neighbours"):
			var colors: Array = []
			var names: Array = []
			for nb: Dictionary in (request["neighbours"] as Array).slice(0, NeighborAnglers.COUNT - NeighborAnglers.RIGHT):
				colors.append(nb["jacket"])
				names.append(nb.get("figure", ""))
			var others := Stage3D.FIGURES.duplicate()
			for i in colors.size():
				others.erase(names[i] if names[i] in Stage3D.FIGURES else Stage3D.figure_name(Stage3D.figure_for(colors[i])))
			for i in NeighborAnglers.RIGHT:
				colors.append(Color.WHITE)
				names.append(others[(_session_seed + i) % others.size()])
			_water.stage.set_people(colors, names)


# ------------------------------------------------------------------ input


func _on_main_down() -> void:
	if _motion:
		_motion.request_permission()
	if phase == Phase.READY:
		begin_charge()
	elif phase == Phase.WAIT:
		strike()


## Aims the next cast from the left thumb at screen x on the aim gauge.
func aim_at(x: float) -> void:
	_aim = CastMotion.aim_from_gauge(x)
	_aim_base = _aim
	_press_x = -1.0   # a swipe on Cast fine-tunes from here


## Thumb travel sideways while holding Cast fine-tunes the aim.
func _on_main_input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed)
	if pressed:
		_press_x = event.position.x
	elif phase == Phase.CHARGE and _press_x >= 0.0 and (event is InputEventScreenDrag or (event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))):
		_aim = clampf(_aim_base + CastMotion.aim_from_drag(event.position.x - _press_x, _overlay.size.x if _overlay else 1280.0), -CastMotion.AIM_MAX, CastMotion.AIM_MAX)


func _on_main_up() -> void:
	if phase == Phase.CHARGE:
		release_cast()


# ------------------------------------------------------------------ UI


## The catch attempt explained (PRD F10): the stage numbers behind the result
## in words the player can act on.
func _show_why() -> void:
	if _fight_ctx.is_empty() or _controller == null:
		return
	var resolved := CatchModel.resolve(_fight_ctx, _k)
	var stats := {
		"max_tension_kg": float(_hud["max_tension_kg"]), "drag_kg": float(_hud["drag_set_kg"]),
		"line_strength_kg": float(_hud["line_strength_kg"]), "distance_m": float(_hud["distance_m"]),
		"cap_applied": bool(_hud["cap_applied"]), "thrown_on_jump": bool(_hud["thrown_on_jump"]),
		"cut_on_dive": bool(_hud["cut_on_dive"]), "thrown_on_shake": bool(_hud["thrown_on_shake"]),
	}
	var lines := WhyReport.lines(resolved, _fight_ctx, tr(_fight_ctx["species"]["name_key"]), tr("SLOT_%s" % String(conditions["slot"]).to_upper()), String(_result["outcome"]), stats, Weather.climate(_db, spot()))
	_ui.why_head.text = _why_words(lines[0])
	_ui.why_board.show_lines(lines, _fight_ctx["species"], String(_fight_ctx["lure"]["id"]), String(conditions["slot"]))
	_why_notes = lines.slice(1).filter(func(l: Dictionary) -> bool: return not l["key"] in WhyBoard.KEYS)
	_write_why()
	_ui.result_panel.visible = false
	_ui.why_panel.visible = true


## A line of the report in the player's language.
func _why_words(l: Dictionary) -> String:
	var args: Array = []
	for a: Variant in l["args"]:
		args.append(tr(a) if (typeof(a) == TYPE_STRING and is_key(a)) else a)
	return tr(l["key"]) % args if not args.is_empty() else tr(l["key"])


## Under the pictures: the open one in words, then what has no picture.
func _write_why() -> void:
	var texts: Array[String] = [_why_words(_ui.why_board.cards[_ui.why_board.open])]
	for l: Dictionary in _why_notes:
		texts.append(_why_words(l))
	texts.append(tr("FIGHT_DETAIL") % [_hud["time_s"], _hud["max_tension_kg"], _hud["line_strength_kg"]] + ("\n" + tr("FIGHT_CAP") if _hud["cap_applied"] else ""))
	texts.append(tr("DATA_NOTE"))
	_ui.why_text.text = "\n\n".join(texts)


## Whether an argument of the why report is itself a translation key.
static func is_key(a: String) -> bool:
	return a.begins_with("WHY_") or a.begins_with("FOOD_") or a.begins_with("WEATHER_") or a.begins_with("WIND_")


func _change_setting(key: String, value: Variant) -> void:
	SaveGame.set_setting(save, key, value)
	_apply_settings()


## Puts the saved settings to work: sound volume, motion sensitivity and
## direction. Also moves the controls to the saved values.
func _apply_settings() -> void:
	var st := SaveGame.settings_of(save)
	AudioBuses.set_volume(float(st["volume"]))
	_gesture.sensitivity = float(st["motion_sens"])
	if _motion:
		_motion.set_flip(bool(st["motion_flip"]))
	_ui.settings_panel.show_values(save)


func _build_audio() -> void:
	AudioBuses.ensure()
	for cue: String in ["nibble", "take", "landed", "line_break", "shutter"]:
		var player := AudioStreamPlayer.new()
		player.stream = CueSynth.make(cue) if cue != "shutter" else AudioCache.ogg("%s/shutter.ogg" % SoundDirector.AUDIO_DIR, false)
		player.bus = AudioBuses.INTERFACE
		add_child(player)
		_audio[cue] = player
	_audio["shutter"].volume_db = -4.0


func _build_debug() -> void:
	if not (OS.is_debug_build() or OS.has_feature("mera_debug")):
		return
	if not ResourceLoader.exists(DEBUG_MENU):
		return
	var script: GDScript = load(DEBUG_MENU)
	_debug_menu = script.new(self)
	add_child(_debug_menu)
	_ui.settings_button.offset_left -= 136.0   # the debug key takes the corner
	_ui.settings_button.offset_right -= 136.0


func _play(cue: String) -> void:
	var player: AudioStreamPlayer = _audio.get(cue)
	if player and player.is_inside_tree():
		player.play()


func _slap(volume_db: float) -> void:
	if _sound:
		_sound.slap(volume_db)


func _snd(name_id: String, volume_db: float) -> void:
	if _sound:
		_sound.play(name_id, volume_db)


## Writes the save with the trip so far in it (Profile.flush_trip).
func _store() -> void:
	Profile.flush_trip(result(), _level_from, _parts_from)


## The size the 3D view is drawn at, by how fast this device draws it.
func _apply_quality() -> void:
	get_viewport().scaling_3d_scale = _governor.scale()
	_water.set_lean(_governor.lean())


## Leaves the fishing view: whoever opened it gets the result; opened on its
## own (tests, the old entry), it goes back to the title scene.
func _exit_tree() -> void:
	get_viewport().scaling_3d_scale = 1.0
	get_tree().call_group(Music.GROUP, "duck", false)
	Engine.time_scale = 1.0   # never leave the whole game in slow motion


func leave() -> void:
	Engine.time_scale = 1.0
	_moment = ""
	if not _session.live.is_empty():
		_session.release_live()   # a live bait still alive goes back into the bag
		_store()
	if finished.get_connections().is_empty():
		get_tree().change_scene_to_file.call_deferred(MAIN_SCENE)
	else:
		finished.emit(result())


## Time passed at the spot: when the clock's slot or hour changed, the
## conditions follow before the next cast (never in the middle of one), and a
## new time of day is told in a toast. The time shown moves every minute.
func follow_clock() -> void:
	if not _clock_driven:
		return
	var now := Profile.clock_at(spot())
	conditions["hour"] = now["hour"]
	conditions["minute"] = now["minute"]
	if phase == Phase.READY and (now["slot"] != _clock_applied.get("slot") or now["hour"] != _clock_applied.get("hour") or Tide.moved(_k, _clock_applied, now) or now.has("tide") != conditions.has("tide")):
		var new_slot: bool = now["slot"] != _clock_applied.get("slot")
		var new_weather: bool = now["weather"] != _clock_applied.get("weather", "clear")
		_clock_applied = now
		conditions.erase("tide")   # another place may have none
		conditions.merge(now, true)
		apply_conditions()
		if new_weather:
			_toast(WaitPanel.weather_text(String(now["weather"]), Weather.climate(_db, spot())), 5.0)
		elif new_slot:
			_toast(tr("CLOCK_NOW_%s" % String(now["slot"]).to_upper()), 3.0)
		if new_slot:
			if _ui.wait_panel.visible:
				open_wait()   # its keys were for the time of day that has just begun
	_update_texts()


## Waits at the water until the slot next begins here (PRD F3: the player
## picks the time of day). Only between casts, so the conditions follow at once.
func wait_for(slot: String) -> void:
	var waited := WorldClock.until(_db, _k, spot(), Game.now_utc(), slot)
	Game.waited_s += waited
	_clock_driven = true
	follow_clock()
	_toast(WaitPanel.waited_text(slot, waited, String(conditions.get("weather", "clear")), Weather.climate(_db, spot())), 4.0)


## Opens the wait panel with the times of day still to come here.
func open_wait() -> void:
	_ui.rig_panel.visible = false
	_ui.log_panel.visible = false
	_ui.settings_panel.visible = false
	var now := "%02d:%02d · %s" % [int(conditions.get("hour", 0)), int(conditions.get("minute", 0)), tr("SLOT_%s" % String(conditions["slot"]).to_upper())]
	_ui.wait_panel.open(WorldClock.choices(_db, _k, spot(), Game.now_utc(), String(conditions["slot"])), now, Weather.climate(_db, spot()))


## The conditions stay as they are set (the debug menu): the clock no longer
## moves them, its time is no longer shown and the wait key is hidden for the
## rest of the visit.
func stop_clock() -> void:
	_clock_driven = false
	conditions.erase("minute")
	_update_boat_button()


## The session so far as a FishingResult (Game.empty_result).
func result() -> Dictionary:
	return _session.result()


func _toast(text: String, seconds: float) -> void:
	_ui.say(_ui.toast_label, text)
	_toast_s = seconds
	_ui.toast_label.visible = true


## The bucket beside the result: the visit's kept fish, the newest dropping in.
func _open_bucket(new_count: int) -> void:
	var kept: Array = []
	var fresh := 0
	var catches: Array = _session.trip["catches"]
	for i in catches.size():
		if catches[i].get("kept", false):
			kept.append(catches[i])
			if i >= catches.size() - new_count:
				fresh += 1
	_bucket_view.open(kept, fresh)
	_ui.result_panel.anchor_left = 0.72
	_ui.result_panel.anchor_right = 0.72


## The result's button: put this landing's undersize fish back in the sea,
## or with none of those its legal ones, which frees their place in the day.
func release_landed() -> void:
	var before := _limit_text()
	if _session.release_undersize(_landed_count()) == 0:
		_session.release_landing(_landed_count())
	_store()
	_offer_release()
	_ui.result_detail.text = _ui.result_detail.text.replace(before, _limit_text())
	_snd("splash", -6.0)
	_open_bucket(0)


## How many fish the last landing brought up.
func _landed_count() -> int:
	return 1 + (_result.get("extra", []) as Array).size()


func _offer_release() -> void:
	var small := _session.undersize_count(_landed_count())
	var legal := _session.releasable(_landed_count()) if DayLimits.near(_k, _tally()) else 0
	_ui.release_button.text = tr("FISH_RELEASE_SMALL") % small if small > 0 else tr("LIMIT_LET_GO") % legal
	_ui.release_button.visible = small + legal > 0


func _tally() -> Dictionary:
	return DayLimits.tally(_db, _session.jurisdiction(), _session.kept_today(Game.now_utc()), String(_fight_ctx["species"]["id"]))


## The last landing against the day's limit: what had to go back and why, and
## how much of the limit is used.
func _limit_text() -> String:
	var lines: Array[String] = []
	var catches: Array = _session.trip["catches"]
	var over := catches.slice(-_landed_count()).filter(func(c: Dictionary) -> bool: return c.has("over"))
	if not over.is_empty():
		var rule := Regulations.rule(_db, _session.jurisdiction(), String(over[0]["species_id"]))
		lines.append(tr("LIMIT_BACK_CLOSED") % LimitWords.span(rule["closed_season"]) if over[0]["over"] == "closed" else tr("LIMIT_BACK") % over.size())
	var t := _tally()
	if DayLimits.near(_k, t) and (over.is_empty() or over[0]["over"] != "closed"):
		lines.append(LimitWords.today(t))
	return "\n".join(lines)


## The catch card of the fish just landed (CatchCard.info_of); empty when
## the last cast landed nothing.
func card_info() -> Dictionary:
	if String(_result.get("outcome", "")) != FightSim.OUTCOME_LANDED:
		return {}
	return CatchCard.info_of(_fight_ctx["species"], float(_result["length_cm"]), float(_result["weight_kg"]), spot(), _ctx["position"],
		String(conditions.get("slot", "day")), Time.get_date_string_from_system())


## The catch card as a PNG: where the browser can share files (phones) the
## share sheet opens with it; otherwise the browser downloads it, and other
## builds save it under user://cards/. The game sends nothing itself.
func save_card() -> void:
	var info := card_info()
	if info.is_empty():
		return
	var vp := SubViewport.new()
	vp.size = Vector2i(CatchCard.SIZE)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var card := CatchCard.new()
	card.info = info
	vp.add_child(card)
	add_child(vp)
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img == null:
		return
	if CardShare.hand_over(img, String(info["file"]), CatchCard.share_text(info), _can_share):
		return   # the share sheet is the answer
	# Said on the key itself: a toast would sit under the result panel.
	_ui.card_button.text = tr("CARD_SAVED")


func has_photo() -> bool:
	return String(_result.get("outcome", "")) == FightSim.OUTCOME_LANDED


## The photo mode for the fish just landed.
func open_photo() -> void:
	if has_photo():
		_open_photo(card_info())


func _open_photo(info: Dictionary) -> void:
	_photo = PhotoShot.new(_water)
	_photo.set_fish(String(info["species_id"]), float(info["length_cm"]))
	_water.add_to_scene(_photo)
	_ui.visible = false
	_overlay.visible = false
	_photo_view.open(_photo, info, _can_share)


func _close_photo() -> void:
	_photo.queue_free()
	_photo = null
	_ui.visible = true
	_overlay.visible = true


## Debug menu: the photo mode with a species, without landing one.
func debug_photo(species_id: String, share: float) -> void:
	if phase != Phase.READY or arriving():
		return
	var sp := _species_by_id(species_id)
	var cm := lerpf(float(sp["length_min_cm"]), float(sp["length_max_cm"]), share)
	var kg := float(sp["lw_a"]) * pow(cm, float(sp["lw_b"])) / 1000.0
	_open_photo(CatchCard.info_of(sp, cm, kg, spot(), _ctx["position"], String(conditions.get("slot", "day")), Time.get_date_string_from_system()))


## Debug menu: today's limit is full of a species (nothing enters the bag);
## where no limit is on it, nothing happens.
func debug_fill_limit(species_id: String) -> void:
	var jur := _session.jurisdiction()
	var sp := _species_by_id(species_id)
	var cm := maxf(0.5 * (float(sp["length_min_cm"]) + float(sp["length_max_cm"])), float(Regulations.rule(_db, jur, species_id).get("min_length_cm", 0.0)))
	var fish := {"species_id": species_id, "weight_kg": float(sp["lw_a"]) * pow(cm, float(sp["lw_b"])) / 1000.0, "at_s": Game.now_utc()}
	while not DayLimits.on(_db, jur, species_id).is_empty() and DayLimits.refusal(_db, jur, _session.kept_today(fish["at_s"]), fish, int(conditions.get("day", 15)), int(conditions["month"])) == "":
		_session.carried.append(fish)


func _show_result() -> void:
	_ui.release_button.visible = false
	_ui.photo_button.visible = has_photo()
	_ui.street_button.visible = false
	_ui.card_button.visible = String(_result.get("outcome", "")) == FightSim.OUTCOME_LANDED
	_ui.card_button.text = tr("CARD_SHARE") if _can_share else tr("CARD_SAVE")
	var outcome: String = _result["outcome"]
	_ui.result_label.text = tr(FightSim.outcome_key(outcome, _hud))
	var lines: Array[String] = []
	if first_fish_moment(_began_newcomer, _first_fish_shown, outcome):
		_first_fish_shown = true
		_ui.photo_button.visible = false
		_ui.street_button.visible = challenge.is_empty() and spot()["id"] == Homes.chosen(save, _k)["spot_id"]
		_ui.result_label.text = tr("FISH_FIRST_EVER")
		lines.append(tr(Homes.chosen(save, _k)["first_key"]))
		_ui.result_label.pivot_offset = _ui.result_label.size / 2.0
		_ui.result_label.scale = Vector2(0.6, 0.6)
		create_tween().tween_property(_ui.result_label, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _result.has("legend"):
		var name_text := tr(_result["legend"]["name_key"])
		if outcome == FightSim.OUTCOME_LANDED:
			_ui.result_label.text = tr("LEGEND_LANDED") % name_text
			lines.append(tr("LEGEND_LET_GO"))
			lines.append(tr("QUEST_REWARD") % WorldScreen.reward_text(_result["legend"]["reward"]))
		else:
			lines.append(tr("LEGEND_LOST") % name_text)
	if outcome == FightSim.OUTCOME_LANDED:
		lines.append(tr("FISH_CATCH") % [tr(_fight_ctx["species"]["name_key"]), _result["length_cm"], _result["weight_kg"]])
		var extra: Array = _result.get("extra", [])
		if not extra.is_empty():
			var sizes: Array[String] = []
			for x: Dictionary in extra:
				sizes.append("%.0f cm" % float(x["length_cm"]))
			lines.append(tr("FISH_SABIKI_EXTRA") % [extra.size(), int(_k["SABIKI_HOOKS"]) - 1 - extra.size(), ", ".join(sizes)])
		# Next to the fish, so the key that lets it go never stands without its reason.
		var rule := Regulations.rule(_db, _session.jurisdiction(), String(_fight_ctx["species"]["id"]))
		if _session.undersize_count(_landed_count()) > 0:
			lines.append(tr("FISH_UNDERSIZE") % float(rule["min_length_cm"]))
		if not _result.has("legend"):   # that one went back to the sea
			if _limit_text() != "":
				lines.append(_limit_text())
			_offer_release()
			_open_bucket(_landed_count())
		if _result.has("unhook"):
			var u: Dictionary = _result["unhook"]
			lines.append(tr("UNHOOK_RESULT_CUT" if bool(u["cut"]) else ("UNHOOK_RESULT_CLEAN" if bool(u["clean"]) else "UNHOOK_RESULT")) % float(u["time_s"]))
		if _result.get("first", false):
			lines.append(tr("FISH_FIRST"))
		elif _result.get("length_record", false) or _result.get("weight_record", false):
			lines.append(tr("FISH_RECORD"))
	var xp_parts: Array[String] = []
	for skill: String in _xp["gained"]:
		xp_parts.append("%s +%d" % [tr("SKILL_%s" % skill.to_upper()), int(_xp["gained"][skill])])
	if not xp_parts.is_empty():
		lines.append(tr("XP_GAINED") % " · ".join(xp_parts))
	if int(_result.get("level_xp", 0)) > 0:
		lines.append(tr("FISH_LEVEL_XP") % int(_result["level_xp"]))
	if String(_result.get("medal", "")) != "":
		lines.append(tr("FISH_ALBUM_MEDAL") % tr("ALBUM_MEDAL_%s" % String(_result["medal"]).to_upper()))
	if _result.get("lure_lost", false):
		lines.append(tr("LURE_LOST") % lure_stock())
	if _result.get("leader_lost", false):
		lines.append(leader_lost_text())
	# The fight's numbers and the data note are in the why view (proof
	# sprint: the result fits the screen and leads with the fish).
	_ui.result_detail.text = "\n".join(lines)
	_ui.reel_pressed = false
	_ui.pull_pressed = false


## The catch log: every fish of the place, what was caught of it and how
## likely it is now; a tap opens its page in the guide.
func _update_log() -> void:
	var missing := 0
	var in_season := 0
	for c: Node in _ui.log_rows.get_children():
		_ui.log_rows.remove_child(c)
		c.queue_free()
	for row: Dictionary in Almanac.today(_db, _k, spot(), int(conditions["month"]), String(conditions["slot"]), String(conditions.get("weather", "clear")))["species"]:
		var id: String = row["species_id"]
		if row["level"] != "out":
			in_season += 1
			missing += int(not save["log"].has(id))
		var line := FishRow.of_log(row, save["log"].get(id, {}), Almanac.is_rare(_k, _species_by_id(id)))
		line.pressed.connect(func() -> void: open_guide("" if line.secret else id))
		_ui.log_rows.add_child(line)
	_ui.log_text.text = tr("LOG_SEASON_GOAL") % [missing, in_season]
	_ui.log_note.text = skills_text() + "\n\n" + tr("DATA_NOTE")


## The guide over the water: this place now, on a fish's page or the list.
func open_guide(species_id: String) -> void:
	var guide := AlmanacScreen.new()
	guide.save = save
	guide.look_only()
	guide.spot_index = (_db["spot"] as Array).find(spot())
	guide.read_clock()
	if not conditions.has("minute") or conditions["month"] != guide.month or conditions["slot"] != guide.slot:
		guide.go_to(int(conditions["month"]), String(conditions["slot"]))   # a day set by hand
	guide.picked = species_id
	_water.visible = false   # nothing to draw behind a full screen
	guide.closed.connect(func() -> void:
		_water.visible = true
		guide.queue_free())
	add_child(guide)


func _update_texts() -> void:
	if _ui.status_label == null or _ctx.is_empty():
		return
	_strike_flash = maxf(_strike_flash - get_process_delta_time(), 0.0)
	_ui.look_button.visible = phase == Phase.WAIT and (not is_nan(_look) or _fighter() >= 0)
	_ui.look_button.text = tr("LOOK_BESIDE") if is_nan(_look) else tr("LOOK_WATER")
	_ui.status_label.modulate.a = 0.0 if _ui.settings_panel.visible else 1.0
	if _ui.mon_label and _ui.settings_panel.visible:
		var live := _motion != null and _motion.available
		_ui.mon_pull.visible = live
		_ui.mon_jig.visible = live
		if live:
			_ui.mon_label.text = tr("SET_MON_TEXT") % [rad_to_deg(float(_motion_state.get("tilt", 0.0))), _motion.pitch_rate, 100.0 * float(_motion_state.get("pull", 0.0)), 100.0 * float(_motion_state.get("jig", 0.0))]
			if _strike_flash > 0.0:
				_ui.mon_label.text += "  " + tr("SET_MON_STRIKE")
			_ui.mon_pull.value = float(_motion_state.get("pull", 0.0))
			_ui.mon_jig.value = float(_motion_state.get("jig", 0.0))
		else:
			_ui.mon_label.text = tr("SET_MON_NONE")
	if _ui.motion_chip and _motion:
		var st := _motion.status()
		_ui.motion_chip.visible = st == DeviceMotion.STATUS_TAP or st == DeviceMotion.STATUS_DENIED
		_ui.mon_label.visible = not _ui.motion_chip.visible   # one line: the data, or how to turn it on
		_ui.motion_chip.text = tr({DeviceMotion.STATUS_ON: "MOTION_ON", DeviceMotion.STATUS_TAP: "MOTION_TAP", DeviceMotion.STATUS_DENIED: "MOTION_DENIED"}.get(st, "MOTION_ON"))
	var pos: Dictionary = _ctx["position"]
	var clock := "%02d:%02d · " % [int(conditions["hour"]), int(conditions["minute"])] if conditions.has("minute") else ""
	# Short (2026-12-12): the place, the time and the wind; the position is in the rig sheet.
	_ui.status_label.text = tr(spot()["name_key"]) + " · " + clock + sky_text()
	if not challenge.is_empty():
		# The casts left in place of the place's name: the line keeps its length.
		_ui.status_label.text = tr("CHALLENGE_CASTS_LEFT") % Challenge.casts_left(int(_k["CHALLENGE_CASTS"]), int(_session.trip["casts"])) + " · " + tr(spot()["name_key"]) + " · " + sky_text()
	_ui.rig_cycle.text = "%s: %s" % [tr("FIGHT_TACKLE"), tr(_ctx["rod"]["name_key"])]
	_ui.position_cycle.text = "%s: %s" % [tr("FISH_POSITION"), tr(pos["name_key"])]
	var cast_check := CatchModel.cast(_k, _ctx["rod"], _ctx["lure"], _ctx["angler"], pos, conditions, 1.0)
	_ui.rig_label.text = tr("FISH_RIG_INFO") % [tr(_ctx["lure"]["name_key"]), float(cast_check["cast_max_m"])] + "\n" + tr("RIG_STOCK") % lure_stock()
	_ui.float_row.visible = is_float()
	if is_float():
		_ui.float_label.text = tr("RIG_FLOAT_DEPTH") % float_depth()
	_ui.bait_cycle.text = "%s: %s" % [tr("RIG_BAIT"), tr(_ctx["lure"]["name_key"])]
	_show_leader()
	if cast_check["lure_out_of_range"]:
		_ui.rig_label.text += "\n" + tr("RIG_WARN_RANGE")
	_ui.speed_button.button_pressed = _speed_on
	_ui.drift_button.button_pressed = _give_line
	_ui.drift_button.text = tr("FISH_GIVE_LINE_ON") if _give_line else tr("FISH_GIVE_LINE")   # says it is on, not only by its look
	match phase:
		Phase.WAIT:
			_ui.distance_label.text = "%.1f m" % float(_wait_state.get("lure_distance_m", 0.0))
			var at := tr("WAIT_HUD") % [float(_wait_state.get("depth_m", 0.0)), float(_wait_state.get("water_depth_m", 0.0)), float(_wait_state.get("retrieve_ms", 0.0))]
			if _wait_state.get("boat", false):
				at += "\n" + tr("BOAT_DRIFT_HUD") % [float(_wait_state.get("drift_ms", 0.0)), float(_wait_state.get("drift_m", 0.0))]
			elif float(_wait_state.get("float_drift_ms", 0.0)) > 0.0 and (_give_line or float(_wait_state.get("float_drift_m", 0.0)) > 0.0):
				at += "\n" + tr("FLOAT_DRIFT_HUD") % [float(_wait_state["float_drift_ms"]), float(_wait_state.get("float_drift_m", 0.0))]
			_ui.say(_ui.depth_label, at)
			_ui.move_label.visible = not (_wait_state.get("follow", {}) as Dictionary).is_empty()
			if _ui.move_label.visible:
				_ui.move_label.text = _follow_says
				_ui.move_label.modulate.a = 0.8 + 0.2 * sin(_time * 10.0)
		Phase.FIGHT:
			_ui.tension_label.text = "%.2f / %.2f kg" % [_hud["tension_kg"], _hud["line_strength_kg"]]
			var landing: bool = _hud["in_landing"]
			_ui.drag_slider.visible = not landing
			_ui.pull_button.visible = not landing
			var move := move_hint_key(_hud) if standing_hint() == "" else ""
			_ui.move_label.visible = move != ""
			if move != "":
				_ui.move_label.text = tr(move)
				_ui.move_label.modulate.a = 0.8 + 0.2 * sin(_time * 10.0)   # it pulses: act now
			_ui.hint_label.visible = landing or _controller.overmatched
			if landing:
				_ui.hint_label.text = tr("LAND_WAIT") if _hud["kicking"] else tr("LAND_REEL")
			else:
				_ui.hint_label.text = tr("FISH_OVERMATCHED")
			_ui.distance_label.text = "%.1f m" % _hud["distance_m"]
			_ui.drag_lever.readout = "%.1f kg" % _hud["drag_set_kg"]


const LOOSE_SAY_M := 0.25     ## line left loose before the reel is asked for
const FIRST_REEL_S := 2.0     ## held that long, a newcomer has found the reel
const TOP_SAY_S := 0.7        ## the rod held at the top before it is asked down again

## The callout for the fish's move in the fight, "" when it makes none: a
## jump and a head shake ask for the rod eased, a dive for the rod held up.
## Then the stroke's own: let go of a rod pulled flat, wind up loose line, and lower a rod that is up.
static func move_hint_key(hud: Dictionary) -> String:
	if hud.is_empty() or bool(hud["in_landing"]):
		return ""
	if hud["jumping"]:
		return "FIGHT_JUMP_HINT"
	if hud["diving"]:
		return "FIGHT_DIVE_HINT"
	if hud["shaking"]:
		return "FIGHT_SHAKE_HINT"
	if float(hud["flat_s"]) > 0.0:
		return "FIGHT_FLAT_HINT"
	if float(hud["loose_m"]) > LOOSE_SAY_M:
		return "FIGHT_LOOSE_HINT"
	if float(hud["top_s"]) > TOP_SAY_S and hud["fish_state"] != "run":
		return "FIGHT_PUMP_HINT"
	return ""


## Text for the debug menu's "why" view (PRD F10): the last stage numbers.
func debug_info() -> String:
	var lines: Array[String] = []
	lines.append("env chop %.2f clarity %.1f light %.2f visibility %.2f" % [_env["chop"], _env["clarity_eff"], _env["light"], _env["visibility"]])
	if not _cast.is_empty():
		lines.append("cast %.1f m of %.1f max (fit %.2f, headwind %.2f)" % [_cast["cast_m"], _cast["cast_max_m"], _cast["weight_fit"], _cast["headwind"]])
	if _wait:
		lines.append("median wait here %.0f s; shoal boost x%.2f (nearest bait fish %.0f m from the lure, water boiling %.0f%% there)" % [_wait.median_wait_s(), _wait.shoal_boost(), _shoals.nearest_m(_wait.lure_x(), _wait.lure_z()), 100.0 * _shoals.feeding_at(_wait.lure_x(), _wait.lure_z())])
		for e: Dictionary in _wait.events.slice(maxi(_wait.events.size() - 4, 0)):
			lines.append("%.1fs %s %s" % [e["time_s"], e["event"], e.get("species_id", "")])
		var last_take := {}
		for e: Dictionary in _wait.events:
			if e["event"] == "take":
				last_take = e
		if not last_take.is_empty():
			var st: Dictionary = last_take["stages"]
			lines.append("take %s: depth %.1f presence %.2f attraction %.2f commit %.2f window %.2fs" % [last_take["species_id"], st["water_depth_m"], st["presence"]["presence"], st["attraction"]["attraction"], st["commit"]["commit"], last_take["window_s"]])
	if _controller:
		var s := _controller.sim
		lines.append("fight W %.2f kg Fmax %.2f line %.2f hook_hold %.2f landing_q %.2f" % [s.weight_kg, s.f_max, s.b_eff, s.hook_hold, s.landing_q])
		lines.append("estimated fight %.0f s%s" % [_controller.estimated_fight_s, " (over the 90 s cap)" if _controller.overmatched else ""])
	if _motion and _motion.available:
		lines.append("motion pitch %.0f deg rate %.1f rad/s pull %.2f jig %.2f (%s)" % [rad_to_deg(_motion.pitch), _motion.pitch_rate, float(_motion_state.get("pull", 0.0)), float(_motion_state.get("jig", 0.0)), _motion.permission])
	else:
		lines.append("motion: no sensor data (%s); tap water to jig: %.2f" % [_motion.permission if _motion else "-", _tap_jig])
	lines.append("wind across screen %.0f px/s2; rod bend %.2f rad" % [wind_accel(), _rod.total_bend()])
	if _governor:
		lines.append("3D size %.2f of %s%s" % [_governor.scale(), get_window().size, ", no shadows" if _governor.lean() else ""])
	lines.append("fps avg %.0f, worst 1%% %.0f over %.0f s" % [_stats.average_fps(), _stats.low_1pct_fps(), _stats.seconds()])
	return "\n".join(lines)


func _species_by_id(id: String) -> Dictionary:
	for sp: Dictionary in _db["species"]:
		if sp["id"] == id:
			return sp
	return {}


## The spot being fished: the one that has the current position.
func spot() -> Dictionary:
	return FightSetup.spot_of(_db, position_id)


static func _position_record(spot_record: Dictionary, id: String) -> Dictionary:
	for p: Dictionary in spot_record["positions"]:
		if p["id"] == id:
			return p
	return {}


## The spot's rented-boat position (R23), or an empty dictionary.
func boat_position() -> Dictionary:
	for p: Dictionary in spot()["positions"]:
		if BoatDrift.is_boat(p):
			return p
	return {}


func in_boat() -> bool:
	return not _ctx.is_empty() and BoatDrift.is_boat(_ctx["position"])


## Debug menu: into the spot's boat or back, with no level or rent.
func debug_boat() -> void:
	if in_boat():
		toggle_boat()
	elif not boat_position().is_empty():
		set_rig(rig, boat_position()["id"])


## Rents the spot's boat (it opens with the level, D7, and costs its rent) or,
## in the boat, goes back to the shore.
func toggle_boat() -> void:
	if in_boat():
		_session.anchored = false   # the anchor comes up with the boat returned
		for p: Dictionary in spot()["positions"]:
			if not BoatDrift.is_boat(p):
				set_rig(rig, p["id"])
				break
		_toast(tr("BOAT_BACK"), 2.0)
		_update_boat_button()
		return
	var b := boat_position()
	if b.is_empty():
		return
	if not Db.is_open(save, "boat", "boat"):
		_toast(lock_text("boat", "boat"), 3.0)
		return
	if not Economy.pay(save, int(b.get("rent_tl", 0))):
		_toast(tr("BOAT_NO_MONEY") % int(b.get("rent_tl", 0)), 3.0)
		return
	_store()
	set_rig(rig, b["id"])
	_toast(tr("BOAT_RENTED") % int(b.get("rent_tl", 0)), 3.0)
	_update_boat_button()


## Drops or weighs the boat's anchor (R23 part 2): at anchor the boat holds
## over the same water instead of drifting with the wind.
func toggle_anchor() -> void:
	if not in_boat() or phase != Phase.READY:
		return
	_session.anchored = not _session.anchored
	apply_conditions()
	_toast(tr("BOAT_ANCHORED") if _session.anchored else tr("BOAT_DRIFTING"), 2.0)
	_update_boat_button()


func _update_boat_button() -> void:
	_ui.anchor_button.visible = phase == Phase.READY and in_boat()
	_ui.anchor_button.text = tr("BOAT_ANCHOR_UP") if _session != null and _session.anchored else tr("BOAT_ANCHOR_DOWN")
	var b := boat_position()
	# Not on a first trip: one less key before the first fish (proof sprint).
	_ui.boat_button.visible = phase == Phase.READY and not b.is_empty() and (not first_trip() or in_boat()) and challenge.is_empty()
	_ui.boat_button.text = tr("BOAT_BACK_KEY") if in_boat() else tr("BOAT_RENT_KEY") % int(b.get("rent_tl", 0))
	# The wait key shares the right column, under the boat key (the left is
	# the aim gauge's); ashore only, like the first trip's other keys.
	_ui.wait_button.visible = phase == Phase.READY and not first_trip() and _clock_driven and not in_boat()
	if not _ui.wait_button.visible:
		_ui.wait_panel.visible = false   # the panel goes with its key
	var top := 262.0 + (FishingHud.TOUCH_MIN + 12.0 if _ui.boat_button.visible else 0.0)
	_ui.wait_button.offset_top = top
	_ui.wait_button.offset_bottom = top + FishingHud.TOUCH_MIN


static func _spot_has(spot_record: Dictionary, id: String) -> bool:
	for p: Dictionary in spot_record["positions"]:
		if p["id"] == id:
			return true
	return false


func _position_index(id: String) -> int:
	var positions: Array = spot()["positions"]
	for i in positions.size():
		if positions[i]["id"] == id:
			return i
	return -1
