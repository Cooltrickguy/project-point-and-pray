extends CharacterBody3D
## Cultist Acolyte: walks at the Pastor and hurts on contact.
## Hits on the top quarter of the body count as headshots (double damage).

signal died(at_position: Vector3, headshot: bool)

const HEIGHT := 1.9
const CONTACT_DAMAGE := 10
const CONTACT_INTERVAL := 1.0

var max_hp := 50
var hp := 50
var speed := 3.0
var target: Node3D
var _contact_cooldown := 0.0
var _dead := false
var _body_mat: StandardMaterial3D
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	hp = max_hp
	var col := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = HEIGHT
	col.shape = capsule
	col.position.y = HEIGHT * 0.5
	add_child(col)

	# Robe
	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = Color("3A0A0F")
	var robe := MeshInstance3D.new()
	var robe_mesh := CapsuleMesh.new()
	robe_mesh.radius = 0.4
	robe_mesh.height = HEIGHT
	robe_mesh.material = _body_mat
	robe.mesh = robe_mesh
	robe.position.y = HEIGHT * 0.5
	add_child(robe)

	# Featureless bone-white mask with a glowing eye slit
	var mask_mat := StandardMaterial3D.new()
	mask_mat.albedo_color = Color("E8E1D3")
	var mask := MeshInstance3D.new()
	var mask_mesh := SphereMesh.new()
	mask_mesh.radius = 0.22
	mask_mesh.height = 0.44
	mask_mesh.material = mask_mat
	mask.mesh = mask_mesh
	mask.position = Vector3(0.0, HEIGHT - 0.2, -0.18)
	add_child(mask)

	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color("FF2A3A")
	eye_mat.emission_enabled = true
	eye_mat.emission = Color("FF2A3A")
	eye_mat.emission_energy_multiplier = 3.0
	var eyes := MeshInstance3D.new()
	var eye_mesh := BoxMesh.new()
	eye_mesh.size = Vector3(0.26, 0.03, 0.02)
	eye_mesh.material = eye_mat
	eyes.mesh = eye_mesh
	eyes.position = Vector3(0.0, HEIGHT - 0.18, -0.4)
	add_child(eyes)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	_contact_cooldown -= delta
	if target == null or not is_instance_valid(target):
		move_and_slide()
		return

	var to := target.global_position - global_position
	to.y = 0.0
	var dist := to.length()
	if dist > 1.2:
		var d := to / dist
		velocity.x = d.x * speed
		velocity.z = d.z * speed
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		if _contact_cooldown <= 0.0:
			GameState.damage(CONTACT_DAMAGE)
			_contact_cooldown = CONTACT_INTERVAL
	if dist > 0.05:
		look_at(global_position + to, Vector3.UP)
	move_and_slide()


## Called by the player's hitscan.
func take_hit(amount: int, at: Vector3) -> void:
	if _dead:
		return
	var headshot := at.y > global_position.y + HEIGHT * 0.75
	hp -= amount * (2 if headshot else 1)
	_flash()
	if hp <= 0:
		_dead = true
		died.emit(global_position, headshot)
		queue_free()


func _flash() -> void:
	_body_mat.albedo_color = Color("B3121E")
	var tw := create_tween()
	tw.tween_property(_body_mat, "albedo_color", Color("3A0A0F"), 0.15)
