extends RefCounted
## Vahşi doğa parçalarının büyük yapıları ve sık süsü: zıplanarak tırmanılan kayalık tepeler,
## bazalt sütun tarlaları, merdivenli gözcü kuleleri, antik harabeler, devrik kütükler, terk edilmiş
## kamplar, mezar kümeleri, dikili taş halkaları, çalı/ot/çakıl örtüsü ve dünyanın kenarındaki dağlar.
##
## Tırmanma kuralı (player.gd): Boşluk ile ~1,8 m zıplanır, 0,5 m'ye kadar basamak zıplamadan çıkılır.
## Bu yüzden basamakların arası 1,2-1,8 m tutulur. Her yapının çarpışması görünen üst yüzeyle aynı
## yükseklikte biter; oyuncu tepesine basabilir. Tepelerdeki Kül özü yığınları tırmanmanın ödülüdür.

const MK := preload("res://scripts/world/mesh_kit.gd")
const WM := preload("res://scripts/world/world_map.gd")
const LootScript := preload("res://scripts/loot.gd")

## Bu oturumda toplanmış tepe ödülleri (parça yeniden yüklenince geri gelmesin). (T: kayda yazılmıyor)
static var taken := {}

const ROCK_COLS := [Color(0.38, 0.36, 0.34), Color(0.33, 0.31, 0.3), Color(0.43, 0.41, 0.38), Color(0.29, 0.28, 0.28)]


## Bir parçaya büyük yapıları ve süsleri ekler. occ: dolu daireler (x, z, yarıçap).
## rewards: [Vector3] tepe ödüllerinin yerleri (bake'ten sonra spawn_rewards ile kurulur).
static func populate(root: Node3D, rng: RandomNumberGenerator, coord: Vector2i, level: int, occ: Array, rewards: Array) -> void:
	var center := WM.chunk_center(coord)
	var half := WM.CHUNK_SIZE / 2.0
	var green_r := 0.0 if level <= 1 else WM.fog_clear_radius(level) * 0.8
	var near_village := Vector2(center.x, center.z).distance_to(WM.HEARTH_POS) < WM.CHUNK_SIZE * 1.2

	# 1) Büyük yapı(lar): her parçada en az bir tırmanılacak yer
	var kinds := ["mesa", "basalt", "tower", "ruins", "mesa", "basalt"]
	var count := 1 if near_village else rng.randi_range(1, 2)
	for i in count:
		var kind: String = kinds[rng.randi() % kinds.size()]
		var radius: float = {"mesa": 11.0, "basalt": 8.0, "tower": 6.0, "ruins": 9.0}[kind]
		var p := _find_spot(rng, center, half - radius * 0.6, radius, occ, 14)
		if p == Vector2.INF:
			continue
		var pos := Vector3(p.x, 0, p.y)
		match kind:
			"mesa":
				mesa(root, rng, pos, rewards)
			"basalt":
				basalt_field(root, rng, pos, rewards)
			"tower":
				watchtower(root, rng, pos, rewards)
			"ruins":
				ruins(root, rng, pos, rewards)

	# 2) Orta boy: tırmanılabilir kaya blokları, devrik kütükler
	for i in rng.randi_range(4, 7):
		var p := _find_spot(rng, center, half - 2, 2.4, occ, 4)
		if p != Vector2.INF:
			boulder(root, rng, Vector3(p.x, 0, p.y))
	for i in rng.randi_range(1, 3):
		var p := _find_spot(rng, center, half - 3, 3.0, occ, 4)
		if p != Vector2.INF:
			fallen_log(root, rng, Vector3(p.x, 0, p.y), p.distance_to(WM.HEARTH_POS) < green_r)

	# 3) Küçük yerler: kamp, mezarlık, dikili taşlar, araba, kuyu
	var smalls := ["camp", "graves", "stones", "cart", "well", "graves", "camp", "bones"]
	for i in rng.randi_range(1, 3):
		var kind: String = smalls[rng.randi() % smalls.size()]
		var p := _find_spot(rng, center, half - 6, 5.0, occ, 6)
		if p == Vector2.INF:
			continue
		var pos := Vector3(p.x, 0, p.y)
		match kind:
			"camp":
				camp(root, rng, pos)
			"graves":
				graves(root, rng, pos)
			"stones":
				standing_stones(root, rng, pos)
			"cart":
				broken_cart(root, rng, pos)
			"well":
				well(root, rng, pos)
			"bones":
				bone_pile(root, rng, pos)

	# 4) Yolun kenarına tabelalar ve taş fenerler
	signposts(root, rng, coord)

	# 5) Yer örtüsü: ot/çalı tutamları, çakıl, kütükler (çarpışmasız)
	ground_cover(root, rng, coord, green_r)

	# 6) Dünyanın kenarında yükselen dağlar (sınır duvarının ardında)
	edge_mountains(root, rng, coord)


## Parça içinde boş bir nokta bulur; bulunca occ'a ekler. Bulamazsa Vector2.INF.
static func _find_spot(rng: RandomNumberGenerator, center: Vector3, spread: float, r: float, occ: Array, tries: int) -> Vector2:
	for t in tries:
		var p := Vector2(center.x + rng.randf_range(-spread, spread), center.z + rng.randf_range(-spread, spread))
		if not is_free(p, r, occ):
			continue
		occ.append(Vector3(p.x, p.y, r))
		return p
	return Vector2.INF


static func is_free(p: Vector2, r: float, occ: Array) -> bool:
	if p.distance_to(WM.HEARTH_POS) < WM.VILLAGE_RADIUS + 6.0 + r:
		return false
	if absf(p.x) > WM.WORLD_HALF - 22.0 - r or absf(p.y) > WM.WORLD_HALF - 22.0 - r:
		return false
	for d in WM.DUNGEONS:
		if p.distance_to(d["pos"]) < 8.0 + r:
			return false
	if WM.road_distance(p) < r + 2.0:
		return false
	for o in occ:
		if p.distance_to(Vector2(o.x, o.y)) < r + o.z:
			return false
	return true


static func _rock_mat(rng: RandomNumberGenerator) -> StandardMaterial3D:
	return MK.mat(ROCK_COLS[rng.randi() % ROCK_COLS.size()])


## Düz tepeli, köşeli kaya sütunu: görünüm + aynı yükseklikte çarpışma. base_y'den top'a kadar.
static func _column(root: Node3D, pos: Vector3, r: float, top: float, mat: Material, seg := 7, yaw := 0.0, base_y := 0.0, taper := 1.12) -> void:
	var h := top - base_y
	MK.add(root, MK.cyl(1.0, taper, 1.0, seg), mat, Vector3(pos.x, base_y + h / 2.0, pos.z), Vector3(0, yaw, 0), Vector3(r, h, r))
	MK.solid_round(root, Vector3(pos.x, 0, pos.z), r * 0.93, top)


## Kayalık tepe: üst üste binen, gittikçe daralan kaya katları. Her kat bir zıplama yüksekliğinde.
static func mesa(root: Node3D, rng: RandomNumberGenerator, pos: Vector3, rewards: Array) -> void:
	var tiers := rng.randi_range(3, 5)
	var r := rng.randf_range(8.0, 10.0)
	var c := Vector2(pos.x, pos.z)
	var top := 0.0
	var moss := MK.mat(Color(0.3, 0.3, 0.24))
	for t in tiers:
		var step := rng.randf_range(1.25, 1.65)
		var base := top
		top += step
		var mat := _rock_mat(rng)
		_column(root, Vector3(c.x, 0, c.y), r, top, mat, 7, rng.randf() * 360.0, maxf(base - 0.3, 0.0))
		# Üst yüzeyde ince yosun/kül kabuğu
		MK.add(root, MK.cyl(1.0, 1.0, 1.0, 7), moss, Vector3(c.x, top + 0.03, c.y), Vector3(0, rng.randf() * 360.0, 0), Vector3(r * 0.9, 0.08, r * 0.9))
		# Kat kenarında yuvarlanmış taşlar (dekor)
		for k in rng.randi_range(1, 3):
			var a := rng.randf() * TAU
			var bp := c + Vector2(cos(a), sin(a)) * r * 0.75
			var s := rng.randf_range(0.3, 0.6)
			MK.add(root, MK.sphere(1.0, 5), mat, Vector3(bp.x, top + s * 0.3, bp.y), Vector3(rng.randf() * 40, rng.randf() * 360, 0), Vector3(s * 1.3, s * 0.7, s))
		# Bir sonraki kat: daha dar ve hafif kaymış, böylece bir yanda geniş bir basamak kalır
		var nr := r - rng.randf_range(1.6, 2.4)
		if nr < 2.2:
			break
		var a2 := rng.randf() * TAU
		c += Vector2(cos(a2), sin(a2)) * (r - nr - 1.3) * rng.randf_range(0.2, 0.9)
		r = nr
	# Tepede: kurumuş ağaç ya da yarım kalmış nöbet ateşi + ödül
	var tp := Vector3(c.x, top, c.y)
	if rng.randf() < 0.5:
		var bark := MK.mat(Color(0.16, 0.14, 0.13))
		MK.add(root, MK.cyl(0.08, 0.2, 2.6, 5), bark, tp + Vector3(r * 0.4, 1.3, 0), Vector3(0, 0, 8))
		MK.add(root, MK.cyl(0.03, 0.07, 1.3, 5), bark, tp + Vector3(r * 0.4 + 0.4, 2.1, 0), Vector3(0, 0, -50))
	else:
		_fire_ring(root, rng, tp + Vector3(-r * 0.35, 0, 0))
	rewards.append(tp + Vector3(0, 0, r * 0.2))


## Bazalt sütun tarlası: farklı boylarda altıgen sütunlar, merdiven gibi yükselir.
static func basalt_field(root: Node3D, rng: RandomNumberGenerator, pos: Vector3, rewards: Array) -> void:
	var cols: Array = []  # Vector4(x, z, r, top)
	var dark := MK.mat(Color(0.22, 0.21, 0.22))
	var mid := MK.mat(Color(0.28, 0.27, 0.28))
	var a0 := rng.randf() * TAU
	# Spiral: dıştan içe ve yukarı; komşu sütunların farkı tek zıplamalık
	var n := rng.randi_range(7, 10)
	var top := 0.0
	for i in n:
		var a := a0 + i * 0.8
		var d := lerpf(6.0, 1.2, float(i) / n)
		var p := Vector2(pos.x, pos.z) + Vector2(cos(a), sin(a)) * d
		top += rng.randf_range(0.6, 1.1)
		var r := rng.randf_range(0.9, 1.3)
		cols.append(Vector4(p.x, p.y, r, top))
	# Etrafına alçak, tırmanmaya yardım eden kısa sütunlar
	for i in rng.randi_range(6, 10):
		var a := rng.randf() * TAU
		var p := Vector2(pos.x, pos.z) + Vector2(cos(a), sin(a)) * rng.randf_range(3.0, 8.0)
		var ok := true
		for c in cols:
			if p.distance_to(Vector2(c.x, c.y)) < c.z + 1.1:
				ok = false
				break
		if ok:
			cols.append(Vector4(p.x, p.y, rng.randf_range(0.7, 1.1), rng.randf_range(0.5, 2.2)))
	for c in cols:
		_column(root, Vector3(c.x, 0, c.y), c.z, c.w, dark if rng.randf() < 0.5 else mid, 6, rng.randf() * 60.0, 0.0, 1.05)
	var last: Vector4 = cols[n - 1]
	rewards.append(Vector3(last.x, last.w, last.y))


## Yıkık gözcü kulesi: duvarından taşan taş basamaklar spiral çizerek tepeye çıkar.
static func watchtower(root: Node3D, rng: RandomNumberGenerator, pos: Vector3, rewards: Array) -> void:
	var w := 3.6
	var height := 7.6
	var yaw := rng.randf() * 360.0
	var stone := MK.mat(Color(0.45, 0.43, 0.4))
	var dark := MK.mat(Color(0.34, 0.32, 0.3))
	var t := Node3D.new()
	t.position = pos
	t.rotation_degrees.y = yaw
	root.add_child(t)
	MK.add(t, MK.box(Vector3(w, height, w)), stone, Vector3(0, height / 2.0, 0))
	MK.add(t, MK.box(Vector3(w + 0.5, 0.5, w + 0.5)), dark, Vector3(0, 0.25, 0))
	MK.add(t, MK.box(Vector3(w + 0.3, 0.3, w + 0.3)), dark, Vector3(0, height - 0.15, 0))
	MK.solid(t, Vector3(0, height / 2.0, 0), Vector3(w, height, w))
	# Mazgallar (biri kırık)
	var broken := rng.randi() % 8
	for i in 8:
		if i == broken:
			continue
		var side := i / 2
		var off := -0.9 if i % 2 == 0 else 0.9
		var v: Vector3 = [Vector3(off, 0, -w / 2 + 0.2), Vector3(w / 2 - 0.2, 0, off), Vector3(-off, 0, w / 2 - 0.2), Vector3(-w / 2 + 0.2, 0, -off)][side]
		MK.add(t, MK.box(Vector3(0.6, 0.7, 0.6)), stone, v + Vector3(0, height + 0.35, 0))
	# Kapı ve pencere boşlukları (koyu)
	MK.add(t, MK.box(Vector3(1.1, 1.9, 0.1)), MK.mat(Color(0.08, 0.07, 0.07)), Vector3(0, 0.95, w / 2 + 0.01))
	MK.add(t, MK.box(Vector3(0.45, 0.8, 0.1)), MK.mat(Color(0.08, 0.07, 0.07)), Vector3(0, 4.6, w / 2 + 0.01))
	# Spiral basamaklar: her yüzde iki tane, 1,3 m arayla
	var y := 1.25
	var i := 0
	var start_side := rng.randi() % 4
	while y < height - 0.4:
		var side := (start_side + i / 2) % 4
		var along := -0.9 if i % 2 == 0 else 0.9
		var out := w / 2 + 0.6
		var lp: Vector3 = [Vector3(along, 0, out), Vector3(out, 0, -along), Vector3(-along, 0, -out), Vector3(-out, 0, along)][side]
		var size := Vector3(1.3, 0.35, 1.2) if side % 2 == 0 else Vector3(1.2, 0.35, 1.3)
		MK.add(t, MK.box(size), dark, lp + Vector3(0, y - 0.175, 0))
		MK.solid(t, lp + Vector3(0, y - 0.175, 0), size)
		y += 1.3
		i += 1
	# Tepede nöbet ateşi kalıntısı ve ödül
	var top := pos + Vector3(0, height, 0)
	_fire_ring(root, rng, top + Vector3(0.6, 0, 0.6).rotated(Vector3.UP, deg_to_rad(yaw)))
	rewards.append(top + Vector3(-0.6, 0, -0.6).rotated(Vector3.UP, deg_to_rad(yaw)))


## Antik harabe: alçaklı yüksekli duvarlar ve kırık sütunlar; duvarların üstünde yürünür.
static func ruins(root: Node3D, rng: RandomNumberGenerator, pos: Vector3, rewards: Array) -> void:
	var t := Node3D.new()
	t.position = pos
	t.rotation_degrees.y = rng.randf() * 90.0
	root.add_child(t)
	var stone := MK.mat(Color(0.52, 0.5, 0.46))
	var old := MK.mat(Color(0.42, 0.41, 0.37))
	var s := rng.randf_range(6.0, 8.0)
	MK.add(t, MK.box(Vector3(s * 2 + 1, 0.2, s * 2 + 1)), old, Vector3(0, 0.1, 0))
	# Dört duvar, kırık parçalar halinde; yükseklik merdiven gibi artıp azalır
	var h := rng.randf_range(0.4, 0.9)
	var best := Vector3.ZERO
	for side in 4:
		var n := 5
		for k in n:
			if rng.randf() < 0.18:
				h = maxf(h - 0.6, 0.4)
				continue  # yıkılmış kısım: içeri girilir
			var along := lerpf(-s, s, (k + 0.5) / n)
			var seg_len := s * 2.0 / n
			h = clampf(h + rng.randf_range(-0.5, 1.1), 0.5, 3.6)
			var lp: Vector3
			var size: Vector3
			if side % 2 == 0:
				lp = Vector3(along, h / 2.0, s if side == 0 else -s)
				size = Vector3(seg_len, h, 0.9)
			else:
				lp = Vector3(s if side == 1 else -s, h / 2.0, along)
				size = Vector3(0.9, h, seg_len)
			MK.add(t, MK.box(size), stone if rng.randf() < 0.6 else old, lp)
			MK.solid(t, lp, size)
			if h > best.y:
				best = Vector3(lp.x, h, lp.z)
	# İç avluda kırık sütunlar ve devrik sütun parçaları
	for k in rng.randi_range(3, 5):
		var cp := Vector3(rng.randf_range(-s + 2, s - 2), 0, rng.randf_range(-s + 2, s - 2))
		var ch := rng.randf_range(1.0, 3.4)
		MK.add(t, MK.cyl(0.45, 0.5, ch, 8), stone, cp + Vector3(0, ch / 2.0, 0))
		MK.add(t, MK.box(Vector3(1.2, 0.3, 1.2)), old, cp + Vector3(0, 0.15, 0))
		MK.solid_round(t, cp, 0.48, ch)
	var fallen := Vector3(rng.randf_range(-2, 2), 0.45, rng.randf_range(-2, 2))
	MK.add(t, MK.cyl(0.45, 0.45, 3.2, 8), stone, fallen, Vector3(90, rng.randf() * 180.0, 0))
	# Ortada kırık bir heykel kaidesi
	MK.add(t, MK.box(Vector3(1.6, 1.0, 1.6)), old, Vector3(0, 0.5, 0))
	MK.add(t, MK.box(Vector3(0.7, 1.2, 0.5)), stone, Vector3(0, 1.6, 0), Vector3(0, 20, 6))
	MK.solid(t, Vector3(0, 0.5, 0), Vector3(1.6, 1.0, 1.6))
	rewards.append(t.transform * best)


## Tırmanılabilir düz tepeli büyük kaya.
static func boulder(root: Node3D, rng: RandomNumberGenerator, pos: Vector3) -> void:
	var r := rng.randf_range(1.0, 2.0)
	var top := rng.randf_range(0.8, 2.0)
	var mat := _rock_mat(rng)
	_column(root, pos, r, top, mat, 6, rng.randf() * 360.0, 0.0, 1.25)
	# Yanına basamak olacak küçük kaya
	if top > 1.4:
		var a := rng.randf() * TAU
		_column(root, pos + Vector3(cos(a), 0, sin(a)) * (r + 0.6), 0.7, top * 0.5, mat, 5, rng.randf() * 360.0)
	MK.add(root, MK.sphere(1.0, 5), mat, pos + Vector3(r * 0.9, 0.15, 0), Vector3(0, rng.randf() * 360, 0), Vector3(0.5, 0.3, 0.4))


static func fallen_log(root: Node3D, rng: RandomNumberGenerator, pos: Vector3, alive: bool) -> void:
	var t := Node3D.new()
	t.position = pos
	t.rotation_degrees.y = rng.randf() * 180.0
	root.add_child(t)
	var bark := MK.mat(Color(0.3, 0.23, 0.17) if alive else Color(0.17, 0.15, 0.13))
	var len := rng.randf_range(3.5, 5.5)
	var r := rng.randf_range(0.35, 0.5)
	MK.add(t, MK.cyl(r, r * 1.1, len, 7), bark, Vector3(0, r, 0), Vector3(90, 0, 0))
	MK.add(t, MK.cyl(0.01, r * 1.1, 0.25, 7), MK.mat(Color(0.55, 0.45, 0.32)), Vector3(0, r, len / 2 + 0.1), Vector3(90, 0, 0))
	MK.add(t, MK.cyl(0.05, 0.1, 1.1, 5), bark, Vector3(0, r + 0.4, -0.6), Vector3(0, 0, 40))
	if alive:
		MK.add(t, MK.sphere(0.4, 5), MK.mat(Color(0.3, 0.42, 0.2)), Vector3(0.3, r * 1.5, 0.8), Vector3.ZERO, Vector3(1, 0.5, 1.4))
	MK.solid(t, Vector3(0, r * 0.9, 0), Vector3(r * 1.8, r * 1.8, len))


## Terk edilmiş kamp: çadır, sönmüş ateş, sandıklar, kütük oturaklar.
static func camp(root: Node3D, rng: RandomNumberGenerator, pos: Vector3) -> void:
	var t := Node3D.new()
	t.position = pos
	t.rotation_degrees.y = rng.randf() * 360.0
	root.add_child(t)
	var cloth := MK.mat(Color(0.45, 0.38, 0.3).lerp(Color(0.35, 0.3, 0.32), rng.randf()))
	var wood := MK.mat(Color(0.3, 0.23, 0.17))
	MK.add(t, MK.prism(Vector3(2.6, 1.7, 2.8)), cloth, Vector3(-2.0, 0.85, 0), Vector3(0, 0, 0), Vector3(1, 1, 1))
	MK.add(t, MK.box(Vector3(0.08, 1.9, 0.08)), wood, Vector3(-2.0, 0.95, 1.45))
	MK.solid(t, Vector3(-2.0, 0.6, 0), Vector3(2.4, 1.2, 2.6))
	if rng.randf() < 0.6:
		# İkinci, yıkılmış çadır
		MK.add(t, MK.prism(Vector3(2.2, 0.6, 2.4)), cloth, Vector3(1.8, 0.3, -1.8), Vector3(0, 35, 12))
	_fire_ring(root, rng, pos)
	for k in 3:
		var a := k * 2.1 + rng.randf() * 0.5
		MK.add(t, MK.cyl(0.25, 0.27, 0.45, 6), wood, Vector3(cos(a) * 1.4, 0.22, sin(a) * 1.4))
	MK.add(t, MK.box(Vector3(0.8, 0.7, 0.8)), wood, Vector3(1.6, 0.35, 1.2), Vector3(0, 15, 0))
	MK.add(t, MK.box(Vector3(0.6, 0.5, 0.6)), wood, Vector3(1.7, 0.95, 1.15), Vector3(0, 40, 0))
	MK.solid(t, Vector3(1.6, 0.6, 1.2), Vector3(0.8, 1.2, 0.8))


static func _fire_ring(root: Node3D, rng: RandomNumberGenerator, pos: Vector3) -> void:
	var stone := MK.mat(Color(0.35, 0.33, 0.31))
	for k in 7:
		var a := k * TAU / 7.0
		MK.add(root, MK.sphere(0.2, 5), stone, pos + Vector3(cos(a) * 0.55, 0.1, sin(a) * 0.55))
	var charw := MK.mat(Color(0.1, 0.08, 0.07))
	for k in 3:
		MK.add(root, MK.box(Vector3(0.1, 0.1, 0.8)), charw, pos + Vector3(0, 0.12, 0), Vector3(0, k * 60.0 + rng.randf() * 20.0, 0))
	MK.add(root, MK.cyl(0.4, 0.45, 0.04, 7), MK.mat(Color(0.2, 0.19, 0.18)), pos + Vector3(0, 0.02, 0))


## Küçük mezarlık: eğri mezar taşları ve tahta haçlar, biri açık.
static func graves(root: Node3D, rng: RandomNumberGenerator, pos: Vector3) -> void:
	var t := Node3D.new()
	t.position = pos
	t.rotation_degrees.y = rng.randf() * 360.0
	root.add_child(t)
	var stone := MK.mat(Color(0.46, 0.45, 0.43))
	var wood := MK.mat(Color(0.28, 0.22, 0.17))
	var dirt := MK.mat(Color(0.22, 0.19, 0.16))
	for row in 2:
		for k in rng.randi_range(2, 4):
			var gp := Vector3(k * 1.6 - 2.0, 0, row * 2.4 - 1.2)
			if rng.randf() < 0.55:
				MK.add(t, MK.box(Vector3(0.7, 0.9, 0.18)), stone, gp + Vector3(0, 0.4, 0), Vector3(rng.randf_range(-12, 12), 0, rng.randf_range(-10, 10)))
			else:
				MK.add(t, MK.box(Vector3(0.1, 1.0, 0.1)), wood, gp + Vector3(0, 0.5, 0), Vector3(0, 0, rng.randf_range(-15, 15)))
				MK.add(t, MK.box(Vector3(0.6, 0.1, 0.1)), wood, gp + Vector3(0, 0.75, 0))
			MK.add(t, MK.box(Vector3(0.8, 0.15, 1.5)), dirt, gp + Vector3(0, 0.07, 0.9))
	# Etrafında alçak taş duvar
	MK.add(t, MK.box(Vector3(7.5, 0.5, 0.4)), stone, Vector3(0, 0.25, -2.6))
	MK.solid(t, Vector3(0, 0.25, -2.6), Vector3(7.5, 0.5, 0.4))


## Dikili taş halkası: yükseklikleri farklı, üstlerine zıplanabilir.
static func standing_stones(root: Node3D, rng: RandomNumberGenerator, pos: Vector3) -> void:
	var n := rng.randi_range(5, 7)
	var r := rng.randf_range(3.2, 4.2)
	var mat := MK.mat(Color(0.4, 0.41, 0.42))
	for k in n:
		if rng.randf() < 0.15:
			continue
		var a := k * TAU / n
		var p := pos + Vector3(cos(a) * r, 0, sin(a) * r)
		var h := rng.randf_range(1.2, 2.8)
		MK.add(root, MK.box(Vector3(0.9, h, 0.6)), mat, p + Vector3(0, h / 2.0, 0), Vector3(0, -rad_to_deg(a), rng.randf_range(-5, 5)))
		MK.solid(root, p + Vector3(0, h / 2.0, 0), Vector3(0.8, h, 0.8))
	# Ortada yatık sunak taşı
	MK.add(root, MK.box(Vector3(1.8, 0.6, 1.0)), mat, pos + Vector3(0, 0.3, 0), Vector3(0, rng.randf() * 180, 0))
	MK.solid_round(root, pos, 0.7, 0.6)


static func broken_cart(root: Node3D, rng: RandomNumberGenerator, pos: Vector3) -> void:
	var t := Node3D.new()
	t.position = pos
	t.rotation_degrees.y = rng.randf() * 360.0
	root.add_child(t)
	var wood := MK.mat(Color(0.33, 0.25, 0.18))
	MK.add(t, MK.box(Vector3(1.6, 0.15, 2.6)), wood, Vector3(0, 0.6, 0), Vector3(0, 0, 14))
	MK.add(t, MK.box(Vector3(0.1, 0.5, 2.6)), wood, Vector3(0.8, 0.95, 0), Vector3(0, 0, 14))
	MK.add(t, MK.cyl(0.55, 0.55, 0.1, 10), wood, Vector3(-0.95, 0.55, 0.8), Vector3(0, 0, 90))
	MK.add(t, MK.cyl(0.55, 0.55, 0.1, 10), wood, Vector3(0.6, 0.08, -0.4), Vector3(0, 30, 0))
	MK.add(t, MK.box(Vector3(0.08, 0.08, 2.0)), wood, Vector3(0, 0.3, 2.2), Vector3(-10, 0, 0))
	for k in 2:
		MK.add(t, MK.box(Vector3(0.5, 0.45, 0.5)), MK.mat(Color(0.4, 0.32, 0.22)), Vector3(rng.randf_range(-1.5, 1.5), 0.22, rng.randf_range(-2.0, -1.2)), Vector3(0, rng.randf() * 90, 0))
	MK.solid(t, Vector3(0, 0.6, 0), Vector3(1.6, 1.2, 2.6))


static func well(root: Node3D, rng: RandomNumberGenerator, pos: Vector3) -> void:
	var stone := MK.mat(Color(0.45, 0.43, 0.4))
	var wood := MK.mat(Color(0.3, 0.23, 0.17))
	MK.add(root, MK.cyl(1.0, 1.05, 0.9, 10), stone, pos + Vector3(0, 0.45, 0))
	MK.add(root, MK.cyl(0.75, 0.75, 0.05, 10), MK.mat(Color(0.05, 0.05, 0.06)), pos + Vector3(0, 0.9, 0))
	MK.add(root, MK.box(Vector3(0.12, 1.6, 0.12)), wood, pos + Vector3(-0.9, 1.5, 0))
	if rng.randf() < 0.6:
		MK.add(root, MK.box(Vector3(0.12, 1.6, 0.12)), wood, pos + Vector3(0.9, 1.5, 0))
		MK.add(root, MK.prism(Vector3(2.4, 0.7, 1.3)), MK.mat(Color(0.26, 0.2, 0.16)), pos + Vector3(0, 2.6, 0))
	MK.solid_round(root, pos, 1.0, 0.9)


static func bone_pile(root: Node3D, rng: RandomNumberGenerator, pos: Vector3) -> void:
	var bone := MK.mat(Color(0.78, 0.74, 0.64))
	for k in rng.randi_range(8, 14):
		var p := pos + Vector3(rng.randf_range(-1.2, 1.2), 0.06, rng.randf_range(-1.2, 1.2))
		MK.add(root, MK.cyl(0.04, 0.05, rng.randf_range(0.4, 0.8), 5), bone, p, Vector3(90, rng.randf() * 360, 0))
	for k in rng.randi_range(1, 3):
		MK.add(root, MK.sphere(0.16, 6), bone, pos + Vector3(rng.randf_range(-0.8, 0.8), 0.14, rng.randf_range(-0.8, 0.8)), Vector3.ZERO, Vector3(1, 0.9, 1.15))
	# Kırık kalkan ve saplanmış kılıç
	MK.add(root, MK.cyl(0.4, 0.4, 0.06, 8), MK.mat(Color(0.35, 0.3, 0.25)), pos + Vector3(0.9, 0.12, -0.6), Vector3(14, 0, 8))
	MK.add(root, MK.box(Vector3(0.08, 1.0, 0.02)), MK.mat(Color(0.5, 0.5, 0.52), 0.5), pos + Vector3(-0.8, 0.45, 0.7), Vector3(0, 30, 12))


## Yol kenarı: yön tabelası ve sönmüş taş fenerler.
static func signposts(root: Node3D, rng: RandomNumberGenerator, coord: Vector2i) -> void:
	var center := WM.chunk_center(coord)
	var half := WM.CHUNK_SIZE / 2.0
	var wood := MK.mat(Color(0.32, 0.25, 0.18))
	var stone := MK.mat(Color(0.42, 0.4, 0.38))
	for road in WM.ROADS:
		for i in road.size() - 1:
			var a: Vector2 = road[i]
			var b: Vector2 = road[i + 1]
			var seg_len := a.distance_to(b)
			var steps := int(seg_len / 16.0)
			for k in steps:
				var p := a.lerp(b, (k + 0.5) / steps)
				if absf(p.x - center.x) > half or absf(p.y - center.z) > half:
					continue
				if p.distance_to(WM.HEARTH_POS) < WM.VILLAGE_RADIUS + 6.0:
					continue
				var nrm := (b - a).normalized().orthogonal() * (2.4 if (k + i) % 2 == 0 else -2.4)
				var q := p + nrm
				if rng.randf() < 0.3:
					# Tabela
					MK.add(root, MK.box(Vector3(0.12, 1.8, 0.12)), wood, Vector3(q.x, 0.9, q.y))
					MK.add(root, MK.box(Vector3(0.9, 0.25, 0.06)), wood, Vector3(q.x, 1.5, q.y), Vector3(0, rad_to_deg(-atan2(b.y - a.y, b.x - a.x)), rng.randf_range(-6, 6)))
				else:
					# Taş fener (alçak sütun)
					MK.add(root, MK.box(Vector3(0.35, 1.0, 0.35)), stone, Vector3(q.x, 0.5, q.y))
					MK.add(root, MK.box(Vector3(0.5, 0.25, 0.5)), stone, Vector3(q.x, 1.12, q.y))
					MK.solid_round(root, Vector3(q.x, 0, q.y), 0.25, 1.2)


## Ot, kuru çalı, çakıl ve kütük: tek bir MultiMesh ile yüzlerce küçük parça (WebGL için ucuz).
static func ground_cover(root: Node3D, rng: RandomNumberGenerator, coord: Vector2i, green_r: float) -> void:
	var center := WM.chunk_center(coord)
	var half := WM.CHUNK_SIZE / 2.0
	var tufts: Array[Transform3D] = []
	var tuft_cols: Array[Color] = []
	var pebbles: Array[Transform3D] = []
	var pebble_cols: Array[Color] = []
	# Kümeler halinde: doğada ot rastgele değil öbek öbek
	for cl in rng.randi_range(10, 16):
		var cc := Vector2(center.x + rng.randf_range(-half, half), center.z + rng.randf_range(-half, half))
		if cc.distance_to(WM.HEARTH_POS) < WM.VILLAGE_RADIUS + 2.0:
			continue
		var alive := cc.distance_to(WM.HEARTH_POS) < green_r
		var spread := rng.randf_range(2.0, 5.0)
		for k in rng.randi_range(10, 24):
			var p := cc + Vector2(rng.randfn(0, spread * 0.5), rng.randfn(0, spread * 0.5))
			if WM.road_distance(p) < WM.ROAD_HALF_WIDTH:
				continue
			var h := rng.randf_range(0.25, 0.7)
			var s := rng.randf_range(0.15, 0.3)
			tufts.append(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.2, 0.2))).scaled(Vector3(s, h, s)), Vector3(p.x, h * 0.5, p.y)))
			if alive:
				tuft_cols.append(Color(0.32, 0.45, 0.2).lerp(Color(0.45, 0.52, 0.24), rng.randf()))
			else:
				tuft_cols.append(Color(0.3, 0.26, 0.19).lerp(Color(0.4, 0.36, 0.27), rng.randf()))
	for k in rng.randi_range(40, 70):
		var p := Vector2(center.x + rng.randf_range(-half, half), center.z + rng.randf_range(-half, half))
		if p.distance_to(WM.HEARTH_POS) < WM.VILLAGE_RADIUS:
			continue
		var s := rng.randf_range(0.08, 0.25)
		pebbles.append(Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf() * TAU, rng.randf())).scaled(Vector3(s * 1.4, s * 0.6, s)), Vector3(p.x, s * 0.2, p.y)))
		pebble_cols.append(Color(0.4, 0.39, 0.37).lerp(Color(0.25, 0.24, 0.23), rng.randf()))
	_multimesh(root, MK.cone(1.0, 1.0, 4), tufts, tuft_cols)
	_multimesh(root, MK.sphere(1.0, 4), pebbles, pebble_cols)


static func _multimesh(root: Node3D, mesh: Mesh, xf: Array[Transform3D], cols: Array[Color]) -> void:
	if xf.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		mm.set_instance_color(i, cols[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var sm := StandardMaterial3D.new()
	sm.vertex_color_use_as_albedo = true
	sm.roughness = 1.0
	mmi.material_override = sm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)


## Dünyanın kenarındaki parçalarda, sınırın ardında yükselen kül kaplı dağ sırası.
static func edge_mountains(root: Node3D, rng: RandomNumberGenerator, coord: Vector2i) -> void:
	var R := WM.WORLD_CHUNK_RADIUS
	var center := WM.chunk_center(coord)
	var half := WM.CHUNK_SIZE / 2.0
	var rock := MK.mat(Color(0.27, 0.26, 0.26))
	var rock2 := MK.mat(Color(0.33, 0.31, 0.3))
	var snow := MK.mat(Color(0.72, 0.71, 0.7))
	var edge := WM.WORLD_HALF - 8.0  # dağların eteği sınır duvarının hemen ardında
	for axis in 2:
		for sgn in [-1, 1]:
			var c: int = coord.x if axis == 0 else coord.y
			if c != sgn * R:
				continue
			for k in 6:
				var along := (center.z if axis == 0 else center.x) + lerpf(-half, half, (k + rng.randf()) / 6.0)
				var out: float = sgn * (edge + rng.randf_range(-4.0, 6.0))
				var p := Vector3(out, 0, along) if axis == 0 else Vector3(along, 0, out)
				var r := rng.randf_range(10.0, 16.0)
				var h := rng.randf_range(14.0, 28.0)
				MK.add(root, MK.cyl(0.0, 1.0, 1.0, 6), rock if k % 2 == 0 else rock2, p + Vector3(0, h / 2.0, 0), Vector3(0, rng.randf() * 60, 0), Vector3(r, h, r))
				MK.add(root, MK.cyl(0.0, 1.0, 1.0, 6), snow, p + Vector3(0, h * 0.86, 0), Vector3(0, rng.randf() * 60, 0), Vector3(r * 0.29, h * 0.3, r * 0.29))
				# Eteklerde kayalar
				for j in 2:
					var a := rng.randf() * TAU
					var bp := p + Vector3(cos(a), 0, sin(a)) * r * 0.9
					var bh := rng.randf_range(3.0, 7.0)
					MK.add(root, MK.cyl(0.3, 1.0, 1.0, 5), rock2, bp + Vector3(0, bh / 2.0, 0), Vector3.ZERO, Vector3(bh * 0.7, bh, bh * 0.7))


## Tepelere konan Kül özü yığınları (bake'ten sonra çağrılır; toplanınca bu oturumda geri gelmez).
static func spawn_rewards(root: Node3D, coord: Vector2i, rewards: Array, rng: RandomNumberGenerator) -> void:
	for i in rewards.size():
		var key := "%d,%d,%d" % [coord.x, coord.y, i]
		if taken.has(key):
			continue
		var l := Node3D.new()
		l.set_script(LootScript)
		l.kind = "ash"
		l.amount = rng.randi_range(4, 8) + int((rewards[i] as Vector3).y)
		l.persist = true
		l.need_height = true
		l.on_pick = func(): taken[key] = true
		l.position = rewards[i]
		root.add_child(l)
