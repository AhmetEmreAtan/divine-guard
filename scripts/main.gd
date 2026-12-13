extends Node3D
## Sahneyi tamamen koddan kurar: ışık, zemin, engeller, oyuncu, kamera, arayüz ve düşman dalgaları.

const PlayerScript := preload("res://scripts/player.gd")
const EnemyScript := preload("res://scripts/enemy.gd")
const CameraScript := preload("res://scripts/top_down_camera.gd")
const HudScript := preload("res://scripts/hud.gd")
const WorldScript := preload("res://scripts/world/world.gd")
const AttackData := preload("res://scripts/attack_data.gd")

## Köyün içi güvenli; dalgalar oyuncu köyden çıkınca başlar ve oyuncunun çevresinde doğar.
const SPAWN_MIN := 12.0
const SPAWN_MAX := 18.0

var player: CharacterBody3D
var camera: Camera3D
var world: Node3D
var hud: CanvasLayer
var wave := 0
var score := 0
var game_over := false
var _next_wave_timer := 0.0


func _ready() -> void:
	randomize()
	_setup_input()
	# Açık dünya: ışık, gün/gece, parça akışı ve ilk köy (scripts/world/)
	world = Node3D.new()
	world.set_script(WorldScript)
	add_child(world)

	player = CharacterBody3D.new()
	player.set_script(PlayerScript)
	player.name = "Player"
	add_child(player)
	player.global_position = world.spawn_point()
	world.set_tracked(player)
	player.health_changed.connect(_on_player_health_changed)
	player.died.connect(_on_player_died)
	player.xp_changed.connect(func(x, n, l): hud.set_xp(x, n, l))
	player.leveled_up.connect(func(l, unlocked): hud.show_level_up(l, unlocked))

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
	hud.set_xp(player.xp, AttackData.xp_needed(player.level), player.level)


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
		"skill_panel": [KEY_T],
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


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("menu"):
		get_tree().change_scene_to_file("res://menu.tscn")
		return
	if game_over:
		if Input.is_action_just_pressed("restart"):
			get_tree().reload_current_scene()
		return
	if world.is_safe(player.global_position):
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
	var dist := randf_range(SPAWN_MIN, SPAWN_MAX)
	var pos := player.global_position + Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
	# Ocak'ın ışığının içinde doğmasınlar: köy sınırının dışına it
	var flat := Vector2(pos.x, pos.z)
	if flat.length() < 32.0:
		flat = flat.normalized() * 32.0 if flat.length() > 0.1 else Vector2(0, -32)
		pos = Vector3(flat.x, 0.0, flat.y)
	enemy.position = pos
	add_child(enemy)
	enemy.died.connect(_on_enemy_died)


func _on_enemy_died(points: int, _pos: Vector3, _brute: bool) -> void:
	score += points
	hud.set_score(score)
	player.add_xp(points)


func _on_player_health_changed(current: float, maximum: float) -> void:
	hud.set_health(current, maximum)


func _on_player_died() -> void:
	game_over = true
	hud.show_game_over(score, wave)
