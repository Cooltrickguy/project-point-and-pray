extends Node3D
## Level 1: "The Narthex". Three rooms joined by corridors. Entering a room
## seals you in and summons its cultists; cleansing the room raises the next
## door. Behind the final altar a red cross opens the way to the next level.
##
## Layout runs down -Z (the Pastor starts at z = 0 facing -Z).

signal room_started(index: int)
signal room_cleansed(index: int)
signal level_exited

const Enemy := preload("res://scripts/enemy.gd")

const WALL_H := 9.0

# Each room: x half-width, z start (near), z end (far), and its encounter.
# Encounter entries: [kind, x, z] in level space.
const ROOMS := [
	{"hw": 12.0, "z0": -12.0, "z1": -36.0, "spawns": [
		[0, -8.0, -30.0], [0, 8.0, -30.0], [0, -4.0, -34.0], [0, 4.0, -34.0]]},
	{"hw": 14.0, "z0": -50.0, "z1": -74.0, "spawns": [
		[0, -10.0, -68.0], [0, 10.0, -68.0], [1, -11.0, -72.0], [1, 11.0, -72.0], [0, 0.0, -72.0]]},
	{"hw": 14.0, "z0": -84.0, "z1": -112.0, "spawns": [
		[0, -9.0, -100.0], [0, 9.0, -100.0], [1, -12.0, -108.0], [1, 12.0, -108.0],
		[0, -4.0, -106.0], [0, 4.0, -106.0], [1, 0.0, -110.0]]},
]

var player: Node3D
var _doors: Array[Node3D] = []        # door i sits at the far end of room i
var _alive := [0, 0, 0]
var _started := [false, false, false]
var _exit_open := false
var _mats := {}


func build(p: Node3D) -> void:
	player = p
	_mats = {
		"stone": _tex_mat("tex_wall_church_bricks", Color("5A4C52"), 0.95, 0.5),
		"floor": _tex_mat("tex_floor_marble", Color("4A3F44"), 0.55, 0.4),
		"pillar": _tex_mat("tex_pillar_blocks", Color("6A5A5E"), 0.9, 0.5),
		"ceiling": _tex_mat("tex_wall_slates", Color("3A3036"), 0.95, 0.4),
		"wood": _tex_mat("tex_wood_dark", Color("7A4A40"), 0.8, 0.6),
		"blood": _mat(Color("5C0A12"), 0.6),
		"bone": _mat(Color("E8E1D3"), 0.8),
		"door": _tex_mat("tex_wood_dark", Color("8A2A30"), 0.7, 0.6),
	}
	# Entry corridor
	_corridor(3.0, 4.0, -12.0, false)
	# Rooms and the corridors between them
	for i in ROOMS.size():
		var r: Dictionary = ROOMS[i]
		_room(r.hw, r.z0, r.z1, i)
		_room_trigger(i, r.hw, r.z0, r.z1)
	_corridor(2.5, -36.0, -50.0, true)
	_corridor(2.5, -74.0, -84.0, true)
	_dressing()


func _process(_delta: float) -> void:
	if player == null:
		return
	# Exit: walk into the open red cross behind the altar.
	if _exit_open and player.global_position.distance_to(Vector3(0.0, 1.0, -110.5)) < 2.2:
		_exit_open = false
		level_exited.emit()


# --- encounters -------------------------------------------------------------

func _room_trigger(i: int, hw: float, z0: float, z1: float) -> void:
	var a := Area3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	# Trigger a few metres inside the room so the Pastor is committed.
	box.size = Vector3(hw * 2.0, 4.0, absf(z1 - z0) - 6.0)
	col.shape = box
	a.add_child(col)
	a.position = Vector3(0.0, 2.0, (z0 + z1) * 0.5 + 1.0)
	a.body_entered.connect(func(b: Node3D) -> void:
		if b.is_in_group("player"):
			start_room(i))
	add_child(a)


## Summon room i's cultists (idempotent). Public so QA tests can drive it.
func start_room(i: int) -> void:
	if _started[i]:
		return
	_started[i] = true
	var spawns: Array = ROOMS[i].spawns
	_alive[i] = spawns.size()
	for s in spawns:
		var e := Enemy.new()
		e.kind = s[0]
		e.max_hp = 50 + (GameState.level - 1) * 15
		e.speed = 3.0 + (GameState.level - 1) * 0.3
		e.target = player
		e.position = Vector3(s[1], 0.2, s[2])
		e.died.connect(func(at: Vector3, headshot: bool) -> void: _on_enemy_died(i, at, headshot))
		add_child(e)
		_summon_flash(e.position)
	room_started.emit(i)


func _on_enemy_died(i: int, at: Vector3, headshot: bool) -> void:
	get_parent().on_enemy_died(at, headshot)
	_alive[i] -= 1
	if _alive[i] <= 0:
		room_cleansed.emit(i)
		_open_door(i)


func _open_door(i: int) -> void:
	if i < _doors.size():
		var d := _doors[i]
		Sfx.play_at("sfx_door_open", d.global_position + Vector3(0, 1.5, 0))
		var tw := create_tween()
		tw.tween_property(d, "position:y", d.position.y + WALL_H, 1.6).set_trans(Tween.TRANS_QUAD)
	else:
		_open_exit()


func _open_exit() -> void:
	_exit_open = true
	var glow := OmniLight3D.new()
	glow.light_color = Color("FF2A3A")
	glow.light_energy = 6.0
	glow.omni_range = 10.0
	glow.position = Vector3(0.0, 2.0, -110.0)
	add_child(glow)
	var mat := _mat(Color("FF2A3A"), 0.2)
	mat.emission_enabled = true
	mat.emission = Color("FF2A3A")
	mat.emission_energy_multiplier = 4.0
	_mesh_box(Vector3(0.5, 3.6, 0.3), Vector3(0.0, 1.9, -110.5), mat)
	_mesh_box(Vector3(2.2, 0.5, 0.3), Vector3(0.0, 2.8, -110.5), mat)


func _summon_flash(at: Vector3) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color("B3121E")
	l.light_energy = 5.0
	l.omni_range = 4.0
	l.position = at + Vector3(0.0, 1.0, 0.0)
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.6)
	tw.tween_callback(l.queue_free)


# --- geometry ---------------------------------------------------------------

func _room(hw: float, z0: float, z1: float, i: int) -> void:
	var length := absf(z1 - z0)
	var cz := (z0 + z1) * 0.5
	_box(Vector3(hw * 2.0, 1.0, length), Vector3(0.0, -0.5, cz), _mats.floor)
	_box(Vector3(1.0, WALL_H, length), Vector3(-hw - 0.5, WALL_H * 0.5, cz), _mats.stone)
	_box(Vector3(1.0, WALL_H, length), Vector3(hw + 0.5, WALL_H * 0.5, cz), _mats.stone)
	# Near wall with doorway, far wall with doorway (+ door) or solid (last room).
	_wall_with_gap(hw, z0, 3.0 if i == 0 else 2.5)
	if i < ROOMS.size() - 1:
		_wall_with_gap(hw, z1, 2.5)
		var door := _box(Vector3(5.0, WALL_H, 0.6), Vector3(0.0, WALL_H * 0.5, z1), _mats.door)
		_doors.append(door)
	else:
		_box(Vector3(hw * 2.0, WALL_H, 1.0), Vector3(0.0, WALL_H * 0.5, z1 - 0.5), _mats.stone)
	# Leaning pillars down both sides.
	var z := z0 - 5.0
	while z > z1 + 4.0:
		for side in [-1.0, 1.0]:
			var p := _box(Vector3(1.2, WALL_H, 1.2), Vector3(side * (hw - 3.5), WALL_H * 0.5, z), _mats.pillar)
			p.rotation_degrees.z = 5.0 * side
		z -= 7.0
	var key := OmniLight3D.new()
	key.light_color = Color("B3121E")
	key.light_energy = 2.2
	key.omni_range = hw * 1.6
	key.position = Vector3(0.0, WALL_H - 2.0, cz)
	add_child(key)


func _corridor(hw: float, z0: float, z1: float, bloodlit: bool) -> void:
	var length := absf(z1 - z0)
	var cz := (z0 + z1) * 0.5
	_box(Vector3(hw * 2.0, 1.0, length), Vector3(0.0, -0.5, cz), _mats.floor)
	_box(Vector3(1.0, WALL_H, length), Vector3(-hw - 0.5, WALL_H * 0.5, cz), _mats.stone)
	_box(Vector3(1.0, WALL_H, length), Vector3(hw + 0.5, WALL_H * 0.5, cz), _mats.stone)
	_box(Vector3(hw * 2.0 + 2.0, 1.0, length), Vector3(0.0, WALL_H, cz), _mats.ceiling)  # low ceiling
	if z0 > 0.0:
		_box(Vector3(hw * 2.0, WALL_H, 1.0), Vector3(0.0, WALL_H * 0.5, z0 + 0.5), _mats.stone)
	if not bloodlit:
		# Entry: wall candles so the first steps are readable.
		var zc := z0 - 2.0
		while zc > z1:
			for side in [-1.0, 1.0]:
				var c := OmniLight3D.new()
				c.light_color = Color("FF9A4A")
				c.light_energy = 1.3
				c.omni_range = 4.5
				c.position = Vector3(side * (hw - 0.3), 2.2, zc)
				add_child(c)
			zc -= 5.0
	if bloodlit:
		var z := z0 - 2.0
		while z > z1:
			var l := OmniLight3D.new()
			l.light_color = Color("FF2A3A")
			l.light_energy = 1.6
			l.omni_range = 5.0
			l.position = Vector3(0.0, 3.0, z)
			add_child(l)
			# blood streak on the floor
			_mesh_box(Vector3(randf_range(0.6, 1.4), 0.02, randf_range(1.5, 3.0)),
				Vector3(randf_range(-1.0, 1.0), 0.01, z), _mats.blood)
			z -= 5.0


func _wall_with_gap(hw: float, z: float, gap_hw: float) -> void:
	var seg := hw - gap_hw
	_box(Vector3(seg, WALL_H, 1.0), Vector3(-gap_hw - seg * 0.5, WALL_H * 0.5, z), _mats.stone)
	_box(Vector3(seg, WALL_H, 1.0), Vector3(gap_hw + seg * 0.5, WALL_H * 0.5, z), _mats.stone)
	_box(Vector3(gap_hw * 2.0, 3.0, 1.0), Vector3(0.0, WALL_H - 1.5, z), _mats.stone)  # lintel


func _dressing() -> void:
	# Room 2: broken pews for cover.
	for row in 3:
		for side in [-1.0, 1.0]:
			var pew := _box(Vector3(5.0, 1.0, 0.8), Vector3(side * 5.0, 0.5, -56.0 - row * 5.0), _mats.wood)
			pew.rotation_degrees.y = randf_range(-12.0, 12.0)
	# Room 3: blood altar and broken cross.
	_box(Vector3(6.0, 1.2, 2.0), Vector3(0.0, 0.6, -106.0), _mats.blood)
	_box(Vector3(0.4, 6.0, 0.4), Vector3(0.0, 4.2, -108.5), _mats.bone)
	var arm := _box(Vector3(3.0, 0.4, 0.4), Vector3(0.3, 5.6, -108.5), _mats.bone)
	arm.rotation_degrees.z = -18.0
	# Floating abstract slabs overhead in every room.
	for r in ROOMS:
		for k in 4:
			var slab := _mesh_box(Vector3(randf_range(2.0, 5.0), 0.3, randf_range(1.0, 3.0)),
				Vector3(randf_range(-r.hw + 3.0, r.hw - 3.0), randf_range(6.0, 8.0), randf_range(r.z1 + 3.0, r.z0 - 3.0)),
				_mats.bone if k == 0 else _mats.stone)
			slab.rotation_degrees = Vector3(randf_range(-25.0, 25.0), randf_range(0.0, 180.0), randf_range(-25.0, 25.0))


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


func _mesh_box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	mi.mesh = mesh
	mi.position = pos
	add_child(mi)
	return mi


func _mat(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


## Textured material: Poly Haven CC0 albedo + normal, world-space triplanar UVs
## so boxes of any size keep a consistent texel density.
func _tex_mat(tex_name: String, tint: Color, rough: float, uv_scale: float) -> StandardMaterial3D:
	var m := _mat(tint, rough)
	var base := "res://assets/art/textures/%s" % tex_name
	m.albedo_texture = load(base + ".jpg")
	m.normal_enabled = true
	m.normal_texture = load(base + "_normal.jpg")
	m.normal_scale = 1.2
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * uv_scale
	return m
