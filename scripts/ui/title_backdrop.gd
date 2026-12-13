extends SubViewportContainer
## Giriş ekranının arka planı: gün batımında Ocak Köyü ve onu tepeden izleyen Alden.
## Gerçek oyun dünyasındaki köy ve Kül Ovası parçaları kurulur (aynı kod), kamera yavaşça süzülür,
## fare hafif paralaks verir; Ocak'tan kıvılcımlar yükselir, havada kül uçuşur.

const MK := preload("res://scripts/world/mesh_kit.gd")
const WM := preload("res://scripts/world/world_map.gd")
const WildChunk := preload("res://scripts/world/wild_chunk.gd")
const CharacterModel := preload("res://scripts/character_model.gd")

## Köyün kurulacağı Ocak seviyesi ve tepede duran Alden'in görünümü (sınıf id'si ya da "alden").
var hearth_level := 4
var hero_class := "alden"

const HERO_POS := Vector3(-9.0, 0.0, 43.0)
const CLIFF_H := 5.0
const CAM_BASE := Vector3(-17.5, 10.8, 54.0)
const LOOK_AT := Vector3(-5.0, 1.5, 4.0)

var _vp: SubViewport
var _cam: Camera3D
var _hero: Node3D
var _cape: Node3D
var _hearth_halo: MeshInstance3D
var _t := 0.0
var _mouse := Vector2.ZERO
var _parallax := Vector2.ZERO


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_2X
	add_child(_vp)
	_build_environment()
	_build_world()
	_build_hero()
	_build_particles()
	_cam = Camera3D.new()
	_cam.fov = 42.0
	_cam.far = 400.0
	_vp.add_child(_cam)
	_update_camera(0.0)


func _build_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.13, 0.11, 0.22)
	sky_mat.sky_horizon_color = Color(0.95, 0.5, 0.26)
	sky_mat.sky_curve = 0.18
	sky_mat.ground_horizon_color = Color(0.55, 0.3, 0.2)
	sky_mat.ground_bottom_color = Color(0.08, 0.06, 0.06)
	sky_mat.sun_angle_max = 12.0
	sky_mat.sun_curve = 0.08
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.4, 0.5)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = false
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.38, 0.32)
	env.fog_density = 0.008
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)

	# Batan güneş: Alden'in tam karşısında, köyün ardında; uzun gölgeler ve kızıl ters ışık
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.58, 0.32)
	sun.light_energy = 0.75
	sun.rotation_degrees = Vector3(-8, 158, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	_vp.add_child(sun)
	# Arkadan soğuk dolgu ışığı (gece yaklaşıyor)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.5, 0.55, 0.9)
	fill.light_energy = 0.25
	fill.rotation_degrees = Vector3(-40, -20, 0)
	_vp.add_child(fill)

	# Alacakaranlık: fenerler yanar, Ocak güçlenir, sis gece rengine döner (DayNight'taki gibi)
	MK.lamp().emission_energy_multiplier = 2.4
	WildChunk.get_mist_material().set_shader_parameter("night", 0.55)


func _build_world() -> void:
	var world := Node3D.new()
	world.name = "World"
	_vp.add_child(world)
	for cx in range(-1, 2):
		for cz in range(-1, 2):
			var c := Vector2i(cx, cz)
			world.add_child(WildChunk.build_ground(c, hearth_level))
			if cz == 1:
				continue  # kameranın bulunduğu güney parçalar boş kalır: ön plan Alden'in tepesine ait
			if WM.REGIONS.has(c):
				var region: Node3D = load(WM.REGIONS[c]).instantiate()
				region.set("level", hearth_level)
				world.add_child(region)
			else:
				world.add_child(WildChunk.build_wild(c, hearth_level))
	# Uzakta Solgunluk'un sardığı dağlar (ufku doldurur)
	var far := Node3D.new()
	far.name = "FarMountains"
	world.add_child(far)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var rock := MK.mat(Color(0.2, 0.17, 0.19))
	var rock2 := MK.mat(Color(0.25, 0.2, 0.21))
	var snow := MK.mat(Color(0.62, 0.52, 0.52))
	for i in 34:
		var a := deg_to_rad(lerpf(-200.0, 20.0, i / 33.0) + rng.randf_range(-3, 3))
		var d := rng.randf_range(170.0, 230.0)
		var p := Vector3(cos(a) * d, 0, sin(a) * d)
		var r := rng.randf_range(22.0, 36.0)
		var h := rng.randf_range(16.0, 34.0)
		MK.add(far, MK.cyl(0.0, 1.0, 1.0, 6), rock if i % 2 == 0 else rock2, p + Vector3(0, h / 2.0 - 2.0, 0), Vector3(0, rng.randf() * 60, 0), Vector3(r, h, r))
		MK.add(far, MK.cyl(0.0, 1.0, 1.0, 6), snow, p + Vector3(0, h * 0.84 - 2.0, 0), Vector3(0, rng.randf() * 60, 0), Vector3(r * 0.3, h * 0.32, r * 0.3))
	MK.bake(far)
	_build_hearth_glow(world)


## Ocak'ın üstünde uzaktan görünen sıcak ışık halesi ve göğe uzanan soluk ışık sütunu.
func _build_hearth_glow(parent: Node3D) -> void:
	var y := 2.6 if hearth_level >= 4 else 1.2
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.8, 0.45, 0.85))
	g.add_point(0.35, Color(1.0, 0.6, 0.25, 0.35))
	g.set_color(g.get_point_count() - 1, Color(1.0, 0.5, 0.2, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = tex
	m.no_depth_test = false
	var q := QuadMesh.new()
	q.size = Vector2(13, 13)
	var halo := MeshInstance3D.new()
	halo.mesh = q
	halo.material_override = m
	halo.position = Vector3(0, y + 2.2, 0)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(halo)
	_hearth_halo = halo
	# İnce ışık sütunu: Aurel'in ışığı hâlâ burada
	var col := MeshInstance3D.new()
	col.mesh = MK.cyl(0.35, 0.6, 60.0, 10)
	col.material_override = MK.clear_glow(Color(1.0, 0.85, 0.55), 0.12)
	col.position = Vector3(0, y + 30.0, 0)
	col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(col)


func _process(delta: float) -> void:
	_t += delta
	# Fenerler/Ocak ışığı: köy düğümleri bir karede kurulduğu için ilk karelerde ayarla
	if _t < 0.5:
		_light_lamps(_vp)
	var vs := get_viewport_rect().size
	if vs.x > 0:
		var m := get_viewport().get_mouse_position()
		_mouse = Vector2(clampf(m.x / vs.x * 2.0 - 1.0, -1, 1), clampf(m.y / vs.y * 2.0 - 1.0, -1, 1))
	_parallax = _parallax.lerp(_mouse, clampf(delta * 1.5, 0, 1))
	_update_camera(delta)
	if _hearth_halo:
		var f := 1.0 + sin(_t * 7.0) * 0.05 + sin(_t * 17.0) * 0.03
		_hearth_halo.scale = Vector3.ONE * f
	if _hero:
		# Nefes alma ve pelerinin rüzgârda dalgalanması
		_hero.position.y = HERO_POS.y + CLIFF_H + sin(_t * 1.6) * 0.008
		if _cape:
			_cape.rotation_degrees.x = 18.0 + sin(_t * 2.3) * 7.0 + sin(_t * 5.1) * 2.0


func _light_lamps(n: Node) -> void:
	for c in n.get_children():
		if c is OmniLight3D:
			if c.is_in_group("lamp_lights"):
				c.light_energy = c.get_meta("base_energy", 1.0)
				c.visible = true
			elif c.is_in_group("hearth_lights"):
				c.set_meta("night_boost", 2.0)
		_light_lamps(c)


func _update_camera(_delta: float) -> void:
	# Çok yavaş bir yan kayma + ileri-geri nefes; fareye göre hafif paralaks
	var drift := Vector3(sin(_t * 0.06) * 3.0, sin(_t * 0.09) * 0.5, cos(_t * 0.06) * 1.5)
	var px := Vector3(_parallax.x * 1.2, -_parallax.y * 0.5, 0)
	_cam.position = CAM_BASE + drift + px
	_cam.look_at(LOOK_AT + px * 0.3, Vector3.UP)


func _build_hero() -> void:
	# Köyü tepeden gören kaya çıkıntısı
	var cliff := Node3D.new()
	cliff.name = "Cliff"
	_vp.add_child(cliff)
	var r1 := MK.mat(Color(0.3, 0.27, 0.26))
	var r2 := MK.mat(Color(0.24, 0.22, 0.22))
	var moss := MK.mat(Color(0.28, 0.3, 0.22))
	var base := HERO_POS
	var H := CLIFF_H
	MK.add(cliff, MK.cyl(1.7, 3.4, H, 7), r1, base + Vector3(0, H / 2.0, 0), Vector3(0, 12, 0))
	MK.add(cliff, MK.cyl(1.2, 2.6, H * 0.7, 6), r2, base + Vector3(2.6, H * 0.35, 1.6), Vector3(0, 40, 6))
	MK.add(cliff, MK.cyl(1.0, 2.2, H * 0.5, 6), r2, base + Vector3(-2.6, H * 0.25, 2.0), Vector3(0, 5, -4))
	MK.add(cliff, MK.cyl(1.5, 1.75, 0.12, 7), moss, base + Vector3(0, H + 0.02, 0), Vector3(0, 12, 0))
	for i in 7:
		var a := i * 0.95
		MK.add(cliff, MK.sphere(0.7, 5), r2, base + Vector3(cos(a) * 4.0, 0.3, sin(a) * 3.6 + 1.0), Vector3(0, i * 40, 0), Vector3(1.4, 0.8, 1.1))
	# Yanında tek, kömürleşmiş bir ağaç (siluet)
	var trunk := MK.mat(Color(0.12, 0.1, 0.09))
	var tp := base + Vector3(3.2, CLIFF_H * 0.62, 0.4)
	MK.add(cliff, MK.cyl(0.12, 0.22, 4.2, 6), trunk, tp + Vector3(0, 2.1, 0), Vector3(0, 0, -6))
	MK.add(cliff, MK.cyl(0.05, 0.1, 1.8, 5), trunk, tp + Vector3(-0.5, 3.4, 0), Vector3(0, 0, 40))
	MK.add(cliff, MK.cyl(0.04, 0.09, 1.5, 5), trunk, tp + Vector3(0.5, 3.0, 0.1), Vector3(10, 0, -45))
	MK.add(cliff, MK.cyl(0.03, 0.07, 1.1, 5), trunk, tp + Vector3(-0.2, 4.1, -0.2), Vector3(-30, 0, 15))
	MK.bake(cliff)

	_hero = CharacterModel.build(hero_class)
	for c in _hero.get_children():
		if c is MeshInstance3D and c.mesh is TorusMesh:
			c.visible = false
			break
	# Pelerin: modelin sırttaki ince kutusu (yükseklik 0.78)
	for c in _hero.get_children():
		if c is MeshInstance3D and c.mesh is BoxMesh and absf((c.mesh as BoxMesh).size.y - 0.78) < 0.01:
			_cape = c
			break
	_hero.scale = Vector3.ONE * 1.3
	_hero.position = base + Vector3(0, CLIFF_H, 0)
	# Yüzü köye (Ocak'a) dönük; model -Z'ye bakıyor
	_hero.rotation.y = atan2(base.x, base.z)
	_vp.add_child(_hero)
	# Aurel'in ışığı: Alden'in etrafında soluk altın parıltı
	var halo := OmniLight3D.new()
	halo.light_color = Color(1.0, 0.82, 0.45)
	halo.light_energy = 0.9
	halo.omni_range = 4.0
	halo.position = base + Vector3(0.6, CLIFF_H + 2.0, 1.2)
	_vp.add_child(halo)


func _build_particles() -> void:
	# Ocak'tan yükselen kıvılcımlar
	var embers := CPUParticles3D.new()
	embers.amount = 90
	embers.lifetime = 4.5
	embers.preprocess = 4.0
	embers.position = Vector3(0, 3.0 if hearth_level >= 4 else 1.4, 0)
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	embers.emission_sphere_radius = 0.8
	embers.direction = Vector3(0, 1, 0)
	embers.spread = 25.0
	embers.gravity = Vector3(0.6, 0.9, 0.2)
	embers.initial_velocity_min = 1.0
	embers.initial_velocity_max = 2.4
	embers.scale_amount_min = 0.5
	embers.scale_amount_max = 1.2
	var ember_mesh := QuadMesh.new()
	ember_mesh.size = Vector2(0.16, 0.16)
	var em := StandardMaterial3D.new()
	em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	em.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	em.vertex_color_use_as_albedo = true
	em.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ember_mesh.material = em
	embers.mesh = ember_mesh
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.85, 0.4, 1.0))
	g.set_color(1, Color(1.0, 0.3, 0.05, 0.0))
	embers.color_ramp = g
	_vp.add_child(embers)

	# Havada savrulan kül: kameranın önünden, rüzgârla yana
	var ash := CPUParticles3D.new()
	ash.amount = 160
	ash.lifetime = 9.0
	ash.preprocess = 9.0
	ash.position = Vector3(-10, 13, 40)
	ash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ash.emission_box_extents = Vector3(22, 6, 18)
	ash.direction = Vector3(1, -0.3, -0.3)
	ash.spread = 30.0
	ash.gravity = Vector3(0.4, -0.35, -0.1)
	ash.initial_velocity_min = 0.4
	ash.initial_velocity_max = 1.2
	ash.angular_velocity_min = -90
	ash.angular_velocity_max = 90
	ash.scale_amount_min = 0.6
	ash.scale_amount_max = 1.4
	var ash_mesh := QuadMesh.new()
	ash_mesh.size = Vector2(0.08, 0.06)
	var am := StandardMaterial3D.new()
	am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	am.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	am.vertex_color_use_as_albedo = true
	am.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ash_mesh.material = am
	ash.mesh = ash_mesh
	var ag := Gradient.new()
	ag.set_color(0, Color(0.85, 0.8, 0.78, 0.0))
	ag.add_point(0.2, Color(0.8, 0.75, 0.72, 0.75))
	ag.add_point(0.8, Color(0.7, 0.62, 0.6, 0.6))
	ag.set_color(ag.get_point_count() - 1, Color(0.6, 0.5, 0.5, 0.0))
	ash.color_ramp = ag
	_vp.add_child(ash)

	# Alden'in etrafında süzülen altın ışık zerreleri (Aurel'in lütfu)
	var motes := CPUParticles3D.new()
	motes.amount = 24
	motes.lifetime = 3.5
	motes.preprocess = 3.0
	motes.position = HERO_POS + Vector3(0, CLIFF_H + 1.0, 0)
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	motes.emission_sphere_radius = 1.3
	motes.direction = Vector3(0, 1, 0)
	motes.spread = 60.0
	motes.gravity = Vector3(0, 0.15, 0)
	motes.initial_velocity_min = 0.1
	motes.initial_velocity_max = 0.35
	var mote_mesh := QuadMesh.new()
	mote_mesh.size = Vector2(0.07, 0.07)
	mote_mesh.material = em
	motes.mesh = mote_mesh
	var mg := Gradient.new()
	mg.set_color(0, Color(1.0, 0.95, 0.6, 0.0))
	mg.add_point(0.5, Color(1.0, 0.88, 0.45, 0.9))
	mg.set_color(mg.get_point_count() - 1, Color(1.0, 0.8, 0.3, 0.0))
	motes.color_ramp = mg
	_vp.add_child(motes)
