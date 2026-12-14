extends Node
## Zindanlar: açık dünyadaki giriş kapıları ve zindana iniş/çıkış.
##
## Girişte [E] ile inilir: ekran kararır, açık dünya sahneden çıkarılır (bellekte bekler) ve zindan
## haritası ayrı bir harita olarak kurulur. Çıkınca zindan silinir, dünya aynen geri takılır.
## Zindanda ölen oyuncu Ocak'ta uyanır (main.gd önce force_exit çağırır).

const WM := preload("res://scripts/world/world_map.gd")
const MK := preload("res://scripts/world/mesh_kit.gd")
const FX := preload("res://scripts/fx.gd")
const Crypt := preload("res://scripts/dungeon/crypt.gd")

const ENTER_REACH := 3.4

var main: Node
var active := false
var current: Node3D
var _entry: Dictionary
var _fade: ColorRect
var _busy := false


func setup(m: Node) -> void:
	main = m
	for d in WM.DUNGEONS:
		var theme: String = d.get("theme", "crypt")
		var gate := _build_hollow_entrance() if theme == "hollow" else (_build_bell_entrance() if theme == "bell" else _build_entrance())
		gate.position = Vector3(d["pos"].x, 0, d["pos"].y)
		main.world.add_child(gate)  # dünyayla birlikte gelir gider
	var layer := CanvasLayer.new()
	layer.layer = 80
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0.0
	layer.add_child(_fade)


func _process(_delta: float) -> void:
	if _busy or main._respawning:
		return
	if active:
		current.tick(main)
		return
	var p: Vector3 = main.player.global_position
	for d in WM.DUNGEONS:
		if Vector2(p.x, p.z).distance_to(d["pos"]) < ENTER_REACH:
			main.hud.set_prompt("[E] İçeri gir: %s" % d["name"])
			if Input.is_action_just_pressed("interact"):
				enter(d)
			return


func enter(d: Dictionary) -> void:
	_busy = true
	_entry = d
	await _fade_to(1.0)
	# Dışarıdaki savaş yarıda kalır: düşmanlar dağılır, yarım kalan dalga sonra baştan gelir
	_clear_enemies()
	if is_instance_valid(main.boss):
		main.boss = null
		main.hud.set_boss(null)
	main.wave = maxi(main.wave - 1, 0)
	main.player.dismount()
	main.remove_child(main.world)
	main.villagers.visible = false
	current = Node3D.new()
	current.set_script(Crypt)
	current.dungeon_id = d["id"]
	main.add_child(current)
	active = true
	_place_player(current.start_position())
	main.hud.set_prompt("")
	await _fade_to(0.0)
	main.hud.flash("%s\nOdayı temizle, kapı açılsın." % d["name"], 2.5)
	_busy = false


## Yüzeye çık. died = true ise oyuncu Ocak'ta uyanacak (konumu main.gd ayarlar).
func leave(died := false) -> void:
	if not active:
		return
	_busy = true
	if not died:
		await _fade_to(1.0)
	_clear_enemies()
	main.hud.set_boss(null)
	current.queue_free()
	current = null
	active = false
	main.add_child(main.world)
	main.move_child(main.world, 0)
	main.villagers.visible = true
	main._next_wave_timer = 4.0
	if not died:
		var e: Vector2 = _entry["exit"]
		_place_player(Vector3(e.x, 0, e.y))
		main.hud.toast("Yüzeye çıktın")
		await _fade_to(0.0)
	_busy = false


func force_exit() -> void:
	await leave(true)


func _clear_enemies() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	for c in get_tree().get_nodes_in_group("corpses"):
		c.queue_free()


func _place_player(pos: Vector3) -> void:
	main.player.global_position = pos
	main.player.velocity = Vector3.ZERO
	main.player.cam_y = pos.y
	main.camera.global_position = pos + main.camera.offset


func _fade_to(a: float) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "modulate:a", a, 0.45)
	await tw.finished


## Mezarlıktaki mahzen kapısı: yere gömülü taş mezar odası, aşağı inen merdiven, iki solgun meşale.
func _build_entrance() -> Node3D:
	var root := Node3D.new()
	var stone := MK.mat(Color("6a645c"))
	var dark := MK.mat(Color("1c1917"))
	var moss := MK.mat(Color("4b5040"))
	# Taban ve arka duvar (kapı doğuya, yola bakar)
	MK.add(root, MK.box(Vector3(5.2, 0.3, 5.2)), stone, Vector3(0, 0.15, 0))
	MK.add(root, MK.box(Vector3(0.7, 3.2, 4.6)), stone, Vector3(-2.2, 1.6, 0))
	for z in [-2.1, 2.1]:
		MK.add(root, MK.box(Vector3(4.2, 2.6, 0.6)), stone, Vector3(-0.3, 1.3, z))
		MK.add(root, MK.box(Vector3(0.8, 3.4, 0.8)), stone, Vector3(1.8, 1.7, z))
		MK.add(root, MK.cone(0.5, 0.6, 4), stone, Vector3(1.8, 3.7, z))
	# Üçgen alınlık ve çatı
	MK.add(root, MK.box(Vector3(4.6, 0.4, 5.0)), stone, Vector3(-0.2, 3.1, 0))
	MK.add(root, MK.prism(Vector3(4.6, 1.2, 5.0)), moss, Vector3(-0.2, 3.9, 0), Vector3(0, 90, 0))
	# Karanlık ağız ve aşağı inen basamaklar
	MK.add(root, MK.box(Vector3(2.6, 0.05, 3.0)), dark, Vector3(-0.4, 0.31, 0))
	for i in 4:
		MK.add(root, MK.box(Vector3(0.5, 0.12, 2.6)), stone, Vector3(1.4 - i * 0.55, 0.28 - i * 0.07, 0))
	# Kırık mezar taşları
	for p in [Vector3(3.2, 0, -3.0), Vector3(3.6, 0, 2.6), Vector3(-3.6, 0, 3.4)]:
		MK.add(root, MK.box(Vector3(0.25, 1.0, 0.7)), stone, p + Vector3(0, 0.5, 0), Vector3(0, 0, 8))
	MK.bake(root)
	for z in [-1.3, 1.3]:
		var flame := Node3D.new()
		flame.add_to_group("no_bake")
		root.add_child(flame)
		MK.add(flame, MK.box(Vector3(0.12, 0.7, 0.12)), MK.mat(Color("3a2c22")), Vector3(2.4, 0.35, z * 1.9))
		MK.add(flame, MK.sphere(0.16, 5), MK.glow(Color(0.5, 1.0, 0.75), 1.6), Vector3(2.4, 0.85, z * 1.9))
	var light := OmniLight3D.new()
	light.light_color = Color(0.55, 1.0, 0.75)
	light.light_energy = 1.4
	light.omni_range = 7.0
	light.position = Vector3(2.6, 1.5, 0)
	root.add_child(light)
	MK.solid(root, Vector3(-0.6, 1.5, 0), Vector3(3.2, 3.0, 5.0))
	return root



## Fısıltılı Orman'daki Kovuk Ağacı: içi oyuk dev ölü ağaç, köklerin arasında aşağı inen karanlık ağız,
## dallarında soluk mavi ruh fenerleri. Ağız doğuya (yola) bakar.
func _build_hollow_entrance() -> Node3D:
	var root := Node3D.new()
	var bark := MK.mat(Color("2e2620"))
	var dark := MK.mat(Color("0e0c0b"))
	var moss := MK.mat(Color("34432f"))
	MK.add(root, MK.cyl(2.0, 2.8, 7.0, 9), bark, Vector3(-0.8, 3.5, 0))
	# Dev kökler
	for k in 7:
		var a := TAU * k / 7.0 + 0.3
		MK.add(root, MK.box(Vector3(0.6, 0.5, 3.0)), bark, Vector3(-0.8 + cos(a) * 2.6, 0.25, sin(a) * 2.6), Vector3(0, -rad_to_deg(a) + 90, -12))
	# Karanlık ağız (doğu)
	MK.add(root, MK.box(Vector3(0.4, 2.4, 2.0)), dark, Vector3(1.85, 1.2, 0))
	MK.add(root, MK.prism(Vector3(2.0, 0.8, 0.4)), dark, Vector3(1.85, 2.8, 0), Vector3(0, 90, 0))
	# Kırık tepe ve kuru dallar
	for k in 5:
		var a := TAU * k / 5.0
		var br := Node3D.new()
		br.position = Vector3(-0.8, 6.6, 0)
		br.rotation_degrees = Vector3(0, rad_to_deg(a), 50)
		root.add_child(br)
		MK.add(br, MK.cyl(0.08, 0.25, 2.6, 5), bark, Vector3(0, 1.3, 0))
	MK.add(root, MK.box(Vector3(3.6, 0.3, 3.6)), moss, Vector3(-0.8, 7.0, 0))
	MK.bake(root)
	for z in [-1.4, 1.4]:
		var lantern := Node3D.new()
		lantern.add_to_group("no_bake")
		root.add_child(lantern)
		MK.add(lantern, MK.box(Vector3(0.12, 0.9, 0.12)), MK.mat(Color("2a2420")), Vector3(2.6, 0.45, z * 1.3))
		MK.add(lantern, MK.sphere(0.17, 5), MK.glow(Color(0.55, 0.85, 1.0), 1.6), Vector3(2.6, 1.0, z * 1.3))
	var light := OmniLight3D.new()
	light.light_color = Color(0.55, 0.8, 1.0)
	light.light_energy = 1.5
	light.omni_range = 7.0
	light.position = Vector3(2.8, 1.5, 0)
	root.add_child(light)
	MK.solid_round(root, Vector3(-0.8, 0, 0), 2.5, 3.0)
	return root



## Çürük Bataklık'taki Batık Çan Kulesi: yarısı balçığa gömülmüş, eğilmiş yuvarlak taş kule;
## tepesinde kırık çan iskelesi, dibinde suya inen basamaklı kapı. Kapı doğuya bakar.
func _build_bell_entrance() -> Node3D:
	var root := Node3D.new()
	var stone := MK.mat(Color("5a6058"))
	var moss := MK.mat(Color("3f4a2c"))
	var dark := MK.mat(Color("0e1210"))
	var wood := MK.mat(Color("3a2c20"))
	var bronze := MK.mat(Color("6e5e34"), 0.5)
	var tower := Node3D.new()
	tower.rotation_degrees = Vector3(0, 0, 6)  # balçığa gömülürken eğilmiş
	root.add_child(tower)
	MK.add(tower, MK.cyl(2.2, 2.6, 5.5, 10), stone, Vector3(-0.8, 2.75, 0))
	MK.add(tower, MK.cyl(2.45, 2.45, 0.35, 10), moss, Vector3(-0.8, 5.5, 0))
	for k in 4:
		var a := TAU * k / 4.0
		MK.add(tower, MK.box(Vector3(0.35, 1.6, 0.35)), wood, Vector3(-0.8 + cos(a) * 1.5, 6.4, sin(a) * 1.5))
	MK.add(tower, MK.cone(2.1, 1.2, 4), MK.mat(Color("2c3028")), Vector3(-0.8, 7.8, 0), Vector3(0, 45, 0))
	MK.add(tower, MK.cyl(0.4, 0.8, 0.9, 10), bronze, Vector3(-0.8, 6.5, 0), Vector3(0, 0, -20))
	# Yosun lekeleri ve sızan su izleri
	for k in 5:
		var a := rng_angle(k)
		MK.add(tower, MK.box(Vector3(0.6, 1.6, 0.1)), moss, Vector3(-0.8 + cos(a) * 2.4, 1.2 + k * 0.6, sin(a) * 2.4), Vector3(0, -rad_to_deg(a) + 90, 0))
	# Kapı: doğu yüzünde karanlık ağız ve suya inen basamaklar
	MK.add(root, MK.box(Vector3(0.6, 2.4, 2.4)), stone, Vector3(1.5, 1.2, 0))
	MK.add(root, MK.box(Vector3(0.2, 2.0, 1.6)), dark, Vector3(1.85, 1.0, 0))
	for i in 3:
		MK.add(root, MK.box(Vector3(0.5, 0.1, 2.0)), stone, Vector3(2.3 + i * 0.5, 0.25 - i * 0.08, 0))
	# Çevresinde batık taşlar
	for p in [Vector3(3.2, 0, -2.6), Vector3(2.8, 0, 2.9), Vector3(-3.5, 0, 2.8)]:
		MK.add(root, MK.box(Vector3(0.7, 0.5, 0.9)), stone, p + Vector3(0, 0.2, 0), Vector3(12, 30, 8))
	MK.bake(root)
	for z in [-1.4, 1.4]:
		var lamp := Node3D.new()
		lamp.add_to_group("no_bake")
		root.add_child(lamp)
		MK.add(lamp, MK.box(Vector3(0.1, 1.6, 0.1)), wood, Vector3(2.6, 0.8, z * 1.5))
		MK.add(lamp, MK.sphere(0.15, 5), MK.glow(Color(0.65, 1.0, 0.45), 1.8), Vector3(2.6, 1.7, z * 1.5))
	var light := OmniLight3D.new()
	light.light_color = Color(0.65, 1.0, 0.5)
	light.light_energy = 1.4
	light.omni_range = 7.0
	light.position = Vector3(2.8, 1.5, 0)
	root.add_child(light)
	MK.solid_round(root, Vector3(-0.8, 0, 0), 2.5, 5.0)
	return root


static func rng_angle(k: int) -> float:
	return k * 1.3 + 0.4
