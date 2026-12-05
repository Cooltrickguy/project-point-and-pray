extends Area3D
## A burning candle lobbed by a Candle Bearer. Simple ballistic arc; hurts the
## Pastor on contact and gutters out when it hits the floor.

const DAMAGE := 12
const FLIGHT_TIME := 0.9

var velocity := Vector3.ZERO
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _life := 4.0


## Velocity that lands a lob on `to` after FLIGHT_TIME seconds.
static func lob_velocity(from: Vector3, to: Vector3) -> Vector3:
	var g: float = ProjectSettings.get_setting("physics/3d/default_gravity")
	var v := (to - from) / FLIGHT_TIME
	v.y += 0.5 * g * FLIGHT_TIME
	return v


func _ready() -> void:
	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.35
	col.shape = sphere
	add_child(col)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("FF7A1A")
	mat.emission_enabled = true
	mat.emission = Color("FF7A1A")
	mat.emission_energy_multiplier = 3.0
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.05
	mesh.bottom_radius = 0.05
	mesh.height = 0.3
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	add_child(mi)
	var light := OmniLight3D.new()
	light.light_color = Color("FF7A1A")
	light.omni_range = 3.0
	add_child(light)
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	velocity.y -= _gravity * delta
	position += velocity * delta
	rotate_x(delta * 9.0)
	_life -= delta
	if position.y < 0.05 or _life <= 0.0:
		queue_free()


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		Sfx.play("sfx_candle_hit", -2.0)
		GameState.damage(DAMAGE)
		queue_free()
	elif body is StaticBody3D:
		queue_free()
