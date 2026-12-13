extends RefCounted
## Ortam modelleri için küçük yardımcılar: renk başına önbellekli malzeme, temel şekiller,
## görünmez çarpışma gövdeleri. Bütün köy ve vahşi doğa modelleri bunlarla koddan kurulur.

static var _mats := {}
static var _meshes := {}
## Fener/meşale gibi geceleri parlayan her şeyin ortak malzemesi. DayNight parlaklığını değiştirir.
static var lamp_mat: StandardMaterial3D
static var ember_mat: StandardMaterial3D


static func mat(c: Color, rough := 0.92) -> StandardMaterial3D:
	var key := "m%s_%s" % [c.to_html(), rough]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	_mats[key] = m
	return m


static func glow(c: Color, energy := 1.5) -> StandardMaterial3D:
	var key := "g%s_%s" % [c.to_html(), energy]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	_mats[key] = m
	return m


static func clear_glow(c: Color, alpha: float) -> StandardMaterial3D:
	var key := "t%s_%s" % [c.to_html(), alpha]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c, alpha)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	_mats[key] = m
	return m


static func lamp() -> StandardMaterial3D:
	if lamp_mat == null:
		lamp_mat = StandardMaterial3D.new()
		lamp_mat.albedo_color = Color(1.0, 0.8, 0.45)
		lamp_mat.emission_enabled = true
		lamp_mat.emission = Color(1.0, 0.72, 0.35)
		lamp_mat.emission_energy_multiplier = 0.6
	return lamp_mat


static func ember() -> StandardMaterial3D:
	if ember_mat == null:
		ember_mat = StandardMaterial3D.new()
		ember_mat.albedo_color = Color(1.0, 0.55, 0.15)
		ember_mat.emission_enabled = true
		ember_mat.emission = Color(1.0, 0.5, 0.12)
		ember_mat.emission_energy_multiplier = 2.5
		ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return ember_mat


static func box(size: Vector3) -> BoxMesh:
	var key := "b%s" % size
	if not _meshes.has(key):
		var b := BoxMesh.new()
		b.size = size
		_meshes[key] = b
	return _meshes[key]


static func cyl(top: float, bottom: float, h: float, seg := 8) -> CylinderMesh:
	var key := "c%s_%s_%s_%s" % [top, bottom, h, seg]
	if not _meshes.has(key):
		var c := CylinderMesh.new()
		c.top_radius = top
		c.bottom_radius = bottom
		c.height = h
		c.radial_segments = seg
		c.rings = 1
		_meshes[key] = c
	return _meshes[key]


static func cone(r: float, h: float, seg := 6) -> CylinderMesh:
	return cyl(0.0, r, h, seg)


static func prism(size: Vector3) -> PrismMesh:
	var key := "p%s" % size
	if not _meshes.has(key):
		var p := PrismMesh.new()
		p.size = size
		_meshes[key] = p
	return _meshes[key]


static func sphere(r: float, seg := 6) -> SphereMesh:
	var key := "s%s_%s" % [r, seg]
	if not _meshes.has(key):
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0
		s.radial_segments = seg
		s.rings = maxi(seg / 2, 2)
		_meshes[key] = s
	return _meshes[key]


static func add(parent: Node3D, mesh: Mesh, material: Material, pos := Vector3.ZERO,
		rot_deg := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	parent.add_child(mi)
	return mi


## Görünmez kutu çarpışması (katman 1 = dünya). Oyuncu ve düşmanlar buna çarpar.
static func solid(parent: Node3D, pos: Vector3, size: Vector3, rot_y_deg := 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	body.rotation_degrees.y = rot_y_deg
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)
	return body


static func solid_round(parent: Node3D, pos: Vector3, radius: float, height := 2.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	cs.shape = shape
	cs.position.y = height / 2.0
	body.add_child(cs)
	parent.add_child(body)
	return body


## Konumdan merkeze bakan Y açısı (yapının kapısı -Z yönünde).
static func face_center(p: Vector3) -> float:
	return rad_to_deg(atan2(p.x, p.z))


## Bir düğümün altındaki bütün durağan MeshInstance3D'leri malzemeye göre birkaç birleşik modele toplar.
## Tarayıcıda (WebGL) çok sayıda ayrı nesne sahnenin hiç çizilmemesine yol açıyordu; ayrıca çok daha hızlı.
## "no_bake" grubundaki düğümler (hareket eden alev, kristaller vb.) ve altları olduğu gibi kalır.
static func bake(root: Node3D) -> void:
	var groups := {}  # Material -> SurfaceTool
	var shadow_off := {}
	var victims: Array[Node] = []
	_collect(root, root, Transform3D.IDENTITY, groups, victims)
	if victims.is_empty():
		return
	var mesh := ArrayMesh.new()
	for m in groups:
		var st: SurfaceTool = groups[m]
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, m)
	for v in victims:
		v.get_parent().remove_child(v)
		v.free()
	var mi := MeshInstance3D.new()
	mi.name = "Baked"
	mi.mesh = mesh
	root.add_child(mi)


static func _collect(root: Node3D, node: Node, xf: Transform3D, groups: Dictionary, victims: Array[Node]) -> void:
	for c in node.get_children():
		if c.is_in_group("no_bake") or not (c is Node3D):
			continue
		var cxf: Transform3D = xf * (c as Node3D).transform
		if c is MeshInstance3D and c.get_child_count() == 0:
			var mi := c as MeshInstance3D
			var mat: Material = mi.material_override
			if mat == null or mi.mesh == null:
				continue
			if not groups.has(mat):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				groups[mat] = st
			for s in mi.mesh.get_surface_count():
				(groups[mat] as SurfaceTool).append_from(mi.mesh, s, cxf)
			victims.append(mi)
		elif c is MeshInstance3D or c.get_class() == "Node3D":
			_collect(root, c, cxf, groups, victims)
