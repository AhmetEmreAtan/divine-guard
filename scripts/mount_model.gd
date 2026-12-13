extends RefCounted
## Kül Kısrak: Mezar Bekçisi yenilince Solgunluk'tan kurtarılan ilk binek.
## Kül rengi gövde, yelesinde ve toynaklarında köz ışığı. Yüzü -Z'ye bakar.
## Bacaklar "Leg0..3" adlı eklemlerde; koşu animasyonu bunları döndürür.

const ASH := Color("6e6a66")
const ASH_DARK := Color("4a4644")
const EMBER := Color("ff8a3c")


static func build() -> Node3D:
	var root := Node3D.new()
	root.name = "AshMare"
	var body_mat := _mat(ASH)
	var dark := _mat(ASH_DARK)
	var glow := _glow(EMBER)
	# Gövde
	_add(root, _box(0.5, 0.45, 1.3), body_mat, Vector3(0, 0.95, 0.05))
	# Boyun ve baş
	_add(root, _box(0.3, 0.6, 0.3), body_mat, Vector3(0, 1.32, -0.62), Vector3(-35, 0, 0))
	_add(root, _box(0.24, 0.26, 0.5), body_mat, Vector3(0, 1.58, -0.88))
	# Yele ve kuyruk: köz
	_add(root, _box(0.08, 0.5, 0.18), glow, Vector3(0, 1.45, -0.5), Vector3(-35, 0, 0))
	_add(root, _box(0.1, 0.55, 0.1), glow, Vector3(0, 0.85, 0.78), Vector3(30, 0, 0))
	# Eyer
	_add(root, _box(0.54, 0.08, 0.42), _mat(Color("6b3a24")), Vector3(0, 1.2, 0.0))
	# Bacaklar
	var legs := [Vector3(-0.17, 0.75, -0.45), Vector3(0.17, 0.75, -0.45), Vector3(-0.17, 0.75, 0.5), Vector3(0.17, 0.75, 0.5)]
	for i in legs.size():
		var j := Node3D.new()
		j.name = "Leg%d" % i
		j.position = legs[i]
		root.add_child(j)
		_add(j, _box(0.13, 0.7, 0.13), dark, Vector3(0, -0.35, 0))
		_add(j, _box(0.15, 0.08, 0.16), glow, Vector3(0, -0.7, 0))
	return root


static func animate(root: Node3D, t: float, moving: float) -> void:
	for i in 4:
		var j: Node3D = root.get_node("Leg%d" % i)
		var phase := 0.0 if i in [0, 3] else PI
		j.rotation.x = sin(t * 14.0 + phase) * 0.6 * moving


static func _add(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi


static func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	return m


static func _glow(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 1.5
	return m
