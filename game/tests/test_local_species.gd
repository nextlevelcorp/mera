extends "res://tests/test_base.gd"
## The local fish of the later shores (2026-12-22): two-banded, striped and
## saddled seabream and the rainbow wrasse, from sourced lists for Genoa,
## Patras, Puerto Banús and Almería.

const NEW := ["karagoz", "mirmir", "melanur", "gunbaligi"]


func _species_at(spot_id: String) -> Array:
	return (Db.record("spot", spot_id)["species"] as Array).map(func(e: Dictionary) -> String: return e["species_id"])


func _kg(sp: Dictionary, cm: float) -> float:
	return float(sp["lw_a"]) * pow(cm, float(sp["lw_b"])) / 1000.0


func _size(jurisdiction: String, id: String) -> float:
	return float(Regulations.rule(Db.database(), jurisdiction, id).get("min_length_cm", 0.0))


func test_genoa_and_patras_no_longer_share_one_short_list() -> void:
	var genoa := _species_at("genova_corso_italia")
	var patras := _species_at("patras_port")
	for id: String in ["gunbaligi", "karagoz", "melanur", "mirmir", "isparoz", "iskorpit", "hani", "eskina"]:
		assert_true(genoa.has(id), "%s lives at Genoa" % id)
	for id: String in ["kefal", "karagoz", "melanur", "isparoz"]:
		assert_true(patras.has(id), "%s lives at Patras" % id)
	assert_true(not patras.has("gunbaligi"), "two records are too few to put the rainbow wrasse at Patras")
	assert_true(not genoa.has("kefal"), "and one is too few for the mullet at Genoa")
	for id: String in ["karagoz", "mirmir", "mercan"]:
		assert_true(_species_at("puerto_banus").has(id), "%s is on the Junta's list for Puerto Banús" % id)
	assert_true(_species_at("almeria_espigon").has("mirmir"), "herrera is on its list for Almería")
	for id: String in ["iskorpit", "melanur", "isparoz", "gunbaligi", "karagoz", "zargana", "mercan"]:
		assert_true(_species_at("almeria_espigon").has(id), "%s lives at Almería" % id)
	assert_true(not _species_at("almeria_espigon").has("barbunya"), "a mullet of the mud is not caught off the blocks")
	for id: String in ["sargoz", "levrek", "cipura", "karagoz", "gunbaligi", "melanur", "hani", "iskorpit", "mirmir"]:
		assert_true(_species_at("maro").has(id), "%s lives at Maro" % id)
	assert_true(_species_at("napoli_moli").has("mirmir"), "and Visit Naples names striped seabream on the piers")


func test_the_white_seabream_stays_the_fish_of_maro() -> void:
	var by := {}
	for s: Dictionary in Db.record("spot", "maro")["species"]:
		by[s["species_id"]] = s["abundance_by_month"]
	for id: String in by:
		for m in 12:
			assert_true(float(by["sargoz"][m]) >= float(by[id][m]), "the Junta's guide names sargos first: %s in month %d" % [id, m + 1])


func test_every_fish_of_a_spot_has_its_country_s_rule() -> void:
	for spot_id: String in ["genova_corso_italia", "patras_port", "puerto_banus", "almeria_espigon", "maro"]:
		var jur := String(Db.record("spot", spot_id)["jurisdiction"])
		for id: String in _species_at(spot_id):
			var r := Regulations.rule(Db.database(), jur, id)
			assert_true(r.has("min_length_cm") or r.has("no_minimum"), "%s has a rule in %s" % [id, jur])
			assert_true(float(Db.record("species", id)["length_max_cm"]) > float(r.get("min_length_cm", 0.0)), "a legal %s exists at %s" % [id, spot_id])
	assert_eq(_size("es_andalusia", "karagoz"), 18.0, "Annex IX: Diplodus vulgaris 18 cm")
	assert_eq(_size("es_andalusia", "mirmir"), 20.0, "Annex IX: Lithognathus mormyrus 20 cm")
	assert_eq(_size("es_andalusia", "mercan"), 15.0, "Annex IX: Pagellus erythrinus 15 cm")
	assert_eq(_size("es_andalusia", "isparoz"), 12.0, "Annex IX: Diplodus annularis 12 cm")
	assert_eq(_size("tr_national", "karagoz"), 18.0, "Çizelge 7: Karagöz 18 cm")
	assert_eq(_size("it_national", "gunbaligi"), 7.0, "Italy: the 7 cm juvenile rule for a fish on no list")


func test_greece_s_150_g_rule_is_turned_into_a_length() -> void:
	for id: String in ["melanur", "kefal"]:
		var sp := Db.record("species", id)
		var cm := _size("gr_national", id)
		assert_true(_kg(sp, cm) >= 0.15, "a %s of %.0f cm weighs 150 g" % [id, cm])
		assert_true(_kg(sp, cm - 1.0) < 0.15, "and one centimetre less does not")


func test_the_street_goes_by_its_own_country_s_sizes() -> void:
	Profile.open("")
	var mullet := func(spot_id: String, cm: float) -> Dictionary:
		var save := SaveGame.fresh()
		Inventory.add_fish(save, "kefal", cm, 0.17, "2026-12-22")
		var list := Regulations.species_at(Db.database(), String(Db.record("spot", spot_id)["jurisdiction"]))
		return Economy.bag_fish(save, Db.shop(), list)[0]
	assert_true(not mullet.call("patras_port", 29.0)["undersize"], "a 29 cm mullet can be sold at Patras")
	assert_true(mullet.call("galata_bridge", 29.0)["undersize"], "and not at Galata, where the size is 30 cm")
	assert_true(mullet.call("patras_port", 27.0)["undersize"], "27 cm goes back at Patras too")
	var world := WorldScreen.new()
	world.area_id = "patras_port"
	world.profile_path = ""
	world.conditions = {"slot": "day", "month": 9, "wind_dir": "N", "wind_ms": 3}
	world.setup()
	(Quests.state(Profile.save)["done"] as Array).append("fotis_lavraki")
	Inventory.add_fish(Profile.save, "kefal", 29.0, 0.17, "2026-12-22")
	world._talk.open({"id": "fotis", "name_key": "NPC_FOTIS"})
	assert_eq(String(world._talk.quest.get("id", "")), "fotis_kefalos", "Fotis asks for his mullet")
	assert_true(world._talk._info.text.contains("28"), "28 cm or more, as at Patras: %s" % world._talk._info.text)
	var sp := world._talk._wanted()
	assert_true(Quests.matching(Profile.save, world._talk.quest, sp).size() == 1, "and a 29 cm one counts")
	world.free()
	Profile.open("")


func test_weights_follow_their_studies() -> void:
	assert_near(_kg(Db.record("species", "karagoz"), 32.0), 0.57, "the heaviest two-banded seabream in Soldo (2020), 570 g", 0.06)
	assert_near(_kg(Db.record("species", "mirmir"), 32.7), 0.488, "striped seabream, 488 g", 0.05)
	assert_near(_kg(Db.record("species", "gunbaligi"), 23.0), 0.116, "rainbow wrasse, 116 g", 0.03)


func test_the_new_fish_bite_at_their_shores() -> void:
	var cond := {"slot": "day", "month": 6, "wind_dir": "SW", "wind_ms": 3}
	for row: Array in [["genova_scogliera", ["gunbaligi", "karagoz", "melanur"]], ["patras_mole", ["kefal", "karagoz", "melanur"]], ["maro_rocks", ["gunbaligi", "karagoz", "hani"]], ["almeria_sea", ["gunbaligi", "karagoz", "melanur"]]]:
		var ctx := FightSetup.build(Db.database(), "sargoz", "float", row[0], 0.5, cond)
		var w := WaitSim.new(ctx, Db.constants(), Db.database()["species"], 20.0, 1)
		for id: String in row[1]:
			assert_true(float(w._rates[id]["rate_interest"]) > 0.0, "%s takes an interest in shrimp under a float at %s" % [id, row[0]])


func test_each_new_fish_is_drawn_as_itself() -> void:
	var fish := Fish3D.new()
	var marks := {}
	for id: String in NEW:
		assert_true(LandingView.LOOKS.has(id) and Fish3D.SHAPES.has(id), "%s has colours and a shape" % id)
		marks[LandingView.LOOKS[id][3]] = true
		fish.set_species(id)
		var plain := fish.colour_at(0.5, 0.95, 0)
		var marked := false
		for i in Fish3D.RINGS:
			for up: float in [0.0, 0.25, 0.5]:
				var c := fish.colour_at(float(i) / float(Fish3D.RINGS - 1), up, 0)
				if absf(c.get_luminance() - plain.get_luminance()) > 0.15 or absf(c.r - plain.r) > 0.3:
					marked = true
		assert_true(marked, "%s shows its mark on the 3D body" % id)
	assert_eq(marks.size(), NEW.size(), "four different marks")
	fish.free()
