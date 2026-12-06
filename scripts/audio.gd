extends Node
## Sound player. Autoloaded as `Sfx`. All sounds are in-house (tools/audio_synth.py).
##   Sfx.play("sfx_coin_pickup")              # non-positional (UI / the Pastor)
##   Sfx.play_at("sfx_cultist_death", pos)    # 3D, falls off with distance

const NAMES := [
	"sfx_pistol_fire", "sfx_pistol_reload", "sfx_pistol_dry", "sfx_coin_pickup",
	"sfx_health_pickup", "sfx_butterfly_pickup", "sfx_cigarette_pickup",
	"sfx_cultist_death", "sfx_cultist_hurt", "sfx_candle_throw", "sfx_candle_hit",
	"sfx_door_open", "sfx_amen", "sfx_dash", "sfx_player_hurt",
]
const MUSIC := "res://assets/audio/mus_narthex_loop.ogg"

var _streams := {}
var _music: AudioStreamPlayer


func _ready() -> void:
	for n in NAMES:
		_streams[n] = load("res://assets/audio/%s.ogg" % n)
	_music = AudioStreamPlayer.new()
	var m: AudioStreamOggVorbis = load(MUSIC)
	m.loop = true
	_music.stream = m
	_music.volume_db = -9.0
	add_child(_music)


func play(sound: String, volume_db := 0.0, pitch_jitter := 0.06, pitch := 1.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = _streams[sound]
	p.volume_db = volume_db
	p.pitch_scale = pitch + randf_range(-pitch_jitter, pitch_jitter)
	p.process_mode = Node.PROCESS_MODE_ALWAYS  # UI sounds play while paused
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func play_at(sound: String, pos: Vector3, volume_db := 0.0) -> void:
	var tree := get_tree()
	if tree.current_scene == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = _streams[sound]
	p.volume_db = volume_db
	p.unit_size = 6.0
	p.max_distance = 45.0
	p.pitch_scale = 1.0 + randf_range(-0.08, 0.08)
	tree.current_scene.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()


func start_music() -> void:
	if not _music.playing:
		_music.play()
