extends Node3D
## Düşman önizleme sahnesi: Kül Ovası düşmanlarını oyundaki izometrik açıyla yan yana gösterir.
## Üstlerinde Arkham tarzı uyarılar (beyaz, kırmızı, sarı), rahibin kalkanı ve bir kemik yığını.
## Komut satırı: -- --shot <klasör> ile ekran görüntüsü alıp kapanır; -- --forest ile Fısıltılı Orman ruhları.

const EnemyScript := preload("res://scripts/enemy.gd")
const SwampEnemy := preload("res://scripts/swamp_enemy.gd")
const SWAMP := ["leech", "drowned", "bloater", "harpooner", "lantern", "spitter", "rust_knight", "sunken_king", "bell_warden"]
const ASH := ["skeleton", "archer", "rat", "hound", "priest", "brute", "boss"]
const FOREST := ["whisper", "raven", "ghost_hunter", "mourner", "rootdead", "silent_warden", "weeping_mother"]
const BOSSES := ["boss", "archpriest", "weeping_mother", "silent_warden", "sunken_king", "bell_warden"]
var KINDS: Array = ASH

var _cam: Camera3D
var _enemies := {}


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("3b3633")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.9, 0.85, 0.8)
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_energy = 0.8
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.34, 0.32, 0.29)
	ground.material_override = gm
	add_child(ground)

	if OS.get_cmdline_user_args().has("--forest"):
		KINDS = FOREST
		gm.albedo_color = Color(0.2, 0.25, 0.21)
	if OS.get_cmdline_user_args().has("--swamp"):
		KINDS = SWAMP
		gm.albedo_color = Color(0.23, 0.22, 0.15)
	var spacing := [0.0, 2.0, 1.7, 1.7, 2.0, 2.0, 2.6] if KINDS != SWAMP else [0.0, 1.4, 1.8, 1.7, 1.6, 1.7, 1.8, 2.6, 3.0]
	var x := -6.0
	for i in KINDS.size():
		x += spacing[i]
		var e := CharacterBody3D.new()
		e.set_script(SwampEnemy if KINDS[i] in SwampEnemy.KINDS else EnemyScript)
		e.kind = KINDS[i]
		if KINDS[i] == "drowned":
			e.emerge = false
		e.is_brute = KINDS[i] == "brute"
		e.is_boss = KINDS[i] in BOSSES
		e.position = Vector3(1, 0, -1).normalized() * x
		add_child(e)
		e._visual.rotation.y = deg_to_rad(215)
		_enemies[KINDS[i]] = e
		if e.cloaked:
			e._set_cloak(false, true)

	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = 9.0
	add_child(_cam)
	_place_camera(Vector3(0, 1.0, 0))

	var args := OS.get_cmdline_user_args()
	var idx := args.find("--shot")
	if idx >= 0 and idx + 1 < args.size():
		_shoot(args[idx + 1])


func _place_camera(target: Vector3) -> void:
	var dir := Vector3(1, 0, 1).normalized()
	_cam.position = target + (dir * cos(deg_to_rad(35.26)) + Vector3.UP * sin(deg_to_rad(35.26))) * 30.0
	_cam.look_at(target, Vector3.UP)


func _warnings() -> void:
	# Oyundaki durumları taklit et: saldırıya hazırlanan düşmanlar
	_enemies["skeleton"]._show_warning(EnemyScript.Warn.WHITE)
	_enemies["archer"]._show_warning(EnemyScript.Warn.YELLOW)
	_enemies["archer"]._update_aim(Vector3(1, 0, 1).normalized(), 0.8)
	_enemies["hound"]._show_warning(EnemyScript.Warn.RED)
	_enemies["hound"]._update_aim(Vector3(1, 0, 1).normalized(), 0.8)
	_enemies["brute"]._show_warning(EnemyScript.Warn.RED)
	_enemies["brute"].give_shield(30.0)
	_enemies["boss"]._show_warning(EnemyScript.Warn.RED)
	_enemies["priest"]._show_warning(EnemyScript.Warn.YELLOW)
	_enemies["skeleton"]._leave_corpse()
	var corpse: Node3D = get_tree().get_nodes_in_group("corpses")[0]
	corpse.global_position = _enemies["skeleton"].global_position + Vector3(1.2, 0, 1.2)


func _shoot(dir: String) -> void:
	for f in 4:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join("dusmanlar.png"))
	if KINDS == SWAMP:
		for k in SWAMP:
			_enemies[k]._visual.rotation.y = deg_to_rad(200)
			_cam.size = 3.8 if k in BOSSES else (1.4 if k == "leech" else 2.6)
			_place_camera(_enemies[k].position + Vector3(0, 1.6 if k in BOSSES else (0.2 if k == "leech" else 0.9), 0))
			for f in 4:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(dir.path_join("bataklik_%s.png" % k))
		get_tree().quit()
		return
	if KINDS == FOREST:
		for k in ["whisper", "ghost_hunter", "mourner", "rootdead", "weeping_mother", "silent_warden"]:
			_enemies[k]._visual.rotation.y = deg_to_rad(200)
			_cam.size = 3.6 if k in BOSSES else 2.6
			_place_camera(_enemies[k].position + Vector3(0, 1.5 if k in BOSSES else 0.9, 0))
			for f in 4:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(dir.path_join("orman_%s.png" % k))
		get_tree().quit()
		return
	_warnings()
	for f in 8:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join("uyarilar.png"))
	for k in ["hound", "priest", "rat"]:
		_enemies[k]._visual.rotation.y = deg_to_rad(135)
		_enemies[k]._hide_warning()
		_cam.size = 2.4
		_place_camera(_enemies[k].position + Vector3(0, 0.9, 0))
		for f in 4:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join("yakin_%s.png" % k))
	get_tree().quit()
