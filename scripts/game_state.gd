extends Node
## Global run state for Point & Pray. Autoloaded as `GameState`.
##
## Design rule: coins are the ONLY currency. No stamina, no energy, no second
## premium currency. Everything here works fully offline.

signal changed
signal player_died

const MAX_HEALTH := 100
const FOCUS_DURATION := 30.0  # "Last Smoke" cigarette power-up length (seconds)

var health: int = MAX_HEALTH
var coins: int = 0
var level: int = 1
var ammo: int = 0
var mag_size: int = 0
var reloading: bool = false
var focus_time_left: float = 0.0  # > 0 while the cigarette aim buff is active
var headshot_kills: int = 0
var continuing: bool = false  # true while moving to the next level (keep the run)
var amen_ready: bool = false  # next Sermon shot is an Amen Round


func _ready() -> void:
	_register_inputs()


func _process(delta: float) -> void:
	if focus_time_left > 0.0:
		focus_time_left = maxf(0.0, focus_time_left - delta)
		changed.emit()


## Start a fresh run (keeps nothing; persistence comes in a later week).
func reset() -> void:
	health = MAX_HEALTH
	coins = 0
	level = 1
	focus_time_left = 0.0
	headshot_kills = 0
	reloading = false
	changed.emit()


func add_coins(amount: int) -> void:
	coins += amount
	changed.emit()


func heal(amount: int) -> void:
	health = mini(MAX_HEALTH, health + amount)
	changed.emit()


func damage(amount: int) -> void:
	if health <= 0:
		return
	health = maxi(0, health - amount)
	Sfx.play("sfx_player_hurt", -4.0)
	changed.emit()
	if health == 0:
		player_died.emit()


func start_focus() -> void:
	focus_time_left = FOCUS_DURATION
	changed.emit()


func set_amen_ready(ready: bool) -> void:
	amen_ready = ready
	changed.emit()


func set_ammo(current: int, size: int, is_reloading: bool) -> void:
	ammo = current
	mag_size = size
	reloading = is_reloading
	changed.emit()


# Input actions are registered in code so project.godot stays readable.
func _register_inputs() -> void:
	_add_key("move_forward", KEY_W)
	_add_key("move_back", KEY_S)
	_add_key("move_left", KEY_A)
	_add_key("move_right", KEY_D)
	_add_key("jump", KEY_SPACE)
	_add_key("reload", KEY_R)
	_add_key("dash", KEY_SHIFT)
	_add_mouse("fire", MOUSE_BUTTON_LEFT)


func _add_key(action: StringName, keycode: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	InputMap.action_add_event(action, ev)


func _add_mouse(action: StringName, button: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)
