extends "res://tests/test_base.gd"
## Guards the technical decisions in docs/project_spec.md section 6.1.


func test_design_space_and_stretch() -> void:
	assert_eq(ProjectSettings.get_setting("display/window/size/viewport_width"), 1280, "design width")
	assert_eq(ProjectSettings.get_setting("display/window/size/viewport_height"), 720, "design height")
	assert_eq(ProjectSettings.get_setting("display/window/stretch/mode"), "canvas_items", "stretch mode")
	assert_eq(ProjectSettings.get_setting("display/window/stretch/aspect"), "expand", "stretch aspect")


func test_landscape_only() -> void:
	# 0 = landscape
	assert_eq(ProjectSettings.get_setting("display/window/handheld/orientation"), 0, "orientation")


func test_compatibility_renderer() -> void:
	assert_eq(ProjectSettings.get_setting("rendering/renderer/rendering_method"), "gl_compatibility", "renderer")


func test_main_scene_exists() -> void:
	var path: String = ProjectSettings.get_setting("application/run/main_scene")
	assert_true(ResourceLoader.exists(path), "main scene exists: %s" % path)


func test_web_preset_is_single_threaded() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://export_presets.cfg"), OK, "export_presets.cfg loads")
	var found := false
	for section in cfg.get_sections():
		if cfg.get_value(section, "platform", "") == "Web":
			found = true
			var options := section + ".options"
			assert_eq(cfg.get_value(options, "variant/thread_support"), false, "web export is single-threaded")
			assert_eq(cfg.get_value(options, "variant/extensions_support"), false, "web export has no GDExtension")
	assert_true(found, "a Web export preset exists")


## What a search or a shared link says of the game: the same sentence in
## both, with as many shores as there are (owner, 2026-12-25).
func test_the_page_and_the_shared_link_speak_of_every_shore() -> void:
	var cfg := ConfigFile.new()
	cfg.load("res://export_presets.cfg")
	var head := String(cfg.get_value("preset.0.options", "html/head_include", ""))
	var said := RegEx.create_from_string("(?:name=\"description\"|property=\"og:description\") content=\"([^\"]*)\"").search_all(head)
	assert_eq(said.size(), 2, "the page and the link each have their words")
	for m in said:
		assert_eq(m.get_string(1), "Free in your browser: fish from %d real shores in six countries. Real places, real fish, no ads." % Db.database()["spot"].size(), "the words the owner chose")
	# The picture a shared link shows is the opening picture itself.
	var picture := Image.load_from_file("res://assets/splash.png")
	for side: Array in [["width", picture.get_width()], ["height", picture.get_height()]]:
		assert_true(head.contains("og:image:%s\" content=\"%d\"" % side), "the link gives the picture's %s: %d" % side)
