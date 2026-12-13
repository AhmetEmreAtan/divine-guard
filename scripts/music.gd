extends Node
## Müzik yöneticisi (autoload "Music"). Parçalar audio/music/*.ogg: hepsi tools/music/compose.py ile
## sentezlendi, telifsiz. İki çalar arasında yumuşak geçiş yapar; ses ayarı user://settings.cfg'de saklanır.
## Tuşlar her ekranda çalışır: P müzik aç/kapa, - / + ses azalt/artır.
## Web: tarayıcı sesi ancak ilk tıklama/tuştan sonra açar; Godot bunu kendisi bekler, çağrı yine yapılır.

const TRACKS := {
	"menu": "res://audio/music/menu.ogg",
	"village": "res://audio/music/village.ogg",
	"explore": "res://audio/music/explore.ogg",
	"dungeon": "res://audio/music/dungeon.ogg",
	"combat": "res://audio/music/combat.ogg",
	"boss": "res://audio/music/boss.ogg",
}
## Parçaların kendi ses düzeyi farkı (dB); dövüş biraz önde, keşif arka planda
const TRACK_DB := {"menu": 0.0, "village": -1.5, "explore": -1.0, "dungeon": 0.0, "combat": -1.0, "boss": 0.0}
const SETTINGS_PATH := "user://settings.cfg"
const SILENT_DB := -60.0
const VOLUME_STEP := 0.1

var volume := 0.7  # 0..1
var muted := false
var current := ""

var _players: Array[AudioStreamPlayer] = []
var _active := 0
var _tweens: Array = [null, null]
var _streams := {}
var _toast: Label
var _toast_t := 0.0
## Dövüşten çıkınca kaldığı yerden devam etsin diye keşif parçalarının konumu
var _resume := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if AudioServer.get_bus_index("Music") == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "Music")
		AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		p.volume_db = SILENT_DB
		add_child(p)
		_players.append(p)
	_load_settings()
	_apply_volume()
	_build_toast()


func play(track: String, fade := 1.6) -> void:
	if track == current or not TRACKS.has(track):
		return
	var old := _players[_active]
	if current != "" and old.playing and current in ["village", "explore", "dungeon", "menu"]:
		_resume[current] = old.get_playback_position()
	current = track
	_active = 1 - _active
	var nw := _players[_active]
	nw.stream = _stream(track)
	nw.volume_db = SILENT_DB
	var from := 0.0
	if _resume.has(track) and track not in ["combat", "boss"]:
		from = _resume[track]
	nw.play(from)
	_fade(_active, TRACK_DB.get(track, 0.0), fade, false)
	_fade(1 - _active, SILENT_DB, fade, true)


func stop(fade := 1.0) -> void:
	current = ""
	for i in 2:
		_fade(i, SILENT_DB, fade, true)


func _fade(i: int, to_db: float, dur: float, stop_after: bool) -> void:
	var p := _players[i]
	if _tweens[i] != null and _tweens[i].is_valid():
		_tweens[i].kill()
	if not p.playing:
		return
	var tw := create_tween()
	# lineer ses düzeyinde geçiş: dB'de geçiş kulağa ani gelir
	var from_lin := db_to_linear(p.volume_db)
	var to_lin := db_to_linear(to_db)
	tw.tween_method(func(v: float): p.volume_db = linear_to_db(maxf(v, 0.0001)), from_lin, to_lin, dur)
	if stop_after:
		tw.tween_callback(p.stop)
	_tweens[i] = tw


func _stream(track: String) -> AudioStream:
	if not _streams.has(track):
		var s: AudioStream = load(TRACKS[track])
		if s is AudioStreamOggVorbis:
			s.loop = true
		_streams[track] = s
	return _streams[track]


# ------------------------------------------------------------ ayarlar

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_P:
			set_muted(not muted)
		KEY_MINUS, KEY_KP_SUBTRACT:
			set_volume(volume - VOLUME_STEP)
		KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
			set_volume(volume + VOLUME_STEP)
		_:
			return
	get_viewport().set_input_as_handled()


func set_volume(v: float) -> void:
	volume = clampf(snappedf(v, 0.05), 0.0, 1.0)
	muted = volume <= 0.0
	_apply_volume()
	_save_settings()
	_show_toast()


func set_muted(m: bool) -> void:
	muted = m
	if not muted and volume <= 0.0:
		volume = 0.5
	_apply_volume()
	_save_settings()
	_show_toast()


func _apply_volume() -> void:
	var idx := AudioServer.get_bus_index("Music")
	AudioServer.set_bus_mute(idx, muted)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(volume, 0.0001)))


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		volume = clampf(float(cfg.get_value("audio", "music_volume", volume)), 0.0, 1.0)
		muted = bool(cfg.get_value("audio", "music_muted", false))


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("audio", "music_volume", volume)
	cfg.set_value("audio", "music_muted", muted)
	cfg.save(SETTINGS_PATH)


# ------------------------------------------------------------ bildirim

func _build_toast() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_toast = Label.new()
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.position = Vector2(-200, 150)
	_toast.size = Vector2(400, 40)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 18)
	_toast.add_theme_color_override("font_color", Color(1.0, 0.86, 0.6))
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.04, 0.06, 0.85)
	bg.border_color = Color(0.75, 0.6, 0.3, 0.9)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(6)
	_toast.add_theme_stylebox_override("normal", bg)
	_toast.modulate.a = 0.0
	layer.add_child(_toast)


func _show_toast() -> void:
	if muted:
		_toast.text = "Müzik kapalı  (P: aç)"
	else:
		_toast.text = "Müzik sesi: %%%d   (- / + , P: kapat)" % int(round(volume * 100))
	_toast.modulate.a = 1.0
	_toast_t = 1.6


func _process(delta: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= delta
		if _toast_t < 0.5:
			_toast.modulate.a = maxf(_toast_t / 0.5, 0.0)
