extends "res://tests/test_base.gd"
## The angler a player picks (owner, 2026-12-24): one of six, kept in the
## save's settings, the same person in the street, on the way down to the
## water, in the photo and in the hands on the rod.


func _wear(figure: String) -> void:
	Profile.open("")
	SaveGame.set_setting(Profile.save, "angler", figure)


func test_the_save_keeps_the_angler() -> void:
	var s := SaveGame.fresh()
	assert_eq(SaveGame.settings_of(s)["angler"], "", "none until the player picks one")
	assert_eq(AnglerLook.of(s)["figure"], "female-c", "then the one the game always had")
	for look: Dictionary in AnglerLook.LOOKS:
		SaveGame.set_setting(s, "angler", look["figure"])
		var read: Dictionary = SaveGame.from_data(JSON.parse_string(JSON.stringify(s)))["save"]
		assert_eq(AnglerLook.of(read)["figure"], look["figure"], "%s after reading the file" % look["figure"])
	SaveGame.set_setting(s, "angler", "nobody")
	assert_eq(AnglerLook.of(s)["figure"], "female-c", "one the game does not have is the first again")
	assert_eq(SaveGame.settings_of({"settings": {"angler": 3}})["angler"], "", "and so is a broken one")


func test_every_angler_is_whole_and_nobody_elses() -> void:
	assert_eq(AnglerLook.LOOKS.size(), 6, "six to pick from")
	var seen := {}
	for look: Dictionary in AnglerLook.LOOKS:
		var figure: String = look["figure"]
		seen[figure] = true
		assert_true(figure in PixelArt.FIGURES, "%s walks the street" % figure)
		assert_true(figure not in Stage3D.FIGURES, "%s is no neighbour at the rail" % figure)
		assert_true(ResourceLoader.exists(AnglerLook.portrait_path(figure)), "%s has a portrait" % figure)
		var person := Person3D.make(figure)
		assert_eq(person.skeleton.get_bone_count(), 21, "%s has a skeleton with two grips" % figure)
		var mesh: MeshInstance3D = person.find_children("*", "MeshInstance3D", true, false)[0]
		var tall := mesh.get_aabb().size.y
		assert_true(tall > 1.55 and tall < 1.90, "%s is %.2f m tall" % [figure, tall])
		person.free()
	assert_eq(seen.size(), 6, "each once")


func test_the_same_person_everywhere() -> void:
	_wear("male-i")
	var w := WaterView.new()
	w.set_stage("bridge")
	var a := Arrival.new(w)
	w.add_to_scene(a)
	assert_eq(a._figure.figure, "male-i", "coming down to the water")
	w.free()
	var shot := PhotoShot.new()
	assert_eq(shot._person.figure, "male-i", "in the photo")
	shot.free()
	for i in 40:
		assert_true(WorldScreen.walker(i, "male-i") != "male-i", "nobody in the street is the player's double")
	Profile.open("")


func test_the_hands_are_the_anglers_own() -> void:
	_wear("female-c")
	var light := _hand_colour()
	_wear("male-i")
	var dark := _hand_colour()
	assert_true(dark.get_luminance() < light.get_luminance() * 0.75, "a darker person has darker hands: %s, %s" % [dark, light])
	var sleeves := {}
	for look: Dictionary in AnglerLook.LOOKS:
		_wear(look["figure"])
		var arm := MeshInstance3D.new()
		arm.mesh = ArrayMesh.new()
		Rig3D.shape_arm(arm, 0.02, 0.04)
		var cols: PackedColorArray = arm.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		sleeves[cols[cols.size() / 2].to_html()] = true
		arm.free()
	assert_eq(sleeves.size(), 6, "and each their own sleeve")
	Profile.open("")


## The mean colour of the first-person right hand.
func _hand_colour() -> Color:
	var rig := Rig3D.new()
	var cols: PackedColorArray = rig._hand_r.mesh_instance.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var sum := Color(0, 0, 0)
	for c in cols:
		sum += c
	rig.free()
	return sum / float(cols.size())


func test_the_picker_offers_all_and_marks_the_one_worn() -> void:
	var picked: Array[String] = []
	var picker := AnglerPicker.new("male-j")
	picker.picked.connect(func(figure: String) -> void: picked.append(figure))
	assert_eq(picker.cards.size(), 6, "a card each")
	for figure: String in picker.cards:
		var card: Button = picker.cards[figure]
		assert_eq(card.theme_type_variation == UiTheme.PRIMARY, figure == "male-j", "%s: the one worn stands out" % figure)
		assert_true(card.custom_minimum_size.y >= UiTheme.LEAST_KEY, "a finger finds it")
	(picker.cards["female-h"] as Button).pressed.emit()
	assert_eq(picked, ["female-h"] as Array[String], "a tap says who")
	var size := picker.panel.get_combined_minimum_size()
	assert_true(size.x <= 1280.0 and size.y <= 720.0, "it fits the screen: %s" % size)
	picker.free()


## The title without its screen: what it asks a newcomer, in order.
class Title extends "res://scenes/main.gd":
	var asked: Array[String] = []

	func _ready() -> void:
		pass

	func _pick_angler(then: Callable) -> void:
		asked.append("angler")
		then.call("male-h")

	func _pick_home(then: Callable, _title_key := "", _first := "") -> void:
		asked.append("home")
		then.call("istanbul")

	func _apply_home() -> void:
		pass


func test_a_newcomer_says_who_and_then_where() -> void:
	Profile.open("")
	var title := Title.new()
	title._with_home(func(_home: Dictionary) -> void: title.asked.append("go"))
	assert_eq(title.asked, ["angler", "home", "go"] as Array[String], "who, where, and off")
	assert_eq(AnglerLook.of(Profile.save)["figure"], "male-h", "kept")
	title.asked.clear()
	title._with_home(func(_home: Dictionary) -> void: title.asked.append("go"))
	assert_eq(title.asked, ["go"] as Array[String], "asked once")
	title.free()
	Profile.open("")
