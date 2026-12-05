extends CharacterBody3D
## Cultists. ACOLYTE walks at the Pastor and hurts on contact.
## CANDLE_BEARER keeps its distance and lobs burning candles.
## Hits on the top quarter of the body count as headshots (double damage).

enum Kind { ACOLYTE, CANDLE_BEARER }
const CandleScript := preload("res://scripts/candle.gd")
const THROW_INTERVAL := 2.4
const PREFERRED_RANGE := Vector2(7.0, 13.0)  # candle bearers try to stay in this band

signal died(at_position: Vector3, headshot: bool)

const HEIGHT := 1.9
const CONTACT_DAMAGE := 10
const CONTACT_INTERVAL := 1.0

var max_hp := 50
var hp := 50
var speed := 3.0
var target: Node3D
var _contact_cooldown := 0.0
var dead := false
var kind: Kind = Kind.ACOLYTE
var _throw_cooldown := 1.5
var _body_mat: StandardMaterial3D
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	add_to_group("enemies")
	if kind == Kind.CANDLE_BEARER:
		max_hp = int(max_hp * 0.8)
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

	if kind == Kind.CANDLE_BEARER:
		var flame_mat := StandardMaterial3D.new()
		flame_mat.albedo_color = Color("FF7A1A")
		flame_mat.emission_enabled = true
		flame_mat.emission = Color("FF7A1A")
		flame_mat.emission_energy_multiplier = 4.0
		var flame := MeshInstance3D.new()
		var fm := SphereMesh.new()
		fm.radius = 0.08
		fm.height = 0.2
		fm.material = flame_mat
		flame.mesh = fm
		flame.position = Vector3(0.45, 1.3, -0.2)
		add_child(flame)
		var fl := OmniLight3D.new()
		fl.light_color = Color("FF7A1A")
		fl.light_energy = 1.2
		fl.omni_range = 4.0
		fl.position = flame.position
		add_child(fl)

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
	if kind == Kind.CANDLE_BEARER:
		_candle_bearer_ai(to, dist, delta)
	elif dist > 1.2:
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


func _candle_bearer_ai(to: Vector3, dist: float, delta: float) -> void:
	var d := to / maxf(dist, 0.01)
	if dist > PREFERRED_RANGE.y:
		velocity.x = d.x * speed
		velocity.z = d.z * speed
	elif dist < PREFERRED_RANGE.x:
		velocity.x = -d.x * speed * 0.8
		velocity.z = -d.z * speed * 0.8
	else:
		velocity.x = 0.0
		velocity.z = 0.0
	_throw_cooldown -= delta
	if _throw_cooldown <= 0.0 and dist < PREFERRED_RANGE.y + 6.0:
		_throw_cooldown = THROW_INTERVAL
		var c := CandleScript.new()
		var start := global_position + Vector3(0.0, HEIGHT - 0.3, 0.0) + d * 0.6
		c.position = start
		c.velocity = CandleScript.lob_velocity(start, target.global_position + Vector3(0.0, 0.9, 0.0))
		get_parent().add_child(c)
		Sfx.play_at("sfx_candle_throw", start, -3.0)


## Called by the player's hitscan.
func take_hit(amount: int, at: Vector3) -> void:
	if dead:
		return
	var headshot := at.y > global_position.y + HEIGHT * 0.75
	hp -= amount * (2 if headshot else 1)
	_flash()
	if hp > 0:
		Sfx.play_at("sfx_cultist_hurt", global_position + Vector3(0, 1.6, 0), -4.0)
	if hp <= 0:
		Sfx.play_at("sfx_cultist_death", global_position + Vector3(0, 1.4, 0))
		dead = true
		died.emit(global_position, headshot)
		queue_free()


func _flash() -> void:
	_body_mat.albedo_color = Color("B3121E")
	var tw := create_tween()
	tw.tween_property(_body_mat, "albedo_color", Color("3A0A0F"), 0.15)
