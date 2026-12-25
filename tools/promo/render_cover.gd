extends SceneTree
## Renders the title's picture (TitleWater) with the game's name on it and
## nothing else, for whatever shows the game before it runs: the opening
## picture (also the link preview) and a store page's cover (630x500).
##
## xvfb-run godot --path game --rendering-driver opengl3 --script <abs path> -- HOME SKY WIDTH HEIGHT PLACE OUT.png
##   HOME istanbul|sesimbra, SKY one of TitleScene.SLOTS,
##   PLACE corner (where the title has the name) or water (large, under the
##   surface: for a narrow picture)
##
## game/assets/splash.png: sesimbra evening 1200 630 corner, then made small,
## as it is the first thing the page loads and the engine writes it out again:
## python3 -c "from PIL import Image; Image.open('OUT.png').convert('RGB').resize((960, 504), Image.LANCZOS).quantize(160, dither=0).save('game/assets/splash.png', optimize=True)"
const TALL := 720.0   ## the title's own pixels
const MONTH := 7

var _vp := SubViewport.new()


func _initialize() -> void:
	_render.call_deferred()


func _render() -> void:
	var a := OS.get_cmdline_user_args()
	var size := Vector2i(int(a[2]), int(a[3]))
	Profile.open("")
	UiTheme.install()
	_vp.size = size
	_vp.size_2d_override = Vector2i(roundi(TALL * size.x / size.y), int(TALL))
	_vp.size_2d_override_stretch = true
	_vp.msaa_2d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	var view := TitleWater.new()
	view.look = a[0]
	_vp.add_child(view)
	view.set_life(Almanac.today(Db.database(), Db.constants(), Db.record("spot", "galata_bridge" if a[0] == "istanbul" else "sesimbra_port"), MONTH, a[1])["species"])
	view.set_sky(a[1])
	view._t = 6.0
	var mark := Wordmark.new()
	var in_water := a[4] == "water"
	mark.set_height(112.0 if in_water else Wordmark.X)
	mark.position = Vector2((_vp.size_2d_override.x - mark.size.x) * 0.5, 510.0) if in_water else Vector2(44, 30) - Wordmark.MARGIN * Wordmark.X
	var light := in_water or view.is_dark()
	mark.set_ink(UiTheme.PEARL if light else UiTheme.INK, Color(UiTheme.INK if light else UiTheme.PEARL, 0.5))
	_vp.add_child(mark)
	for i in 8:
		await process_frame
	_vp.get_texture().get_image().save_png(a[5])
	quit()
