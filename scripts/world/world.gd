extends Node3D
## Açık dünya: ışık/ortam, gün-gece döngüsü ve parça (chunk) akışı.
## İzlenen hedefin (oyuncu) çevresindeki parçalar yüklenir, uzaktakiler kaldırılır.
## Bir parçanın el yapımı bölge sahnesi varsa (world_map.REGIONS) o kurulur, yoksa biyom dolgusu.
##
## Test tuşları: O = Ocak seviyesini değiştir (1-6), N = zamanı hızlandır (x40), B = saati 6 saat ileri al.

const WM := preload("res://scripts/world/world_map.gd")
const WildChunk := preload("res://scripts/world/wild_chunk.gd")
const DayNight := preload("res://scripts/world/day_night.gd")
const HV := preload("res://scripts/world/regions/hearth_village.gd")

signal hearth_level_changed(level: int)
signal region_entered(name: String)

## Ocak seviyesi = toplanan kristal parçası + 1 (1-6). İleride kayıt sisteminden gelecek.
var hearth_level := 1
## Yüklenecek parça halkası (1 = 3x3 parça, 192 x 192 m).
var load_radius := 1
var tracked: Node3D
## tracked yokken akışın merkezi (önizleme için).
var focus := Vector3.ZERO
var show_ui := true

var day_night: Node
var sun: DirectionalLight3D
var env: Environment

var _chunks := {}  # Vector2i -> Node3D
var _queue: Array[Vector2i] = []
var _village: Node3D
var _ui_label: Label
var _toast: Label
var _toast_t := 0.0
var _region := ""


func _ready() -> void:
	_setup_input()
	_build_lighting()
	_build_bounds()
	if show_ui:
		_build_ui()
	update_streaming(true)


func _setup_input() -> void:
	var actions := {"world_hearth_level": KEY_O, "world_time_fast": KEY_N, "world_time_skip": KEY_B}
	for a in actions:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
			var ev := InputEventKey.new()
			ev.physical_keycode = actions[a]
			InputMap.action_add_event(a, ev)


func _build_lighting() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = false
	env.glow_intensity = 0.6
	env.glow_bloom = 0.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)

	day_night = DayNight.new()
	day_night.sun = sun
	day_night.env = env
	add_child(day_night)
	day_night.apply()


## Dünyanın kenarı: kalın Solgunluk sisi ve görünmez duvar.
func _build_bounds() -> void:
	var h := WM.WORLD_HALF
	for i in 4:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		var horizontal := i < 2
		box.size = Vector3(h * 2 + 4, 60, 2) if horizontal else Vector3(2, 60, h * 2 + 4)  # zıplayarak aşılmasın
		cs.shape = box
		body.add_child(cs)
		var sgn := 1.0 if i % 2 == 0 else -1.0
		body.position = Vector3(0, 30, sgn * (h - 20)) if horizontal else Vector3(sgn * (h - 20), 30, 0)
		add_child(body)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_ui_label = Label.new()
	_ui_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_ui_label.position = Vector2(-360, 298)  # mini haritanın altında
	_ui_label.size = Vector2(340, 60)
	_ui_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ui_label.add_theme_font_size_override("font_size", 17)
	_ui_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_ui_label.add_theme_constant_override("outline_size", 5)
	layer.add_child(_ui_label)
	_toast = Label.new()
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.position = Vector2(-300, 70)
	_toast.size = Vector2(600, 50)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 30)
	_toast.add_theme_color_override("font_color", Color(1.0, 0.92, 0.7))
	_toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_toast.add_theme_constant_override("outline_size", 8)
	_toast.modulate.a = 0.0
	layer.add_child(_toast)


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("world_hearth_level"):
		set_hearth_level(hearth_level % 6 + 1)
	if Input.is_action_just_pressed("world_time_fast"):
		day_night.time_scale = 40.0 if day_night.time_scale == 1.0 else 1.0
	if Input.is_action_just_pressed("world_time_skip"):
		day_night.set_hour(day_night.hour + 6.0)
	update_streaming(false)

	var p := _center()
	var rn := WM.region_name_at(p)
	if rn != _region:
		_region = rn
		region_entered.emit(rn)
		_show_toast(rn)
	if _ui_label:
		var stage: String = HV.STAGES[hearth_level]
		_ui_label.text = "%s\nOcak Sv %d · %s%s\nO: Ocak seviyesi · N: hızlı zaman · B: +6 saat" % [
			day_night.clock_text(), hearth_level, stage, "  (x40)" if day_night.time_scale > 1.0 else ""]
	if _toast and _toast_t > 0.0:
		_toast_t -= delta
		_toast.modulate.a = clampf(_toast_t, 0.0, 1.0)


func _show_toast(text: String) -> void:
	if _toast:
		_toast.text = text
		_toast_t = 3.0


func _center() -> Vector3:
	return tracked.global_position if is_instance_valid(tracked) else focus


## Parça akışı. immediate = true: eksik parçaların hepsini hemen kur (ilk açılış, önizleme).
func update_streaming(immediate: bool) -> void:
	var cc := WM.chunk_of(_center())
	var wanted := {}
	for dz in range(-load_radius, load_radius + 1):
		for dx in range(-load_radius, load_radius + 1):
			var c := cc + Vector2i(dx, dz)
			if WM.in_world(c):
				wanted[c] = true
				if not _chunks.has(c) and not _queue.has(c):
					_queue.append(c)
	# Uzaklaşan parçaları kaldır (bir halka pay bırakarak, sınırda gidip gelmesin)
	for c in _chunks.keys():
		if maxi(absi(c.x - cc.x), absi(c.y - cc.y)) > load_radius + 1:
			_chunks[c].queue_free()
			_chunks.erase(c)
	_queue = _queue.filter(func(c): return wanted.has(c))
	# Yakındakiler önce
	_queue.sort_custom(func(a, b): return (a - cc).length_squared() < (b - cc).length_squared())
	if immediate:
		while not _queue.is_empty():
			_build_chunk(_queue.pop_front())
	elif not _queue.is_empty():
		_build_chunk(_queue.pop_front())  # karede bir parça: takılma olmasın


func _build_chunk(c: Vector2i) -> void:
	var root := Node3D.new()
	root.name = "Chunk_%d_%d" % [c.x, c.y]
	root.add_child(WildChunk.build_ground(c, hearth_level))
	if WM.REGIONS.has(c):
		var region: Node3D = load(WM.REGIONS[c]).instantiate()
		region.set("level", hearth_level)
		region.set("tracked", tracked)
		root.add_child(region)
		if c == Vector2i(0, 0):
			_village = region
	else:
		root.add_child(WildChunk.build_wild(c, hearth_level))
	add_child(root)
	_chunks[c] = root


func set_hearth_level(l: int) -> void:
	hearth_level = clampi(l, 1, 6)
	# Zemin rengi, sis ve köy seviyeye bağlı: yüklü parçaları yeniden kur
	for c in _chunks.keys():
		_chunks[c].free()
	_chunks.clear()
	_queue.clear()
	update_streaming(true)
	hearth_level_changed.emit(hearth_level)
	_show_toast("Ocak Sv %d · %s" % [hearth_level, HV.STAGES[hearth_level]])


func get_village() -> Node3D:
	return _village


func set_tracked(n: Node3D) -> void:
	tracked = n
	if is_instance_valid(_village):
		_village.tracked = n


## Köyün içi güvenli: Ocak'ın ışığı sisi ve yaratıkları uzak tutar.
func is_safe(p: Vector3) -> bool:
	return Vector2(p.x, p.z).distance_to(WM.HEARTH_POS) < WM.VILLAGE_RADIUS


func spawn_point() -> Vector3:
	return Vector3(0, 0, 4.0)
