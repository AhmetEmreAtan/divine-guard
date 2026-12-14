extends Node
## Biyom sakinleri: gündüz de dünyada dolaşan düşman sürüleri. Her parçada (chunk) sabit "yuva"
## noktaları vardır; oyuncu yaklaşınca yuvanın sürüsü doğar, evinin çevresinde gezinir, oyuncu
## yaklaşınca ya da vurulunca saldırır. Oyuncu uzaklaşınca sürü kaldırılır (sonra yeniden gelir).
## Temizlenen yuva ertesi gün yeniden dolar. Sürüler bulundukları biyomun düşmanlarıdır.
## Gece ayrıca dalgalar gelir (main.gd). (T: yuva sayıları, sürü bileşimi, mesafeler)

const WM := preload("res://scripts/world/world_map.gd")

const ACTIVATE_R := 46.0  # bu mesafede yuva dolar
const DESPAWN_R := 80.0  # bu mesafeden uzaktaki sürü kaldırılır
const MAX_ACTIVE := 28  # aynı anda en fazla sakin (WebGL)
## Biyoma göre parça başına yuva sayısı: orman ve bataklık daha kalabalık.
const NESTS := {"kul_ovasi": 3, "fisiltili_orman": 5, "curuk_bataklik": 5}

var main: Node
var _nests := {}  # anahtar -> {pos, biome, tier, state: idle/active/cleared, enemies, left, day}
var _t := 0.0


func setup(m: Node) -> void:
	main = m


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	if main.dungeons.active or main._respawning:
		return
	var p: Vector3 = main.player.global_position
	var day: int = main.world.day_night.day
	var c: Vector2i = WM.chunk_of(p)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var cc := c + Vector2i(dx, dz)
			if WM.in_world(cc):
				_ensure_chunk(cc)
	var active := 0
	for n in _nests.values():
		if n["state"] == "active":
			active += _alive(n).size()
	for key in _nests:
		var n: Dictionary = _nests[key]
		var d: float = Vector2(p.x, p.z).distance_to(Vector2(n["pos"].x, n["pos"].z))
		match n["state"]:
			"cleared":
				if day > n["day"]:
					n["state"] = "idle"
			"idle":
				if d < ACTIVATE_R and active < MAX_ACTIVE:
					active += _populate(n)
			"active":
				var alive := _alive(n)
				if n["left"] <= 0:
					n["state"] = "cleared"
					n["day"] = day
				elif alive.is_empty():
					n["state"] = "idle"  # zindana girerken ya da başka biçimde kaldırıldı
				elif d > DESPAWN_R and not alive.any(func(e): return e.aggro):
					for e in alive:
						e.queue_free()
					n["state"] = "idle"


func _alive(n: Dictionary) -> Array:
	return n["enemies"].filter(func(e): return is_instance_valid(e) and not e.is_queued_for_deletion() and e._state != e.State.DEAD)


## Parçanın yuvaları (her seferinde aynı yerler).
func _ensure_chunk(c: Vector2i) -> void:
	var key0 := "%d,%d,0" % [c.x, c.y]
	if _nests.has(key0) or _nests.has("%d,%d,x" % [c.x, c.y]):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(c.x * 31337 + 5, c.y * 7331 + 11))
	var center := WM.chunk_center(c)
	var biome := WM.biome_at(Vector2(center.x, center.z))
	var count: int = NESTS.get(biome, 3)
	var made := 0
	for i in count * 3:
		if made >= count:
			break
		var p := Vector2(center.x + rng.randf_range(-28, 28), center.z + rng.randf_range(-28, 28))
		if p.distance_to(WM.HEARTH_POS) < WM.VILLAGE_RADIUS + 22.0:
			continue
		if absf(p.x) > WM.WORLD_HALF - 12.0 or absf(p.y) > WM.WORLD_HALF - 12.0:
			continue
		var near_dungeon := false
		for d in WM.DUNGEONS:
			if p.distance_to(d["pos"]) < 12.0:
				near_dungeon = true
		if near_dungeon:
			continue
		var tier := clampi(int(p.distance_to(WM.HEARTH_POS) / 70.0), 0, 2)
		_nests["%d,%d,%d" % [c.x, c.y, made]] = {"pos": Vector3(p.x, 0, p.y), "biome": WM.biome_at(p), "tier": tier,
			"state": "idle", "enemies": [], "left": 0, "day": 0, "seed": rng.randi()}
		made += 1
	if made == 0:
		_nests["%d,%d,x" % [c.x, c.y]] = {"pos": Vector3(99999, 0, 99999), "biome": "", "tier": 0,
			"state": "cleared", "enemies": [], "left": 0, "day": 1 << 30, "seed": 0}


## Sürü bileşimi: biyoma ve köyden uzaklığa (tier 0-2) göre. Çeşitlilik için yuvanın tohumundan seçilir.
func _pack(biome: String, tier: int, rng: RandomNumberGenerator) -> Dictionary:
	var packs: Array
	match biome:
		"fisiltili_orman":
			packs = [
				{"whisper": 2}, {"raven": 5}, {"ghost_hunter": 1, "whisper": 1}, {"rootdead": 1, "raven": 3},
				{"mourner": 1, "whisper": 2}, {"ghost_hunter": 2, "raven": 3}, {"rootdead": 2, "whisper": 1},
			]
		"curuk_bataklik":
			packs = [
				{"drowned": 3}, {"leech": 5}, {"bloater": 2, "drowned": 1}, {"harpooner": 1, "drowned": 2},
				{"lantern": 1, "drowned": 2}, {"spitter": 1, "leech": 3}, {"rust_knight": 1, "drowned": 2},
				{"rust_knight": 1, "lantern": 1, "spitter": 1},
			]
		_:
			packs = [
				{"skeleton": 3}, {"rat": 5}, {"archer": 2, "skeleton": 1}, {"hound": 3},
				{"priest": 1, "skeleton": 2}, {"brute": 1, "skeleton": 2}, {"archer": 1, "hound": 2},
			]
	# Köye yakın yuvalar hafif sürülerden seçer; uzaktakiler hepsinden ve biraz kalabalık
	var limit := packs.size() if tier >= 1 else mini(4, packs.size())
	var pack: Dictionary = packs[rng.randi() % limit].duplicate()
	if tier >= 2:
		var extra: String = pack.keys()[0]
		pack[extra] = int(pack[extra]) + 1
	return pack


func _populate(n: Dictionary) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = n["seed"] + n["day"]
	var pack := _pack(n["biome"], n["tier"], rng)
	n["enemies"] = []
	n["left"] = 0
	for kind in pack:
		for k in pack[kind]:
			var pos := Vector3.INF
			for attempt in 6:
				var r := 3.0 + attempt
				var q: Vector3 = n["pos"] + Vector3(rng.randf_range(-r, r), 0, rng.randf_range(-r, r))
				if main._spot_clear(q):
					pos = q
					break
			if pos == Vector3.INF:
				continue  # yuva bir kayanın içinde kaldı: bu sakin doğmaz
			var e: CharacterBody3D = main._spawn_enemy(kind, pos)
			e.set_meta("resident", true)
			e.home = pos
			e.aggro = false
			if kind == "drowned":
				e._visual.position.y = 0.0  # sakin Boğulmuşlar zaten dışarıda bekler
				e._state = e.State.CHASE
				e._sub = ""
			e.died.connect(func(_p, _pos, _b): n["left"] -= 1)
			n["enemies"].append(e)
			n["left"] += 1
	n["state"] = "active"
	return n["left"]


## Gece ya da ölünce: oyuncu Ocak'ta uyanınca yakın sürüler eve dönsün.
func calm_all() -> void:
	for n in _nests.values():
		for e in _alive(n):
			e.aggro = false
