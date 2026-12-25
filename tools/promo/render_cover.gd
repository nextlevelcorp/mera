extends SceneTree
## Renders the title's picture with the game's name on it and nothing else,
## for whatever shows the game before it runs: the opening picture (also the
## link preview, 1200x630) and a store page's cover (630x500).
##
## xvfb-run godot --path game --rendering-driver opengl3 --script <abs path> -- HOME SKY WIDTH HEIGHT FONT OUT.png
##   HOME istanbul|sesimbra, SKY one of TitleScene.SLOTS, FONT the name's size
##
## game/assets/splash.png: istanbul evening 1200 630 150, then made small, as
## it is the first thing the page loads and the engine writes it out again:
## python3 -c "from PIL import Image; Image.open('OUT.png').convert('RGB').resize((960, 504), Image.LANCZOS).quantize(128, dither=0).save('game/assets/splash.png', optimize=True)"
var _vp := SubViewport.new()


func _initialize() -> void:
	_render.call_deferred()


func _render() -> void:
	var a := OS.get_cmdline_user_args()
	var size := Vector2i(int(a[2]), int(a[3]))
	UiTheme.install()
	_vp.size = size
	_vp.msaa_2d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	var scene := TitleScene.new()
	scene.look = a[0]
	_vp.add_child(scene)
	scene.set_sky(a[1])
	var name_label := Label.new()
	name_label.text = "Mera"
	name_label.add_theme_font_size_override("font_size", int(a[4]))
	name_label.add_theme_color_override("font_color", UiTheme.INK if not scene.is_dark() else UiTheme.PEARL)
	name_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, int(size.y * -0.01))
	_vp.add_child(name_label)
	for i in 100:   # the fish the second angler has on is up in the air
		await process_frame
	_vp.get_texture().get_image().save_png(a[5])
	quit()
