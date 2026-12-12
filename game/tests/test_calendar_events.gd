extends "res://tests/test_base.gd"
## Calendar events (2026-12-12): what is happening on Istanbul's water this
## week, from the closed seasons and the yearly highs.

const ISTANBUL := ["galata_bridge", "sarayburnu", "moda"]


func _events(month: int, day: int) -> Array[Dictionary]:
	return CalendarEvents.current(Db.database(), Db.constants(), ISTANBUL, {"year": 2026, "month": month, "day": day})


func _has(events: Array[Dictionary], kind: String, id: String) -> bool:
	return events.any(func(e: Dictionary) -> bool: return e["kind"] == kind and e["species_id"] == id)


func test_the_bonito_season_opens_on_15_august() -> void:
	assert_true(_has(_events(8, 15), "open", "palamut"), "15 August: bonito is open again (closed 1 April - 14 August)")
	assert_true(_has(_events(8, 28), "open", "palamut"), "still news two weeks on")
	assert_true(not _has(_events(8, 29), "open", "palamut"), "not after EVENT_OPEN_DAYS")
	assert_true(not _has(_events(8, 14), "open", "palamut"), "not on the last closed day")
	assert_eq(String(_events(8, 15)[0]["kind"]), "open", "a season opening leads")


func test_a_closed_fish_is_flagged_and_never_runs() -> void:
	var june := _events(6, 1)
	assert_true(_has(june, "closed", "palamut"), "June: bonito is closed")
	assert_true(not _has(june, "run", "palamut"), "a closed fish is never a run")


func test_autumn_brings_the_bluefish_and_bonito_runs() -> void:
	var oct := _events(10, 15)
	assert_true(_has(oct, "run", "lufer"), "October: bluefish at its high")
	assert_true(_has(oct, "run", "palamut"), "October: bonito at its high")
	assert_true(not _has(_events(5, 15), "run", "lufer"), "not in May")


func test_one_event_per_fish_and_kind() -> void:
	var seen := {}
	for e: Dictionary in _events(10, 15):
		var key := String(e["kind"]) + String(e["species_id"])
		assert_true(not seen.has(key), "%s once" % key)
		seen[key] = true
