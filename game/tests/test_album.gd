extends "res://tests/test_base.gd"
## The collection album (2026-12-18): a medal per species from the log's best
## length, the album's totals, the medal a landed fish raises and the cards.


func _k() -> Dictionary:
	return Db.constants()


func test_medals_follow_the_best_length() -> void:
	var sp := Db.record("species", "istavrit")   # usual 9.2 to 18.8 cm
	assert_eq(Album.medal_for(sp, 0.0, _k()), "none", "no fish, no medal")
	assert_eq(Album.medal_for(sp, 9.5, _k()), "bronze", "any fish is bronze")
	assert_eq(Album.medal_for(sp, 13.9, _k()), "bronze", "just under halfway is still bronze")
	assert_eq(Album.medal_for(sp, 14.0, _k()), "silver", "halfway from 9.2 to 18.8 is silver")
	assert_eq(Album.medal_for(sp, 17.4, _k()), "gold", "85% of the way is gold")
	assert_eq(Album.medal_for(sp, 30.0, _k()), "gold", "a fish past the usual largest is gold")
	assert_eq(Album.next_cm(sp, "bronze", _k()), 14.0, "silver needs 14 cm")
	assert_eq(Album.next_cm(sp, "silver", _k()), 18.0, "gold needs 18 cm (17.36 rounded up)")
	assert_eq(Album.medal_for(sp, Album.next_cm(sp, "silver", _k()), _k()), "gold", "the length named for gold earns it")
	assert_eq(Album.next_cm(sp, "gold", _k()), 0.0, "nothing after gold")


func test_silver_and_gold_are_as_rare_as_the_design_says() -> void:
	# Lengths are lo + (hi - lo) * u^2: share s comes with chance 1 - sqrt(s).
	var sp := Db.record("species", "lufer")
	var silver := 0
	var gold := 0
	var n := 10000
	for i in n:
		var u := (float(i) + 0.5) / float(n)
		var m := Album.medal_for(sp, FightController.draw_length_cm(sp, u), _k())
		if m in ["silver", "gold"]:
			silver += 1
		if m == "gold":
			gold += 1
	assert_near(float(silver) / n, 1.0 - sqrt(float(_k()["ALBUM_SILVER_SHARE"])), "silver or better about 29% of fish", 0.01)
	assert_near(float(gold) / n, 1.0 - sqrt(float(_k()["ALBUM_GOLD_SHARE"])), "gold about 8% of fish", 0.01)


func test_the_summary_counts_each_medal_once() -> void:
	var save := SaveGame.fresh()
	var all: Array = Db.database()["species"]
	var none := Album.summary(all, save, _k())
	assert_eq([int(none["caught"]), int(none["total"]), int(none["percent"])], [0, all.size(), 0], "an empty album")
	SaveGame.record_catch(save, "istavrit", 10.0, 0.01, "2026-12-18")   # bronze
	SaveGame.record_catch(save, "istavrit", 15.0, 0.03, "2026-12-18")   # now silver
	var lufer := Db.record("species", "lufer")
	SaveGame.record_catch(save, "lufer", float(lufer["length_max_cm"]), 1.0, "2026-12-18")   # gold
	var s := Album.summary(all, save, _k())
	assert_eq([int(s["caught"]), int(s["bronze"]), int(s["silver"]), int(s["gold"])], [2, 0, 1, 1], "one silver and one gold, two species")
	assert_eq(int(s["percent"]), int(floorf(100.0 * 5.0 / (3.0 * all.size()))), "silver 2 and gold 3 of 3 per species")


func test_a_landed_fish_names_the_medal_it_raised() -> void:
	var sp := Db.record("species", "istavrit")
	assert_eq(Album.raised(sp, 0.0, 10.0, _k()), "bronze", "the first fish")
	assert_eq(Album.raised(sp, 10.0, 12.0, _k()), "", "a bigger bronze raises none")
	assert_eq(Album.raised(sp, 12.0, 15.0, _k()), "silver", "into silver")
	assert_eq(Album.raised(sp, 12.0, 18.0, _k()), "gold", "straight to gold")
	assert_eq(Album.raised(sp, 18.0, 18.0, _k()), "", "nothing above gold")


func test_every_species_has_a_home_and_a_card() -> void:
	var spots: Array = Db.database()["spot"]
	for sp: Dictionary in Db.database()["species"]:
		assert_true(not Album.home_spot(spots, sp["id"]).is_empty(), "%s lives at some spot" % sp["id"])
	var save := SaveGame.fresh()
	var cards := AlbumPanel.cards(save)
	assert_eq(cards.size(), (Db.database()["species"] as Array).size(), "one card per species")
	for c: Dictionary in cards:
		var sp := Db.record("species", c["species_id"])
		assert_true(not c["caught"] and c["medal"] == "none", "nothing caught yet")
		if Almanac.is_rare(_k(), sp):
			assert_eq(c["name"], TranslationServer.translate("ALBUM_RARE_UNKNOWN"), "a rare fish is a secret: %s" % sp["id"])
		else:
			assert_eq(c["name"], TranslationServer.translate(sp["name_key"]), "a common fish shows its name")
	SaveGame.record_catch(save, "istavrit", 12.0, 0.02, "2026-12-18")
	var first: Dictionary = AlbumPanel.cards(save)[0]
	assert_true(first["caught"] and first["medal"] == "bronze", "the horse mackerel is in")
	assert_true(String(first["detail"]).begins_with(TranslationServer.translate("ALBUM_BEST") % 12.0), "its best: %s" % first["detail"])


func test_every_species_name_fits_its_card_in_every_language() -> void:
	var view := AlbumPanel.AlbumCard.new()
	var font := view.get_theme_default_font()
	var w := AlbumPanel.CARD.x - 28
	for locale: String in ["en", "tr", "es", "pt"]:
		TranslationServer.set_locale(locale)
		for sp: Dictionary in Db.database()["species"]:
			var shown := "★ " + TranslationServer.translate(sp["name_key"])
			var size := AlbumPanel.AlbumCard.fit_size(font, shown, w, 20, 14)
			assert_true(font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= w, "%s fits its card in %s" % [shown, locale])
	TranslationServer.set_locale("en")
	view.free()
