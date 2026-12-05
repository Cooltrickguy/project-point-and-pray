extends SceneTree
## Headless smoke test (QA). Run:
##   godot --headless --path . --script res://tests/smoke_test.gd
## Loads the main scene, headshots every cultist, and checks that loot drops,
## the wave clears and the next level starts. Exits 0 on pass, 1 on fail.

var _frames := 0
var _elapsed := 0.0
var _done := false
var _main: Node
var _failures: Array[String] = []


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _process(delta: float) -> bool:
	_frames += 1
	_elapsed += delta
	if _frames == 30:
		var gs := root.get_node("GameState")
		_check(gs.health == 100, "health starts at 100")
		_check(gs.ammo == 8, "pistol starts with 8 rounds")
		var enemies := _main.get_children().filter(func(n): return n.has_method("take_hit"))
		_check(enemies.size() == 5, "level 1 spawns 5 cultists (got %d)" % enemies.size())
		for e in enemies:
			e.take_hit(999, e.global_position + Vector3(0, 1.8, 0))  # headshot
	if _frames == 40:
		var pickups := _main.get_children().filter(func(n): return n is Area3D)
		_check(pickups.size() >= 5, "every kill drops at least a coin (got %d pickups)" % pickups.size())
		var gs := root.get_node("GameState")
		_check(gs.level == 2, "wave clear advances to level 2")
		_check(gs.headshot_kills == 5, "headshots counted")
	if _elapsed >= 4.0 and _frames > 40 and not _done:
		_done = true
		var enemies := _main.get_children().filter(func(n): return n.has_method("take_hit"))
		_check(enemies.size() == 6, "level 2 spawns 6 cultists (got %d)" % enemies.size())
		if _failures.is_empty():
			print("SMOKE TEST PASSED")
			quit(0)
		else:
			for f in _failures:
				printerr("FAIL: ", f)
			quit(1)
	return false


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)
