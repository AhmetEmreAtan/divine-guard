extends RefCounted
## Bir dünya parçasının (chunk) zemini ve el yapımı bölgesi olmayan parçaların "dolgu" süslemesi.
## Kül Ovası: yanmış buğday tarlaları, ölü ağaçlar, kayalar, kırık çitler, devrilmiş korkuluklar,
## terk edilmiş çiftlik evleri ve Ocak'ın ışığının ulaşmadığı yerlerde yerden yükselen Solgunluk sisi.
## Aynı parça her seferinde aynı görünür (parça koordinatından tohumlanır).

const MK := preload("res://scripts/world/mesh_kit.gd")
const WM := preload("res://scripts/world/world_map.gd")
const WF := preload("res://scripts/world/wild_features.gd")
const GRID := 48

static var mist_material: ShaderMaterial
static var _ground_mat: StandardMaterial3D

const MIST_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 tint : source_color = vec4(0.8, 0.81, 0.83, 0.55);
uniform float night = 0.0;
varying float v_seed;
varying float v_alpha;
void vertex() {
	v_seed = INSTANCE_CUSTOM.x;
	v_alpha = COLOR.a;
	VERTEX.x += sin(TIME * 0.21 + v_seed * 6.28) * 0.08;
	VERTEX.z += cos(TIME * 0.17 + v_seed * 6.28) * 0.08;
}
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float a = 1.0 - smoothstep(0.0, 1.0, d);
	a *= a;
	float pulse = 0.7 + 0.3 * sin(TIME * 0.45 + v_seed * 12.0);
	ALBEDO = tint.rgb * mix(1.0, 0.35, night);
	ALPHA = a * tint.a * pulse * v_alpha;
}
"""


static func get_mist_material() -> ShaderMaterial:
	if mist_material == null:
		var sh := Shader.new()
		sh.code = MIST_SHADER
		mist_material = ShaderMaterial.new()
		mist_material.shader = sh
	return mist_material


## Parçanın zemini: renkleri world_map.ground_color'dan gelen, köşeli (low-poly) düz bir yüzey.
## Zemin düz kalır çünkü oyuncu ve düşmanlar y = 0 düzleminde hareket ediyor.
static func build_ground(coord: Vector2i, level: int) -> MeshInstance3D:
	if _ground_mat == null:
		_ground_mat = StandardMaterial3D.new()
		_ground_mat.vertex_color_use_as_albedo = true
		_ground_mat.roughness = 1.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var s := WM.CHUNK_SIZE
	var cell := s / GRID
	var origin := WM.chunk_center(coord) - Vector3(s / 2.0, 0, s / 2.0)
	for gz in GRID:
		for gx in GRID:
			var x0 := origin.x + gx * cell
			var z0 := origin.z + gz * cell
			var c := WM.ground_color(Vector2(x0 + cell * 0.5, z0 + cell * 0.5), level)
			st.set_color(c)
			var a := Vector3(x0, 0, z0)
			var b := Vector3(x0 + cell, 0, z0)
			var cc := Vector3(x0 + cell, 0, z0 + cell)
			var d := Vector3(x0, 0, z0 + cell)
			for v in [a, b, cc, a, cc, d]:
				st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _ground_mat
	mi.name = "Ground"
	return mi


static func rng_for(coord: Vector2i) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(coord.x * 7919 + 13, coord.y * 104729 + 7))
	return rng


static func _free_spot(p: Vector2, margin := 3.0) -> bool:
	if p.distance_to(WM.HEARTH_POS) < WM.VILLAGE_RADIUS + 5.0:
		return false
	for d in WM.DUNGEONS:
		if p.distance_to(d["pos"]) < 7.0 + margin:
			return false
	return WM.road_distance(p) > margin


## Dolgu parçası: zemin + biyom süsleri + sis.
static func build_wild(coord: Vector2i, level: int) -> Node3D:
	var root := Node3D.new()
	var rng := rng_for(coord)
	var center := WM.chunk_center(coord)
	var half := WM.CHUNK_SIZE / 2.0
	var green_r := 0.0 if level <= 1 else WM.fog_clear_radius(level) * 0.8
	var occ: Array = []  # dolu daireler (x, z, yarıçap): yapılar üst üste binmesin
	var rewards: Array = []

	# Büyük yapılar (tırmanılan tepeler, kuleler, harabeler) ve sık süs: wild_features.gd
	WF.populate(root, rng, coord, level, occ, rewards)

	if WM.biome_at(Vector2(center.x, center.z)) == "fisiltili_orman":
		_forest_fill(root, rng, center, half, occ)
		MK.bake(root)
		WF.spawn_rewards(root, coord, rewards, rng)
		add_mist(root, rng, coord, level)
		return root
	if WM.biome_at(Vector2(center.x, center.z)) == "curuk_bataklik":
		_swamp_fill(root, rng, center, half, occ)
		MK.bake(root)
		_water_surface(root, coord)
		WF.spawn_rewards(root, coord, rewards, rng)
		add_mist(root, rng, coord, level)
		return root

	# Tarlalar (yanmış buğday; Ocak'ın ışığı ulaşınca altın buğday)
	var fields := rng.randi_range(1, 3)
	var stalks: Array[Transform3D] = []
	var stalk_cols: Array[Color] = []
	for f in fields:
		var fc := Vector2(center.x + rng.randf_range(-half + 8, half - 8), center.z + rng.randf_range(-half + 8, half - 8))
		var fw := rng.randf_range(8, 14)
		var fd := rng.randf_range(6, 11)
		if not _free_spot(fc, fw * 0.5 + 2.0) or not WF.is_free(fc, fw * 0.6, occ):
			continue
		occ.append(Vector3(fc.x, fc.y, fw * 0.6))
		var alive := fc.distance_to(WM.HEARTH_POS) < green_r
		for i in int(fw * fd * 1.6):
			var p := fc + Vector2(rng.randf_range(-fw / 2, fw / 2), rng.randf_range(-fd / 2, fd / 2))
			var h := rng.randf_range(0.35, 0.8) * (1.4 if alive else 1.0)
			var t := Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.35, 0.35), rng.randf() * TAU, rng.randf_range(-0.35, 0.35))).scaled(Vector3(1, h, 1)), Vector3(p.x, h * 0.5, p.y))
			stalks.append(t)
			stalk_cols.append(Color(0.82, 0.68, 0.3).lerp(Color(0.7, 0.58, 0.25), rng.randf()) if alive else Color(0.17, 0.14, 0.11).lerp(Color(0.3, 0.25, 0.18), rng.randf()))
		# Tarlanın çiti: bir kısmı kırık ya da devrik
		_fence_rect(root, rng, fc, fw + 2, fd + 2)
		if rng.randf() < 0.5:
			_scarecrow(root, rng, Vector3(fc.x + rng.randf_range(-2, 2), 0, fc.y + rng.randf_range(-2, 2)), not alive)
	if not stalks.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = MK.box(Vector3(0.06, 1.0, 0.06))
		mm.instance_count = stalks.size()
		for i in stalks.size():
			mm.set_instance_transform(i, stalks[i])
			mm.set_instance_color(i, stalk_cols[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		var sm := StandardMaterial3D.new()
		sm.vertex_color_use_as_albedo = true
		sm.roughness = 1.0
		mmi.material_override = sm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi)

	# Ölü ağaçlar (ışık ulaşınca yeniden yeşerir): tek tük ve koru halinde
	for i in rng.randi_range(6, 10):
		var p := Vector2(center.x + rng.randf_range(-half, half), center.z + rng.randf_range(-half, half))
		if _free_spot(p) and WF.is_free(p, 0.8, occ):
			_tree(root, rng, Vector3(p.x, 0, p.y), p.distance_to(WM.HEARTH_POS) < green_r * 0.9)
	for g in rng.randi_range(1, 3):
		var gc := Vector2(center.x + rng.randf_range(-half + 6, half - 6), center.z + rng.randf_range(-half + 6, half - 6))
		for i in rng.randi_range(6, 12):
			var p := gc + Vector2(rng.randfn(0, 3.5), rng.randfn(0, 3.5))
			if absf(p.x - center.x) < half and absf(p.y - center.z) < half and _free_spot(p) and WF.is_free(p, 1.0, occ):
				occ.append(Vector3(p.x, p.y, 1.0))
				_tree(root, rng, Vector3(p.x, 0, p.y), p.distance_to(WM.HEARTH_POS) < green_r * 0.9)

	# Kayalar
	for i in rng.randi_range(8, 14):
		var p := Vector2(center.x + rng.randf_range(-half, half), center.z + rng.randf_range(-half, half))
		if _free_spot(p, 2.0) and WF.is_free(p, 1.2, occ):
			_rock(root, rng, Vector3(p.x, 0, p.y))

	# Terk edilmiş çiftlik evi
	if rng.randf() < 0.45:
		var p := Vector2(center.x + rng.randf_range(-half + 10, half - 10), center.z + rng.randf_range(-half + 10, half - 10))
		if _free_spot(p, 6.0) and WF.is_free(p, 5.0, occ):
			_ruined_farmhouse(root, rng, Vector3(p.x, 0, p.y))

	MK.bake(root)
	WF.spawn_rewards(root, coord, rewards, rng)
	add_mist(root, rng, coord, level)
	return root


## Solgunluk sisi: Ocak'tan uzaklaştıkça yoğunlaşan, yerde süzülen soluk bulutlar.
static func add_mist(root: Node3D, rng: RandomNumberGenerator, coord: Vector2i, level: int) -> void:
	var center := WM.chunk_center(coord)
	var half := WM.CHUNK_SIZE / 2.0
	var clear_r := WM.fog_clear_radius(level)
	var edge := maxi(absi(coord.x), absi(coord.y)) >= WM.WORLD_CHUNK_RADIUS
	var xf: Array[Transform3D] = []
	var alphas: Array[float] = []
	var tries := 110 if edge else 75
	# Fısıltılı Orman'da sis daha koyu: daha çok ve daha yoğun bulut
	var forest := WM.biome_at(Vector2(center.x, center.z)) in ["fisiltili_orman", "curuk_bataklik"]
	if forest:
		tries = 140
	for i in tries:
		var p := Vector2(center.x + rng.randf_range(-half, half), center.z + rng.randf_range(-half, half))
		var dens := smoothstep(clear_r - 4.0, clear_r + 20.0, p.distance_to(WM.HEARTH_POS))
		if edge or forest:
			dens = maxf(dens, 0.8)
		if dens <= 0.02 or rng.randf() > dens:
			continue
		var s := rng.randf_range(7.0, 13.0)
		var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, 1, s)), Vector3(p.x, rng.randf_range(0.15, 1.6), p.y))
		xf.append(t)
		alphas.append(clampf(dens, 0.3, 1.0))
	if xf.is_empty():
		return
	var quad := PlaneMesh.new()
	quad.size = Vector2(1, 1)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		mm.set_instance_color(i, Color(1, 1, 1, alphas[i]))
		mm.set_instance_custom_data(i, Color(rng.randf(), 0, 0, 0))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Mist"
	mmi.multimesh = mm
	mmi.material_override = get_mist_material()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)


static func _tree(root: Node3D, rng: RandomNumberGenerator, pos: Vector3, alive: bool) -> void:
	var t := Node3D.new()
	t.position = pos
	t.rotation.y = rng.randf() * TAU
	root.add_child(t)
	var h := rng.randf_range(2.4, 4.0)
	var bark := MK.mat(Color(0.36, 0.27, 0.2) if alive else Color(0.16, 0.14, 0.13))
	MK.add(t, MK.cyl(0.14, 0.26, h, 6), bark, Vector3(0, h / 2, 0), Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6)))
	if alive:
		var leaf := MK.mat(Color(0.3, 0.45, 0.22).lerp(Color(0.42, 0.55, 0.25), rng.randf()))
		MK.add(t, MK.sphere(1.3, 6), leaf, Vector3(0, h + 0.4, 0), Vector3.ZERO, Vector3(1, 0.85, 1))
		MK.add(t, MK.sphere(0.9, 6), leaf, Vector3(0.6, h - 0.2, 0.3))
	else:
		# Çıplak, kıvrık dallar
		for b in rng.randi_range(2, 4):
			var bh := h * rng.randf_range(0.55, 0.9)
			var blen := rng.randf_range(0.9, 1.6)
			var yaw := rng.randf() * 360.0
			var br := Node3D.new()
			br.position = Vector3(0, bh, 0)
			br.rotation_degrees = Vector3(0, yaw, rng.randf_range(35, 65))
			t.add_child(br)
			MK.add(br, MK.cyl(0.04, 0.09, blen, 5), bark, Vector3(0, blen / 2, 0))
	MK.solid_round(root, pos, 0.35, 2.0)


static func _rock(root: Node3D, rng: RandomNumberGenerator, pos: Vector3) -> void:
	var s := rng.randf_range(0.4, 1.4)
	var c := Color(0.4, 0.39, 0.37).lerp(Color(0.3, 0.29, 0.28), rng.randf())
	MK.add(root, MK.sphere(1.0, 5), MK.mat(c), pos + Vector3(0, s * 0.3, 0),
		Vector3(rng.randf_range(-20, 20), rng.randf() * 360.0, rng.randf_range(-20, 20)),
		Vector3(s * rng.randf_range(0.9, 1.4), s * rng.randf_range(0.5, 0.8), s))
	if s > 0.8:
		MK.solid_round(root, pos, s * 0.9, s * 0.85)  # üstüne basılabilir: görünen tepeyle aynı yükseklik


static func _fence_rect(root: Node3D, rng: RandomNumberGenerator, c: Vector2, w: float, d: float) -> void:
	var wood := MK.mat(Color(0.3, 0.24, 0.18))
	var corners := [Vector2(-w / 2, -d / 2), Vector2(w / 2, -d / 2), Vector2(w / 2, d / 2), Vector2(-w / 2, d / 2)]
	for side in 4:
		var a: Vector2 = c + corners[side]
		var b: Vector2 = c + corners[(side + 1) % 4]
		var n := int(a.distance_to(b) / 2.0)
		for i in n:
			if rng.randf() < 0.3:
				continue  # kırık / eksik parça
			var p := a.lerp(b, (i + 0.5) / n)
			var lean := rng.randf_range(-25, 25) if rng.randf() < 0.3 else 0.0
			var seg := Node3D.new()
			seg.position = Vector3(p.x, 0, p.y)
			seg.rotation_degrees = Vector3(0, rad_to_deg(atan2(b.y - a.y, -(b.x - a.x))) + 90.0, lean)
			root.add_child(seg)
			MK.add(seg, MK.box(Vector3(0.12, 0.9, 0.12)), wood, Vector3(0, 0.45, -0.95))
			MK.add(seg, MK.box(Vector3(0.07, 0.08, 2.0)), wood, Vector3(0, 0.65, 0))
			MK.add(seg, MK.box(Vector3(0.07, 0.08, 2.0)), wood, Vector3(0, 0.35, 0))


static func _scarecrow(root: Node3D, rng: RandomNumberGenerator, pos: Vector3, fallen: bool) -> void:
	var s := Node3D.new()
	s.position = pos
	s.rotation_degrees = Vector3(0, rng.randf() * 360.0, 80.0 if fallen else rng.randf_range(-8, 8))
	if fallen:
		s.position.y = 0.15
	root.add_child(s)
	var wood := MK.mat(Color(0.32, 0.25, 0.18))
	MK.add(s, MK.box(Vector3(0.1, 2.0, 0.1)), wood, Vector3(0, 1.0, 0))
	MK.add(s, MK.box(Vector3(1.4, 0.08, 0.08)), wood, Vector3(0, 1.5, 0))
	MK.add(s, MK.box(Vector3(0.5, 0.6, 0.3)), MK.mat(Color(0.45, 0.32, 0.25)), Vector3(0, 1.4, 0))
	MK.add(s, MK.sphere(0.2, 6), MK.mat(Color(0.62, 0.55, 0.38)), Vector3(0, 1.92, 0))
	MK.add(s, MK.cone(0.32, 0.3, 6), MK.mat(Color(0.5, 0.42, 0.25)), Vector3(0, 2.12, 0))


static func _ruined_farmhouse(root: Node3D, rng: RandomNumberGenerator, pos: Vector3) -> void:
	var h := Node3D.new()
	h.position = pos
	h.rotation_degrees.y = rng.randf() * 360.0
	root.add_child(h)
	var stone := MK.mat(Color(0.42, 0.4, 0.38))
	var char_wood := MK.mat(Color(0.12, 0.1, 0.09))
	# Taş temel ve yarım kalmış duvarlar
	MK.add(h, MK.box(Vector3(6, 0.3, 5)), stone, Vector3(0, 0.15, 0))
	MK.add(h, MK.box(Vector3(6, 1.6, 0.4)), stone, Vector3(0, 0.8, -2.3))
	MK.add(h, MK.box(Vector3(0.4, 1.1, 3.0)), stone, Vector3(-2.8, 0.55, -0.8))
	MK.add(h, MK.box(Vector3(2.2, 0.8, 0.4)), stone, Vector3(1.9, 0.4, 2.3))
	# Yanmış kirişler
	for i in 4:
		MK.add(h, MK.box(Vector3(0.22, 0.22, rng.randf_range(2.5, 4.5))), char_wood,
			Vector3(rng.randf_range(-2, 2), 0.4 + rng.randf() * 0.4, rng.randf_range(-1, 1.5)),
			Vector3(rng.randf_range(-20, 20), rng.randf() * 360.0, rng.randf_range(-10, 10)))
	MK.add(h, MK.box(Vector3(0.25, 2.6, 0.25)), char_wood, Vector3(2.8, 1.3, -2.2), Vector3(0, 0, 8))
	MK.solid(h, Vector3(0, 0.8, -2.3), Vector3(6, 1.6, 0.4))
	MK.solid(h, Vector3(-2.8, 0.55, -0.8), Vector3(0.4, 1.1, 3.0))
	MK.solid(h, Vector3(1.9, 0.4, 2.3), Vector3(2.2, 0.8, 0.4))



# ---------------------------------------------------------------- Fısıltılı Orman

## Ruhların ormanı: sık, koyu gövdeli ağaçlar, ölü beyaz ağaçlar, sarkan yosun, soluk ışıyan mantarlar,
## devrik kütükler ve taş höyükler. Ruh sisi ova sisinden koyu.
static func _forest_fill(root: Node3D, rng: RandomNumberGenerator, center: Vector3, half: float, occ: Array) -> void:
	for i in rng.randi_range(22, 32):
		var p := Vector2(center.x + rng.randf_range(-half, half), center.z + rng.randf_range(-half, half))
		if not _free_spot(p, 2.5) or WM.forest_weight(p) < 0.5 or not WF.is_free(p, 1.0, occ):
			continue
		if rng.randf() < 0.22:
			_pale_tree(root, rng, Vector3(p.x, 0, p.y))
		else:
			_dark_tree(root, rng, Vector3(p.x, 0, p.y))
	for i in rng.randi_range(8, 14):
		var p := Vector2(center.x + rng.randf_range(-half, half), center.z + rng.randf_range(-half, half))
		if _free_spot(p, 1.5):
			_mushrooms(root, rng, Vector3(p.x, 0, p.y))
	for i in rng.randi_range(2, 4):
		var p := Vector2(center.x + rng.randf_range(-half, half), center.z + rng.randf_range(-half, half))
		if _free_spot(p, 3.0) and WF.is_free(p, 2.5, occ):
			_log(root, rng, Vector3(p.x, 0, p.y))
	for i in rng.randi_range(3, 7):
		var p := Vector2(center.x + rng.randf_range(-half, half), center.z + rng.randf_range(-half, half))
		if _free_spot(p, 2.0) and WF.is_free(p, 1.2, occ):
			_rock(root, rng, Vector3(p.x, 0, p.y))
	if rng.randf() < 0.6:
		var p := Vector2(center.x + rng.randf_range(-half + 6, half - 6), center.z + rng.randf_range(-half + 6, half - 6))
		if _free_spot(p, 3.0) and WF.is_free(p, 1.0, occ):
			_cairn(root, rng, Vector3(p.x, 0, p.y))


static func _dark_tree(root: Node3D, rng: RandomNumberGenerator, pos: Vector3) -> void:
	var t := Node3D.new()
	t.position = pos
	t.rotation.y = rng.randf() * TAU
	root.add_child(t)
	var h := rng.randf_range(2.6, 3.8)
	var bark := MK.mat(Color(0.17, 0.15, 0.14).lerp(Color(0.22, 0.2, 0.18), rng.randf()))
	var leaf := MK.mat(Color(0.12, 0.2, 0.19).lerp(Color(0.16, 0.26, 0.24), rng.randf()))
	MK.add(t, MK.cyl(0.16, 0.34, h, 6), bark, Vector3(0, h / 2, 0))
	# Kökler
	for k in 3:
		var a := TAU * k / 3.0 + rng.randf()
		MK.add(t, MK.box(Vector3(0.16, 0.16, 0.9)), bark, Vector3(cos(a) * 0.4, 0.08, sin(a) * 0.4), Vector3(0, -rad_to_deg(a) + 90, 0))
	# Katman katman sivri, koyu taç
	for k in 3:
		var r := 1.4 - k * 0.38
		MK.add(t, MK.cone(r, 1.2, 7), leaf, Vector3(0, h * 0.55 + k * 0.8, 0))
	# Sarkan solgun yosun
	var moss := MK.mat(Color(0.5, 0.58, 0.52))
	for k in rng.randi_range(1, 3):
		var a := rng.randf() * TAU
		MK.add(t, MK.box(Vector3(0.06, rng.randf_range(0.6, 1.2), 0.02)), moss, Vector3(cos(a) * 1.1, h * 0.5, sin(a) * 1.1))
	MK.solid_round(root, pos, 0.4, 2.0)


static func _pale_tree(root: Node3D, rng: RandomNumberGenerator, pos: Vector3) -> void:
	var t := Node3D.new()
	t.position = pos
	t.rotation.y = rng.randf() * TAU
	root.add_child(t)
	var h := rng.randf_range(3.0, 4.2)
	var bark := MK.mat(Color(0.72, 0.74, 0.72))
	MK.add(t, MK.cyl(0.1, 0.22, h, 6), bark, Vector3(0, h / 2, 0), Vector3(rng.randf_range(-5, 5), 0, rng.randf_range(-5, 5)))
	for b in rng.randi_range(3, 5):
		var br := Node3D.new()
		br.position = Vector3(0, h * rng.randf_range(0.5, 0.95), 0)
		br.rotation_degrees = Vector3(0, rng.randf() * 360.0, rng.randf_range(30, 70))
		t.add_child(br)
		var blen := rng.randf_range(0.8, 1.5)
		MK.add(br, MK.cyl(0.03, 0.07, blen, 5), bark, Vector3(0, blen / 2, 0))
	MK.solid_round(root, pos, 0.3, 2.0)


static func _mushrooms(root: Node3D, rng: RandomNumberGenerator, pos: Vector3) -> void:
	var cap := MK.glow(Color(0.55, 0.85, 1.0), 0.9)
	var stem := MK.mat(Color(0.75, 0.75, 0.7))
	for k in rng.randi_range(2, 5):
		var o := Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6))
		var h := rng.randf_range(0.12, 0.35)
		MK.add(root, MK.cyl(0.03, 0.04, h, 5), stem, pos + o + Vector3(0, h / 2, 0))
		MK.add(root, MK.sphere(rng.randf_range(0.07, 0.14), 5), cap, pos + o + Vector3(0, h, 0), Vector3.ZERO, Vector3(1, 0.5, 1))


static func _log(root: Node3D, rng: RandomNumberGenerator, pos: Vector3) -> void:
	var bark := MK.mat(Color(0.2, 0.17, 0.15))
	var len := rng.randf_range(3.0, 5.0)
	var yaw := rng.randf() * 180.0
	MK.add(root, MK.cyl(0.32, 0.38, len, 7), bark, pos + Vector3(0, 0.33, 0), Vector3(90, yaw, 0))
	MK.solid(root, pos + Vector3(0, 0.4, 0), Vector3(0.7, 0.8, len), yaw)


## Taş höyük: ormanda kaybolanlar için dikilmiş, üstünde soluk bir kandil.
static func _cairn(root: Node3D, rng: RandomNumberGenerator, pos: Vector3) -> void:
	var st := MK.mat(Color(0.42, 0.44, 0.42))
	for k in 4:
		var r := 0.5 - k * 0.1
		MK.add(root, MK.sphere(r, 5), st, pos + Vector3(rng.randf_range(-0.05, 0.05), r * 0.7 + k * 0.32, 0), Vector3.ZERO, Vector3(1, 0.6, 1))
	MK.add(root, MK.sphere(0.09, 5), MK.glow(Color(0.6, 0.95, 1.0), 1.4), pos + Vector3(0, 1.45, 0))
	MK.solid_round(root, pos, 0.5, 1.5)



# ---------------------------------------------------------------- Çürük Bataklık

## Boğulmuşların bataklığı: sığ su birikintileri, eğri kökleri sudan çıkan ölü ağaçlar, sazlar,
## nilüferler, çürük kütükler, yarı batık arabalar ve sisin içinde yanan bataklık fenerleri.
static func _swamp_fill(root: Node3D, rng: RandomNumberGenerator, center: Vector3, half: float, occ: Array) -> void:
	for i in rng.randi_range(12, 18):
		var p := Vector2(center.x + rng.randf_range(-half, half), center.z + rng.randf_range(-half, half))
		if not _free_spot(p, 2.5) or WM.swamp_weight(p) < 0.5 or not WF.is_free(p, 1.2, occ):
			continue
		_mangrove(root, rng, Vector3(p.x, 0, p.y))
	# Sazlar: su kenarında sık tutamlar (tek MultiMesh)
	var reeds: Array[Transform3D] = []
	var reed_cols: Array[Color] = []
	for i in 260:
		var p := Vector2(center.x + rng.randf_range(-half, half), center.z + rng.randf_range(-half, half))
		if WM.swamp_weight(p) < 0.5 or WM.road_distance(p) < 2.0:
			continue
		var wet := WM.is_water(p)
		var edge := wet != WM.is_water(p + Vector2(1.6, 0)) or wet != WM.is_water(p + Vector2(0, 1.6))
		if not edge and rng.randf() > 0.15:
			continue
		for k in rng.randi_range(3, 6):
			var o := p + Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4))
			var h := rng.randf_range(0.6, 1.3)
			reeds.append(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.2, 0.2))).scaled(Vector3(1, h, 1)), Vector3(o.x, h * 0.5, o.y)))
			reed_cols.append(Color(0.3, 0.34, 0.18).lerp(Color(0.45, 0.42, 0.24), rng.randf()))
	if not reeds.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = MK.box(Vector3(0.04, 1.0, 0.04))
		mm.instance_count = reeds.size()
		for i in reeds.size():
			mm.set_instance_transform(i, reeds[i])
			mm.set_instance_color(i, reed_cols[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		var rm := MK.mat(Color.WHITE)
		rm.vertex_color_use_as_albedo = true
		mmi.material_override = rm
		mmi.add_to_group("no_bake")
		root.add_child(mmi)
	# Nilüferler suyun üstünde
	var lily := MK.mat(Color(0.22, 0.32, 0.16))
	for i in 40:
		var p := Vector2(center.x + rng.randf_range(-half, half), center.z + rng.randf_range(-half, half))
		if WM.is_water(p):
			MK.add(root, MK.cyl(0.3, 0.3, 0.02, 7), lily, Vector3(p.x, 0.05, p.y), Vector3(0, rng.randf() * 360.0, 0), Vector3.ONE * rng.randf_range(0.6, 1.3))
			if rng.randf() < 0.2:
				MK.add(root, MK.sphere(0.08, 5), MK.mat(Color(0.85, 0.8, 0.75)), Vector3(p.x, 0.1, p.y))
	for i in rng.randi_range(2, 4):
		var p := Vector2(center.x + rng.randf_range(-half, half), center.z + rng.randf_range(-half, half))
		if _free_spot(p, 2.0) and WF.is_free(p, 1.4, occ):
			_stump(root, rng, Vector3(p.x, 0, p.y))
	if rng.randf() < 0.5:
		var p := Vector2(center.x + rng.randf_range(-half + 6, half - 6), center.z + rng.randf_range(-half + 6, half - 6))
		if _free_spot(p, 3.0) and WF.is_free(p, 2.5, occ):
			_sunken_cart(root, rng, Vector3(p.x, 0, p.y))
	for i in rng.randi_range(1, 3):
		var p := Vector2(center.x + rng.randf_range(-half, half), center.z + rng.randf_range(-half, half))
		if _free_spot(p, 1.5) and not WM.is_water(p) and WF.is_free(p, 0.8, occ):
			_swamp_lantern(root, Vector3(p.x, 0, p.y))


## Ölü bataklık ağacı: eğri gövde, sudan kavis yapan kökler, sarkan bataklık yosunu.
static func _mangrove(root: Node3D, rng: RandomNumberGenerator, pos: Vector3) -> void:
	var t := Node3D.new()
	t.position = pos
	t.rotation.y = rng.randf() * TAU
	root.add_child(t)
	var bark := MK.mat(Color(0.2, 0.18, 0.13).lerp(Color(0.26, 0.22, 0.15), rng.randf()))
	var moss := MK.mat(Color(0.36, 0.4, 0.26))
	var h := rng.randf_range(2.4, 3.4)
	var lean := rng.randf_range(-12, 12)
	MK.add(t, MK.cyl(0.14, 0.26, h, 6), bark, Vector3(0, h / 2 + 0.5, 0), Vector3(lean, 0, rng.randf_range(-8, 8)))
	for k in 5:
		var a := TAU * k / 5.0 + rng.randf() * 0.5
		MK.add(t, MK.cyl(0.06, 0.1, 1.2, 5), bark, Vector3(cos(a) * 0.45, 0.4, sin(a) * 0.45), Vector3(0, -rad_to_deg(a), 0).rotated(Vector3.UP, 0) + Vector3(cos(a) * 35, 0, -sin(a) * 35))
	for k in rng.randi_range(2, 4):
		var br := Node3D.new()
		br.position = Vector3(0, h * rng.randf_range(0.6, 1.0) + 0.5, 0)
		br.rotation_degrees = Vector3(0, rng.randf() * 360.0, rng.randf_range(40, 75))
		t.add_child(br)
		var bl := rng.randf_range(0.8, 1.4)
		MK.add(br, MK.cyl(0.03, 0.07, bl, 5), bark, Vector3(0, bl / 2, 0))
		MK.add(br, MK.box(Vector3(0.05, rng.randf_range(0.5, 1.0), 0.03)), moss, Vector3(0, bl * 0.8, 0.0), Vector3(0, 0, -rng.randf_range(40, 75)))
	MK.add(t, MK.sphere(0.5, 5), moss, Vector3(0, h + 0.5, 0), Vector3.ZERO, Vector3(1.4, 0.45, 1.2))
	MK.solid_round(root, pos, 0.35, 2.0)


static func _stump(root: Node3D, rng: RandomNumberGenerator, pos: Vector3) -> void:
	var bark := MK.mat(Color(0.24, 0.2, 0.14))
	var h := rng.randf_range(0.5, 0.9)
	MK.add(root, MK.cyl(0.4, 0.5, h, 7), bark, pos + Vector3(0, h / 2, 0))
	MK.add(root, MK.cyl(0.36, 0.36, 0.03, 7), MK.mat(Color(0.42, 0.36, 0.22)), pos + Vector3(0, h + 0.01, 0))
	for k in rng.randi_range(2, 4):
		var o := Vector3(rng.randf_range(-0.25, 0.25), h + 0.05, rng.randf_range(-0.25, 0.25))
		MK.add(root, MK.sphere(0.07, 5), MK.glow(Color(0.6, 1.0, 0.4), 0.6), pos + o, Vector3.ZERO, Vector3(1, 0.5, 1))
	MK.solid_round(root, pos, 0.5, h)


## Yarı batmış araba: eğik kasa, tek tekerlek, sudan çıkan kemikler.
static func _sunken_cart(root: Node3D, rng: RandomNumberGenerator, pos: Vector3) -> void:
	var wood := MK.mat(Color(0.3, 0.24, 0.16))
	var yaw := rng.randf() * 360.0
	var c := Node3D.new()
	c.position = pos
	c.rotation_degrees = Vector3(0, yaw, 14)
	root.add_child(c)
	MK.add(c, MK.box(Vector3(2.4, 0.5, 1.4)), wood, Vector3(0, 0.15, 0))
	for z in [-0.7, 0.7]:
		MK.add(c, MK.box(Vector3(2.4, 0.4, 0.08)), wood, Vector3(0, 0.55, z))
	MK.add(c, MK.cyl(0.5, 0.5, 0.1, 10), wood, Vector3(0.8, 0.3, 0.78), Vector3(90, 0, 0))
	var bone := MK.mat(Color(0.8, 0.77, 0.68))
	MK.add(root, MK.sphere(0.15, 6), bone, pos + Vector3(1.4, 0.12, 0.5))
	MK.add(root, MK.box(Vector3(0.05, 0.5, 0.05)), bone, pos + Vector3(1.6, 0.2, 0.2), Vector3(30, 0, 20))
	MK.solid(root, pos + Vector3(0, 0.5, 0), Vector3(2.4, 1.0, 1.5), yaw)


## Bataklık feneri: eğri sırık, ucunda yeşil yanan fener (yolunu kaybedenler için).
static func _swamp_lantern(root: Node3D, pos: Vector3) -> void:
	var wood := MK.mat(Color(0.25, 0.2, 0.14))
	MK.add(root, MK.box(Vector3(0.1, 2.2, 0.1)), wood, pos + Vector3(0, 1.1, 0), Vector3(0, 0, 6))
	MK.add(root, MK.box(Vector3(0.6, 0.06, 0.06)), wood, pos + Vector3(0.3, 2.15, 0))
	MK.add(root, MK.box(Vector3(0.2, 0.26, 0.2)), MK.mat(Color(0.15, 0.14, 0.12)), pos + Vector3(0.55, 1.88, 0))
	MK.add(root, MK.sphere(0.09, 5), MK.glow(Color(0.65, 1.0, 0.45), 2.0), pos + Vector3(0.55, 1.88, 0))
	MK.solid_round(root, pos, 0.15, 2.0)


static var _water_mat: StandardMaterial3D


## Su birikintilerinin yüzeyi: zemin hücrelerinin üstünde ince, yarı saydam, parlak katman.
static func _water_surface(root: Node3D, coord: Vector2i) -> void:
	if _water_mat == null:
		_water_mat = StandardMaterial3D.new()
		_water_mat.albedo_color = Color(0.18, 0.27, 0.24, 0.55)
		_water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_water_mat.roughness = 0.12
		_water_mat.metallic_specular = 0.9
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var s := WM.CHUNK_SIZE
	var cell := s / GRID
	var origin := WM.chunk_center(coord) - Vector3(s / 2.0, 0, s / 2.0)
	var any := false
	for gz in GRID:
		for gx in GRID:
			var x0 := origin.x + gx * cell
			var z0 := origin.z + gz * cell
			if not WM.is_water(Vector2(x0 + cell * 0.5, z0 + cell * 0.5)):
				continue
			any = true
			var y := 0.035
			for v in [Vector3(x0, y, z0), Vector3(x0 + cell, y, z0), Vector3(x0 + cell, y, z0 + cell), Vector3(x0, y, z0), Vector3(x0 + cell, y, z0 + cell), Vector3(x0, y, z0 + cell)]:
				st.add_vertex(v)
	if not any:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _water_mat
	mi.name = "Water"
	root.add_child(mi)
