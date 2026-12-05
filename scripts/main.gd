extends Node3D
## Grey-box arena for the setup build: an abstract church nave built in code,
## waves of cultists, glowing loot, and a HUD. Week 1 replaces the arena with
## the first hand-made level ("The Narthex").

const Enemy := preload("res://scripts/enemy.gd")
const Pickup := preload("res://scripts/pickup.gd")
const PlayerScript := preload("res://scripts/player.gd")

const CIGARETTE_EVERY_N_HEADSHOTS := 3

var player: CharacterBody3D
var alive_enemies := 0
var hud_label: Label
var banner: Label


func _ready() -> void:
	GameState.reset()
	GameState.changed.connect(_update_hud)
	GameState.player_died.connect(_on_player_died)
	_build_environment()
	_build_nave()
	player = PlayerScript.new()
	player.position = Vector3(0.0, 0.5, 14.0)
	add_child(player)
	_build_hud()
	_spawn_wave()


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


func _build_nave() -> void:
	var stone := _mat(Color("1E1B1F"))
	var blood := _mat(Color("5C0A12"))
	var bone := _mat(Color("E8E1D3"))
	_box(Vector3(40.0, 1.0, 40.0), Vector3(0.0, -0.5, 0.0), stone)      # floor
	_box(Vector3(40.0, 10.0, 1.0), Vector3(0.0, 5.0, -20.0), stone)     # walls
	_box(Vector3(40.0, 10.0, 1.0), Vector3(0.0, 5.0, 20.0), stone)
	_box(Vector3(1.0, 10.0, 40.0), Vector3(-20.0, 5.0, 0.0), stone)
	_box(Vector3(1.0, 10.0, 40.0), Vector3(20.0, 5.0, 0.0), stone)
	for z in [-10.0, -2.0, 6.0]:                                         # leaning pillars
		for x in [-7.0, 7.0]:
			var p := _box(Vector3(1.2, 9.0, 1.2), Vector3(x, 4.5, z), stone)
			p.rotation_degrees.z = 6.0 * signf(x)
	_box(Vector3(6.0, 1.2, 2.0), Vector3(0.0, 0.6, -16.0), blood)        # altar
	_box(Vector3(0.4, 6.0, 0.4), Vector3(0.0, 4.2, -17.0), bone)         # broken cross
	var arm := _box(Vector3(3.0, 0.4, 0.4), Vector3(0.3, 5.6, -17.0), bone)
	arm.rotation_degrees.z = -18.0
	var altar_light := OmniLight3D.new()
	altar_light.light_color = Color("B3121E")
	altar_light.light_energy = 3.0
	altar_light.omni_range = 12.0
	altar_light.position = Vector3(0.0, 3.0, -15.0)
	add_child(altar_light)


func _spawn_wave() -> void:
	var count := 4 + GameState.level
	alive_enemies = count
	for i in count:
		var e := Enemy.new()
		e.max_hp = 50 + (GameState.level - 1) * 15
		e.speed = 3.0 + (GameState.level - 1) * 0.3
		e.target = player
		e.position = Vector3(randf_range(-16.0, 16.0), 0.2, randf_range(-17.0, -4.0))
		e.died.connect(_on_enemy_died)
		add_child(e)
	_show_banner("LEVEL %d" % GameState.level)


func _on_enemy_died(at: Vector3, headshot: bool) -> void:
	_drop(Pickup.Kind.COIN, at)
	if randf() < 0.3:
		_drop(Pickup.Kind.HEALTH, at + Vector3(0.6, 0.0, 0.0))
	if randf() < 0.12:
		_drop(Pickup.Kind.BUTTERFLY, at + Vector3(-0.6, 0.0, 0.0))
	if headshot:
		GameState.headshot_kills += 1
		if GameState.headshot_kills % CIGARETTE_EVERY_N_HEADSHOTS == 0:
			_drop(Pickup.Kind.CIGARETTE, at + Vector3(0.0, 0.0, 0.6))
	alive_enemies -= 1
	if alive_enemies <= 0:
		GameState.level += 1
		_show_banner("CLEANSED")
		get_tree().create_timer(2.5).timeout.connect(_spawn_wave)


func _drop(kind: int, at: Vector3) -> void:
	var p := Pickup.new()
	p.kind = kind
	p.position = Vector3(at.x, 0.0, at.z)
	add_child.call_deferred(p)


func _on_player_died() -> void:
	_show_banner("YOU WERE CONSUMED")
	get_tree().create_timer(2.0).timeout.connect(get_tree().reload_current_scene)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud_label = Label.new()
	hud_label.position = Vector2(24.0, 18.0)
	hud_label.add_theme_font_size_override("font_size", 26)
	hud_label.add_theme_color_override("font_color", Color("E8E1D3"))
	layer.add_child(hud_label)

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

	banner = Label.new()
	banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner.position.y = 90.0
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_font_size_override("font_size", 48)
	banner.add_theme_color_override("font_color", Color("B3121E"))
	layer.add_child(banner)

	# Touch buttons (only drawn on touchscreens). Multitouch-safe.
	var size := get_viewport().get_visible_rect().size
	var fire_rect := Rect2(size.x - 220.0, size.y - 220.0, 180.0, 180.0)
	var reload_rect := Rect2(size.x - 330.0, size.y - 130.0, 90.0, 90.0)
	_touch_button(layer, fire_rect, "fire", Color(0.7, 0.07, 0.12, 0.45))
	_touch_button(layer, reload_rect, "reload", Color(0.9, 0.88, 0.83, 0.3))
	player.ui_blocked_rects.assign([fire_rect, reload_rect])
	_update_hud()


func _touch_button(layer: CanvasLayer, rect: Rect2, action: StringName, color: Color) -> void:
	var img := Image.create_empty(int(rect.size.x), int(rect.size.y), false, Image.FORMAT_RGBA8)
	img.fill(color)
	var b := TouchScreenButton.new()
	b.texture_normal = ImageTexture.create_from_image(img)
	b.action = action
	b.visibility_mode = TouchScreenButton.VISIBILITY_TOUCHSCREEN_ONLY
	b.position = rect.position
	layer.add_child(b)


func _update_hud() -> void:
	if hud_label == null:
		return
	var ammo_text := "RELOADING" if GameState.reloading else "%d / %d" % [GameState.ammo, GameState.mag_size]
	var text := "HP %d   COINS %d   AMMO %s   LV %d" % [GameState.health, GameState.coins, ammo_text, GameState.level]
	if GameState.focus_time_left > 0.0:
		text += "\nLAST SMOKE %ds" % ceili(GameState.focus_time_left)
	hud_label.text = text


func _show_banner(text: String) -> void:
	banner.text = text
	banner.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.2)
	tw.tween_property(banner, "modulate:a", 0.0, 0.6)


func _box(size: Vector3, pos: Vector3, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	mi.mesh = mesh
	body.add_child(mi)
	body.position = pos
	add_child(body)
	return body


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m
