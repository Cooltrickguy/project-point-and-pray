extends CanvasLayer
## The Reliquary (Update 3): spend coins on sealed reliquary crates that hold
## cosmetic skins for the Sermon. Odds are printed on the crate. Duplicates are
## melted back into coins. Opened from the Confessional; the game stays paused.
##   var r := Reliquary.new(); add_child(r); await r.closed

signal closed

const BONE := Color("E8E1D3")
const RED := Color("B3121E")
const GOLD := Color("FFC233")
const ABYSS := Color("0B0A0D")
const WOOD := Color("2A1712")

var _coins: Label
var _open_btn: Button
var _reveal: Control
var _reveal_gun: _GunSwatch
var _reveal_name: Label
var _reveal_note: Label
var _crate: _Crate
var _grid: GridContainer
var _busy := false


func _ready() -> void:
	layer = 21
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_refresh()
	GameState.changed.connect(_refresh)


func _build() -> void:
	var size := get_viewport().get_visible_rect().size
	var bg := ColorRect.new()
	bg.color = Color(ABYSS, 0.97)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 10)
	scroll.add_child(col)
	var pad := Control.new()
	pad.custom_minimum_size.y = 12.0
	col.add_child(pad)

	col.add_child(_label("THE RELIQUARY", 46, GOLD, true))
	col.add_child(_label("Sealed relics. Cosmetic only: no relic changes how the Sermon fires.", 20, Color(BONE, 0.7)))
	_coins = _label("", 32, GOLD)
	col.add_child(_coins)

	# Crate + odds + reveal, side by side on wide screens.
	var row: BoxContainer = HBoxContainer.new() if size.x >= 900.0 else VBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(row)

	var crate_col := VBoxContainer.new()
	crate_col.add_theme_constant_override("separation", 6)
	_crate = _Crate.new()
	_crate.custom_minimum_size = Vector2(170.0, 150.0)
	_crate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	crate_col.add_child(_crate)
	for k in GameState.RARITIES:
		var r: Array = GameState.RARITIES[k]
		crate_col.add_child(_label("%s  %d%%" % [r[0], r[1]], 22, r[2]))
	crate_col.add_child(_label("Duplicate: +%d coins back" % GameState.DUPE_REFUND, 18, Color(BONE, 0.6)))
	_open_btn = _button("", GOLD, ABYSS)
	_open_btn.custom_minimum_size = Vector2(260.0, 68.0)
	_open_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_open_btn.pressed.connect(_open)
	crate_col.add_child(_open_btn)
	row.add_child(crate_col)

	_reveal = VBoxContainer.new()
	_reveal.custom_minimum_size = Vector2(320.0, 0.0)
	_reveal.alignment = BoxContainer.ALIGNMENT_CENTER
	_reveal_gun = _GunSwatch.new()
	_reveal_gun.custom_minimum_size = Vector2(300.0, 170.0)
	_reveal_gun.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_reveal.add_child(_reveal_gun)
	_reveal_name = _label("", 30, BONE, true)
	_reveal.add_child(_reveal_name)
	_reveal_note = _label("", 20, Color(BONE, 0.7))
	_reveal.add_child(_reveal_note)
	_reveal.modulate.a = 0.0
	row.add_child(_reveal)

	col.add_child(_label("YOUR RELICS  (tap to equip)", 24, RED, true))
	_grid = GridContainer.new()
	_grid.columns = 5 if size.x >= 1100.0 else (3 if size.x >= 640.0 else 2)
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(_grid)

	var back := _button("BACK TO THE BOOTH", RED, BONE)
	back.custom_minimum_size = Vector2(320.0, 68.0)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_close)
	col.add_child(back)
	var pad2 := Control.new()
	pad2.custom_minimum_size.y = 12.0
	col.add_child(pad2)


func _refresh() -> void:
	if _coins == null:
		return
	_coins.text = "%d COINS" % GameState.coins
	_open_btn.text = "OPEN RELIC  %d" % GameState.CRATE_COST
	_open_btn.disabled = _busy or GameState.coins < GameState.CRATE_COST
	for c in _grid.get_children():
		c.queue_free()
	for id in GameState.SKINS:
		_grid.add_child(_skin_card(id))


func _skin_card(id: String) -> Control:
	var sk: Dictionary = GameState.SKINS[id]
	var owned := GameState.owned_skins.has(id)
	var rc: Color = GameState.RARITIES[sk.rarity][2]
	var b := Button.new()
	b.custom_minimum_size = Vector2(190.0, 130.0)
	b.disabled = not owned
	var sb := StyleBoxFlat.new()
	sb.bg_color = WOOD if owned else Color("15121A")
	sb.border_color = rc if owned else Color(rc, 0.3)
	sb.set_border_width_all(6 if id == GameState.equipped_skin else 2)
	sb.set_corner_radius_all(6)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, sb)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(v)
	var g := _GunSwatch.new()
	g.skin = id
	g.hidden_relic = not owned
	g.custom_minimum_size = Vector2(150.0, 72.0)
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(g)
	var name_l := _label(sk.name if owned else "? ? ?", 17, BONE if owned else Color(BONE, 0.4))
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(name_l)
	var tag: String = "EQUIPPED" if id == GameState.equipped_skin else GameState.RARITIES[sk.rarity][0]
	var tag_l := _label(tag, 15, rc if owned else Color(rc, 0.4))
	tag_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(tag_l)
	b.pressed.connect(_equip.bind(id))
	return b


func _equip(id: String) -> void:
	if GameState.equip_skin(id):
		Sfx.play("sfx_pistol_reload", -6.0)


func _open() -> void:
	if _busy:
		return
	var res := GameState.open_crate()
	if res.is_empty():
		return
	_busy = true
	_refresh()
	_reveal.modulate.a = 0.0
	# Shake the crate, then burst it open in the relic's rarity colour.
	var rc: Color = GameState.RARITIES[GameState.SKINS[res.skin].rarity][2]
	Sfx.play("sfx_door_open", -4.0)
	var tw := create_tween()
	for i in 6:
		tw.tween_property(_crate, "rotation", 0.08 if i % 2 == 0 else -0.08, 0.06)
	tw.tween_property(_crate, "rotation", 0.0, 0.05)
	tw.tween_callback(func():
		_crate.glow = rc
		_crate.queue_redraw()
		Sfx.play("sfx_amen", -2.0, 0.0)
		_show_reveal(res))
	tw.tween_property(_reveal, "modulate:a", 1.0, 0.35)
	tw.tween_callback(func():
		_busy = false
		_refresh())


func _show_reveal(res: Dictionary) -> void:
	var sk: Dictionary = GameState.SKINS[res.skin]
	var r: Array = GameState.RARITIES[sk.rarity]
	_reveal_gun.skin = res.skin
	_reveal_gun.hidden_relic = false
	_reveal_gun.queue_redraw()
	_reveal_name.text = sk.name.to_upper()
	_reveal_name.add_theme_color_override("font_color", r[2])
	if res.new:
		_reveal_note.text = "%s relic. Tap it below to equip." % r[0]
	else:
		_reveal_note.text = "Already blessed. Melted down for %d coins." % GameState.DUPE_REFUND
		Sfx.play("sfx_coin_pickup", -2.0)


func _close() -> void:
	Sfx.play("sfx_door_open", -6.0)
	closed.emit()
	queue_free()


func _label(t: String, size: int, c: Color, outline := false) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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


## Side view of the Sermon pistol, painted in a skin's colours.
class _GunSwatch extends Control:
	var skin := "sermon"
	var hidden_relic := false

	func _draw() -> void:
		var sk: Dictionary = GameState.SKINS[skin]
		var s := minf(size.x / 300.0, size.y / 170.0)
		var o := (size - Vector2(300.0, 170.0) * s) * 0.5
		var shade := Color(0.12, 0.11, 0.14)
		var slide: Color = shade if hidden_relic else sk.slide
		var frame: Color = shade.darkened(0.3) if hidden_relic else sk.frame
		var grip: Color = shade.lightened(0.05) if hidden_relic else sk.grip
		if not hidden_relic and sk.glow != Color.BLACK:
			for i in 4:
				draw_circle(o + Vector2(150, 70) * s, (110.0 - i * 22.0) * s, Color(sk.glow, 0.12))
		# frame + trigger guard
		draw_rect(Rect2(o + Vector2(40, 64) * s, Vector2(210, 26) * s), frame)
		draw_arc(o + Vector2(150, 100) * s, 18.0 * s, 0.0, PI, 12, frame, 6.0 * s)
		# grip (raked back)
		var g := PackedVector2Array([
			o + Vector2(180, 86) * s, o + Vector2(240, 86) * s,
			o + Vector2(268, 160) * s, o + Vector2(212, 160) * s])
		draw_colored_polygon(g, grip)
		# slide with serrations
		draw_rect(Rect2(o + Vector2(30, 30) * s, Vector2(230, 36) * s), slide)
		for i in 6:
			draw_rect(Rect2(o + Vector2(222 + i * 6, 34) * s, Vector2(2, 28) * s), slide.darkened(0.35))
		draw_rect(Rect2(o + Vector2(36, 24) * s, Vector2(8, 8) * s), Color("D9D2C4"))
		# a small cross engraved on the slide
		var c := Vector2(120, 48)
		var ec := slide.lightened(0.35)
		draw_rect(Rect2(o + (c + Vector2(-2, -10)) * s, Vector2(4, 20) * s), ec)
		draw_rect(Rect2(o + (c + Vector2(-8, -5)) * s, Vector2(16, 4) * s), ec)
		if hidden_relic:
			draw_string(ThemeDB.fallback_font, o + Vector2(130, 125) * s, "?", HORIZONTAL_ALIGNMENT_LEFT, -1, int(40 * s), Color(1, 1, 1, 0.3))


## A small iron-bound reliquary box. Glows in the last relic's rarity colour.
class _Crate extends Control:
	var glow := Color(0, 0, 0, 0)

	func _ready() -> void:
		resized.connect(func(): pivot_offset = size * 0.5)
		pivot_offset = size * 0.5

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if glow.a > 0.0:
			draw_circle(Vector2(w, h) * 0.5, minf(w, h) * 0.55, Color(glow, 0.35))
		var body := Rect2(w * 0.1, h * 0.35, w * 0.8, h * 0.6)
		draw_rect(body, Color("3A1E16"))
		var lid := PackedVector2Array([
			Vector2(w * 0.06, h * 0.38), Vector2(w * 0.94, h * 0.38),
			Vector2(w * 0.84, h * 0.12), Vector2(w * 0.16, h * 0.12)])
		draw_colored_polygon(lid, Color("5A2E1E"))
		var iron := Color("1A1A1E")
		draw_rect(Rect2(w * 0.1, h * 0.35, w * 0.8, h * 0.05), iron)
		draw_rect(Rect2(w * 0.22, h * 0.12, w * 0.06, h * 0.83), iron)
		draw_rect(Rect2(w * 0.72, h * 0.12, w * 0.06, h * 0.83), iron)
		# gold cross clasp
		var gc := Color("FFC233")
		draw_rect(Rect2(w * 0.47, h * 0.42, w * 0.06, h * 0.34), gc)
		draw_rect(Rect2(w * 0.39, h * 0.5, w * 0.22, h * 0.06), gc)
