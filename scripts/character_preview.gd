extends Node3D
## Karakter önizleme sahnesi: Alden'in beş görünümünü izometrik ortografik kamerayla gösterir.
## Fareyle sürükle: karakterleri döndür. Komut satırı: -- --shot <klasör> ile ekran görüntüsü alıp kapanır.

const CharacterModel := preload("res://scripts/character_model.gd")
const IDS := ["alden", "kutsal_savasci", "isik_buyucusu", "isik_okcusu", "ilahi_yargic"]

var _models: Array[Node3D] = []
var _cam: Camera3D
var _yaw := 215.0


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("f4d3b5")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.95, 0.85, 0.8)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_color = Color(1.0, 0.96, 0.9)
	sun.light_energy = 0.75
	sun.shadow_enabled = true
	add_child(sun)

	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("7d8a5a")
	ground.material_override = gm
	add_child(ground)

	for i in IDS.size():
		var m := CharacterModel.build(IDS[i])
		m.position = Vector3(1, 0, -1).normalized() * (i - 2) * 1.6
		add_child(m)
		_models.append(m)

	# İzometrik ortografik kamera (oyundaki açı)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = 5.2
	add_child(_cam)
	_place_camera(Vector3(0, 0.9, 0))
	_apply_yaw()

	var args := OS.get_cmdline_user_args()
	var idx := args.find("--shot")
	if idx >= 0 and idx + 1 < args.size():
		_shoot(args[idx + 1])


func _place_camera(target: Vector3) -> void:
	# Klasik izometri: 45° yatay, ~35° aşağı bakış
	var dir := Vector3(1, 0, 1).normalized().rotated(Vector3.UP, 0.0)
	var pos := target + Vector3(0, 0, 0) + (dir * cos(deg_to_rad(35.26)) + Vector3.UP * sin(deg_to_rad(35.26))) * 20.0
	_cam.position = pos
	_cam.look_at(target, Vector3.UP)


func _apply_yaw() -> void:
	for m in _models:
		m.rotation_degrees.y = _yaw


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_yaw += event.relative.x * 0.5
		_apply_yaw()


func _shoot(dir: String) -> void:
	var shots := [
		["lineup_front.png", 215.0, 5.2, Vector3(0, 0.9, 0)],
		["lineup_back.png", 35.0, 5.2, Vector3(0, 0.9, 0)],
		["game_scale.png", 200.0, 16.0, Vector3(0, 0.9, 0)],
	]
	for s in shots:
		_yaw = s[1]
		_apply_yaw()
		_cam.size = s[2]
		_place_camera(s[3])
		for f in 6:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join(s[0]))
	# Yakın çekimler: her sınıf tek tek, önden-yandan
	for i in IDS.size():
		_yaw = 215.0
		_apply_yaw()
		_cam.size = 2.6
		_place_camera(_models[i].position + Vector3(0, 1.0, 0))
		for f in 4:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join("close_%s.png" % IDS[i]))
	get_tree().quit()
