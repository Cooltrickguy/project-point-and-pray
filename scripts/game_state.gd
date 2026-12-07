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

# --- Confessional upgrades (Update 2) --------------------------------------
# Bought with coins between levels. Coins and upgrades are saved on the device
# and survive death, so every run makes the Pastor a little stronger.
const SAVE_PATH := "user://save.cfg"
const UPGRADE_MAX := 5
const UPGRADE_COSTS := [10, 20, 35, 55, 80]
## id -> [title, sin it absolves (flavour), what one tier does]
const UPGRADES := {
	"damage": ["Wrath", "Hollow-point scripture", "+20% damage"],
	"mag": ["Gluttony", "Extended magazine", "+2 rounds"],
	"rate": ["Haste", "Lighter trigger", "+10% fire rate"],
	"reload": ["Sloth", "Quick hands", "+12% reload speed"],
}
var upgrades := {"damage": 0, "mag": 0, "rate": 0, "reload": 0}
var best_level: int = 1

# --- Reliquary skin crates (Update 3) -------------------------------------
# Cosmetic only: skins never change damage, mag, fire rate or reload.
# Bought with coins (the only currency). Odds are shown on the crate screen.
signal skin_changed
const CRATE_COST := 25
const DUPE_REFUND := 10  # a duplicate relic is melted back into coins
## rarity -> [label, odds %, colour]
const RARITIES := {
	"common": ["Common", 60, Color("BFB6A6")],
	"rare": ["Rare", 28, Color("3D8BFF")],
	"holy": ["Holy", 10, Color("FFC233")],
	"miraculous": ["Miraculous", 2, Color("FF2E4D")],
}
## id -> {name, rarity, slide, frame, grip, metal, glow}
const SKINS := {
	"sermon": {"name": "Sermon (Stock)", "rarity": "common", "slide": Color("26262C"), "frame": Color("15151A"), "grip": Color("3A1E16"), "metal": 0.8, "glow": Color.BLACK},
	"pew_oak": {"name": "Pew Oak", "rarity": "common", "slide": Color("2B2B30"), "frame": Color("1A1A1E"), "grip": Color("6B3F22"), "metal": 0.8, "glow": Color.BLACK},
	"ash_wednesday": {"name": "Ash Wednesday", "rarity": "common", "slide": Color("6E6A66"), "frame": Color("3B3936"), "grip": Color("2A2826"), "metal": 0.3, "glow": Color.BLACK},
	"tarnished": {"name": "Tarnished Chalice", "rarity": "common", "slide": Color("5A4A2E"), "frame": Color("2E2618"), "grip": Color("1E140E"), "metal": 0.9, "glow": Color.BLACK},
	"vestment": {"name": "Vestment Violet", "rarity": "rare", "slide": Color("4B1F6E"), "frame": Color("1F0F2E"), "grip": Color("D9D2C4"), "metal": 0.6, "glow": Color.BLACK},
	"bone_ivory": {"name": "Ossuary Ivory", "rarity": "rare", "slide": Color("E8E1D3"), "frame": Color("8F8676"), "grip": Color("3A1E16"), "metal": 0.2, "glow": Color.BLACK},
	"stained_glass": {"name": "Stained Glass", "rarity": "rare", "slide": Color("1F5FBF"), "frame": Color("7A0F1A"), "grip": Color("1E6B3A"), "metal": 0.4, "glow": Color("1F3F7F")},
	"martyr": {"name": "Martyr's Blood", "rarity": "holy", "slide": Color("8A0E19"), "frame": Color("3D050B"), "grip": Color("0B0A0D"), "metal": 0.7, "glow": Color("5C0A12")},
	"gilded": {"name": "Gilded Psalm", "rarity": "holy", "slide": Color("D4A021"), "frame": Color("7A5A10"), "grip": Color("E8E1D3"), "metal": 1.0, "glow": Color("3A2A05")},
	"hellfire": {"name": "Hellfire Homily", "rarity": "miraculous", "slide": Color("FF5A1A"), "frame": Color("1A0505"), "grip": Color("0B0A0D"), "metal": 0.5, "glow": Color("FF3A00")},
}
var owned_skins: Array = ["sermon"]
var equipped_skin := "sermon"


func _ready() -> void:
	_register_inputs()
	load_save()


func _process(delta: float) -> void:
	if focus_time_left > 0.0:
		focus_time_left = maxf(0.0, focus_time_left - delta)
		changed.emit()


## Start a fresh run. Coins and Confessional upgrades are kept (saved).
func reset() -> void:
	health = MAX_HEALTH
	level = 1
	focus_time_left = 0.0
	headshot_kills = 0
	reloading = false
	changed.emit()


func add_coins(amount: int) -> void:
	coins += amount
	save()  # never lose a picked-up coin if the app is closed mid-level
	changed.emit()


# --- Upgrades ---------------------------------------------------------------
func upgrade_cost(id: String) -> int:
	var lv: int = upgrades[id]
	return -1 if lv >= UPGRADE_MAX else UPGRADE_COSTS[lv]


func can_buy(id: String) -> bool:
	var c := upgrade_cost(id)
	return c > 0 and coins >= c


func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	coins -= upgrade_cost(id)
	upgrades[id] += 1
	save()
	changed.emit()
	return true


# --- Reliquary ------------------------------------------------------------
## Rolls a rarity by the published odds, then a skin of that rarity.
## roll is 0..99 (pass one in tests); -1 means random.
func roll_skin(roll := -1) -> String:
	var r := roll if roll >= 0 else randi() % 100
	var rarity := "common"
	var acc := 0
	for k in RARITIES:
		acc += RARITIES[k][1]
		if r < acc:
			rarity = k
			break
	var pool := SKINS.keys().filter(func(id): return SKINS[id].rarity == rarity)
	return pool[randi() % pool.size()]


## Spends CRATE_COST coins and opens a crate. Returns {skin, new} or {} if
## the player can't afford it. Duplicates refund DUPE_REFUND coins.
func open_crate(roll := -1) -> Dictionary:
	if coins < CRATE_COST:
		return {}
	coins -= CRATE_COST
	var id := roll_skin(roll)
	var is_new := not owned_skins.has(id)
	if is_new:
		owned_skins.append(id)
	else:
		coins += DUPE_REFUND
	save()
	changed.emit()
	return {"skin": id, "new": is_new}


func equip_skin(id: String) -> bool:
	if not owned_skins.has(id):
		return false
	equipped_skin = id
	save()
	skin_changed.emit()
	changed.emit()
	return true


func gun_damage(base: int) -> int:
	return roundi(base * (1.0 + 0.2 * upgrades.damage))


func gun_mag(base: int) -> int:
	return base + 2 * upgrades.mag


func gun_fire_rate(base: float) -> float:
	return base / (1.0 + 0.1 * upgrades.rate)


## Reload animation speed multiplier (1.0 = stock).
func reload_speed() -> float:
	return 1.0 + 0.12 * upgrades.reload


# --- Save (offline, on device) ---------------------------------------------
func save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("run", "coins", coins)
	cf.set_value("run", "best_level", best_level)
	for id in upgrades:
		cf.set_value("upgrades", id, upgrades[id])
	cf.set_value("reliquary", "owned", owned_skins)
	cf.set_value("reliquary", "equipped", equipped_skin)
	cf.save(SAVE_PATH)


func load_save() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		return
	coins = cf.get_value("run", "coins", 0)
	best_level = cf.get_value("run", "best_level", 1)
	for id in upgrades:
		upgrades[id] = clampi(cf.get_value("upgrades", id, 0), 0, UPGRADE_MAX)
	owned_skins = ["sermon"]
	for id in cf.get_value("reliquary", "owned", []):
		if SKINS.has(id) and not owned_skins.has(id):
			owned_skins.append(id)
	var eq: String = cf.get_value("reliquary", "equipped", "sermon")
	equipped_skin = eq if owned_skins.has(eq) else "sermon"


## Wipe progress (used by tests).
func wipe_save() -> void:
	coins = 0
	best_level = 1
	for id in upgrades:
		upgrades[id] = 0
	owned_skins = ["sermon"]
	equipped_skin = "sermon"
	save()
	skin_changed.emit()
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
