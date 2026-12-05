extends CharacterBody3D
## The Pastor: first-person controller with visible arms and a starter pistol.
##
## Desktop: WASD + mouse, click to fire, R to reload, Space to jump.
## Touch:   left thumb drags to move, right thumb drags to look,
##          on-screen FIRE / RELOAD buttons (see main.gd).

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

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var camera: Camera3D
var arms: Node3D
var ammo := MAG_SIZE
var reloading := false
var fire_cooldown := 0.0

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
	add_child(camera)
	camera.current = true

	arms = _build_arms()
	camera.add_child(arms)
	GameState.set_ammo(ammo, MAG_SIZE, false)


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
	velocity.x = dir.x * SPEED
	velocity.z = dir.z * SPEED
	move_and_slide()

	fire_cooldown -= delta
	if Input.is_action_pressed("fire"):
		_try_fire()
	if Input.is_action_just_pressed("reload"):
		_reload()


func _look(rel: Vector2) -> void:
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


func _try_fire() -> void:
	if reloading or fire_cooldown > 0.0:
		return
	if ammo <= 0:
		_reload()
		return
	ammo -= 1
	fire_cooldown = FIRE_RATE
	GameState.set_ammo(ammo, MAG_SIZE, false)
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
	if hit and hit.collider.has_method("take_hit"):
		hit.collider.take_hit(DAMAGE, hit.position)


func _reload() -> void:
	if reloading or ammo == MAG_SIZE:
		return
	reloading = true
	GameState.set_ammo(ammo, MAG_SIZE, true)
	# Placeholder reload: dip the arms out of view and back.
	var tw := create_tween()
	tw.tween_property(arms, "rotation_degrees:x", -55.0, RELOAD_TIME * 0.4)
	tw.tween_interval(RELOAD_TIME * 0.2)
	tw.tween_property(arms, "rotation_degrees:x", 0.0, RELOAD_TIME * 0.4)
	await tw.finished
	ammo = MAG_SIZE
	reloading = false
	GameState.set_ammo(ammo, MAG_SIZE, false)


func _recoil() -> void:
	var tw := create_tween()
	tw.tween_property(arms, "position:z", -0.38, 0.04)
	tw.tween_property(arms, "position:z", -0.45, 0.12)


# Grey-box arms + pistol. The Artist replaces these with real models in week 1.
func _build_arms() -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(0.22, -0.22, -0.45)
	var sleeve := _mat(Color("1A1719"))
	var skin := _mat(Color("8C6E5D"))
	var steel := _mat(Color("2B2B30"))
	_part(root, Vector3(0.09, 0.09, 0.35), Vector3(0.0, -0.05, 0.12), sleeve)   # forearm
	_part(root, Vector3(0.08, 0.1, 0.08), Vector3(0.0, -0.02, -0.06), skin)    # hand
	_part(root, Vector3(0.05, 0.08, 0.22), Vector3(0.0, 0.04, -0.12), steel)   # pistol
	return root


func _part(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	box.material = mat
	mi.mesh = box
	mi.position = pos
	parent.add_child(mi)


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	return m
