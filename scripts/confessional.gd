extends CanvasLayer
## The Confessional (Update 2): between levels, and after death, the Pastor
## kneels at the booth and trades coins for Sermon upgrades. Pauses the game.
##   var c := Confessional.new(); c.header = "CLEANSED"; add_child(c)
##   await c.closed

signal closed

const BONE := Color("E8E1D3")
const RED := Color("B3121E")
const GOLD := Color("FFC233")
const ABYSS := Color("0B0A0D")
const WOOD := Color("2A1712")
const Reliquary := preload("res://scripts/reliquary.gd")
const ICONS := {
	"damage": "res://assets/art/ui/upg_wrath.svg",
	"mag": "res://assets/art/ui/upg_gluttony.svg",
	"rate": "res://assets/art/ui/upg_haste.svg",
	"reload": "res://assets/art/ui/upg_sloth.svg",
}
const LINES := [
	"Speak, child. What weighs on your trigger finger?",
	"The collection plate is hungry. Feed it.",
	"Every coin a confession. Every confession, a bullet.",
	"He sees what you did in the Narthex. He approves.",
]

var header := "THE CONFESSIONAL"
var _coins: Label
var _cards := {}  # id -> {button, pips, effect}


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build()
	_refresh()
	GameState.changed.connect(_refresh)


func _exit_tree() -> void:
	get_tree().paused = false


func _build() -> void:
	var size := get_viewport().get_visible_rect().size
	var bg := ColorRect.new()
	bg.color = Color(ABYSS, 0.94)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var lattice := _Lattice.new()
	lattice.set_anchors_preset(Control.PRESET_FULL_RECT)
	lattice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lattice)

	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 24.0
	col.offset_right = -24.0
	col.offset_top = 18.0
	col.offset_bottom = -18.0
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 10)
	add_child(col)

	col.add_child(_label(header, 46, RED, true))
	col.add_child(_label(LINES[randi() % LINES.size()], 22, Color(BONE, 0.75)))
	_coins = _label("", 34, GOLD)
	col.add_child(_coins)

	var grid := GridContainer.new()
	grid.columns = 4 if size.x >= 1100.0 else 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(grid)
	for id in GameState.UPGRADES:
		grid.add_child(_card(id))

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	col.add_child(row)
	var relic := _button("RELIQUARY", GOLD, ABYSS)
	relic.custom_minimum_size = Vector2(240.0, 72.0)
	relic.pressed.connect(open_reliquary)
	row.add_child(relic)
	var rise := _button("RISE", RED, BONE)
	rise.custom_minimum_size = Vector2(240.0, 72.0)
	rise.pressed.connect(_close)
	row.add_child(rise)


func _card(id: String) -> Control:
	var info: Array = GameState.UPGRADES[id]
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = WOOD
	sb.border_color = Color("5C0A12")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(250.0, 0.0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	panel.add_child(v)

	var top := HBoxContainer.new()
	var icon := TextureRect.new()
	icon.texture = load(ICONS[id])
	icon.custom_minimum_size = Vector2(56.0, 56.0)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top.add_child(icon)
	var names := VBoxContainer.new()
	names.add_child(_label(info[0].to_upper(), 28, RED, true, HORIZONTAL_ALIGNMENT_LEFT))
	names.add_child(_label(info[1], 18, BONE, false, HORIZONTAL_ALIGNMENT_LEFT))
	top.add_child(names)
	v.add_child(top)

	var effect := _label(info[2], 20, Color(BONE, 0.7), false, HORIZONTAL_ALIGNMENT_LEFT)
	v.add_child(effect)
	var pips := _label("", 26, GOLD, false, HORIZONTAL_ALIGNMENT_LEFT)
	v.add_child(pips)
	var b := _button("", GOLD, ABYSS)
	b.custom_minimum_size = Vector2(0.0, 60.0)
	b.pressed.connect(_buy.bind(id))
	v.add_child(b)
	_cards[id] = {"button": b, "pips": pips}
	return panel


func _refresh() -> void:
	if _coins == null:
		return
	_coins.text = "%d COINS" % GameState.coins
	for id in _cards:
		var c: Dictionary = _cards[id]
		var lv: int = GameState.upgrades[id]
		c.pips.text = "●".repeat(lv) + "○".repeat(GameState.UPGRADE_MAX - lv)
		var cost := GameState.upgrade_cost(id)
		var b: Button = c.button
		if cost < 0:
			b.text = "ABSOLVED"
			b.disabled = true
		else:
			b.text = "CONFESS  %d" % cost
			b.disabled = not GameState.can_buy(id)


func _buy(id: String) -> void:
	if GameState.buy(id):
		Sfx.play("sfx_amen", -4.0, 0.0)
		Sfx.play("sfx_coin_pickup", -2.0)
		var p: Label = _cards[id].pips
		var tw := p.create_tween()
		p.modulate = Color(2.0, 2.0, 2.0)
		tw.tween_property(p, "modulate", Color.WHITE, 0.35)


## Update 3: the skin crate screen sits on top of the booth.
func open_reliquary() -> Node:
	var r := Reliquary.new()
	add_child(r)
	return r


func _close() -> void:
	Sfx.play("sfx_door_open", -6.0)
	closed.emit()
	queue_free()


func _label(t: String, size: int, c: Color, outline := false,
		align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = align
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if align == HORIZONTAL_ALIGNMENT_CENTER else TextServer.AUTOWRAP_OFF
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	if outline:
		l.add_theme_color_override("font_outline_color", ABYSS)
		l.add_theme_constant_override("outline_size", 8)
	return l


func _button(t: String, bg: Color, fg: Color) -> Button:
	var b := Button.new()
	b.text = t
	b.add_theme_font_size_override("font_size", 26)
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_pressed_color", fg)
	b.add_theme_color_override("font_disabled_color", Color(BONE, 0.35))
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg.lightened(0.15) if state == "hover" else bg
		if state == "pressed":
			sb.bg_color = bg.darkened(0.25)
		if state == "disabled":
			sb.bg_color = Color("1E1B1F")
		if state == "focus":
			sb.draw_center = false
		sb.set_corner_radius_all(6)
		sb.set_content_margin_all(8)
		b.add_theme_stylebox_override(state, sb)
	return b


## Dim wooden lattice behind the menu, like looking through the booth screen.
class _Lattice extends Control:
	func _draw() -> void:
		var c := Color(0.35, 0.18, 0.12, 0.18)
		var step := 46.0
		var n := int((size.x + size.y) / step) + 2
		for i in n:
			var x := i * step
			draw_line(Vector2(x, 0), Vector2(x - size.y, size.y), c, 6.0)
			draw_line(Vector2(x - size.y, 0), Vector2(x, size.y), c, 6.0)
