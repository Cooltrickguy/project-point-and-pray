extends CharacterBody3D
## The Pastor: first-person controller with visible arms and a starter pistol.
##
## Desktop: WASD + mouse, click to fire, R to reload, Space to jump, Shift to dash.
## Touch:   left thumb drags to move (double-tap left side to dash),
##          right thumb drags to look, on-screen FIRE / RELOAD buttons (see main.gd).

const SPEED := 7.0
const JUMP_VELOCITY := 5.0
const MOUSE_SENS := 0.0025
const TOUCH_SENS := 0.005
const MOVE_STICK_RADIUS := 80.0

# Starter pistol "Sermon". Week 1 adds its unique ability (Amen Round).
const MAG_SIZE := 8
const FIRE_RATE := 0.25       # seconds between shots
const RELOAD_TIME := 1.1
const DAMAGE := 25
const BASE_SPREAD := 0.02     # radians-ish; cigarette focus cuts this to 25%
# Amen Round: every Nth shot that hits a cultist ricochets into the nearest other one.
const AMEN_EVERY := 6
const AMEN_RANGE := 18.0
const AMEN_DAMAGE := 50

# Dash: short burst in the move direction (or forward if standing still).
const DASH_SPEED := 22.0
const DASH_TIME := 0.18
const DASH_COOLDOWN := 0.9
const DOUBLE_TAP_WINDOW := 0.3

signal amen_round(from: Vector3, to: Vector3)
signal dashed

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var camera: Camera3D
var arms: Node3D
var ammo := 0
var reloading := false
var fire_cooldown := 0.0
var shots_fired := 0
var _dash_time_left := 0.0
var _dash_cooldown := 0.0
var _dash_dir := Vector3.ZERO
var _last_left_tap := -10.0

# Screen regions owned by on-screen buttons; look/move ignores touches there.
var ui_blocked_rects: Array[Rect2] = []
# Touch fingers are tracked by POSITION, not by event index: on web builds the
# index/relative of drag events is unreliable once two fingers are down (QA bug
# W01-001: moving + looking at the same time made the camera jump).
var _move_active := false
var _move_origin := Vector2.ZERO
var _move_last := Vector2.ZERO
var _move_vector := Vector2.ZERO
var _look_active := false
var _look_last := Vector2.ZERO
const FINGER_MATCH_RADIUS := 220.0


func _ready() -> void:
	add_to_group("player")
	var col := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	col.shape = capsule
	col.position.y = 0.9
	add_child(col)

	camera = Camera3D.new()
	camera.position.y = 1.6
	camera.fov = 80.0
	camera.near = 0.02
	add_child(camera)
	camera.current = true

	arms = _build_arms()
	camera.add_child(arms)
	apply_skin()
	GameState.skin_changed.connect(apply_skin)
	ammo = mag_size()
	GameState.set_ammo(ammo, mag_size(), false)


func _unhandled_input(event: InputEvent) -> void:
	var touch := DisplayServer.is_touchscreen_available()
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look(event.relative * MOUSE_SENS)
	elif event is InputEventMouseButton and event.pressed and not touch \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		# Browsers only allow pointer lock after a click.
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventScreenTouch:
		_on_touch(event)
	elif event is InputEventScreenDrag:
		_on_drag(event)
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP_VELOCITY

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if _move_vector != Vector2.ZERO:
		input_dir = _move_vector
	var dir := transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)
	if dir.length() > 1.0:
		dir = dir.normalized()
	_dash_cooldown -= delta
	if Input.is_action_just_pressed("dash"):
		dash()
	if _dash_time_left > 0.0:
		_dash_time_left -= delta
		velocity.x = _dash_dir.x * DASH_SPEED
		velocity.z = _dash_dir.z * DASH_SPEED
	else:
		velocity.x = dir.x * SPEED
		velocity.z = dir.z * SPEED
	move_and_slide()

	fire_cooldown -= delta
	if Input.is_action_pressed("fire"):
		_try_fire()
	if Input.is_action_just_pressed("reload"):
		_reload()
	_update_viewmodel(delta)


## Burst in the current move direction (forward if not moving).
func dash() -> void:
	if _dash_cooldown > 0.0:
		return
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if _move_vector != Vector2.ZERO:
		input_dir = _move_vector
	if input_dir.length() < 0.2:
		input_dir = Vector2(0.0, -1.0)
	_dash_dir = (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	_dash_time_left = DASH_TIME
	_dash_cooldown = DASH_COOLDOWN
	var tw := create_tween()
	tw.tween_property(camera, "fov", 92.0, DASH_TIME * 0.5)
	tw.tween_property(camera, "fov", 80.0, 0.25)
	Sfx.play("sfx_dash", -3.0)
	dashed.emit()


func _look(rel: Vector2) -> void:
	_sway += rel
	_sway = _sway.limit_length(1.5)
	rotate_y(-rel.x)
	camera.rotate_x(-rel.y)
	camera.rotation.x = clampf(camera.rotation.x, deg_to_rad(-85.0), deg_to_rad(85.0))


func _on_touch(e: InputEventScreenTouch) -> void:
	if e.pressed:
		for r in ui_blocked_rects:
			if r.has_point(e.position):
				return
		var half := get_viewport().get_visible_rect().size.x * 0.5
		if e.position.x < half and not _move_active:
			var now := Time.get_ticks_msec() / 1000.0
			if now - _last_left_tap < DOUBLE_TAP_WINDOW:
				dash()
			_last_left_tap = now
			_move_active = true
			_move_origin = e.position
			_move_last = e.position
		elif e.position.x >= half and not _look_active:
			_look_active = true
			_look_last = e.position
	else:
		match _closest_finger(e.position):
			"move":
				_move_active = false
				_move_vector = Vector2.ZERO
			"look":
				_look_active = false


func _on_drag(e: InputEventScreenDrag) -> void:
	match _closest_finger(e.position):
		"move":
			_move_last = e.position
			_move_vector = ((e.position - _move_origin) / MOVE_STICK_RADIUS).limit_length(1.0)
		"look":
			var delta := e.position - _look_last
			_look_last = e.position
			_look(delta.limit_length(120.0) * TOUCH_SENS)


## Which tracked finger ("move", "look" or "") an event position belongs to.
func _closest_finger(pos: Vector2) -> String:
	var best := ""
	var best_d := FINGER_MATCH_RADIUS
	if _move_active and pos.distance_to(_move_last) < best_d:
		best = "move"
		best_d = pos.distance_to(_move_last)
	if _look_active and pos.distance_to(_look_last) < best_d:
		best = "look"
	return best


# Confessional upgrades feed the Sermon's stats.
func mag_size() -> int:
	return GameState.gun_mag(MAG_SIZE)


func _try_fire() -> void:
	if reloading or fire_cooldown > 0.0:
		return
	if ammo <= 0:
		Sfx.play("sfx_pistol_dry")
		_reload()
		return
	ammo -= 1
	Sfx.play("sfx_pistol_fire", -2.0)
	fire_cooldown = GameState.gun_fire_rate(FIRE_RATE)
	GameState.set_ammo(ammo, mag_size(), false)
	_recoil()

	# Hitscan from screen centre with a little spread.
	var spread := BASE_SPREAD * (0.25 if GameState.focus_time_left > 0.0 else 1.0)
	var centre := get_viewport().get_visible_rect().size * 0.5
	var origin := camera.project_ray_origin(centre)
	var dir := camera.project_ray_normal(centre)
	dir = (dir + Vector3(randf_range(-spread, spread), randf_range(-spread, spread), 0.0)).normalized()
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * 100.0)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	shots_fired += 1
	var is_amen := shots_fired % AMEN_EVERY == 0
	var end_point: Vector3 = hit.position if hit else origin + dir * 100.0
	_tracer(arms.global_position + arms.global_basis.z * -0.3, end_point, Color("E8E1D3"))
	if hit and hit.collider.has_method("take_hit"):
		var first: Node3D = hit.collider
		first.take_hit(GameState.gun_damage(DAMAGE), hit.position)
		if is_amen:
			_amen_ricochet(first, hit.position)
	GameState.set_amen_ready((shots_fired + 1) % AMEN_EVERY == 0)


## Amen Round: bounce from the struck cultist into the nearest other visible one.
func _amen_ricochet(first: Node3D, from: Vector3) -> void:
	var best: Node3D = null
	var best_d := AMEN_RANGE
	for e in get_tree().get_nodes_in_group("enemies"):
		if e == first or not is_instance_valid(e) or e.get("dead"):
			continue
		var target: Vector3 = e.global_position + Vector3(0.0, 1.2, 0.0)
		var d := from.distance_to(target)
		if d >= best_d:
			continue
		var q := PhysicsRayQueryParameters3D.create(from, target)
		q.exclude = [first.get_rid(), get_rid()]
		var los := get_world_3d().direct_space_state.intersect_ray(q)
		if los and los.collider == e:
			best = e
			best_d = d
	if best:
		var to := best.global_position + Vector3(0.0, 1.2, 0.0)
		_tracer(from, to, Color("FFC233"), 0.18)
		best.take_hit(GameState.gun_damage(AMEN_DAMAGE), to)
		Sfx.play("sfx_amen", -2.0, 0.0)
		amen_round.emit(from, to)


func _tracer(a: Vector3, b: Vector3, c: Color, life := 0.05) -> void:
	var mesh := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = c
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	mesh.surface_add_vertex(a)
	mesh.surface_add_vertex(b)
	mesh.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.top_level = true
	get_parent().add_child(mi)
	get_tree().create_timer(life).timeout.connect(mi.queue_free)


func _reload() -> void:
	if reloading or ammo == mag_size():
		return
	reloading = true
	GameState.set_ammo(ammo, mag_size(), true)
	var spd := GameState.reload_speed()
	Sfx.play("sfx_pistol_reload", -1.0, 0.0, spd)
	# Keyframes line up with sfx_pistol_reload: release 0.12, mag out 0.18,
	# mag in 0.58, slide back 0.80, slide home 0.96.
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.set_speed_scale(spd)  # Sloth upgrade: faster hands, sound pitched to match
	# Tilt the gun to show the mag well.
	tw.tween_property(_gun, "rotation_degrees", Vector3(18.0, 0.0, 32.0), 0.14)
	tw.tween_property(_gun, "position", _GUN_REST + Vector3(-0.04, 0.03, 0.0), 0.14)
	# Off hand lets go and drops away.
	tw.tween_property(_off_hand, "position", _OFF_REST + Vector3(-0.06, -0.28, 0.08), 0.22).set_delay(0.06)
	# Old mag falls out.
	tw.tween_property(_mag, "position", _MAG_REST + Vector3(0.0, -0.35, 0.05), 0.2).set_delay(0.12).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): _mag.visible = false).set_delay(0.3)
	# Off hand comes back with the new mag (mag rides in the hand).
	tw.tween_callback(func():
		_mag.position = _MAG_REST + Vector3(0.0, -0.3, 0.06)
		_mag.visible = true).set_delay(0.34)
	tw.tween_property(_off_hand, "position", _OFF_REST + Vector3(0.0, -0.13, 0.03), 0.22).set_delay(0.36)
	tw.tween_property(_mag, "position", _MAG_REST, 0.22).set_delay(0.36)
	# Mag seats: small jolt.
	tw.tween_property(_gun, "position", _GUN_REST + Vector3(-0.04, 0.06, 0.0), 0.05).set_delay(0.58)
	tw.tween_property(_gun, "position", _GUN_REST + Vector3(-0.03, 0.03, 0.0), 0.1).set_delay(0.63)
	# Off hand grabs the slide and racks it.
	tw.tween_property(_off_hand, "position", _OFF_REST + Vector3(0.06, 0.07, -0.02), 0.12).set_delay(0.66)
	tw.tween_property(_slide, "position:z", _SLIDE_REST_Z + 0.06, 0.12).set_delay(0.80)
	tw.tween_property(_off_hand, "position:z", _OFF_REST.z + 0.06, 0.12).set_delay(0.80)
	tw.tween_property(_slide, "position:z", _SLIDE_REST_Z, 0.04).set_delay(0.95).set_trans(Tween.TRANS_LINEAR)
	# Back to the ready pose.
	tw.tween_property(_gun, "rotation_degrees", Vector3.ZERO, 0.14).set_delay(0.96)
	tw.tween_property(_gun, "position", _GUN_REST, 0.14).set_delay(0.96)
	tw.tween_property(_off_hand, "position", _OFF_REST, 0.14).set_delay(0.96)
	await tw.finished
	ammo = mag_size()
	reloading = false
	GameState.set_ammo(ammo, mag_size(), false)


func _recoil() -> void:
	# Slide blows back, gun kicks up, muzzle flashes.
	_slide.position.z = _SLIDE_REST_Z + 0.045
	_flash.visible = true
	_flash.rotation.z = randf() * TAU
	_flash_light.visible = true
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_slide, "position:z", _SLIDE_REST_Z, 0.07)
	tw.tween_property(arms, "position:z", _ARMS_REST.z + 0.07, 0.04)
	tw.tween_property(arms, "rotation_degrees:x", 7.0, 0.04)
	tw.chain().tween_property(arms, "position:z", _ARMS_REST.z, 0.12)
	tw.parallel().tween_property(arms, "rotation_degrees:x", 0.0, 0.14)
	get_tree().create_timer(0.045).timeout.connect(func():
		_flash.visible = false
		_flash_light.visible = false)


# Bob with movement + sway against look, so the arms feel attached to a body.
func _update_viewmodel(delta: float) -> void:
	var flat := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and flat > 0.5:
		_bob_t += delta * flat * 1.4
	var bob := Vector3(sin(_bob_t) * 0.012, -abs(cos(_bob_t)) * 0.014, 0.0) * clampf(flat / SPEED, 0.0, 1.0)
	_sway = _sway.lerp(Vector2.ZERO, clampf(delta * 8.0, 0.0, 1.0))
	var target := _ARMS_REST + bob + Vector3(-_sway.x, _sway.y, 0.0) * 0.02
	arms.position.x = lerpf(arms.position.x, target.x, clampf(delta * 14.0, 0.0, 1.0))
	arms.position.y = lerpf(arms.position.y, target.y, clampf(delta * 14.0, 0.0, 1.0))


# Viewmodel: the Pastor's black-sleeved arms with white cuffs and a blued
# service pistol ("Sermon"). Built from primitives so it stays tiny on mobile;
# separate slide / mag / off-hand nodes are what the reload animates.
const _ARMS_REST := Vector3(0.17, -0.17, -0.38)
const _GUN_REST := Vector3.ZERO
const _OFF_REST := Vector3(-0.075, -0.075, 0.03)
const _MAG_REST := Vector3(0.0, -0.075, 0.05)
const _SLIDE_REST_Z := -0.06
var _gun: Node3D
var _slide: Node3D
var _mag: Node3D
var _off_hand: Node3D
var _flash: MeshInstance3D
var _flash_light: OmniLight3D
var _bob_t := 0.0
var _skin_mats := {}
var _sway := Vector2.ZERO


func _build_arms() -> Node3D:
	var root := Node3D.new()
	root.position = _ARMS_REST
	var sleeve := _mat(Color("141114"), 0.9)
	var cuff := _mat(Color("D9D2C4"), 0.8)
	var skin := _mat(Color("9A7563"), 0.7)
	var blood := _mat(Color("5C0A12"), 0.4)
	var steel := _mat(Color("26262C"), 0.35, 0.8)
	var steel_dark := _mat(Color("15151A"), 0.5, 0.6)
	var grip := _mat(Color("3A1E16"), 0.8)
	_skin_mats = {"slide": steel, "frame": steel_dark, "grip": grip}

	_gun = Node3D.new()
	root.add_child(_gun)
	# Gun hand + arm.
	_part(_gun, Vector3(0.085, 0.085, 0.42), Vector3(0.03, -0.17, 0.25), sleeve, Vector3(28, 0, 0))
	_part(_gun, Vector3(0.092, 0.092, 0.05), Vector3(0.02, -0.1, 0.08), cuff, Vector3(28, 0, 0))
	_part(_gun, Vector3(0.075, 0.085, 0.09), Vector3(0.0, -0.07, 0.03), skin)          # palm on grip
	_part(_gun, Vector3(0.02, 0.02, 0.05), Vector3(-0.028, -0.03, -0.01), skin)        # trigger finger
	_part(_gun, Vector3(0.022, 0.03, 0.03), Vector3(0.03, -0.07, 0.0), blood)          # knuckle cut
	# Pistol.
	_part(_gun, Vector3(0.04, 0.03, 0.2), Vector3(0.0, -0.005, -0.06), steel_dark)     # frame
	_part(_gun, Vector3(0.038, 0.1, 0.055), Vector3(0.0, -0.06, 0.04), grip, Vector3(-14, 0, 0))
	_slide = Node3D.new()
	_slide.position.z = _SLIDE_REST_Z
	_gun.add_child(_slide)
	_part(_slide, Vector3(0.042, 0.038, 0.22), Vector3(0.0, 0.028, 0.0), steel)
	_part(_slide, Vector3(0.01, 0.012, 0.01), Vector3(0.0, 0.052, -0.1), cuff)          # front sight
	_part(_slide, Vector3(0.03, 0.01, 0.01), Vector3(0.0, 0.052, 0.1), steel_dark)      # rear sight
	_mag = Node3D.new()
	_mag.position = _MAG_REST
	_gun.add_child(_mag)
	_part(_mag, Vector3(0.03, 0.07, 0.04), Vector3(0.0, -0.02, 0.0), steel_dark, Vector3(-14, 0, 0))
	# Muzzle flash.
	_flash = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.14, 0.14)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.albedo_color = Color(1.0, 0.75, 0.35, 0.9)
	fm.albedo_texture = _flash_texture()
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	q.material = fm
	_flash.mesh = q
	_flash.position = Vector3(0.0, 0.025, -0.2)
	_flash.visible = false
	_gun.add_child(_flash)
	_flash_light = OmniLight3D.new()
	_flash_light.light_color = Color("FFB050")
	_flash_light.light_energy = 3.0
	_flash_light.omni_range = 6.0
	_flash_light.position = Vector3(0.0, 0.03, -0.3)
	_flash_light.visible = false
	_gun.add_child(_flash_light)

	# Off hand: supports the grip at rest, does the mag swap and slide rack.
	_off_hand = Node3D.new()
	_off_hand.position = _OFF_REST
	root.add_child(_off_hand)
	_part(_off_hand, Vector3(0.085, 0.085, 0.42), Vector3(-0.07, -0.12, 0.22), sleeve, Vector3(28, -22, 0))
	_part(_off_hand, Vector3(0.092, 0.092, 0.05), Vector3(-0.025, -0.045, 0.06), cuff, Vector3(28, -22, 0))
	_part(_off_hand, Vector3(0.08, 0.07, 0.09), Vector3(0.0, 0.0, 0.0), skin, Vector3(0, -18, -20))
	return root


## Reliquary (Update 3): paint the Sermon in the equipped skin. Cosmetic only.
func apply_skin() -> void:
	var sk: Dictionary = GameState.SKINS.get(GameState.equipped_skin, GameState.SKINS.sermon)
	for part in ["slide", "frame", "grip"]:
		var m: StandardMaterial3D = _skin_mats[part]
		m.albedo_color = sk[part]
		if part != "grip":
			m.metallic = sk.metal
		m.emission_enabled = sk.glow != Color.BLACK and part == "slide"
		m.emission = sk.glow
		m.emission_energy_multiplier = 1.5


func _flash_texture() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 0.4, 0.1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t


func _part(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot_deg := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	box.material = mat
	mi.mesh = box
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _mat(c: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m
