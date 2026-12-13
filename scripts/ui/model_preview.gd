extends SubViewportContainer
## Kendi küçük 3D dünyasında Alden modelini gösteren kutu.
## portrait = true: yalnızca baş ve omuzlar (oyun içi portre); false: tam boy, kaide üstünde dönen model (sınıf seçimi).

const CharacterModel := preload("res://scripts/character_model.gd")
const ClassData := preload("res://scripts/class_data.gd")

var portrait := false
var spin_speed := 0.6  # tam boy modda dönme hızı (radyan/sn)

var _vp: SubViewport
var _pivot: Node3D
var _model: Node3D
var _ring_mat: StandardMaterial3D
var _class_id := ""


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	add_child(_vp)

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.95, 0.88, 0.82)
	env.ambient_light_energy = 0.45
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, -35, 0)
	key.light_color = Color(1.0, 0.95, 0.85)
	key.light_energy = 0.9
	_vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 160, 0)
	rim.light_color = Color(1.0, 0.8, 0.5)
	rim.light_energy = 0.6
	_vp.add_child(rim)

	_pivot = Node3D.new()
	_vp.add_child(_pivot)

	var cam := Camera3D.new()
	if portrait:
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 0.95
		cam.position = Vector3(0, 1.28, 3.0)
		_pivot.rotation_degrees.y = 200.0  # yüz kameraya, hafif yan
	else:
		cam.fov = 30.0
		cam.position = Vector3(0, 1.35, 5.4)
		cam.rotation_degrees.x = -7.0
		_build_pedestal()
	_vp.add_child(cam)


func _build_pedestal() -> void:
	var base := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.85
	cm.bottom_radius = 0.95
	cm.height = 0.18
	cm.radial_segments = 10
	base.mesh = cm
	base.position.y = -0.09
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color("6e5233")
	bm.roughness = 0.7
	base.material_override = bm
	_vp.add_child(base)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.86
	tm.outer_radius = 0.93
	tm.rings = 32
	tm.ring_segments = 4
	ring.mesh = tm
	ring.position.y = 0.0
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.emission_enabled = true
	ring.material_override = _ring_mat
	_vp.add_child(ring)


func set_class(id: String) -> void:
	if id == _class_id:
		return
	_class_id = id
	if _model:
		_model.queue_free()
	_model = CharacterModel.build(id)
	# Modelin kendi yer halkası önizlemede gereksiz (kaidenin halkası var)
	for c in _model.get_children():
		if c is MeshInstance3D and c.mesh is TorusMesh:
			c.visible = false
			break
	_pivot.add_child(_model)
	if _ring_mat and ClassData.CLASSES.has(id):
		var c: Color = ClassData.CLASSES[id]["color"]
		_ring_mat.albedo_color = c
		_ring_mat.emission = c
	if not portrait:
		# Seçimde küçük bir "zıplama" ile dikkat çek
		_model.scale = Vector3.ONE * 0.85
		create_tween().tween_property(_model, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if not portrait and _pivot:
		_pivot.rotation.y += spin_speed * delta
