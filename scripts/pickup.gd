extends Area3D
## Glowing loot drop. Colour language is fixed by the style guide:
##   COIN = gold, HEALTH = red, BUTTERFLY = violet (rare), CIGARETTE = ember.

enum Kind { COIN, HEALTH, BUTTERFLY, CIGARETTE }

const COLORS := {
	Kind.COIN: Color("FFC233"),
	Kind.HEALTH: Color("FF2A3A"),
	Kind.BUTTERFLY: Color("9B7BFF"),
	Kind.CIGARETTE: Color("FF7A1A"),
}

var kind: Kind = Kind.COIN
var _visual: Node3D
var _t := 0.0


func _ready() -> void:
	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.7
	col.shape = sphere
	col.position.y = 0.5
	add_child(col)

	var c: Color = COLORS[kind]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.emission_enabled = true
	mat.emission = c
	mat.emission_energy_multiplier = 2.5

	_visual = Node3D.new()
	_visual.position.y = 0.5
	add_child(_visual)
	match kind:
		Kind.COIN:
			var m := CylinderMesh.new()
			m.top_radius = 0.18
			m.bottom_radius = 0.18
			m.height = 0.04
			_add_mesh(m, mat, Vector3(90.0, 0.0, 0.0))
		Kind.HEALTH:
			var m := BoxMesh.new()
			m.size = Vector3(0.3, 0.3, 0.3)
			_add_mesh(m, mat, Vector3(45.0, 0.0, 45.0))
		Kind.BUTTERFLY:
			for side in [-1.0, 1.0]:
				var wing := BoxMesh.new()
				wing.size = Vector3(0.28, 0.02, 0.22)
				var mi := _add_mesh(wing, mat, Vector3(0.0, 0.0, 25.0 * side))
				mi.position.x = 0.15 * side
		Kind.CIGARETTE:
			var m := CylinderMesh.new()
			m.top_radius = 0.03
			m.bottom_radius = 0.03
			m.height = 0.3
			_add_mesh(m, mat, Vector3(0.0, 0.0, 90.0))

	var light := OmniLight3D.new()
	light.light_color = c
	light.light_energy = 1.5
	light.omni_range = 3.0
	_visual.add_child(light)
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_t += delta
	_visual.rotate_y(delta * 2.0)
	_visual.position.y = 0.5 + sin(_t * 3.0) * 0.1
	if kind == Kind.BUTTERFLY:
		_visual.scale.x = 0.7 + absf(sin(_t * 8.0)) * 0.3  # wing flap


func _add_mesh(mesh: PrimitiveMesh, mat: Material, rot_deg: Vector3) -> MeshInstance3D:
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.rotation_degrees = rot_deg
	_visual.add_child(mi)
	return mi


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	Sfx.play(["sfx_coin_pickup", "sfx_health_pickup", "sfx_butterfly_pickup", "sfx_cigarette_pickup"][kind], -3.0)
	match kind:
		Kind.COIN:
			GameState.add_coins(1)
		Kind.HEALTH:
			GameState.heal(20)
		Kind.BUTTERFLY:
			GameState.add_coins(5)
			GameState.heal(25)
		Kind.CIGARETTE:
			GameState.start_focus()
	queue_free()
