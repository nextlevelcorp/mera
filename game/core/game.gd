class_name Game
extends RefCounted
## The contract between the two views of the game (architecture.md 3): what
## the world hands to the fishing view and what comes back. Plain
## dictionaries, so tests can build them. The world mode is not built yet;
## the title screen starts fishing with a request for the first spot.

enum Mode { TITLE, WORLD, FISHING }

## The game's clock (architecture.md 4): the real time, plus what the player
## chose to wait this session (PRD F3: the player picks the time of day). Read
## at a place with WorldClock. Not saved: every start is the real now.
static var waited_s := 0.0
## A link challenge the page was opened with (Challenge.decode), until it is
## taken up at the title; {} when none.
static var challenge := {}
## The lure chosen for each rig since the game started (FishingSession.lures).
## Not saved: every start ties on the rig's first lure.
static var lures := {}
## The rigs with a steel leader on, likewise (FishingSession.wired).
static var wired := {}
## The fish kept today, sold or not: [{species_id, weight_kg, at_s}], for the
## day's limit (DayLimits). Not saved: Profile starts it from the bag.
static var day_catch: Array = []
## Tests: the real time is read as this instead (NAN: the phone's clock).
static var fixed_utc := NAN


## The clock as UTC seconds since 1970.
static func now_utc() -> float:
	return (Time.get_unix_time_from_system() if is_nan(fixed_utc) else fixed_utc) + waited_s


## What starts a fishing session. Empty rig or position: the fishing view
## uses the last ones from the save. conditions empty: the game's clock at the
## spot (WorldClock); conditions with a time ("minute", from the world) keep
## following the clock, without one they stay as given (tests, the debug menu).
## neighbours: [{id, jacket: Color, figure}] of the anglers fishing beside that
## position in the world; null (the title's direct entry) keeps the default four.
static func fishing_request(spot_id: String = "", position_id: String = "", rig: String = "", conditions: Dictionary = {}, neighbours: Variant = null) -> Dictionary:
	var r := {"spot_id": spot_id, "position_id": position_id, "rig": rig, "conditions": conditions}
	if neighbours != null:
		r["neighbours"] = neighbours
	return r


## What a fishing session reports when the player leaves it.
static func empty_result() -> Dictionary:
	return {"catches": [], "lost": [], "casts": 0, "time_s": 0.0, "events": []}
