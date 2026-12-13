extends Node3D
## Dünya önizlemesi: oyuncu olmadan köyü ve çevresini izometrik ortografik kamerayla gösterir.
## Fareyle sürükle: kaydır, tekerlek: yakınlaş. O / N / B tuşları dünyadakiyle aynı.
## Komut satırı: -- --shot <klasör> ile ekran görüntülerini alıp kapanır.

const WorldScript := preload("res://scripts/world/world.gd")
const CharacterModel := preload("res://scripts/character_model.gd")

var world: Node3D
var cam: Camera3D
var target := Vector3.ZERO


func _ready() -> void:
	world = Node3D.new()
	world.set_script(WorldScript)
	world.load_radius = 2
	world.show_ui = false
	add_child(world)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 62.0
	cam.far = 400.0
	add_child(cam)
	_place()
	# Ölçek için Alden'i Ocak'ın yanına koy
	var alden := CharacterModel.build("alden")
	alden.position = Vector3(1.8, 0, 3.4)
	alden.rotation_degrees.y = 200
	add_child(alden)

	var args := OS.get_cmdline_user_args()
	var i := args.find("--shot")
	if i >= 0 and i + 1 < args.size():
		_shoot(args[i + 1])


func _place() -> void:
	var yaw := deg_to_rad(45.0)
	var pitch := deg_to_rad(35.26)
	cam.position = target + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * 120.0
	cam.look_at(target, Vector3.UP)
	world.focus = target


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		var right := cam.global_transform.basis.x
		var fwd := Vector3(-right.z, 0, right.x)
		target -= (right * e.relative.x - fwd * e.relative.y) * cam.size / 700.0
		_place()
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam.size = maxf(cam.size * 0.9, 8.0)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam.size = minf(cam.size * 1.1, 200.0)


func _shot(dir: String, file: String, level: int, hour: float, size: float, at: Vector3, signs := false) -> void:
	if world.hearth_level != level:
		world.set_hearth_level(level)
	world.day_night.paused = true
	world.day_night.set_hour(hour)
	target = at
	cam.size = size
	_place()
	world.update_streaming(true)
	var v: Node3D = world.get_village()
	if v:
		v.show_all_signs = signs
	for f in 8:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(file))
	print("shot ", file)


func _shoot(dir: String) -> void:
	await _shot(dir, "koy_sv1_gunduz.png", 1, 10.5, 62.0, Vector3.ZERO, true)
	await _shot(dir, "koy_sv1_gece.png", 1, 22.0, 62.0, Vector3.ZERO)
	await _shot(dir, "koy_sv1_yakin.png", 1, 16.0, 22.0, Vector3(0, 0, 3), true)
	await _shot(dir, "koy_sv3_gunduz.png", 3, 10.5, 62.0, Vector3.ZERO, true)
	await _shot(dir, "koy_sv4_aksam.png", 4, 17.6, 62.0, Vector3.ZERO)
	await _shot(dir, "koy_sv5_gunduz.png", 5, 10.5, 62.0, Vector3.ZERO, true)
	await _shot(dir, "koy_sv6_gece.png", 6, 22.0, 62.0, Vector3.ZERO)
	await _shot(dir, "dunya_kuzey_yolu.png", 1, 13.0, 90.0, Vector3(0, 0, -60))
	await _shot(dir, "dunya_genel_sv1.png", 1, 12.0, 190.0, Vector3(0, 0, 0))
	get_tree().quit()
