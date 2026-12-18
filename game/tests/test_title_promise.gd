extends "res://tests/test_base.gd"
## The title says what Mera is not (owner, 2026-12-11): no ads, no energy,
## no paying to catch more.


func test_the_title_carries_the_promise_in_every_language() -> void:
	var title: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	assert_true(title.get_node_or_null("Column/Promise") is Label, "a line for the promise under the tagline")
	title.free()
	for locale: String in ["en", "tr", "es", "pt"]:
		TranslationServer.set_locale(locale)
		var text := TranslationServer.translate("MAIN_PROMISE")
		assert_true(text != "MAIN_PROMISE" and text.count("·") == 2, "three promises in %s: %s" % [locale, text])
	TranslationServer.set_locale("en")
