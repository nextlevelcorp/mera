extends SceneTree
## Renders game/assets/map/places/<spot id>.webp, the map's picture of each
## place: its own street with the landmark it is known by, on a clear day.
## Run (needs a display; the street is drawn, not baked):
##   xvfb-run -a -s "-screen 0 384x216x24" godot --path game --rendering-driver opengl3 --resolution 384x216 --script ../tools/map/render_places.gd
## Then import again.

const SIZE := Vector2i(384, 216)
const OUT := "res://assets/map/places/"
## The middle of each picture, in metres of the street (design fill).
const MIDDLE := {
	"galata_bridge": Vector2(48, -1.5), "sarayburnu": Vector2(56, -1.0), "moda": Vector2(45, 50), "izmir_kordon": Vector2(18, 11),
	"puerto_banus": Vector2(20, 36), "maro": Vector2(91, -1.0), "almeria_espigon": Vector2(86, 31),
	"napoli_moli": Vector2(66, -1.0), "trieste_audace": Vector2(73, -1.5), "genova_corso_italia": Vector2(94, 0.0),
	"thessaloniki_paralia": Vector2(83, 29), "kavala_port": Vector2(56, -1.0), "patras_port": Vector2(84, -2.0),
	"sesimbra_port": Vector2(49, -1.0), "lagos_pier": Vector2(23, 28), "cascais_bay": Vector2(26, 38),
	"gomera_port": Vector2(33, -1.5),
	"saint_malo": Vector2(62, -1.5),
	"anses_arlet": Vector2(54, -1.5),
}


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = SIZE
	for spot: Dictionary in Db.database()["spot"]:
		var id := String(spot["id"])
		var w := WorldScreen.new()
		w.area_id = id
		w.conditions = {"slot": "day", "month": 6, "hour": 12, "wind_dir": "N", "wind_ms": 3.0}
		root.add_child(w)
		await process_frame
		w._hud.visible = false
		w.area.signs = []   # no words in a picture
		w.area.shops = []
		w._cam.position_smoothing_enabled = false
		w._cam.zoom = Vector2.ONE
		for i in 3:
			w._cam.position = (MIDDLE[id] as Vector2) * w.area.px_per_m
			w._guide.visible = false
			await process_frame
			w._cam.position = (MIDDLE[id] as Vector2) * w.area.px_per_m
		w.set_process(false)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_webp(ProjectSettings.globalize_path(OUT + id + ".webp"), true, 0.85)
		w.free()
	quit()
