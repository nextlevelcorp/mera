extends RefCounted
## Minimal headless test base. Subclasses define test_* methods and call the
## assert helpers; the runner collects failures. (No test plugin yet: adding
## GUT needs the owner's approval.)

var failures: Array[String] = []


func assert_true(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func assert_eq(actual: Variant, expected: Variant, message: String) -> void:
	if actual != expected:
		failures.append("%s (expected %s, got %s)" % [message, str(expected), str(actual)])


## Relative tolerance for values above 1, absolute below.
func assert_near(actual: float, expected: float, message: String, tolerance: float = 1e-6) -> void:
	if absf(actual - expected) > tolerance * maxf(1.0, absf(expected)):
		failures.append("%s (expected %s, got %s)" % [message, str(expected), str(actual)])


## The room a panel really takes, laid out by the engine in the tree over a few
## frames: await it. (Out of the tree a panel keeps the size it had when it was
## empty, and a wrapped text its height at no width: tests that asked it there
## passed whatever it held.)
func room_of(c: Control) -> Vector2:
	var tree := Engine.get_main_loop() as SceneTree
	var parent := c.get_parent()
	var at := c.get_index() if parent != null else 0
	var shown := c.visible
	if parent != null:
		parent.remove_child(c)
	tree.root.add_child(c)
	c.visible = true   # a hidden panel is not laid out
	for i in 4:
		await tree.process_frame
	var room := c.get_combined_minimum_size()
	tree.root.remove_child(c)
	c.visible = shown
	if parent != null:
		parent.add_child(c)
		parent.move_child(c, at)
	return room
