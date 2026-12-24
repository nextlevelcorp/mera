extends "res://tests/test_base.gd"
## The two shores of northern Greece had three fish each (audit, 2026-12-24).
## More were added from GBIF's records of the two gulfs, each with a size.


func test_thessaloniki_and_kavala_have_a_varied_water() -> void:
	for pair: Array in [["thessaloniki_paralia", 9], ["kavala_port", 8]]:
		var spot := Db.record("spot", String(pair[0]))
		assert_eq((spot["species"] as Array).size(), int(pair[1]), "%s has its fish" % pair[0])
		for e: Dictionary in spot["species"]:
			var rule := Regulations.rule(Db.database(), "gr_national", String(e["species_id"]))
			assert_true(float(rule.get("min_length_cm", 0.0)) > 0.0, "Greece has a size for %s" % e["species_id"])


func test_every_month_has_something_that_bites_there() -> void:
	for spot_id: String in ["thessaloniki_paralia", "kavala_port"]:
		var spot := Db.record("spot", spot_id)
		for month in range(1, 13):
			var here := (spot["species"] as Array).size() - Almanac.away(Db.database(), Db.constants(), spot, month).size()
			assert_true(here >= 2, "%s in month %d: %d kinds" % [spot_id, month, here])


func test_the_new_fish_are_asked_for_by_someone() -> void:
	var asked := {}
	for q: Dictionary in Quests.load_quests(NpcRoster.load_roster(WorldArea.load_area("kavala_port", Db.database())["area"])["all"], Db.database(), Db.shop())["quests"]:
		asked[q["id"]] = [q["giver"], q["need"].get("species", "")]
	assert_eq(asked.get("stavros_striped", []), ["stavros", "mirmir"], "Stavros in Thessaloniki wants striped seabream")
	assert_eq(asked.get("giorgos_saddled", []), ["giorgos", "melanur"], "Giorgos in Kavala saddled seabream")
