extends SceneTree
## Dev tool: renders the Reliquary to user-supplied path (arg after --).
var _f := 0
var _r: Node
func _initialize() -> void:
	_r = load("res://scripts/reliquary.gd").new()
	root.add_child(_r)
func _process(_d: float) -> bool:
	_f += 1
	if _f == 3:
		var gs: Node = root.get_node("GameState")
		gs.coins = 140
		gs.owned_skins = ["sermon", "pew_oak", "vestment", "gilded", "stained_glass", "hellfire"]
		gs.equipped_skin = "gilded"
		_r._refresh()
		if OS.get_cmdline_user_args().size() > 1:
			_r.get_child(1).scroll_vertical = 400
	if _f == 5:
		_r._show_reveal({"skin": "hellfire", "new": true})
		_r._reveal.modulate.a = 1.0
		_r._crate.glow = Color("FF2E4D")
		_r._crate.queue_redraw()
	if _f == 12:
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
		return true
	return false
