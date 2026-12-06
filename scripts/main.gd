extends Node3D
## Game controller: builds the current level, owns loot drops, the HUD,
## touch buttons, death and level-to-level flow.

const Level := preload("res://scripts/level_narthex.gd")
const Pickup := preload("res://scripts/pickup.gd")
const PlayerScript := preload("res://scripts/player.gd")
const Confessional := preload("res://scripts/confessional.gd")

const CIGARETTE_EVERY_N_HEADSHOTS := 3

var player: CharacterBody3D
var level: Node3D
var _hud := {}
var banner: Label


func _ready() -> void:
	if not GameState.continuing:
		GameState.reset()
	GameState.continuing = false
	GameState.changed.connect(_update_hud)
	GameState.player_died.connect(_on_player_died)
	_build_environment()
	player = PlayerScript.new()
	player.position = Vector3(0.0, 0.5, 1.0)
	add_child(player)
	level = Level.new()
	add_child(level)
	level.build(player)
	level.room_cleansed.connect(func(_i: int) -> void: _show_banner("CLEANSED"))
	level.level_exited.connect(_on_level_exited)
	player.amen_round.connect(func(_a: Vector3, _b: Vector3) -> void: _show_banner("AMEN"))
	_build_hud()
	Sfx.start_music()
	_show_banner("THE NARTHEX" if GameState.level == 1 else "THE NARTHEX  -  DEPTH %d" % GameState.level)


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0B0A0D")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("3A2A30")
	env.ambient_light_energy = 0.6
	env.fog_enabled = true
	env.fog_light_color = Color("1A0E12")
	env.fog_density = 0.03
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-60.0, 30.0, 0.0)
	light.light_color = Color("C9B8A8")
	light.light_energy = 0.4
	add_child(light)


## Called by the level whenever a cultist dies.
func on_enemy_died(at: Vector3, headshot: bool) -> void:
	_drop(Pickup.Kind.COIN, at)
	if randf() < 0.3:
		_drop(Pickup.Kind.HEALTH, at + Vector3(0.6, 0.0, 0.0))
	if randf() < 0.12:
		_drop(Pickup.Kind.BUTTERFLY, at + Vector3(-0.6, 0.0, 0.0))
	if headshot:
		GameState.headshot_kills += 1
		if GameState.headshot_kills % CIGARETTE_EVERY_N_HEADSHOTS == 0:
			_drop(Pickup.Kind.CIGARETTE, at + Vector3(0.0, 0.0, 0.6))


func _on_level_exited() -> void:
	# Keep coins and health, go one level deeper (harder cultists).
	var cleansed := GameState.level
	GameState.level += 1
	GameState.best_level = maxi(GameState.best_level, GameState.level)
	GameState.save()
	GameState.continuing = true
	_show_banner("DEEPER")
	await get_tree().create_timer(1.0).timeout
	await open_confessional("DEPTH %d CLEANSED" % cleansed)
	get_tree().reload_current_scene()


## Shows the Confessional upgrade shop and waits until the player rises.
func open_confessional(title: String) -> void:
	var c := Confessional.new()
	c.header = title
	add_child(c)
	await c.closed


func _drop(kind: int, at: Vector3) -> void:
	var p := Pickup.new()
	p.kind = kind
	p.position = Vector3(at.x, 0.0, at.z)
	add_child.call_deferred(p)


func _on_player_died() -> void:
	_show_banner("YOU WERE CONSUMED")
	GameState.save()  # coins survive death
	await get_tree().create_timer(1.6).timeout
	await open_confessional("YOU WERE CONSUMED")
	get_tree().reload_current_scene()


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	# Top-left: health, coins, cigarette timer.   Top-right: ammo, Amen, depth.
	var left := VBoxContainer.new()
	left.position = Vector2(22.0, 14.0)
	layer.add_child(left)
	var row := HBoxContainer.new()
	left.add_child(row)
	_hud["hp"] = _stat(row, "res://assets/art/ui/ui_health.svg")
	_hud["coins"] = _stat(row, "res://assets/art/ui/ui_coin.svg")
	_hud["smoke"] = _stat(left, "res://assets/art/ui/ui_cigarette.svg")

	var right := HBoxContainer.new()
	right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right.position = Vector2(-22.0, 14.0)
	right.alignment = BoxContainer.ALIGNMENT_END
	layer.add_child(right)
	_hud["amen"] = _text(right, "AMEN", Color("FFC233"))
	_hud["ammo"] = _stat(right, "res://assets/art/ui/ui_ammo.svg")
	_hud["depth"] = _text(right, "", Color("B3121E"))

	var cross := Label.new()
	cross.text = "+"
	cross.add_theme_font_size_override("font_size", 32)
	cross.add_theme_color_override("font_color", Color("FF2A3A"))
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.grow_horizontal = Control.GROW_DIRECTION_BOTH
	cross.grow_vertical = Control.GROW_DIRECTION_BOTH
	cross.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cross.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	layer.add_child(cross)
	_hud["cross"] = cross

	banner = Label.new()
	banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner.position.y = 90.0
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_font_size_override("font_size", 48)
	banner.add_theme_color_override("font_color", Color("B3121E"))
	banner.add_theme_color_override("font_outline_color", Color("0B0A0D"))
	banner.add_theme_constant_override("outline_size", 8)
	layer.add_child(banner)

	# Touch buttons (only drawn on touchscreens). Multitouch-safe.
	_buttons = [
		_touch_button(layer, "fire", "res://assets/art/ui/ui_fire.svg"),
		_touch_button(layer, "reload", "res://assets/art/ui/ui_reload.svg"),
		_touch_button(layer, "dash", "res://assets/art/ui/ui_dash.svg"),
	]
	# Re-place them whenever the screen changes size (fullscreen, rotation,
	# Safari's address bar hiding), so they stay pinned to the bottom-right.
	get_viewport().size_changed.connect(_layout_touch_buttons)
	_layout_touch_buttons()
	_update_hud()


var _buttons: Array[TouchScreenButton] = []


func _layout_touch_buttons() -> void:
	var size := get_viewport().get_visible_rect().size
	var rects: Array[Rect2] = [
		Rect2(size.x - 230.0, size.y - 230.0, 190.0, 190.0),  # fire
		Rect2(size.x - 350.0, size.y - 140.0, 100.0, 100.0),  # reload
		Rect2(size.x - 330.0, size.y - 270.0, 90.0, 90.0),    # dash
	]
	for i in _buttons.size():
		var b := _buttons[i]
		b.position = rects[i].position
		b.scale = rects[i].size / b.texture_normal.get_size()
	player.ui_blocked_rects.assign(rects)


func _stat(parent: Control, icon_path: String) -> Label:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var icon := TextureRect.new()
	icon.texture = load(icon_path)
	icon.custom_minimum_size = Vector2(34.0, 34.0)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.add_child(icon)
	var l := _text(box, "", Color("E8E1D3"))
	l.custom_minimum_size.x = 64.0
	parent.add_child(box)
	return l


func _text(parent: Control, t: String, c: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 28)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color("0B0A0D"))
	l.add_theme_constant_override("outline_size", 6)
	parent.add_child(l)
	return l


func _touch_button(layer: CanvasLayer, action: StringName, icon_path: String) -> TouchScreenButton:
	var b := TouchScreenButton.new()
	b.texture_normal = load(icon_path)
	b.action = action
	b.visibility_mode = TouchScreenButton.VISIBILITY_TOUCHSCREEN_ONLY
	layer.add_child(b)
	return b


func _update_hud() -> void:
	if _hud.is_empty():
		return
	_hud.hp.text = str(GameState.health)
	_hud.hp.add_theme_color_override("font_color", Color("FF2A3A") if GameState.health <= 30 else Color("E8E1D3"))
	_hud.coins.text = str(GameState.coins)
	_hud.ammo.text = "..." if GameState.reloading else "%d/%d" % [GameState.ammo, GameState.mag_size]
	_hud.amen.visible = GameState.amen_ready
	_hud.depth.text = "  LV %d" % GameState.level
	var smoking := GameState.focus_time_left > 0.0
	_hud.smoke.get_parent().visible = smoking
	_hud.smoke.text = "%ds" % ceili(GameState.focus_time_left)
	_hud.cross.add_theme_color_override("font_color", Color("FF7A1A") if smoking else Color("FF2A3A"))


func _show_banner(text: String) -> void:
	banner.text = text
	banner.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.2)
	tw.tween_property(banner, "modulate:a", 0.0, 0.6)
