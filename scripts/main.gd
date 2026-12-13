extends Node3D
## Sahneyi tamamen koddan kurar: ışık, zemin, engeller, oyuncu, kamera, arayüz ve düşman dalgaları.

const PlayerScript := preload("res://scripts/player.gd")
const EnemyScript := preload("res://scripts/enemy.gd")
const CameraScript := preload("res://scripts/top_down_camera.gd")
const HudScript := preload("res://scripts/hud.gd")

const ARENA_HALF := 22.0

var player: CharacterBody3D
var camera: Camera3D
var hud: CanvasLayer
var wave := 0
var score := 0
var game_over := false
var _next_wave_timer := 0.0


func _ready() -> void:
	randomize()
	_setup_input()
	_build_environment()
	_build_arena()

	player = CharacterBody3D.new()
	player.set_script(PlayerScript)
	player.name = "Player"
	add_child(player)
	player.global_position = Vector3(0, 0, 0)
	player.health_changed.connect(_on_player_health_changed)
	player.died.connect(_on_player_died)

	camera = Camera3D.new()
	camera.set_script(CameraScript)
	add_child(camera)
	camera.target = player
	player.camera = camera

	hud = CanvasLayer.new()
	hud.set_script(HudScript)
	add_child(hud)
	hud.player = player
	hud.set_health(player.health, player.max_health)
	hud.set_score(score)

	_start_next_wave()


func _setup_input() -> void:
	var actions := {
		"move_up": [KEY_W, KEY_UP],
		"move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"attack": [KEY_J],
		"dash": [KEY_SPACE, KEY_K],
		"heavy_attack": [KEY_U],
		"skill_speed": [KEY_SHIFT],
		"skill_heal": [KEY_C],
		"skill_burst": [KEY_X],
		"skill_aura": [KEY_Z],
		"skill_level_up": [KEY_L],
		"restart": [KEY_R],
		"menu": [KEY_ESCAPE],
	}
	for action in actions:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key in actions[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("attack", mouse)
	# Sağ tık: sert vuruş (atılma Boşluk'ta)
	var rmouse := InputEventMouseButton.new()
	rmouse.button_index = MOUSE_BUTTON_RIGHT
	InputMap.action_add_event("heavy_attack", rmouse)


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.1, 0.13)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.7)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)


func _build_arena() -> void:
	# Zemin
	var ground := StaticBody3D.new()
	var gmesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(ARENA_HALF * 2, ARENA_HALF * 2)
	gmesh.mesh = plane
	gmesh.material_override = _checker_material()
	ground.add_child(gmesh)
	var gshape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(ARENA_HALF * 2, 0.2, ARENA_HALF * 2)
	gshape.shape = box
	gshape.position.y = -0.1
	ground.add_child(gshape)
	add_child(ground)

	# Dış duvarlar
	var wall_mat := _flat_material(Color(0.32, 0.3, 0.36))
	for i in 4:
		var horizontal := i < 2
		var sgn := 1.0 if i % 2 == 0 else -1.0
		var size := Vector3(ARENA_HALF * 2 + 1, 1.5, 1) if horizontal else Vector3(1, 1.5, ARENA_HALF * 2 + 1)
		var pos := Vector3(0, 0.75, sgn * ARENA_HALF) if horizontal else Vector3(sgn * ARENA_HALF, 0.75, 0)
		_add_block(pos, size, wall_mat)

	# Rastgele taş blokları (merkezi boş bırak)
	var rock_mat := _flat_material(Color(0.42, 0.4, 0.38))
	var placed := 0
	while placed < 14:
		var p := Vector3(randf_range(-ARENA_HALF + 3, ARENA_HALF - 3), 0, randf_range(-ARENA_HALF + 3, ARENA_HALF - 3))
		if p.length() < 6.0:
			continue
		var s := Vector3(randf_range(1, 2.5), randf_range(0.8, 2.0), randf_range(1, 2.5))
		p.y = s.y / 2.0
		_add_block(p, s, rock_mat)
		placed += 1


func _add_block(pos: Vector3, size: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	body.global_position = pos


func _flat_material(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m


func _checker_material() -> StandardMaterial3D:
	var img := Image.create(2, 2, false, Image.FORMAT_RGB8)
	img.set_pixel(0, 0, Color(0.22, 0.32, 0.22))
	img.set_pixel(1, 1, Color(0.22, 0.32, 0.22))
	img.set_pixel(1, 0, Color(0.25, 0.36, 0.25))
	img.set_pixel(0, 1, Color(0.25, 0.36, 0.25))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_scale = Vector3(ARENA_HALF, ARENA_HALF, 1)
	m.roughness = 1.0
	return m


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("menu"):
		get_tree().change_scene_to_file("res://menu.tscn")
		return
	if game_over:
		if Input.is_action_just_pressed("restart"):
			get_tree().reload_current_scene()
		return
	if get_tree().get_nodes_in_group("enemies").is_empty():
		_next_wave_timer -= delta
		if _next_wave_timer <= 0.0:
			_start_next_wave()


func _start_next_wave() -> void:
	wave += 1
	_next_wave_timer = 2.0
	hud.set_wave(wave)
	var count := 2 + wave * 2
	for i in count:
		var is_brute := wave >= 2 and i % 4 == 3
		_spawn_enemy(is_brute)


func _spawn_enemy(brute: bool) -> void:
	var enemy := CharacterBody3D.new()
	enemy.set_script(EnemyScript)
	enemy.is_brute = brute
	enemy.target = player
	var angle := randf() * TAU
	var dist := randf_range(12.0, ARENA_HALF - 3.0)
	enemy.position = Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
	add_child(enemy)
	enemy.died.connect(_on_enemy_died)


func _on_enemy_died(points: int) -> void:
	score += points
	hud.set_score(score)


func _on_player_health_changed(current: float, maximum: float) -> void:
	hud.set_health(current, maximum)


func _on_player_died() -> void:
	game_over = true
	hud.show_game_over(score, wave)
