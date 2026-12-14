extends Node3D
## Zindan haritası (dungeon_id ile seçilir): Unutulmuş Mahzen (Kül Ovası, mezarlığın altı) ve
## Kovuk Ağacı (Fısıltılı Orman, dev ölü ağacın kökleri arası).
##
## El yapımı 6 oda kuzeye doğru dizilir (Hades tarzı): odaya girince arkandaki kapı kapanır,
## düşmanlar 1-2 dalga hâlinde gelir, oda temizlenince iki kapı da açılır. Son odada zindan
## bossu Solgun Başrahip Morvan; yenilince sandık (Kül özü) ve yüzeye dönüş ışığı çıkar.
##
## Kamera güneydoğudan baktığı için kuzey ve batı duvarları yüksek, güney ve doğu duvarları alçak
## çizilir (çarpışma hepsinde tam boy). Her oda ayrı birleşik model (WebGL ve ışık sınırı için).

const MK := preload("res://scripts/world/mesh_kit.gd")
const FX := preload("res://scripts/fx.gd")
const EnemyScript := preload("res://scripts/enemy.gd")
const SwampEnemy := preload("res://scripts/swamp_enemy.gd")

## Dünyanın uzağında kurulur ki köy/Ocak kontrolleri karışmasın.
const ORIGIN := Vector3(1000, 0, 1000)
const DOOR_HALF := 2.0
const WALL_T := 0.6
const TALL := 3.4
const LOW := 0.55

## Zindan verileri. c = oda merkezi (x, z), size = (genişlik, derinlik),
## waves = sırayla gelen düşman grupları. (T: denge, isimler)
const DATA := {
	"unutulmus_mahzen": {
		"theme": "crypt",
		"reward": 40,
		"boss": {"kind": "archpriest", "name": "Solgun Başrahip Morvan", "title": "Unutulmuş Mahzen'in efendisi",
			"wake": "Mahzenin efendisi uyandı", "summons": ["skeleton", "hound"]},
		"rooms": [
			{"name": "Merdiven Dibi", "c": Vector2(0, 0), "size": Vector2(10, 10), "waves": []},
			{"name": "Kemik Salonu", "c": Vector2(0, -20), "size": Vector2(18, 14),
				"waves": [{"skeleton": 4, "rat": 4}, {"skeleton": 3, "archer": 1}]},
			{"name": "Okçu Galerisi", "c": Vector2(0, -41), "size": Vector2(16, 14),
				"waves": [{"archer": 3, "skeleton": 2}, {"priest": 1, "skeleton": 3}]},
			{"name": "Tazı Çukuru", "c": Vector2(0, -62), "size": Vector2(18, 14),
				"waves": [{"hound": 3}, {"hound": 2, "skeleton": 3}]},
			{"name": "Solgun Şapel", "c": Vector2(0, -84), "size": Vector2(20, 16),
				"waves": [{"priest": 2, "skeleton": 4}, {"brute": 1, "skeleton": 2, "rat": 4}]},
			{"name": "Başrahip'in Mezarı", "c": Vector2(0, -110), "size": Vector2(24, 20), "boss": true},
		],
	},
	"kovuk_agaci": {
		"theme": "hollow",
		"reward": 60,
		"boss": {"kind": "silent_warden", "name": "Sessiz Bekçi", "title": "Kovuk Ağacı'nın en yaşlı Fısıltısı",
			"wake": "Görmediğin şey seni görüyor", "summons": ["whisper", "raven"]},
		"rooms": [
			{"name": "Kök Girişi", "c": Vector2(0, 0), "size": Vector2(10, 10), "waves": []},
			{"name": "Fısıltılar Geçidi", "c": Vector2(0, -20), "size": Vector2(18, 14),
				"waves": [{"whisper": 3}, {"whisper": 2, "raven": 5}]},
			{"name": "Avcı Tüneli", "c": Vector2(0, -41), "size": Vector2(16, 14),
				"waves": [{"ghost_hunter": 2, "whisper": 2}, {"mourner": 1, "ghost_hunter": 2}]},
			{"name": "Kök Salonu", "c": Vector2(0, -62), "size": Vector2(18, 14),
				"waves": [{"rootdead": 2, "raven": 4}, {"rootdead": 1, "whisper": 3}]},
			{"name": "Yas Odası", "c": Vector2(0, -84), "size": Vector2(20, 16),
				"waves": [{"mourner": 2, "whisper": 3}, {"rootdead": 2, "ghost_hunter": 2, "raven": 4}]},
			{"name": "Bekçinin Yuvası", "c": Vector2(0, -110), "size": Vector2(24, 20), "boss": true},
		],
	},
	"batik_kule": {
		"theme": "bell",
		"reward": 80,
		"flooded": true,
		"boss": {"kind": "bell_warden", "name": "Çan Bekçisi", "title": "Batık Çan Kulesi'nin son zangocu",
			"wake": "Çan senin için çalıyor", "summons": ["leech", "drowned"]},
		"rooms": [
			{"name": "Su Basmış Giriş", "c": Vector2(0, 0), "size": Vector2(10, 10), "waves": []},
			{"name": "Boğulmuşlar Holü", "c": Vector2(0, -20), "size": Vector2(18, 14),
				"waves": [{"drowned": 4, "bloater": 1}, {"drowned": 3, "leech": 4}]},
			{"name": "Zincir Odası", "c": Vector2(0, -41), "size": Vector2(16, 14),
				"waves": [{"harpooner": 2, "drowned": 2}, {"spitter": 2, "bloater": 2}]},
			{"name": "Paslı Nöbet", "c": Vector2(0, -62), "size": Vector2(18, 14),
				"waves": [{"rust_knight": 2, "leech": 5}, {"lantern": 1, "rust_knight": 1, "drowned": 3}]},
			{"name": "Fener Mahzeni", "c": Vector2(0, -84), "size": Vector2(20, 16),
				"waves": [{"lantern": 1, "spitter": 2, "drowned": 3}, {"rust_knight": 1, "harpooner": 2, "bloater": 2}]},
			{"name": "Çan Odası", "c": Vector2(0, -110), "size": Vector2(24, 20), "boss": true},
		],
	},
}

## Görünüm: mahzen (taş, yeşil meşale) ya da kovuk (kabuk duvarlar, ışıyan mantar).
const THEMES := {
	"crypt": {"wall": Color("57524d"), "cap": Color("4a4642"), "floor": Color("3d3935"), "slab": Color("4a4540"),
		"deco": Color("605a54"), "dark": Color("2e2a28"), "flame": Color(0.5, 1.0, 0.72), "light": Color(0.55, 1.0, 0.78),
		"ambient": Color(0.42, 0.45, 0.55)},
	"hollow": {"wall": Color("3e3027"), "cap": Color("4b5a3c"), "floor": Color("2a2620"), "slab": Color("33402c"),
		"deco": Color("4a3a2c"), "dark": Color("1f1a16"), "flame": Color(0.55, 0.85, 1.0), "light": Color(0.55, 0.8, 1.0),
		"ambient": Color(0.38, 0.45, 0.5)},
	"bell": {"wall": Color("4a5049"), "cap": Color("3f4a2c"), "floor": Color("2e3430"), "slab": Color("3a4038"),
		"deco": Color("565c52"), "dark": Color("232825"), "flame": Color(0.65, 1.0, 0.45), "light": Color(0.65, 1.0, 0.5),
		"ambient": Color(0.4, 0.48, 0.45)},
}
## Su basmış zindanda oda suyunun yüksekliği (oda temizlenince çekilir) ve yavaşlatması.
const FLOOD_Y := 0.4
const FLOOD_SLOW := 0.8

## Zindan zorluğu (kullanıcı istedi: daha zor). Düşmanlar açık dünyadakinden dayanıklı ve sert vurur,
## gruplar kalabalık, her odada fazladan bir "seçkin" dalga (ilk dalganın tekrarı) gelir; boss daha
## dayanıklıdır ve daha çok yardım çağırır. (T: çarpanlar)
const HP_MULT := 1.5
const DMG_MULT := 1.3
const COUNT_MULT := 1.5
const BOSS_HP_MULT := 1.5
const BOSS_DMG_MULT := 1.25
const BOSS_SUMMON_EXTRA := 2

## Hangi zindan kurulacak (dungeon_manager add_child'dan önce verir).
var dungeon_id := "unutulmus_mahzen"
var ROOMS: Array = []
var cfg: Dictionary
var T: Dictionary

var _rooms: Array[Dictionary] = []  # çalışma durumu: state, wave, gates
var _boss: CharacterBody3D
var _chest: Node3D
var _chest_open := false
var _portal: Node3D
var _water: Array = []  # oda başına su yüzeyi (yoksa null)


func _ready() -> void:
	cfg = DATA[dungeon_id]
	ROOMS = cfg["rooms"]
	T = THEMES[cfg["theme"]]
	position = ORIGIN
	_build_lighting()
	for i in ROOMS.size():
		_build_room(i)
		if i < ROOMS.size() - 1:
			_build_corridor(i)
	_build_stairs()


func start_position() -> Vector3:
	return ORIGIN + Vector3(0, 0, 2.5)


# ---------------------------------------------------------------- Oyun akışı (her kare)

func tick(main: Node) -> void:
	var p: Vector3 = main.player.global_position - ORIGIN
	var flat := Vector2(p.x, p.z)
	# Merdiven: her an yüzeye çıkılabilir
	if flat.distance_to(Vector2(0, 4.2)) < 1.8:
		main.hud.set_prompt("[E] Yüzeye çık")
		if Input.is_action_just_pressed("interact"):
			main.dungeons.leave()
		return
	if _chest and not _chest_open and flat.distance_to(_v2(_chest.position)) < 2.4:
		main.hud.set_prompt("[E] Sandığı aç")
		if Input.is_action_just_pressed("interact"):
			_open_chest(main)
		return
	if _portal and flat.distance_to(_v2(_portal.position)) < 2.0:
		main.hud.set_prompt("[E] Işığa dokun: yüzeye dön")
		if Input.is_action_just_pressed("interact"):
			main.dungeons.leave()
		return

	if cfg.get("flooded", false):
		for i in ROOMS.size():
			if _water[i] and _water[i].visible and _inside(flat, i, 0.0):
				main.player.apply_slow(FLOOD_SLOW, 0.15)
	for i in range(1, ROOMS.size()):
		var r: Dictionary = _rooms[i]
		match r["state"]:
			"idle":
				if _inside(flat, i, 1.6):
					_start_room(main, i)
			"fight":
				if get_tree().get_nodes_in_group("enemies").is_empty():
					var waves: Array = _waves(i)
					if r["wave"] < waves.size():
						_spawn_wave(main, i, waves[r["wave"]])
						r["wave"] += 1
					elif not ROOMS[i].has("boss"):
						_clear_room(main, i)


func _start_room(main: Node, i: int) -> void:
	var r: Dictionary = _rooms[i]
	r["state"] = "fight"
	_set_gate(r["south"], true)
	main.hud.toast(ROOMS[i]["name"])
	if ROOMS[i].has("boss"):
		_spawn_boss(main, i)
	else:
		_spawn_wave(main, i, ROOMS[i]["waves"][0])
		r["wave"] = 1


func _clear_room(main: Node, i: int) -> void:
	var r: Dictionary = _rooms[i]
	r["state"] = "done"
	_drain(i)
	_set_gate(r["south"], false)
	if r["north"]:
		_set_gate(r["north"], false)
		main.hud.toast("Kapı açıldı")
	main.save_now()


## Odanın dalgaları + sonda seçkin dalga (ilk dalganın tekrarı).
func _waves(i: int) -> Array:
	var w: Array = ROOMS[i].get("waves", []).duplicate()
	if not w.is_empty():
		w.append(w[0])
	return w


func _buff(e: Node, hp_m: float, dmg_m: float) -> void:
	e.max_hp *= hp_m
	e.hp = e.max_hp
	e.damage *= dmg_m


func _spawn_wave(main: Node, i: int, wave: Dictionary) -> void:
	var c: Vector2 = ROOMS[i]["c"]
	var s: Vector2 = ROOMS[i]["size"]
	for kind in wave:
		for k in ceili(wave[kind] * COUNT_MULT):
			# Odanın kuzey yarısında, kenarlardan uzak, rastgele noktalar
			var p := Vector3(c.x + randf_range(-s.x * 0.38, s.x * 0.38), 0, c.y - s.y * 0.1 - randf_range(0, s.y * 0.32))
			var at := ORIGIN + p
			FX.ring(main, at, Color(0.55, 1.0, 0.75, 0.7), 1.6, 0.45, true)
			_buff(main._spawn_enemy(kind, at), HP_MULT, DMG_MULT)


func _spawn_boss(main: Node, i: int) -> void:
	var c: Vector2 = ROOMS[i]["c"]
	var b := CharacterBody3D.new()
	var bd: Dictionary = cfg["boss"]
	b.set_script(SwampEnemy if bd["kind"] in SwampEnemy.KINDS else EnemyScript)
	b.kind = bd["kind"]
	b.is_boss = true
	b.boss_name = bd["name"]
	b.boss_title = bd["title"]
	b.target = main.player
	b.position = ORIGIN + Vector3(c.x, 0, c.y - 4.0)
	main.add_child(b)
	_buff(b, BOSS_HP_MULT, BOSS_DMG_MULT)
	b.died.connect(func(pts, pos, _br): _on_boss_died(main, i, pts, pos))
	b.summon.connect(func(pos, count): _on_boss_summon(main, i, pos, count))
	_boss = b
	main.hud.set_boss(b)
	main.camera.shake(0.3)
	main.hud.flash("%s\n%s" % [bd["name"], bd["wake"]], 2.5)


func _on_boss_summon(main: Node, i: int, pos: Vector3, count: int) -> void:
	var bd: Dictionary = cfg["boss"]
	main.hud.toast("%s yardım çağırıyor!" % bd["name"])
	var kinds: Array = bd["summons"]
	var kind: String = kinds[mini(_rooms[i]["wave"], kinds.size() - 1)]
	_rooms[i]["wave"] += 1
	count += BOSS_SUMMON_EXTRA
	for k in count:
		var a := TAU * k / count
		var p := pos + Vector3(cos(a), 0, sin(a)) * 3.5
		FX.ring(main, p, Color(0.55, 1.0, 0.75, 0.8), 1.6, 0.45, true)
		_buff(main._spawn_enemy(kind, p), HP_MULT, DMG_MULT)


func _on_boss_died(main: Node, i: int, pts: int, pos: Vector3) -> void:
	main._on_enemy_died(pts, pos, true)
	main.hud.set_boss(null)
	_boss = null
	# Bossun çağırdıkları da toz olur
	for e in get_tree().get_nodes_in_group("enemies"):
		e.take_hit(9999.0, Vector3.FORWARD)
	main.camera.shake(0.5)
	main.hud.flash("%s yenildi!\nSandığı aç." % cfg["boss"]["name"], 3.0)
	_clear_room(main, i)
	var c: Vector2 = ROOMS[i]["c"]
	_chest = _build_chest()
	_chest.position = Vector3(c.x, 0, c.y - 5.0)
	add_child(_chest)
	FX.ring(main, ORIGIN + _chest.position, Color(1.0, 0.85, 0.4, 0.8), 3.0, 0.7, true)


func _open_chest(main: Node) -> void:
	_chest_open = true
	var lid: Node3D = _chest.get_node("Lid")
	var tw := create_tween()
	tw.tween_property(lid, "rotation_degrees:x", -110.0, 0.4).set_trans(Tween.TRANS_BACK)
	var at := ORIGIN + _chest.position
	FX.ring(main, at, Color(1.0, 0.85, 0.4, 0.9), 3.0, 0.6, true)
	var reward: int = cfg["reward"]
	for k in 8:
		var a := TAU * k / 8.0
		main._drop("ash", reward / 8, at + Vector3(cos(a), 0, sin(a)) * 1.6)
	main.hud.toast("Sandıktan %d Kül özü çıktı" % reward)
	# Silah ödülü: bu zindanın silahı (scripts/weapon_data.gd), ilk açılışta bir kez
	var WD := preload("res://scripts/weapon_data.gd")
	for wid in WD.order_for(main.player.class_id):
		var w: Dictionary = WD.WEAPONS[wid]
		if w["source"] == "dungeon" and w["dungeon"] == dungeon_id and main.player.grant_weapon(wid):
			FX.ring(main, at, Color(1.0, 0.95, 0.6, 1.0), 4.0, 0.9, true)
			main.hud.flash("Yeni silah: %s!\n[I] Silahlar panelinden kuşan." % w["name"], 3.5)
			main.save_now()
	# Yüzeye dönüş ışığı
	_portal = Node3D.new()
	_portal.position = _chest.position + Vector3(0, 0, 4.5)
	add_child(_portal)
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.9
	cm.bottom_radius = 0.9
	cm.height = 6.0
	cm.radial_segments = 12
	beam.mesh = cm
	beam.material_override = FX.glow_material(Color(1.0, 0.9, 0.55, 0.35))
	beam.position.y = 3.0
	_portal.add_child(beam)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.85, 0.5)
	l.light_energy = 2.0
	l.omni_range = 8.0
	l.position.y = 1.5
	_portal.add_child(l)


func _inside(p: Vector2, i: int, margin: float) -> bool:
	var c: Vector2 = ROOMS[i]["c"]
	var s: Vector2 = ROOMS[i]["size"] * 0.5 - Vector2(margin, margin)
	return absf(p.x - c.x) < s.x and absf(p.y - c.y) < s.y


static func _v2(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


# ---------------------------------------------------------------- Kapılar

## Demir parmaklıklı kapı. closed = true iken yolu kapatır.
func _make_gate(z: float, closed: bool) -> Dictionary:
	var root := Node3D.new()
	root.position = Vector3(0, 0, z)
	add_child(root)
	var bars := Node3D.new()
	root.add_child(bars)
	var iron := MK.mat(Color("2c2a2a"), 0.5)
	for k in 9:
		MK.add(bars, MK.box(Vector3(0.1, 3.0, 0.1)), iron, Vector3(-DOOR_HALF + 0.25 + k * 0.44, 1.5, 0))
	for y in [0.6, 2.4]:
		MK.add(bars, MK.box(Vector3(DOOR_HALF * 2, 0.12, 0.14)), iron, Vector3(0, y, 0))
	MK.bake(bars)
	var g := {"root": root, "bars": bars, "body": null, "closed": not closed}
	_set_gate(g, closed, true)
	return g


func _set_gate(g: Dictionary, closed: bool, instant := false) -> void:
	if g.is_empty() or g["closed"] == closed:
		return
	g["closed"] = closed
	var bars: Node3D = g["bars"]
	if closed:
		g["body"] = MK.solid(g["root"], Vector3(0, 1.5, 0), Vector3(DOOR_HALF * 2, 3.0, 0.5))
	elif g["body"]:
		g["body"].queue_free()
		g["body"] = null
	var y := 0.0 if closed else -3.1
	if instant:
		bars.position.y = y
	else:
		var tw := create_tween()
		tw.tween_property(bars, "position:y", y, 0.35).set_trans(Tween.TRANS_QUAD)
		FX.ring(self, global_position + g["root"].position, Color(0.8, 0.8, 0.75, 0.5), 2.5, 0.3)


# ---------------------------------------------------------------- Harita

func _build_lighting() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.02, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = T["ambient"]
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-60, -35, 0)
	moon.light_color = Color(0.6, 0.68, 0.85)
	moon.light_energy = 0.45
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 40.0
	add_child(moon)


func _build_room(i: int) -> void:
	var def: Dictionary = ROOMS[i]
	var c: Vector2 = def["c"]
	var s: Vector2 = def["size"]
	var hx := s.x / 2.0
	var hz := s.y / 2.0
	var root := Node3D.new()
	root.name = "Room%d" % i
	add_child(root)
	var stone := MK.mat(T["wall"])
	var floor_m := MK.mat(T["floor"])
	var slab := MK.mat(T["slab"])
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + i

	# Zemin ve taş döşemeler
	MK.add(root, MK.box(Vector3(s.x, 0.1, s.y)), floor_m, Vector3(c.x, -0.05, c.y))
	for k in int(s.x * s.y / 9.0):
		var p := Vector3(c.x + rng.randf_range(-hx + 1, hx - 1), 0.01, c.y + rng.randf_range(-hz + 1, hz - 1))
		MK.add(root, MK.box(Vector3(rng.randf_range(0.8, 1.6), 0.02, rng.randf_range(0.8, 1.6))), slab, p, Vector3(0, rng.randf_range(-8, 8), 0))

	var has_north := i < ROOMS.size() - 1
	var has_south := i > 0
	# Kuzey duvarı (yüksek), kapı aralığıyla
	_wall_x(root, stone, c.y - hz - WALL_T / 2, c.x - hx - WALL_T, c.x + hx + WALL_T, TALL, has_north)
	# Güney duvarı (alçak)
	_wall_x(root, stone, c.y + hz + WALL_T / 2, c.x - hx - WALL_T, c.x + hx + WALL_T, LOW, has_south)
	# Batı (yüksek) ve doğu (alçak)
	_wall_z(root, stone, c.x - hx - WALL_T / 2, c.y - hz, c.y + hz, TALL)
	_wall_z(root, stone, c.x + hx + WALL_T / 2, c.y - hz, c.y + hz, LOW)

	_decorate(root, i, c, s, rng)
	MK.bake(root)
	_water.append(_make_water(c, s) if cfg.get("flooded", false) and i > 0 else null)

	# Meşaleler: yüksek duvarlarda solgun yeşil alev + ışık
	var torches := [Vector3(c.x - hx * 0.5, 2.2, c.y - hz + 0.15), Vector3(c.x + hx * 0.5, 2.2, c.y - hz + 0.15)]
	if s.y >= 14:
		torches.append(Vector3(c.x - hx + 0.15, 2.2, c.y + hz * 0.3))
	for t in torches:
		_torch(root, t)

	var state := {"state": "done" if i == 0 else "idle", "wave": 0, "south": {}, "north": {}}
	if has_south:
		state["south"] = _make_gate(c.y + hz + WALL_T / 2, false)
	if has_north and i > 0:
		state["north"] = _make_gate(c.y - hz - WALL_T / 2, true)
	_rooms.append(state)


func _build_corridor(i: int) -> void:
	var a: Dictionary = ROOMS[i]
	var b: Dictionary = ROOMS[i + 1]
	var z0: float = a["c"].y - a["size"].y / 2.0 - WALL_T
	var z1: float = b["c"].y + b["size"].y / 2.0 + WALL_T
	var root := Node3D.new()
	add_child(root)
	var stone := MK.mat(T["wall"])
	var len := z0 - z1
	var mid := (z0 + z1) / 2.0
	MK.add(root, MK.box(Vector3(DOOR_HALF * 2, 0.1, len + WALL_T * 2)), MK.mat(T["floor"]), Vector3(0, -0.05, mid))
	_wall_z(root, stone, -DOOR_HALF - WALL_T / 2, z1, z0, TALL)
	_wall_z(root, stone, DOOR_HALF + WALL_T / 2, z1, z0, LOW)
	# Koridorda dağınık kemikler
	var bone := MK.mat(Color("cfc8b4"))
	for k in 3:
		MK.add(root, MK.box(Vector3(0.5, 0.06, 0.08)), bone, Vector3(randf_range(-1.4, 1.4), 0.03, mid + randf_range(-len * 0.4, len * 0.4)), Vector3(0, randf() * 180, 0))
	MK.bake(root)


func _wall_x(root: Node3D, m: Material, z: float, x0: float, x1: float, h: float, door: bool) -> void:
	var spans := [[x0, -DOOR_HALF], [DOOR_HALF, x1]] if door else [[x0, x1]]
	for sp in spans:
		var w: float = sp[1] - sp[0]
		var cx: float = (sp[0] + sp[1]) / 2.0
		MK.add(root, MK.box(Vector3(w, h, WALL_T)), m, Vector3(cx, h / 2.0, z))
		MK.solid(self, Vector3(cx, 1.5, z), Vector3(w, 3.0, WALL_T))
		if h > 1.0:
			# Duvar başlığı ve payandalar
			MK.add(root, MK.box(Vector3(w, 0.25, WALL_T + 0.2)), MK.mat(T["cap"]), Vector3(cx, h, z))
	if door and h > 1.0:
		MK.add(root, MK.box(Vector3(DOOR_HALF * 2 + 1.2, 0.6, WALL_T + 0.1)), m, Vector3(0, h - 0.3, z))
		for sx in [-DOOR_HALF - 0.3, DOOR_HALF + 0.3]:
			MK.add(root, MK.box(Vector3(0.6, h, WALL_T + 0.3)), MK.mat(T["cap"]), Vector3(sx, h / 2.0, z))


func _wall_z(root: Node3D, m: Material, x: float, z0: float, z1: float, h: float) -> void:
	var d := z1 - z0
	var cz := (z0 + z1) / 2.0
	MK.add(root, MK.box(Vector3(WALL_T, h, d)), m, Vector3(x, h / 2.0, cz))
	MK.solid(self, Vector3(x, 1.5, cz), Vector3(WALL_T, 3.0, d))


func _torch(root: Node3D, p: Vector3) -> void:
	var t := Node3D.new()
	t.add_to_group("no_bake")
	root.add_child(t)
	MK.add(t, MK.box(Vector3(0.12, 0.5, 0.12)), MK.mat(Color("3a2c22")), p + Vector3(0, -0.3, 0))
	MK.add(t, MK.sphere(0.17, 5), MK.glow(T["flame"], 1.6), p + Vector3(0, 0.05, 0))
	var l := OmniLight3D.new()
	l.light_color = T["light"]
	l.light_energy = 1.3
	l.omni_range = 8.5
	l.position = p + Vector3(0, 0, 0.6)
	root.add_child(l)


## Odanın karakteri: lahitler, sütunlar, kemik yığınları, şapelde sunak, boss odasında taht.
func _decorate(root: Node3D, i: int, c: Vector2, s: Vector2, rng: RandomNumberGenerator) -> void:
	if cfg["theme"] == "hollow":
		_decorate_hollow(root, i, c, s, rng)
		return
	if cfg["theme"] == "bell":
		_decorate_bell(root, i, c, s, rng)
		return
	var stone := MK.mat(T["deco"])
	var dark := MK.mat(T["dark"])
	var bone := MK.mat(Color("cfc8b4"))
	var hx := s.x / 2.0
	var hz := s.y / 2.0
	# Kuzey duvarı boyunca lahitler (çarpışmalı)
	if i > 0:
		for sx in [-1.0, 1.0]:
			var p := Vector3(c.x + sx * (hx - 2.2), 0, c.y - hz + 1.3)
			MK.add(root, MK.box(Vector3(2.2, 0.8, 1.0)), stone, p + Vector3(0, 0.4, 0))
			MK.add(root, MK.box(Vector3(2.4, 0.15, 1.15)), dark, p + Vector3(0, 0.87, 0))
			MK.solid(self, p + Vector3(0, 0.5, 0), Vector3(2.2, 1.0, 1.0))
	# Batı duvarı boyunca kemik yığınları
	for k in 3:
		var p := Vector3(c.x - hx + 0.8, 0, c.y + rng.randf_range(-hz + 1.5, hz - 1.5))
		for b in 4:
			MK.add(root, MK.box(Vector3(0.5, 0.07, 0.09)), bone, p + Vector3(rng.randf_range(-0.4, 0.4), 0.04 + b * 0.05, rng.randf_range(-0.4, 0.4)), Vector3(0, rng.randf() * 180, 0))
		MK.add(root, MK.sphere(0.12, 5), bone, p + Vector3(0.1, 0.25, 0))
	match i:
		0:
			# Merdiven dibinde kırık heykel
			MK.add(root, MK.box(Vector3(1.0, 0.5, 1.0)), stone, Vector3(c.x - 3, 0.25, c.y - 3))
			MK.add(root, MK.cyl(0.25, 0.3, 1.4, 6), stone, Vector3(c.x - 3, 1.2, c.y - 3))
			MK.solid(self, Vector3(c.x - 3, 0.8, c.y - 3), Vector3(1.0, 1.6, 1.0))
		2, 4:
			# Sütunlar (alçak kesik, kamerayı kapatmasın)
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					var p := Vector3(c.x + sx * hx * 0.5, 0, c.y + sz * hz * 0.35)
					MK.add(root, MK.cyl(0.45, 0.55, 1.8, 7), stone, p + Vector3(0, 0.9, 0))
					MK.add(root, MK.box(Vector3(1.2, 0.25, 1.2)), dark, p + Vector3(0, 0.12, 0))
					MK.solid_round(self, p, 0.55, 2.0)
			if i == 4:
				# Şapel sunağı
				MK.add(root, MK.box(Vector3(3.0, 1.0, 1.2)), dark, Vector3(c.x, 0.5, c.y - hz + 1.0))
				MK.add(root, MK.box(Vector3(0.2, 1.4, 0.2)), bone, Vector3(c.x, 1.7, c.y - hz + 1.0))
				MK.add(root, MK.box(Vector3(0.9, 0.18, 0.18)), bone, Vector3(c.x, 2.0, c.y - hz + 1.0))
				MK.solid(self, Vector3(c.x, 0.5, c.y - hz + 1.0), Vector3(3.0, 1.0, 1.2))
		3:
			# Tazı çukuru: ortada yarık ve zincirler
			MK.add(root, MK.box(Vector3(5.0, 0.03, 2.4)), MK.mat(Color("1a1716")), Vector3(c.x, 0.02, c.y))
			for sx in [-1.0, 1.0]:
				MK.add(root, MK.box(Vector3(0.08, 0.08, 2.0)), MK.mat(Color("2c2a2a")), Vector3(c.x + sx * 1.8, 0.05, c.y + 1.6), Vector3(0, 20 * sx, 0))
		5:
			# Boss odası: kuzeyde basamaklı taht, iki yanında büyük lahit
			for k in 3:
				MK.add(root, MK.box(Vector3(7.0 - k * 1.6, 0.25, 1.4 - k * 0.3)), stone, Vector3(c.x, 0.12 + k * 0.25, c.y - hz + 0.7))
			MK.add(root, MK.box(Vector3(1.6, 2.4, 0.5)), dark, Vector3(c.x, 1.2, c.y - hz + 0.3))
			for sx in [-1.0, 1.0]:
				MK.add(root, MK.cone(0.35, 1.0, 4), bone, Vector3(c.x + sx * 0.6, 2.8, c.y - hz + 0.3))
			for sx in [-1.0, 1.0]:
				var p := Vector3(c.x + sx * hx * 0.55, 0, c.y + hz * 0.2)
				MK.add(root, MK.cyl(0.6, 0.7, 2.0, 8), stone, p + Vector3(0, 1.0, 0))
				MK.solid_round(self, p, 0.7, 2.0)


## Kovuk Ağacı: duvarlardan sarkan kökler, ışıyan mantar kümeleri, yosun; odaya göre kök sütunları,
## örümcek ağı gibi gerili lifler, boss odasında içi oyuk dev kütük.
func _decorate_hollow(root: Node3D, i: int, c: Vector2, s: Vector2, rng: RandomNumberGenerator) -> void:
	var bark := MK.mat(T["deco"])
	var moss := MK.mat(T["cap"])
	var cap := MK.glow(T["flame"], 0.9)
	var stem := MK.mat(Color(0.75, 0.75, 0.7))
	var hx := s.x / 2.0
	var hz := s.y / 2.0
	# Kuzey ve batı duvarından sarkan kökler
	for k in int(s.x / 2.5):
		var x := c.x - hx + 1.0 + k * 2.5 + rng.randf_range(-0.5, 0.5)
		if absf(x) < DOOR_HALF + 0.6:
			continue
		var h := rng.randf_range(1.2, 2.6)
		MK.add(root, MK.cyl(0.05, 0.14, h, 5), bark, Vector3(x, TALL - h / 2.0, c.y - hz + 0.35), Vector3(rng.randf_range(-12, 12), 0, rng.randf_range(-12, 12)))
	for k in int(s.y / 3.0):
		var z := c.y - hz + 1.5 + k * 3.0
		var h := rng.randf_range(1.0, 2.2)
		MK.add(root, MK.cyl(0.05, 0.12, h, 5), bark, Vector3(c.x - hx + 0.35, TALL - h / 2.0, z))
	# Mantar kümeleri ve yosun lekeleri
	for k in 5:
		var p := Vector3(c.x + rng.randf_range(-hx + 1, hx - 1), 0, c.y + rng.randf_range(-hz + 1, hz - 1))
		if absf(p.x) < DOOR_HALF and (absf(p.z - (c.y - hz)) < 2.0 or absf(p.z - (c.y + hz)) < 2.0):
			continue
		for m in rng.randi_range(2, 4):
			var o := Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
			var mh := rng.randf_range(0.15, 0.4)
			MK.add(root, MK.cyl(0.03, 0.05, mh, 5), stem, p + o + Vector3(0, mh / 2, 0))
			MK.add(root, MK.sphere(rng.randf_range(0.08, 0.16), 5), cap, p + o + Vector3(0, mh, 0), Vector3.ZERO, Vector3(1, 0.5, 1))
	for k in 4:
		MK.add(root, MK.box(Vector3(rng.randf_range(1.5, 3.0), 0.03, rng.randf_range(1.0, 2.0))), moss,
			Vector3(c.x + rng.randf_range(-hx + 2, hx - 2), 0.02, c.y + rng.randf_range(-hz + 2, hz - 2)), Vector3(0, rng.randf() * 90, 0))
	match i:
		2, 4:
			# Kök sütunları: tavandan yere inen kalın kökler (alçak, kamerayı kapatmasın)
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					var p := Vector3(c.x + sx * hx * 0.5, 0, c.y + sz * hz * 0.35)
					MK.add(root, MK.cyl(0.35, 0.6, 1.9, 6), bark, p + Vector3(0, 0.95, 0))
					for r in 3:
						var a := TAU * r / 3.0
						MK.add(root, MK.box(Vector3(0.18, 0.16, 0.8)), bark, p + Vector3(cos(a) * 0.55, 0.08, sin(a) * 0.55), Vector3(0, -rad_to_deg(a) + 90, 0))
					MK.solid_round(self, p, 0.6, 2.0)
		3:
			# Kök Salonu: ortada dev kök kümesi
			for r in 5:
				var a := TAU * r / 5.0
				MK.add(root, MK.box(Vector3(0.4, 0.35, 2.6)), bark, Vector3(c.x + cos(a) * 1.2, 0.18, c.y + sin(a) * 1.2), Vector3(0, -rad_to_deg(a) + 90, rng.randf_range(-8, 8)))
			MK.add(root, MK.cyl(0.5, 0.9, 1.2, 6), bark, Vector3(c.x, 0.6, c.y))
			MK.solid_round(self, Vector3(c.x, 0, c.y), 1.0, 1.4)
		5:
			# Bekçinin Yuvası: kuzeyde içi oyuk dev kütük, iki yanında ruh fenerleri
			MK.add(root, MK.cyl(2.2, 2.6, 2.8, 9), bark, Vector3(c.x, 1.4, c.y - hz + 1.6))
			MK.add(root, MK.box(Vector3(1.6, 2.0, 0.4)), MK.mat(T["dark"]), Vector3(c.x, 1.0, c.y - hz + 3.7))
			MK.solid(self, Vector3(c.x, 1.0, c.y - hz + 1.6), Vector3(4.4, 2.0, 4.0))
			for sx in [-1.0, 1.0]:
				var p := Vector3(c.x + sx * hx * 0.55, 0, c.y + hz * 0.2)
				MK.add(root, MK.cyl(0.5, 0.7, 1.6, 6), bark, p + Vector3(0, 0.8, 0))
				MK.add(root, MK.sphere(0.25, 6), cap, p + Vector3(0, 1.85, 0))
				MK.solid_round(self, p, 0.7, 2.0)


## Batık Çan Kulesi: yosunlu taş, duvarlardan sızan su izleri, kırık çan parçaları, zincirler;
## odaya göre devrik sütunlar, zincirli kuyu, fener nişleri; boss odasında dev çan iskelesi.
func _decorate_bell(root: Node3D, i: int, c: Vector2, s: Vector2, rng: RandomNumberGenerator) -> void:
	var stone := MK.mat(T["deco"])
	var moss := MK.mat(T["cap"])
	var dark := MK.mat(T["dark"])
	var bronze := MK.mat(Color("6e5e34"), 0.5)
	var iron := MK.mat(Color("2c2e2a"), 0.6)
	var hx := s.x / 2.0
	var hz := s.y / 2.0
	# Kuzey duvarından sızan su izleri ve yosun
	for k in int(s.x / 3.0):
		var x := c.x - hx + 1.5 + k * 3.0 + rng.randf_range(-0.4, 0.4)
		if absf(x) < DOOR_HALF + 0.6:
			continue
		MK.add(root, MK.box(Vector3(rng.randf_range(0.3, 0.7), TALL * 0.8, 0.05)), moss, Vector3(x, TALL * 0.4, c.y - hz + 0.03))
	# Kırık çan parçaları, kopmuş zincirler
	for k in 3:
		var p := Vector3(c.x + rng.randf_range(-hx + 1.5, hx - 1.5), 0, c.y + rng.randf_range(-hz + 1.5, hz - 1.5))
		if absf(p.x) < DOOR_HALF + 0.5:
			continue
		MK.add(root, MK.cyl(0.25, 0.45, 0.4, 8), bronze, p + Vector3(0, 0.12, 0), Vector3(rng.randf_range(50, 80), rng.randf() * 360.0, 0))
	for k in 4:
		var p := Vector3(c.x + rng.randf_range(-hx + 1, hx - 1), 0.03, c.y + rng.randf_range(-hz + 1, hz - 1))
		MK.add(root, MK.box(Vector3(0.08, 0.06, rng.randf_range(1.0, 2.2))), iron, p, Vector3(0, rng.randf() * 180.0, 0))
	match i:
		2, 4:
			# Devrik ve kırık sütunlar (alçak, kamerayı kapatmasın)
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					var p := Vector3(c.x + sx * hx * 0.5, 0, c.y + sz * hz * 0.35)
					var hh := rng.randf_range(1.0, 1.9)
					MK.add(root, MK.cyl(0.42, 0.5, hh, 7), stone, p + Vector3(0, hh / 2.0, 0))
					MK.add(root, MK.box(Vector3(1.1, 0.2, 1.1)), dark, p + Vector3(0, 0.1, 0))
					MK.add(root, MK.box(Vector3(0.9, 0.08, 0.9)), moss, p + Vector3(0, hh + 0.02, 0))
					MK.solid_round(self, p, 0.5, 2.0)
			if i == 4:
				# Fener nişleri: kuzey duvarında yeşil yanan bataklık fenerleri
				for sx in [-1.0, 1.0]:
					var p := Vector3(c.x + sx * 3.0, 0, c.y - hz + 0.6)
					MK.add(root, MK.box(Vector3(1.0, 1.4, 0.6)), dark, p + Vector3(0, 0.7, 0))
					MK.add(root, MK.sphere(0.18, 6), MK.glow(T["flame"], 1.6), p + Vector3(0, 1.0, 0.1))
		3:
			# Zincir kuyusu: ortada yuvarlak taş kuyu, tavana uzanan zincirler
			MK.add(root, MK.cyl(1.4, 1.5, 0.7, 10), stone, Vector3(c.x, 0.35, c.y))
			MK.add(root, MK.cyl(1.1, 1.1, 0.02, 10), MK.mat(Color("101814")), Vector3(c.x, 0.71, c.y))
			for k in 3:
				var a := TAU * k / 3.0
				MK.add(root, MK.box(Vector3(0.06, 2.8, 0.06)), iron, Vector3(c.x + cos(a) * 0.8, 2.1, c.y + sin(a) * 0.8))
			MK.solid_round(self, Vector3(c.x, 0, c.y), 1.5, 1.0)
		5:
			# Çan Odası: kuzeyde dev çan iskelesi ve iki yanında kırık çanlar
			for sx in [-1.0, 1.0]:
				MK.add(root, MK.box(Vector3(0.5, 3.2, 0.5)), MK.mat(Color("3a2c20")), Vector3(c.x + sx * 2.4, 1.6, c.y - hz + 1.6))
			MK.add(root, MK.box(Vector3(5.4, 0.4, 0.5)), MK.mat(Color("3a2c20")), Vector3(c.x, 3.2, c.y - hz + 1.6))
			MK.add(root, MK.cyl(0.6, 1.3, 1.8, 12), bronze, Vector3(c.x, 2.0, c.y - hz + 1.6))
			MK.solid(self, Vector3(c.x, 1.0, c.y - hz + 1.6), Vector3(5.4, 2.0, 1.0))
			for sx in [-1.0, 1.0]:
				var p := Vector3(c.x + sx * hx * 0.6, 0, c.y + hz * 0.25)
				MK.add(root, MK.cyl(0.5, 0.9, 1.1, 10), bronze, p + Vector3(0, 0.4, 0), Vector3(0, 0, sx * 70))
				MK.solid_round(self, p, 0.8, 1.2)


## Su basmış oda: zeminin üstünde yarı saydam, parlak su katmanı.
func _make_water(c: Vector2, s: Vector2) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = MK.box(Vector3(s.x, 0.02, s.y))
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.2, 0.32, 0.28, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.1
	m.metallic_specular = 0.9
	mi.material_override = m
	mi.position = Vector3(c.x, FLOOD_Y, c.y)
	add_child(mi)
	return mi


## Oda temizlendi: suyu çekilir (kapı da açılır).
func _drain(i: int) -> void:
	if i >= _water.size() or _water[i] == null:
		return
	var w: MeshInstance3D = _water[i]
	var tw := create_tween()
	tw.tween_property(w, "position:y", -0.05, 1.6).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func(): w.visible = false)


func _build_stairs() -> void:
	# Merdiven dibinde, güney duvarından yukarı çıkan basamaklar (çıkış)
	var root := Node3D.new()
	add_child(root)
	var stone := MK.mat(T["deco"])
	for k in 5:
		var h := 0.15 * (k + 1)
		MK.add(root, MK.box(Vector3(3.0, h, 0.5)), stone, Vector3(0, h / 2.0, 2.75 + k * 0.5))
	# Yukarıdan sızan gün ışığı
	var shaft := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.6, 5.0, 1.6)
	shaft.mesh = bm
	shaft.material_override = FX.glow_material(Color(1.0, 0.92, 0.7, 0.12))
	shaft.position = Vector3(0, 2.5, 4.2)
	root.add_child(shaft)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.9, 0.7)
	l.light_energy = 1.2
	l.omni_range = 6.0
	l.position = Vector3(0, 2.5, 3.6)
	root.add_child(l)


## Hazine sandığı: kapak "Lid" düğümünde menteşeli.
func _build_chest() -> Node3D:
	var root := Node3D.new()
	var wood := MK.mat(Color("6b4426"))
	var gold := MK.mat(Color("c9a24a"), 0.4)
	MK.add(root, MK.box(Vector3(1.4, 0.7, 0.9)), wood, Vector3(0, 0.35, 0))
	for x in [-0.6, 0.6]:
		MK.add(root, MK.box(Vector3(0.1, 0.72, 0.92)), gold, Vector3(x, 0.36, 0))
	var lid := Node3D.new()
	lid.name = "Lid"
	lid.position = Vector3(0, 0.7, 0.45)
	root.add_child(lid)
	MK.add(lid, MK.box(Vector3(1.45, 0.25, 0.95)), wood, Vector3(0, 0.12, -0.45))
	MK.add(lid, MK.box(Vector3(0.2, 0.2, 0.08)), gold, Vector3(0, 0.0, 0.03))
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.8, 0.4)
	l.light_energy = 1.5
	l.omni_range = 4.0
	l.position.y = 1.2
	root.add_child(l)
	MK.solid(root, Vector3(0, 0.4, 0), Vector3(1.4, 0.8, 0.9))
	return root
