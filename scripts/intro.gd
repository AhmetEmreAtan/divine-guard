extends Node3D
## Yeni oyunun hikâye girişi (Önsöz: Kül Gecesi). Yalnızca "Yeni Oyun"da oynar; "Devam et" atlar.
## Beş kısa sahne: Şafak Kristali → Varkas'ın ihaneti → Solgunluk → Kül Gecesi → Alden'in uyanışı.
## Son sahnede Aurel, Alden'e dört ilahi yolu gösterir; ardından sınıf seçme ekranı açılır ve oyun
## Ocak Köyü'nde Rahibe Elara'yla kısa bir konuşmayla başlar (main.gd, GameState.village_intro).
## Her şey koddan kurulur. Space / Enter / tık: devam · Esc: girişi atla.
## Metin hikâye belgesinin önsözünden kısaltıldı.

const MK := preload("res://scripts/world/mesh_kit.gd")
const VB := preload("res://scripts/world/village_buildings.gd")
const CharacterModel := preload("res://scripts/character_model.gd")
const EnemyModel := preload("res://scripts/enemy_model.gd")
const ClassData := preload("res://scripts/class_data.gd")
const GameState := preload("res://scripts/game_state.gd")

const GOLD := Color(1.0, 0.84, 0.4)
const TYPE_SPEED := 45.0  # harf / sn
const AUTO_NEXT := 7.0  # yazı bittikten sonra kendiliğinden geçme süresi (sn)

var env: Environment
var sun: DirectionalLight3D
var cam: Camera3D
var stage: Node3D

# Kamera düzeneği: bakılan noktanın çevresinde açı / uzaklık / yükseklik (hepsi tween'lenir)
var cam_angle := 0.0
var cam_dist := 12.0
var cam_height := 5.0
var cam_look := Vector3.ZERO
var _shake := 0.0

# Arayüz
var _caption: Label
var _who: Label
var _text: Label
var _hint: Label
var _fade: ColorRect
var _flash: ColorRect

var _shots: Array = []
var _shot := -1
var _page := -1
var _typing := false
var _wait := 0.0
var _busy := false  # sahne geçişi sürüyor
var _done := false
var _t := 0.0

# Sahnelerde hareket eden şeyler
var _crystal: Node3D
var _alden: Node3D
var _chest_light: OmniLight3D
var _fires: Array = []
var _ghost_mats: Array = []


func _ready() -> void:
	_build_world()
	_build_ui()
	_shots = [
		{"title": "Önsöz · Şafak Kristali", "build": _build_sky, "cam": [0.6, 13.0, 4.5, Vector3(0, 2.0, 0)], "pan": [2.2, 10.5, 3.6],
			"pages": [
				["", "Eskiden gökyüzünün en yüksek noktasında, bulutların bile ulaşamadığı bir yerde Şafak Kristali yanardı. Işık tanrısı Aurel'in kalbinden kopmuş bir parçaydı."],
				["", "Kristali İlahi Muhafızlar korurdu. Aurel onları sıradan insanların arasından seçerdi: bir çoban kızı, bir demircinin oğlu, adını kimsenin bilmediği bir yolcu. Halk onlara Divine Guard derdi."],
			]},
		{"title": "Önsöz · Varkas", "build": _build_betrayal, "cam": [-0.4, 9.0, 3.2, Vector3(0, 1.8, 0)], "pan": [0.5, 8.0, 3.0],
			"pages": [
				["", "Muhafızların en parlağı Varkas'tı. Yüz yıl boyunca tek bir savaş kaybetmedi. Ama her zaferden sonra biraz daha yaşlandı ve bir gün aynaya bakıp ölümü gördü."],
				["Varkas", "\"Ben ışığı yüz yıl korudum. Neden ışık beni korumuyor?\""],
				["", "Bir gece, sonradan Kül Gecesi diye anılacak o gece, Varkas kılıcını kristale kaldırdı. Kristal beş parçaya bölündü ve parçalar dünyanın beş köşesine düştü.", _shatter],
			]},
		{"title": "Önsöz · Solgunluk", "build": _build_pale, "cam": [0.7, 15.0, 4.5, Vector3(0, 1.4, -3.5)], "pan": [0.15, 12.5, 3.6],
			"pages": [
				["", "Ardından Solgunluk geldi. Önce renkler gitti, sonra kuşların sesi. Gri bir sis yerden yükseldi ve mezarlıklarda ölüler kalktı.", _raise_dead],
				["", "Varkas ölmedi. Kristalin gücünü içine çekip ölümsüz oldu ve insanlar ona Solgun Kral demeye başladı. Beş komutanı, parçaların düştüğü toprakları sisle yönetiyor."],
			]},
		{"title": "Önsöz · Kül Gecesi", "build": _build_ruins, "cam": [0.8, 14.0, 8.0, Vector3(0, 0.3, 0)], "pan": [0.2, 6.5, 3.2],
			"pages": [
				["", "Kül Gecesi'nin ateşleri sınırdaki küçük bir kasabaya da ulaştı. Sabaha karşı geriye yalnızca yanmış kirişler ve dumanı tüten taşlar kaldı."],
				["", "Ve o yıkıntıların arasında, bir zamanlar kimsenin dönüp bakmadığı fakir bir genç yatıyordu. Adı Alden'di."],
			]},
		{"title": "Uyanış", "build": Callable(), "cam": [0.2, 6.5, 3.2, Vector3(0, 0.3, 0)], "pan": [-0.5, 7.5, 2.6],
			"pages": [
				["", "Alden gözlerini açtığında gökyüzü griydi. Göğsünde, kalbinin tam üstünde, onu yakmayan bir ateş vardı.", _wake_up],
				["", "Hayatı boyunca özel bir şeyi olmamıştı: babasından kalan paslı bir kılıç, yamalı bir gömlek, kimsenin hatırlamadığı bir isim."],
				["Aurel", "\"Alden. Son kıvılcımım artık sende. Ocak sönmek üzere ve kristalim beş parça hâlinde sisin içinde.\"", _divine_light],
				["Aurel", "\"Muhafızlar dört yolda yürürdü: kılıç, ışık büyüsü, yay ve yargı. Hangi yolda yürüyeceğini sen seç.\"", _show_paths],
			]},
	]
	Music.play("menu")
	_fade.color.a = 1.0
	_next_shot()


# ---------------------------------------------------------------- Akış

func _unhandled_input(event: InputEvent) -> void:
	if _done:
		return
	var key: bool = event is InputEventKey and event.pressed and not event.echo
	if key and event.keycode == KEY_ESCAPE:
		_finish()
		return
	var advance: bool = (key and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_E]) \
		or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	if advance:
		get_viewport().set_input_as_handled()
		_advance()


func _advance() -> void:
	if _busy:
		return
	if _typing:
		_typing = false
		_text.visible_ratio = 1.0
		_wait = AUTO_NEXT
		return
	_next_page()


func _next_page() -> void:
	var pages: Array = _shots[_shot]["pages"]
	_page += 1
	if _page >= pages.size():
		_next_shot()
		return
	var p: Array = pages[_page]
	_who.text = p[0]
	_who.visible = p[0] != ""
	_text.text = p[1]
	_text.visible_ratio = 0.0
	_typing = true
	_wait = AUTO_NEXT
	if p.size() > 2:
		(p[2] as Callable).call()


func _next_shot() -> void:
	_busy = true
	_shot += 1
	if _shot >= _shots.size():
		_finish()
		return
	var s: Dictionary = _shots[_shot]
	if _shot > 0 and (s["build"] as Callable).is_valid():
		var tw := create_tween()
		tw.tween_property(_fade, "color:a", 1.0, 0.7)
		await tw.finished
	if (s["build"] as Callable).is_valid():
		for c in stage.get_children():
			c.queue_free()
		_crystal = null
		_fires.clear()
		await get_tree().process_frame
		(s["build"] as Callable).call()
	var c: Array = s["cam"]
	cam_angle = c[0]
	cam_dist = c[1]
	cam_height = c[2]
	cam_look = c[3]
	# Yavaş kamera hareketi: sahne boyunca hedef açı / uzaklık / yüksekliğe süzül
	var pan: Array = s["pan"]
	var dur := 7.0 * (s["pages"] as Array).size()
	var cw := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	cw.tween_property(self, "cam_angle", pan[0], dur)
	cw.tween_property(self, "cam_dist", pan[1], dur)
	cw.tween_property(self, "cam_height", pan[2], dur)
	_caption.text = s["title"]
	_caption.modulate.a = 0.0
	_text.text = ""
	_who.visible = false
	var fw := create_tween()
	fw.tween_property(_fade, "color:a", 0.0, 0.9)
	fw.parallel().tween_property(_caption, "modulate:a", 1.0, 1.2)
	await fw.finished
	_busy = false
	_page = -1
	_next_page()


func _finish() -> void:
	if _done:
		return
	_done = true
	GameState.intro_to_select = true
	GameState.village_intro = true
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.6)
	await tw.finished
	get_tree().change_scene_to_file("res://menu.tscn")


func _process(delta: float) -> void:
	_t += delta
	if _typing:
		var n := _text.text.length()
		_text.visible_ratio = minf(1.0, _text.visible_ratio + TYPE_SPEED * delta / maxf(1.0, n))
		if _text.visible_ratio >= 1.0:
			_typing = false
	elif not _busy and not _done and _page >= 0:
		_wait -= delta
		if _wait <= 0.0:
			_next_page()
	_hint.modulate.a = 0.45 + 0.25 * sin(_t * 3.0)

	# Kamera
	var off := Vector3(sin(cam_angle) * cam_dist, cam_height, cos(cam_angle) * cam_dist)
	var shake := Vector3.ZERO
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 1.5)
		shake = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * 0.5
	cam.global_position = cam_look + off + shake
	cam.look_at(cam_look + shake * 0.5, Vector3.UP)

	if is_instance_valid(_crystal):
		_crystal.rotation.y += delta * 0.6
		_crystal.position.y = 2.7 + sin(_t * 1.4) * 0.08
	for f in _fires:
		if is_instance_valid(f):
			f.light_energy = f.get_meta("base") * (0.8 + 0.25 * sin(_t * 9.0 + f.get_meta("ph")) + randf() * 0.1)


# ---------------------------------------------------------------- Dünya ve arayüz

func _build_world() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = false  # WebGL'de glow ekranı beyazlatıyor
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)
	cam = Camera3D.new()
	cam.fov = 40.0
	cam.near = 0.1
	cam.far = 200.0
	cam.current = true
	add_child(cam)
	stage = Node3D.new()
	add_child(stage)


func _set_light(bg: Color, ambient: Color, amb_energy: float, sun_col: Color, sun_energy: float, sun_rot: Vector3) -> void:
	env.background_color = bg
	env.ambient_light_color = ambient
	env.ambient_light_energy = amb_energy
	sun.light_color = sun_col
	sun.light_energy = sun_energy
	sun.rotation_degrees = sun_rot


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	# Sinema şeritleri
	var top := ColorRect.new()
	top.color = Color.BLACK
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.custom_minimum_size.y = 64
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	var bottom := ColorRect.new()
	bottom.color = Color(0, 0, 0, 0.92)
	bottom.anchor_left = 0.0
	bottom.anchor_right = 1.0
	bottom.anchor_top = 1.0
	bottom.anchor_bottom = 1.0
	bottom.offset_top = -170
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom)
	var line := ColorRect.new()
	line.color = Color(GOLD, 0.35)
	line.anchor_right = 1.0
	line.offset_left = 0
	line.offset_bottom = 1
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(line)

	_caption = _label("", 22, GOLD)
	_caption.position = Vector2(40, 18)
	_caption.add_theme_constant_override("outline_size", 6)
	top.add_child(_caption)

	_who = _label("", 20, GOLD)
	_who.position = Vector2(170, 18)
	bottom.add_child(_who)
	_text = _label("", 21, Color(0.93, 0.91, 0.86))
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.anchor_right = 1.0
	_text.offset_left = 170
	_text.offset_right = -170
	_text.offset_top = 48
	_text.offset_bottom = 140
	_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	bottom.add_child(_text)
	_hint = _label("Space / tık: devam   ·   Esc: girişi atla", 14, Color(1, 1, 1, 0.8))
	_hint.anchor_left = 1.0
	_hint.anchor_right = 1.0
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_left = -360
	_hint.offset_top = -32
	_hint.offset_right = -24
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bottom.add_child(_hint)

	var skip := Button.new()
	skip.text = "Atla  ›"
	skip.flat = true
	skip.focus_mode = Control.FOCUS_NONE
	skip.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	skip.add_theme_color_override("font_hover_color", GOLD)
	skip.add_theme_font_size_override("font_size", 18)
	skip.anchor_left = 1.0
	skip.anchor_right = 1.0
	skip.offset_left = -120
	skip.offset_top = 14
	skip.offset_right = -24
	skip.pressed.connect(_finish)
	top.add_child(skip)

	_flash = ColorRect.new()
	_flash.color = Color(1, 0.95, 0.8, 0.0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_flash)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 1)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_fade)


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


# ---------------------------------------------------------------- Sahneler

## Gökyüzündeki tapınak: yüzen taş platform, kristal ve dört yolun Muhafızları.
func _build_sky() -> void:
	_set_light(Color(0.05, 0.07, 0.16), Color(0.5, 0.55, 0.8), 0.4, Color(1.0, 0.9, 0.7), 0.75, Vector3(-40, 30, 0))
	_sky_platform()
	var i := 0
	for id in ClassData.ORDER:
		var a := TAU * i / 4.0 + PI / 4.0
		var m := _figure(id)
		m.position = Vector3(cos(a) * 3.2, 0.4, sin(a) * 3.2)
		m.rotation.y = atan2(-m.position.x, -m.position.z)  # dışarı bakar: kristalin bekçileri
		i += 1


func _sky_platform() -> void:
	var p := Node3D.new()
	stage.add_child(p)
	var stone := MK.mat(Color(0.48, 0.46, 0.52))
	var dark := MK.mat(Color(0.4, 0.38, 0.45))
	MK.add(p, MK.cyl(5.0, 4.2, 0.6, 12), stone, Vector3(0, 0.1, 0))
	MK.add(p, MK.cyl(4.0, 1.2, 2.2, 12), dark, Vector3(0, -1.3, 0))
	MK.add(p, MK.cyl(1.3, 1.5, 0.4, 8), dark, Vector3(0, 0.6, 0))
	MK.add(p, MK.cyl(0.7, 0.9, 1.1, 8), stone, Vector3(0, 1.3, 0))
	for k in 8:
		var a := TAU * k / 8.0
		MK.add(p, MK.box(Vector3(0.35, 1.6, 0.35)), stone, Vector3(cos(a) * 4.6, 1.2, sin(a) * 4.6))
		MK.add(p, MK.sphere(0.14, 5), MK.lamp(), Vector3(cos(a) * 4.6, 2.1, sin(a) * 4.6))
	# Bulutlar: platformun altında yumuşak beyaz kümeler
	var cloud := MK.clear_glow(Color(0.85, 0.88, 1.0), 0.22)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k in 26:
		var a := rng.randf() * TAU
		var d := rng.randf_range(6.0, 22.0)
		MK.add(p, MK.sphere(1.0, 8), cloud, Vector3(cos(a) * d, rng.randf_range(-4.5, -2.0), sin(a) * d),
			Vector3.ZERO, Vector3(rng.randf_range(2.5, 5.0), 0.8, rng.randf_range(2.0, 3.5)))
	MK.bake(p)
	# Gökten inen ışık huzmesi
	var beam := MK.add(stage, MK.cyl(0.5, 0.9, 30.0, 10), MK.clear_glow(Color(1.0, 0.9, 0.55), 0.12), Vector3(0, 17, 0))
	beam.add_to_group("no_bake")
	_crystal = Node3D.new()
	stage.add_child(_crystal)
	var cm := MK.glow(Color(1.0, 0.88, 0.45), 2.2)
	MK.add(_crystal, MK.cyl(0.0, 0.55, 0.9, 6), cm, Vector3(0, 0.45, 0))
	MK.add(_crystal, MK.cyl(0.55, 0.0, 0.7, 6), cm, Vector3(0, -0.35, 0))
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.85, 0.5)
	l.light_energy = 2.5
	l.omni_range = 9.0
	_crystal.add_child(l)
	_crystal.position.y = 2.7


func _build_betrayal() -> void:
	_set_light(Color(0.04, 0.04, 0.09), Color(0.5, 0.5, 0.7), 0.4, Color(0.9, 0.85, 0.8), 0.8, Vector3(-30, -50, 0))
	_sky_platform()
	var v := _figure("kutsal_savasci", Color(0.55, 0.55, 0.6))
	v.position = Vector3(0, 0.4, 2.4)
	v.scale = Vector3.ONE * 1.15
	v.set_meta("is_varkas", true)
	var arm: Node3D = v.get_node_or_null("ArmR")
	if arm:
		arm.rotation_degrees.x = 150  # kılıç havada


## Kristal kırılır: beyaz parlama, sarsıntı, beş parça dünyanın beş köşesine uçar.
func _shatter() -> void:
	if not is_instance_valid(_crystal):
		return
	await get_tree().create_timer(1.2).timeout
	if not is_instance_valid(_crystal):
		return
	var at := _crystal.global_position
	_crystal.queue_free()
	_shake = 1.0
	var fl := create_tween()
	fl.tween_property(_flash, "color:a", 0.85, 0.08)
	fl.tween_property(_flash, "color:a", 0.0, 0.9)
	var sm := MK.glow(Color(1.0, 0.85, 0.4), 2.5)
	for k in 5:
		var s := Node3D.new()
		stage.add_child(s)
		s.global_position = at
		MK.add(s, MK.cyl(0.0, 0.22, 0.5, 5), sm, Vector3.ZERO)
		var tl := OmniLight3D.new()
		tl.light_color = Color(1.0, 0.8, 0.4)
		tl.light_energy = 1.5
		tl.omni_range = 4.0
		s.add_child(tl)
		var a := TAU * k / 5.0 + 0.3
		var end := at + Vector3(cos(a) * 30.0, -14.0, sin(a) * 30.0)
		var mid := at + Vector3(cos(a) * 9.0, 5.0, sin(a) * 9.0)
		var tw := s.create_tween()
		tw.tween_property(s, "global_position", mid, 0.7).set_ease(Tween.EASE_OUT)
		tw.tween_property(s, "global_position", end, 1.6).set_ease(Tween.EASE_IN)
		tw.tween_callback(s.queue_free)
	# Işık griye döner
	var lw := create_tween().set_parallel()
	lw.tween_property(env, "background_color", Color(0.12, 0.12, 0.13), 2.5)
	lw.tween_property(env, "ambient_light_color", Color(0.6, 0.6, 0.6), 2.5)
	lw.tween_property(sun, "light_color", Color(0.7, 0.72, 0.75), 2.5)


## Solgunluk: gri ova, mezarlık, sis; ölüler kalkar, arkada Solgun Kral.
func _build_pale() -> void:
	_set_light(Color(0.32, 0.34, 0.33), Color(0.62, 0.66, 0.62), 0.55, Color(0.75, 0.78, 0.76), 0.7, Vector3(-55, 20, 0))
	var g := Node3D.new()
	stage.add_child(g)
	MK.add(g, MK.box(Vector3(80, 0.2, 80)), MK.mat(Color(0.33, 0.34, 0.31)), Vector3(0, -0.1, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var stone := MK.mat(Color(0.5, 0.5, 0.52))
	for k in 18:
		var p := Vector3(rng.randf_range(-9, 9), 0, rng.randf_range(-9, 5))
		MK.add(g, MK.box(Vector3(0.6, 0.9, 0.18)), stone, p + Vector3(0, 0.45, 0), Vector3(rng.randf_range(-12, 12), rng.randf_range(-20, 20), rng.randf_range(-10, 10)))
		MK.add(g, MK.box(Vector3(0.7, 0.08, 1.4)), MK.mat(Color(0.27, 0.27, 0.25)), p + Vector3(0, 0.04, 0.85))
	var wood := MK.mat(Color(0.22, 0.2, 0.19))
	for k in 7:
		var p := Vector3(rng.randf_range(-14, 14), 0, rng.randf_range(-14, -4))
		MK.add(g, MK.cyl(0.12, 0.22, 3.2, 6), wood, p + Vector3(0, 1.6, 0), Vector3(0, 0, rng.randf_range(-8, 8)))
		for b in 3:
			MK.add(g, MK.cyl(0.03, 0.07, 1.4, 5), wood, p + Vector3(0, 2.0 + b * 0.5, 0), Vector3(rng.randf_range(-20, 20), b * 120, 55))
	# Kayanın üstünde Solgun Kral
	MK.add(g, MK.cyl(1.6, 2.6, 2.2, 7), MK.mat(Color(0.3, 0.3, 0.32)), Vector3(0, 1.1, -9))
	MK.bake(g)
	var king := _figure("kutsal_savasci", Color(0.4, 0.42, 0.45))
	king.position = Vector3(0, 2.2, -9)
	king.rotation.y = PI  # kameraya bakar
	king.scale = Vector3.ONE * 1.6
	_fog(Color(0.78, 0.8, 0.78), 0.1, 7)


func _raise_dead() -> void:
	var bone := StandardMaterial3D.new()
	bone.albedo_color = Color(0.86, 0.84, 0.76)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for k in 9:
		var sk := EnemyModel.build("skeleton" if k % 3 else "archer", 1.6, bone)
		stage.add_child(sk)
		var p := Vector3(rng.randf_range(-6, 6), -1.8, rng.randf_range(-6, 4))
		sk.position = p
		sk.visible = false
		sk.rotation.y = PI + rng.randf_range(-0.6, 0.6)
		var tw := sk.create_tween()
		tw.tween_interval(0.3 + k * 0.35)
		tw.tween_callback(sk.show)
		tw.tween_property(sk, "position:y", 0.0, 1.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Kül Gecesi: yanmış kasaba, korlar, alevler; ortada yatan Alden.
func _build_ruins() -> void:
	_set_light(Color(0.06, 0.04, 0.05), Color(0.45, 0.32, 0.3), 0.35, Color(0.55, 0.5, 0.65), 0.35, Vector3(-60, 40, 0))
	var g := Node3D.new()
	stage.add_child(g)
	MK.add(g, MK.box(Vector3(60, 0.2, 60)), MK.mat(Color(0.2, 0.17, 0.15)), Vector3(0, -0.1, 0))
	var spots := [Vector3(-4.5, 0, -3.5), Vector3(4.2, 0, -4.0), Vector3(-5.5, 0, 3.0), Vector3(5.0, 0, 3.5), Vector3(0.5, 0, -7.5), Vector3(-9.0, 0, -1.0), Vector3(9.0, 0, -0.5)]
	var i := 0
	for p in spots:
		var r := VB.ruin(i)
		r.position = p
		r.rotation.y = MK.face_center(p) + i * 0.4
		g.add_child(r)
		i += 1
	var ash := MK.mat(Color(0.12, 0.1, 0.09))
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for k in 30:
		MK.add(g, MK.box(Vector3(rng.randf_range(0.2, 0.6), 0.1, rng.randf_range(0.2, 0.6))), ash,
			Vector3(rng.randf_range(-8, 8), 0.05, rng.randf_range(-8, 8)), Vector3(0, rng.randf() * 90, 0))
	MK.add(g, MK.box(Vector3(0.12, 0.05, 0.95)), MK.mat(Color(0.55, 0.38, 0.26)), Vector3(0.75, 0.04, 0.4), Vector3(0, 35, 0))  # paslı kılıç yanında
	MK.bake(g)
	for p in [spots[0], spots[1], spots[3], spots[4]]:
		_fire(p + Vector3(0, 0.6, 0))
	_embers()
	_alden = _figure("alden")
	_alden.position = Vector3(0, 0.22, -0.4)
	_alden.rotation_degrees = Vector3(90, 200, 0)  # sırtüstü yatıyor
	_fog(Color(0.4, 0.33, 0.3), 0.12, 4)


func _fire(at: Vector3) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.5, 0.2)
	l.omni_range = 6.0
	l.set_meta("base", 1.8)
	l.set_meta("ph", randf() * TAU)
	l.position = at + Vector3(0, 0.6, 0)
	stage.add_child(l)
	_fires.append(l)
	var fl := CPUParticles3D.new()
	fl.mesh = MK.sphere(0.12, 5)
	fl.material_override = MK.ember()
	fl.amount = 18
	fl.lifetime = 0.9
	fl.position = at
	fl.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fl.emission_sphere_radius = 0.35
	fl.direction = Vector3.UP
	fl.spread = 15.0
	fl.gravity = Vector3(0, 1.5, 0)
	fl.initial_velocity_min = 0.6
	fl.initial_velocity_max = 1.4
	fl.scale_amount_min = 0.6
	fl.scale_amount_max = 1.6
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	fl.scale_amount_curve = curve
	stage.add_child(fl)


func _embers() -> void:
	var e := CPUParticles3D.new()
	e.mesh = MK.sphere(0.035, 4)
	e.material_override = MK.ember()
	e.amount = 70
	e.lifetime = 5.0
	e.preprocess = 5.0
	e.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	e.emission_box_extents = Vector3(9, 0.5, 9)
	e.direction = Vector3(0.3, 1, 0)
	e.spread = 30.0
	e.gravity = Vector3(0.2, 0.3, 0)
	e.initial_velocity_min = 0.3
	e.initial_velocity_max = 0.9
	stage.add_child(e)


## Yere yakın, yavaşça kayan yarı saydam sis katmanları.
func _fog(c: Color, alpha: float, count: int) -> void:
	var m := MK.clear_glow(c, alpha)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for k in count:
		var plane := PlaneMesh.new()
		plane.size = Vector2(rng.randf_range(10, 18), rng.randf_range(6, 10))
		var f := MK.add(stage, plane, m, Vector3(rng.randf_range(-6, 6), 0.25 + k * 0.12, rng.randf_range(-6, 6)))
		var tw := f.create_tween().set_loops()  # düğüme bağlı: sahne temizlenince tween de ölür (yoksa sonsuz döngü)
		var dx := rng.randf_range(1.5, 3.0) * (1 if k % 2 else -1)
		tw.tween_property(f, "position:x", f.position.x + dx, rng.randf_range(5, 8)).set_trans(Tween.TRANS_SINE)
		tw.tween_property(f, "position:x", f.position.x, rng.randf_range(5, 8)).set_trans(Tween.TRANS_SINE)


func _wake_up() -> void:
	if not is_instance_valid(_alden):
		return
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_alden, "rotation_degrees", Vector3(0, 195, 0), 2.2)
	tw.tween_property(_alden, "position", Vector3(0, 0, 0), 2.2)
	tw.tween_property(self, "cam_look", Vector3(0, 0.9, 0), 2.2)
	# Göğüste altın ışık
	var glow := MK.add(_alden, MK.sphere(0.09, 8), MK.glow(Color(1.0, 0.85, 0.4), 3.0), Vector3(0, 0.88, -0.29))
	glow.scale = Vector3.ONE * 0.1
	_chest_light = OmniLight3D.new()
	_chest_light.light_color = Color(1.0, 0.82, 0.45)
	_chest_light.light_energy = 0.0
	_chest_light.omni_range = 4.0
	_chest_light.position = Vector3(0, 0.9, -0.6)
	_alden.add_child(_chest_light)
	var gw := create_tween().set_parallel()
	gw.tween_property(glow, "scale", Vector3.ONE, 2.5).set_delay(1.6)
	gw.tween_property(_chest_light, "light_energy", 2.0, 2.5).set_delay(1.6)
	# Alden'in elinde paslı kılıç
	var arm: Node3D = _alden.get_node_or_null("ArmR")
	if arm:
		var aw := create_tween()
		aw.tween_interval(2.0)
		aw.tween_property(arm, "rotation_degrees:x", 25.0, 0.8)


## Aurel konuşur: gökten Alden'in üstüne ışık sütunu iner, gökyüzü aydınlanır.
func _divine_light() -> void:
	var beam := MK.add(stage, MK.cyl(0.9, 1.3, 40.0, 12), MK.clear_glow(Color(1.0, 0.88, 0.5), 0.0), Vector3(0, 20, 0))
	var m := (beam.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
	beam.material_override = m
	var tw := create_tween().set_parallel()
	tw.tween_property(m, "albedo_color:a", 0.22, 1.5)
	tw.tween_property(env, "background_color", Color(0.18, 0.13, 0.1), 2.0)
	tw.tween_property(env, "ambient_light_energy", 0.6, 2.0)
	if _chest_light:
		tw.tween_property(_chest_light, "light_energy", 3.2, 1.5)
	var ring := MK.add(stage, MK.cyl(1.4, 1.4, 0.02, 24), MK.clear_glow(Color(1.0, 0.85, 0.45), 0.35), Vector3(0, 0.03, 0))
	ring.scale = Vector3(0.1, 1, 0.1)
	tw.tween_property(ring, "scale", Vector3.ONE, 1.5)
	_set_cam_tween(0.9, 9.5, 4.0, 6.0)


## Dört yolun ışıktan siluetleri Alden'in çevresinde belirir.
func _show_paths() -> void:
	_ghost_mats.clear()
	var i := 0
	for id in ClassData.ORDER:
		var acc: Color = ClassData.CLASSES[id]["color"]
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(acc.lightened(0.35), 0.0)
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ghost_mats.append(m)
		var a := -PI * 0.75 + i * PI / 2.0 + 0.2
		var g := CharacterModel.build(id)
		_override(g, m)
		g.position = Vector3(cos(a) * 2.6, 0.0, sin(a) * 2.6)
		g.rotation.y = atan2(g.position.x, g.position.z)  # Alden'e bakar
		g.scale = Vector3.ONE * 1.1
		stage.add_child(g)
		MK.bake(g)
		var tw := create_tween()
		tw.tween_interval(0.4 + i * 0.45)
		tw.tween_property(m, "albedo_color:a", 0.6, 1.0)
		i += 1
	_set_cam_tween(1.6, 10.5, 5.0, 7.0)


func _set_cam_tween(angle: float, dist: float, height: float, dur: float) -> void:
	var cw := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	cw.tween_property(self, "cam_angle", angle, dur)
	cw.tween_property(self, "cam_dist", dist, dur)
	cw.tween_property(self, "cam_height", height, dur)


# ---------------------------------------------------------------- Yardımcılar

## Sahneye bir karakter koyar. tint verilirse bütün parçalar o tona çekilir (Varkas, Solgun Kral).
func _figure(class_id: String, tint := Color(0, 0, 0, 0)) -> Node3D:
	var m := CharacterModel.build(class_id)
	if tint.a > 0.0:
		_tint(m, tint)
	stage.add_child(m)
	return m


func _tint(n: Node, c: Color) -> void:
	for ch in n.get_children():
		if ch is MeshInstance3D and ch.material_override is StandardMaterial3D:
			var src: StandardMaterial3D = ch.material_override
			var m := StandardMaterial3D.new()
			var g := src.albedo_color.get_luminance()
			m.albedo_color = Color(c.r * (0.5 + g), c.g * (0.5 + g), c.b * (0.5 + g))
			if src.emission_enabled:
				m.emission_enabled = true
				m.emission = Color(0.55, 0.75, 0.7)
				m.emission_energy_multiplier = 0.8
			ch.material_override = m
		_tint(ch, c)


func _override(n: Node, mat: Material) -> void:
	for ch in n.get_children():
		if ch is MeshInstance3D:
			ch.material_override = mat
		_override(ch, mat)
