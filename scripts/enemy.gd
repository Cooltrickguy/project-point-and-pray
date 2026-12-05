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

	_build_model()


# Romero (Mixamo, Adobe) as the cult's flesh, wearing the cult's bone-white mask.
const CultistScene := preload("res://assets/models/cultist/cultist.scn")
var _model: Node3D
var _anim: AnimationPlayer
var _flash_mat: StandardMaterial3D
var _busy := 0.0  # seconds left on a one-shot animation (hit, throw, attack)


func _build_model() -> void:
	_model = CultistScene.instantiate()
	_model.rotation.y = PI  # Mixamo faces +Z, Godot forward is -Z
	_model.scale = Vector3.ONE * (HEIGHT / 1.8)
	add_child(_model)
	_anim = _model.get_node("AnimationPlayer")
	var skel: Skeleton3D = _model.get_node("Skeleton3D")
	var prefix := skel.get_bone_name(0).split("_")[0] + "_"
	_flash_mat = StandardMaterial3D.new()
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_mat.albedo_color = Color(0.8, 0.0, 0.05, 0.0)
	for c in skel.get_children():
		if c is MeshInstance3D:
			c.material_overlay = _flash_mat

	# Mask + glowing eye slit on the head bone.
	var head := BoneAttachment3D.new()
	head.bone_name = prefix + "Head"
	skel.add_child(head)
	var mask_mat := StandardMaterial3D.new()
	mask_mat.albedo_color = Color("E8E1D3")
	mask_mat.roughness = 0.6
	var mask := MeshInstance3D.new()
	var mask_mesh := SphereMesh.new()
	mask_mesh.radius = 0.11
	mask_mesh.height = 0.26
	mask_mesh.material = mask_mat
	mask.mesh = mask_mesh
	mask.scale = Vector3(1.0, 1.0, 0.55)
	mask.position = Vector3(0.0, 0.09, 0.09)
	head.add_child(mask)
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color("FF2A3A")
	eye_mat.emission_enabled = true
	eye_mat.emission = Color("FF2A3A")
	eye_mat.emission_energy_multiplier = 3.0
	var eyes := MeshInstance3D.new()
	var eye_mesh := BoxMesh.new()
	eye_mesh.size = Vector3(0.13, 0.015, 0.02)
	eye_mesh.material = eye_mat
	eyes.mesh = eye_mesh
	eyes.position = Vector3(0.0, 0.11, 0.155)
	head.add_child(eyes)

	if kind == Kind.CANDLE_BEARER:
		var hand := BoneAttachment3D.new()
		hand.bone_name = prefix + "RightHand"
		skel.add_child(hand)
		var flame_mat := StandardMaterial3D.new()
		flame_mat.albedo_color = Color("FF7A1A")
		flame_mat.emission_enabled = true
		flame_mat.emission = Color("FF7A1A")
		flame_mat.emission_energy_multiplier = 4.0
		var flame := MeshInstance3D.new()
		var fm := SphereMesh.new()
		fm.radius = 0.05
		fm.height = 0.14
		fm.material = flame_mat
		flame.mesh = fm
		flame.position = Vector3(0.0, 0.14, 0.03)
		hand.add_child(flame)
		var fl := OmniLight3D.new()
		fl.light_color = Color("FF7A1A")
		fl.light_energy = 1.2
		fl.omni_range = 4.0
		fl.position = flame.position
		hand.add_child(fl)
	_anim.play("torch_idle" if kind == Kind.CANDLE_BEARER else "idle")
	_anim.seek(randf() * 2.0)


func _play(anim_name: String, blend := 0.2, speed_scale := 1.0) -> void:
	if _anim.current_animation != anim_name:
		_anim.play(anim_name, blend, speed_scale)


func _one_shot(anim_name: String, hold: float, speed_scale := 1.0) -> void:
	_anim.play(anim_name, 0.1, speed_scale)
	_busy = hold


func _update_anim(delta: float) -> void:
	_busy -= delta
	if _busy > 0.0:
		return
	var flat := Vector2(velocity.x, velocity.z).length()
	if flat < 0.2:
		_play("torch_idle" if kind == Kind.CANDLE_BEARER else "idle")
	elif kind == Kind.CANDLE_BEARER:
		_play("walk", 0.2, flat / 1.1)
	else:
		_play("run", 0.2, flat / 3.2)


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
			_one_shot("attack", 0.9, 2.0)
	if dist > 0.05:
		look_at(global_position + to, Vector3.UP)
	move_and_slide()
	_update_anim(delta)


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
		_one_shot("throw", 0.8, 2.0)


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
		remove_from_group("enemies")
		died.emit(global_position, headshot)
		_die()
	else:
		_one_shot("hit", 0.35, 2.2)


func _die() -> void:
	set_physics_process(false)
	collision_layer = 0
	collision_mask = 0
	_anim.play("death" if randf() < 0.5 else "death2", 0.08, 1.6)
	var tw := create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(_model, "position:y", -1.2, 1.2)
	tw.tween_callback(queue_free)


func _flash() -> void:
	_flash_mat.albedo_color.a = 0.65
	var tw := create_tween()
	tw.tween_property(_flash_mat, "albedo_color:a", 0.0, 0.15)
