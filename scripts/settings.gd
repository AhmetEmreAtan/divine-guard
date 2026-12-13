extends RefCounted
## Oyuncu ayarları (ana ses, tam ekran). Müzik sesi scripts/music.gd'de; ikisi de user://settings.cfg dosyasında saklanır; menü açılışta uygular.

const PATH := "user://settings.cfg"

static var master_volume := 0.8  # 0..1
static var fullscreen := false
static var _loaded := false


static func load_and_apply() -> void:
	if not _loaded:
		var cf := ConfigFile.new()
		if cf.load(PATH) == OK:
			master_volume = clampf(float(cf.get_value("audio", "master", master_volume)), 0.0, 1.0)
			fullscreen = bool(cf.get_value("video", "fullscreen", fullscreen))
		_loaded = true
	apply_audio()
	# Tam ekran masaüstünde açılışta uygulanır; tarayıcı bunu yalnızca bir tıklamayla izin verir
	if fullscreen and not OS.has_feature("web"):
		set_fullscreen(true)


static func apply_audio() -> void:
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(master_volume, 0.0001)))
	AudioServer.set_bus_mute(bus, master_volume <= 0.001)


static func set_fullscreen(on: bool) -> void:
	fullscreen = on
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)


static func save() -> void:
	var cf := ConfigFile.new()
	cf.load(PATH)  # müzik ayarları (scripts/music.gd) da aynı dosyada: üzerine yazma
	cf.set_value("audio", "master", master_volume)
	cf.set_value("video", "fullscreen", fullscreen)
	cf.save(PATH)
