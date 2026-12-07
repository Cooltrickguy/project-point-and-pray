extends SceneTree
## Headless smoke test (QA). Run:
##   godot --headless --path . --script res://tests/smoke_test.gd
## Plays through The Narthex: starts each room, headshots every cultist, checks
## loot, doors and the exit, then checks that level 2 loads with the run kept.
## Also checks the Sermon's Amen Round ricochet and the dash.
## Exits 0 on pass, 1 on fail.

var _frames := 0
var _elapsed := 0.0
var _step := 0
var _wait := 0.0
var _main: Node
var _failures: Array[String] = []


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	current_scene = _main


func _gs() -> Node:
	return root.get_node("GameState")


func _enemies() -> Array:
	return get_nodes_in_group("enemies").filter(func(e): return not e.dead)


func _process(delta: float) -> bool:
	_frames += 1
	_elapsed += delta
	_wait -= delta
	if _wait > 0.0 or _frames < 20:
		return false
	match _step:
		0:
			_gs().wipe_save()
			_check(_gs().health == 100, "health starts at 100")
			_check(_gs().ammo == 8, "pistol starts with 8 rounds")
			_check(_enemies().is_empty(), "no cultists before entering a room")
			_main.level.start_room(0)
			_next(0.2)
		1:
			_check(_enemies().size() == 4, "room 1 summons 4 cultists (got %d)" % _enemies().size())
			# Amen Round: fire 6 shots at one cultist; 6th must ricochet into another.
			var p: Node = _main.player
			var es: Array = _enemies()
			var victim: Node3D = es[0]
			var hp_before := {}
			for e in es:
				hp_before[e] = e.hp
			p.shots_fired = p.AMEN_EVERY - 1
			p._amen_ricochet(victim, victim.global_position + Vector3(0, 1.2, 0))
			var others_hit := 0
			for e in es:
				if e != victim and is_instance_valid(e) and e.hp < hp_before[e]:
					others_hit += 1
			_check(others_hit == 1, "Amen Round ricochets into exactly one other cultist (hit %d)" % others_hit)
			# Dash
			var z0: float = p.global_position.z
			p.dash()
			_next(0.3)
			set_meta("z0", z0)
		2:
			var moved: float = absf(_main.player.global_position.z - float(get_meta("z0")))
			_check(moved > 3.0, "dash moves the Pastor >3 m (moved %.1f)" % moved)
			_kill_all()
			_next(0.2)
		3:
			var pickups: Array = _main.get_children().filter(func(n): return n.get_script() != null and n.get_script().resource_path.ends_with("pickup.gd"))
			_check(pickups.size() >= 4, "every kill drops at least a coin (got %d)" % pickups.size())
			_check(_gs().headshot_kills == 3, "headshots counted (Amen kill is a body shot) (got %d)" % _gs().headshot_kills)
			_next(2.0)
		4:
			_check(_main.level._doors[0].position.y > 6.0, "room 1 door rises after cleansing")
			_main.level.start_room(1)
			_next(0.2)
		5:
			var bearers: Array = _enemies().filter(func(e): return e.kind == 1)
			_check(bearers.size() == 2, "room 2 has 2 candle bearers (got %d)" % bearers.size())
			_main.player.global_position = Vector3(0, 0.5, -60)
			_next(3.0)
		6:
			var candles: Array = _main.level.get_children().filter(func(n): return n.get_script() != null and n.get_script().resource_path.ends_with("candle.gd"))
			_check(candles.size() > 0 or _gs().health < 100, "candle bearers throw candles")
			_kill_all()
			_next(0.2)
		7:
			_main.level.start_room(2)
			_next(0.2)
		8:
			_check(_enemies().size() == 7, "room 3 summons 7 cultists (got %d)" % _enemies().size())
			_kill_all()
			_next(0.3)
		9:
			_check(_main.level._exit_open, "exit cross opens after the last room")
			var coins_before: int = _gs().coins
			set_meta("coins", coins_before)
			_main.player.global_position = Vector3(0, 0.5, -110.0)
			_next(2.5)
		10:
			_check(_gs().level == 2, "walking into the cross starts level 2 (level=%d)" % _gs().level)
			_check(_gs().coins >= int(get_meta("coins")), "coins carry over to level 2")
			# Update 2: the Confessional opens between levels and pauses the game.
			var conf: Array = _main.get_children().filter(func(n): return n.get_script() != null and n.get_script().resource_path.ends_with("confessional.gd"))
			_check(conf.size() == 1, "Confessional opens after the exit")
			_check(paused, "game is paused in the Confessional")
			_gs().coins = 100
			_check(_gs().buy("mag") and _gs().buy("mag") and _gs().buy("damage"), "can buy upgrades with coins")
			_check(_gs().coins == 60, "upgrades cost 10, 20 (got %d coins left)" % _gs().coins)
			_gs().coins = 0
			_check(not _gs().buy("rate"), "cannot buy without coins")
			var cf := ConfigFile.new()
			_check(cf.load("user://save.cfg") == OK and cf.get_value("upgrades", "mag") == 2, "upgrades saved to the device")
			_check(_gs().gun_damage(25) == 30, "Wrath I gives +20%% damage (got %d)" % _gs().gun_damage(25))
			# Update 3: Reliquary skin crates (cosmetic, coins only, odds shown).
			var odds := 0
			for k in _gs().RARITIES:
				odds += _gs().RARITIES[k][1]
			_check(odds == 100, "crate odds add up to 100%% (got %d)" % odds)
			_check(_gs().open_crate().is_empty(), "cannot open a crate without coins")
			_gs().coins = 50
			var r1: Dictionary = _gs().open_crate(99)
			_check(_gs().SKINS[r1.skin].rarity == "miraculous" and r1.new, "roll 99 gives a new Miraculous relic")
			_check(_gs().coins == 25, "a crate costs 25 coins (left %d)" % _gs().coins)
			var r2: Dictionary = _gs().open_crate(99)
			_check(not r2.new and _gs().coins == 10, "a duplicate refunds 10 coins (have %d)" % _gs().coins)
			_check(_gs().equip_skin(r1.skin), "can equip an owned relic")
			_check(not _gs().equip_skin("gilded"), "cannot equip an unowned relic")
			_check(_gs().gun_damage(25) == 30, "skins are cosmetic: damage unchanged")
			var cf2 := ConfigFile.new()
			cf2.load("user://save.cfg")
			_check(cf2.get_value("reliquary", "equipped") == "hellfire", "equipped relic saved to the device")
			var rel: Node = conf[0].open_reliquary() if conf.size() == 1 else null
			set_meta("rel", rel)
			_next(0.5)
		11:
			var rel: Node = get_meta("rel")
			_check(rel != null and rel.is_inside_tree(), "Reliquary opens from the Confessional")
			if rel:
				rel._close()
			var conf: Array = _main.get_children().filter(func(n): return n.get_script() != null and n.get_script().resource_path.ends_with("confessional.gd"))
			_check(paused, "closing the Reliquary keeps the booth paused")
			if conf.size() == 1:
				conf[0]._close()
			_next(1.0)
		12:
			_check(not paused, "rising from the Confessional unpauses")
			var m: Node = current_scene
			_check(m != _main and m.player != null and m.player.ammo == 12, "level 2 Sermon has the Gluttony mag (12 rounds)")
			var mats: Dictionary = m.player._skin_mats
			_check(mats.slide.albedo_color == _gs().SKINS.hellfire.slide, "level 2 Sermon wears the equipped Hellfire skin")
			_gs().wipe_save()
			_finish()
	return false


func _kill_all() -> void:
	for e in _enemies():
		e.take_hit(999, e.global_position + Vector3(0, 1.8, 0))  # headshot


func _next(wait: float) -> void:
	_step += 1
	_wait = wait


func _finish() -> void:
	if _failures.is_empty():
		print("SMOKE TEST PASSED")
		quit(0)
	else:
		for f in _failures:
			printerr("FAIL: ", f)
		quit(1)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)
