class_name UiFeel
extends RefCounted
## Small motion and sound for every control (owner, 2026-12-12: "fun but
## professional"): a key gives a short squash and a soft pop when pressed,
## and a sheet (a PanelContainer) eases in when it opens. One hook on the
## scene tree reaches every button and panel, so no screen has to ask.
## The pop is generated (CueSynth "tap"): no recording, no licence.

const PRESS_SCALE := Vector2(0.95, 0.95)
const PRESS_S := 0.07
const RELEASE_S := 0.16
const OPEN_FROM := Vector2(0.94, 0.94)
const OPEN_S := 0.18
const TAP_DB := -16.0

static var _player: AudioStreamPlayer


## Hooks the tree once: every button and panel added from now on, and those
## already in it.
static func install(tree: SceneTree) -> void:
	if tree.node_added.is_connected(_on_node_added):
		return
	AudioBuses.ensure()
	_player = AudioStreamPlayer.new()
	_player.stream = CueSynth.make("tap")
	_player.volume_db = TAP_DB
	_player.bus = AudioBuses.INTERFACE
	tree.root.add_child.call_deferred(_player)
	tree.node_added.connect(_on_node_added)
	for n: Node in tree.root.find_children("*", "Control", true, false):
		_on_node_added(n)


static func _on_node_added(n: Node) -> void:
	if n is BaseButton:
		var b := n as BaseButton
		if not b.button_down.is_connected(_press.bind(b)):
			b.button_down.connect(_press.bind(b))
			b.button_up.connect(_release.bind(b))
	elif n is PanelContainer:
		var p := n as PanelContainer
		if not p.visibility_changed.is_connected(_open.bind(p)):
			p.visibility_changed.connect(_open.bind(p))


static func _press(b: BaseButton) -> void:
	if not b.is_inside_tree():
		return
	b.pivot_offset = b.size * 0.5
	b.create_tween().tween_property(b, "scale", PRESS_SCALE, PRESS_S).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _player and _player.is_inside_tree():
		_player.play()


static func _release(b: BaseButton) -> void:
	if not b.is_inside_tree():
		return
	b.create_tween().tween_property(b, "scale", Vector2.ONE, RELEASE_S).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


static func _open(p: PanelContainer) -> void:
	if not p.visible or not p.is_inside_tree():
		return
	p.pivot_offset = p.size * 0.5
	p.scale = OPEN_FROM
	p.modulate.a = 0.0
	var t := p.create_tween().set_parallel(true)
	t.tween_property(p, "scale", Vector2.ONE, OPEN_S).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(p, "modulate:a", 1.0, OPEN_S * 0.8)
