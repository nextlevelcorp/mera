extends "res://tests/test_base.gd"
## The first real spot (owner choice 2026-11-13): the Galata Bridge data loads,
## carries its sources, and plays like the PRD asks.

var _db: Dictionary
var _k: Dictionary


func _init() -> void:
	var loaded := DataStore.load_all("res://data")
	_db = loaded["database"]
	_k = DataStore.load_constants()


func test_game_data_is_valid() -> void:
	var loaded := DataStore.load_all("res://data")
	assert_true(loaded["ok"], "res://data validates: %s" % str(loaded["errors"]))
	var turkish: Array = (_db["spot"] as Array).filter(func(s: Dictionary) -> bool: return String(s.get("jurisdiction", "tr_national")) == "tr_national")
	assert_eq(turkish.size(), 4, "four Turkish spots: the Galata Bridge, Sarayburnu (R14), İzmir Kordon (R17) and Moda (2026-11-28)")
	assert_eq(_db["spot"][0]["id"], "galata_bridge", "the Galata Bridge stays the first")


func test_sourced_fields_carry_their_sources() -> void:
	var spot: Dictionary = _db["spot"][0]
	for field: String in ["lat", "lon", "water_temp_by_month_c", "pressure"]:
		var entry: Dictionary = spot["provenance"]["fields"].get(field, {})
		assert_true(String(entry.get("source", "")) != "", "spot %s has a source" % field)
	for sp: Dictionary in _db["species"]:
		var fields: Dictionary = sp["provenance"]["fields"]
		for field: String in ["scientific_name", "length_min_cm", "length_max_cm", "lw_a", "lw_b", "regulation"]:
			assert_true(String(fields.get(field, {}).get("source", "")) != "", "%s %s has a source" % [sp["id"], field])
		# A legal minimum size, or a checked "no minimum" (owner decision 2026-11-20).
		assert_true(sp.has("regulation") and (sp["regulation"].has("min_length_cm") or sp["regulation"].get("no_minimum") == true), "%s has a checked legal size" % sp["id"])


func test_every_name_key_is_translated() -> void:
	var csv := FileAccess.get_file_as_string("res://locale/translations.csv")
	var keys := [_db["spot"][0]["name_key"]]
	for p: Dictionary in _db["spot"][0]["positions"]:
		keys.append(p["name_key"])
	for entity: String in ["species", "rod", "reel", "line", "leader", "lure", "angler"]:
		for r: Dictionary in _db[entity]:
			keys.append(r["name_key"])
	for key: String in keys:
		assert_true(csv.contains("\n%s," % key), "%s is in translations.csv" % key)
		assert_true(not key.begins_with("DEMO_"), "%s is not a demo key" % key)


func test_october_evening_wait_is_in_the_prd_band() -> void:
	var cond := {"slot": "evening", "month": 10, "wind_dir": "NE", "wind_ms": 3}
	var ctx := FightSetup.build(_db, "istavrit", "lrf", "karakoy_east", 0.5, cond)
	var w := WaitSim.new(ctx, _k, _db["species"], 15.0, 1)
	var m := w.median_wait_s()
	assert_true(m >= 20.0 and m <= 40.0, "best case at Galata: median wait %.0f s within 20-40 s (PRD F6)" % m)


func test_bonito_is_absent_in_its_closed_season() -> void:
	var cond := {"slot": "dawn", "month": 6, "wind_dir": "NE", "wind_ms": 3}
	var ctx := FightSetup.build(_db, "palamut", "spin", "karakoy_east", 0.5, cond)
	var w := WaitSim.new(ctx, _k, _db["species"], 15.0, 1)
	assert_eq(float(w._rates["palamut"]["rate_interest"]), 0.0, "no bonito in June (closed 1 April - 14 August; Zengin 2009: September to November)")


func test_every_species_can_be_fought_on_both_rigs() -> void:
	var cond := {"slot": "evening", "month": 10, "wind_dir": "NE", "wind_ms": 3}
	for sp: Dictionary in _db["species"]:
		for tackle: String in FightSetup.TACKLES:
			var ctx := FightSetup.build(_db, sp["id"], tackle, "karakoy_east", 0.7, cond)
			var c := FightController.new(ctx, _k, 3)
			var guard := 0
			while c.hud()["outcome"] == "" and guard < 20000:
				c.advance(1.0 / 30.0, {"reel": 1.0, "rod": 0.0, "drag_kg": float(ctx["reel"]["drag_max_kg"]) / 3.0})
				guard += 1
			assert_true(c.hud()["outcome"] != "", "%s on %s ends: %s" % [sp["id"], tackle, c.hud()["outcome"]])


func test_sabiki_rig_catches_horse_mackerel() -> void:
	var cond := {"slot": "evening", "month": 10, "wind_dir": "NE", "wind_ms": 3}
	var ctx := FightSetup.build(_db, "istavrit", "capari", "karakoy_east", 0.5, cond)
	assert_eq(ctx["lure"]["type"], "sabiki", "the çapari rig uses the sabiki lure")
	assert_true(not CatchModel.cast(_k, ctx["rod"], ctx["lure"], ctx["angler"], ctx["position"], cond, 1.0)["lure_out_of_range"], "the sabiki weight suits the çapari rod")
	var w := WaitSim.new(ctx, _k, _db["species"], 10.0, 1)
	assert_true(float(w._rates["istavrit"]["rate_interest"]) > 0.0, "horse mackerel are interested in the sabiki")


func test_horse_mackerel_legal_size_follows_the_2026_amendment() -> void:
	var reg: Dictionary = Db.record("species", "istavrit")["regulation"]
	assert_eq(float(reg["min_length_cm"]), 12.0, "Tebliğ 2026/26 Madde 5 lowered it from 13 to 12 cm")
	assert_eq(String(reg["as_of"]), "2026-09-16", "in force on publication")
	assert_true(String(reg["source"]).contains("2026/26"), "the amendment is cited")
	assert_eq(float(Db.record("species", "lufer")["regulation"]["min_length_cm"]), 18.0, "bluefish unchanged")
	assert_eq(float(Db.record("species", "palamut")["regulation"]["min_length_cm"]), 25.0, "bonito unchanged")


func test_picarel_joins_the_bridge_with_no_minimum_size() -> void:
	var sp := Db.record("species", "izmarit")
	assert_eq(sp["scientific_name"], "Spicara smaris", "picarel")
	assert_true(sp["regulation"]["no_minimum"] == true and not sp["regulation"].has("min_length_cm"), "not in Çizelge 7: no minimum size")
	assert_true(not Economy.is_undersize(sp, 9.5), "so no picarel is undersize")
	var at_galata := false
	for s: Dictionary in Db.record("spot", "galata_bridge")["species"]:
		at_galata = at_galata or s["species_id"] == "izmarit"
	assert_true(at_galata, "it is fished at the Galata Bridge (Zengin 2009)")
	assert_true(Economy.load_catalog(Db.database())["ok"], "and the fishmonger buys it")


func test_picarel_bites_on_a_sabiki_and_on_shrimp() -> void:
	var cond := {"slot": "dawn", "month": 10, "wind_dir": "NE", "wind_ms": 3}
	var pos: String = Db.record("spot", "galata_bridge")["positions"][0]["id"]
	for rig: String in ["capari", "float"]:
		var ctx := FightSetup.build(Db.database(), "izmarit", rig, pos, 0.5, cond)
		var wait_s := WaitSim.new(ctx, Db.constants(), Db.database()["species"], 20.0, 1).median_wait_s()
		assert_true(wait_s < 600.0, "picarel takes the %s in time (median %.0f s)" % [rig, wait_s])
