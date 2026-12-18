extends "res://tests/test_base.gd"
## Every key in the translation table must exist in en, tr, es and pt.

const CSV_PATH := "res://locale/translations.csv"
const LANGUAGES: Array[String] = ["en", "tr", "es", "pt"]


func test_all_keys_translated() -> void:
	var file := FileAccess.open(CSV_PATH, FileAccess.READ)
	assert_true(file != null, "translation table opens")
	if file == null:
		return
	var header := file.get_csv_line()
	assert_eq(Array(header), ["keys"] + LANGUAGES, "csv header")
	var rows := 0
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() == 1 and row[0] == "":
			continue
		rows += 1
		assert_eq(row.size(), header.size(), "column count for key %s" % row[0])
		for i in range(1, row.size()):
			assert_true(row[i].strip_edges() != "", "key %s has %s text" % [row[0], header[i]])
	assert_true(rows > 0, "translation table has rows")


func test_translations_loaded_in_engine() -> void:
	assert_true(not TranslationServer.get_loaded_locales().is_empty(), "translations are loaded")


func test_portuguese_is_loaded() -> void:
	assert_true("pt" in TranslationServer.get_loaded_locales(), "the pt table is registered in project.godot")


func test_every_language_formats_like_english() -> void:
	var file := FileAccess.open(CSV_PATH, FileAccess.READ)
	var header := file.get_csv_line()
	var spec := RegEx.create_from_string("%[-+ 0#]*\\d*(?:\\.\\d+)?[dsfx]")
	var keys := {}
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() < header.size():
			continue
		keys[row[0]] = _specs(spec, row[1])
		for i in range(2, row.size()):
			assert_eq(_specs(spec, row[i]), keys[row[0]], "%s in %s takes the same values as in en" % [row[0], header[i]])
	for k: String in keys:
		if k.ends_with("_ONE"):
			var base := k.trim_suffix("_ONE")
			assert_true(keys.has(base), "%s has a base key" % k)
			assert_eq(keys.get(base, []), keys[k], "%s takes the same values as %s" % [k, base])


func test_a_count_of_one_reads_in_the_singular() -> void:
	var cases := {"en": ["1 coin", "2 coins"], "es": ["1 moneda", "2 monedas"], "pt": ["1 moeda", "2 moedas"], "tr": ["1 jeton", "2 jeton"]}
	for locale: String in cases:
		TranslationServer.set_locale(locale)
		assert_eq(Plural.text("MONEY_FMT", 1), cases[locale][0], "one coin in %s" % locale)
		assert_eq(Plural.text("MONEY_FMT", 2), cases[locale][1], "two coins in %s" % locale)
	TranslationServer.set_locale("en")
	assert_eq(Plural.key("WORLD_BAG", 0), "WORLD_BAG", "zero takes the plural")
	assert_eq(Plural.key("LURE_LOST", 1), "LURE_LOST", "a key without a _ONE sibling serves every count")


func _specs(spec: RegEx, text: String) -> Array:
	var out: Array = []
	for m: RegExMatch in spec.search_all(text.replace("%%", "")):
		out.append(m.get_string())
	return out
