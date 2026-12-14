extends Node
## Efekt sesleri (autoload "Sound"). Sesler audio/sfx/*.wav: hepsi tools/music/sfx.py ile sentezlendi, telifsiz.
## Kullanım: Sound.play("hit"), Sound.play_at("enemy_die", global_position). Konumlu seslerde oyuncudan
## uzaklık arttıkça ses kısılır (kuş bakışı kamera için basit düşüş; 3D ses kullanılmaz).
## Çalarlar Master yolunda: Godot 4.3 web'de sonradan eklenen ses yolları hoparlöre bağlanmıyor (bkz. music.gd).
## Ayar: Ayarlar menüsündeki "Efektler" (user://settings.cfg, audio/sfx).

const NAMES := [
	"swing", "swing_heavy", "hit", "hit_crit", "hit_bone", "hit_spirit", "shield", "enemy_die", "spirit_die",
	"hurt", "player_death", "dash", "jump", "land", "bow", "cast", "blast", "zap", "holy", "potion",
	"level_up", "pickup", "enemy_swing", "enemy_bow", "enemy_orb", "slam",
]
## Sesin kendi düzeyi (dB)
const GAIN_DB := {
	"swing": -6.0, "swing_heavy": -4.0, "hit": -3.0, "hit_crit": -2.0, "hit_bone": -4.0, "hit_spirit": -4.0,
	"shield": -6.0, "enemy_die": -5.0, "spirit_die": -6.0, "hurt": -3.0, "player_death": -2.0,
	"dash": -8.0, "jump": -12.0, "land": -10.0, "bow": -5.0, "cast": -6.0, "blast": -3.0, "zap": -6.0,
	"holy": -7.0, "potion": -5.0, "level_up": -4.0, "pickup": -12.0, "enemy_swing": -9.0,
	"enemy_bow": -9.0, "enemy_orb": -10.0, "slam": -2.0,
}
## Aynı ses bu süreden (sn) sık çalınmaz: alan vuruşlarında üst üste binip patlamasın
const MIN_GAP := 0.045
const VOICES := 14
const HEAR_FULL := 10.0  # bu mesafeye kadar tam ses (m)
const HEAR_MAX := 34.0  # bu mesafeden uzağı duyulmaz
const SETTINGS_PATH := "user://settings.cfg"

var volume := 0.8  # 0..1
var listener: Node3D  # genelde oyuncu (main.gd atar)

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _last := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in NAMES:
		var s: AudioStream = load("res://audio/sfx/%s.wav" % n)
		if s:
			_streams[n] = s
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		volume = clampf(float(cfg.get_value("audio", "sfx", volume)), 0.0, 1.0)


## Konumsuz ses (oyuncunun kendi sesleri, arayüz).
func play(sound: String, vol_db := 0.0, pitch := 1.0, pitch_var := 0.06) -> void:
	if volume <= 0.001 or not _streams.has(sound):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last.get(sound, -1.0)) < MIN_GAP:
		return
	_last[sound] = now
	var p := _free_player()
	p.stream = _streams[sound]
	var ps := maxf(pitch * (1.0 + randf_range(-pitch_var, pitch_var)), 0.05)
	var db: float = GAIN_DB.get(sound, 0.0) + 2.0 + vol_db + linear_to_db(volume * volume)
	p.pitch_scale = ps
	p.volume_db = db
	p.play()


## Konumlu ses: dinleyiciden (oyuncu) uzaklaştıkça kısılır.
func play_at(sound: String, pos: Vector3, vol_db := 0.0, pitch := 1.0, pitch_var := 0.08) -> void:
	var att := 0.0
	if is_instance_valid(listener):
		var d := Vector2(pos.x - listener.global_position.x, pos.z - listener.global_position.z).length()
		if d >= HEAR_MAX:
			return
		if d > HEAR_FULL:
			att = linear_to_db(1.0 - (d - HEAR_FULL) / (HEAR_MAX - HEAR_FULL))
	play(sound, vol_db + att, pitch, pitch_var)


func set_volume(v: float) -> void:
	volume = clampf(v, 0.0, 1.0)
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("audio", "sfx", volume)
	cfg.save(SETTINGS_PATH)


func _free_player() -> AudioStreamPlayer:
	for i in VOICES:
		var p := _players[(_next + i) % VOICES]
		if not p.playing:
			_next = (_next + i + 1) % VOICES
			return p
	# hepsi doluysa en eskisini kes
	var q := _players[_next]
	_next = (_next + 1) % VOICES
	q.stop()
	return q
