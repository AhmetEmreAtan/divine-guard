extends CharacterBody3D
## Oyuncu (Alden, Kutsal Savaşçı): WASD ile hareket, fareye dönme, kılıç savurma,
## atılma (dash), can ve dört ilahi yetenek (Shift, C, X, Z).

signal health_changed(current: float, maximum: float)
signal died

const SkillData := preload("res://scripts/skill_data.gd")

const SPEED := 7.0
const ACCEL := 40.0
const DASH_SPEED := 22.0
const DASH_TIME := 0.16
const DASH_COOLDOWN := 0.7
const ATTACK_COOLDOWN := 0.32
const ATTACK_RANGE := 2.6
const ATTACK_ARC_DEG := 120.0
const ATTACK_DAMAGE := 10.0

var camera: Camera3D
var max_health := 100.0
var health := 100.0
var facing := Vector3.FORWARD

var _dash_timer := 0.0
var _dash_cd := 0.0
var _dash_dir := Vector3.ZERO
var _attack_cd := 0.0
var _invuln := 0.0
var _dead := false

# Yetenekler
var skill_levels := {}
var skill_cooldowns := {}
var speed_timer := 0.0
var aura_timer := 0.0
var _speed_bonus := 0.0
var _aura_reduction := 0.0
var _aura_mesh: MeshInstance3D

var _visual: Node3D
var _body_mat: StandardMaterial3D
var _sword_pivot: Node3D


func _ready() -> void:
	add_to_group("player")
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = 2
	collision_mask = 1 | 4

	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.45
	capsule.height = 1.6
	shape.shape = capsule
	shape.position.y = 0.8
	add_child(shape)

	_visual = Node3D.new()
	add_child(_visual)

	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = Color(0.25, 0.6, 1.0)
	var body := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.45
	cm.height = 1.6
	body.mesh = cm
	body.position.y = 0.8
	body.material_override = _body_mat
	_visual.add_child(body)

	# Yön göstergesi: önde küçük "vizör"
	var visor := MeshInstance3D.new()
	var vm := BoxMesh.new()
	vm.size = Vector3(0.5, 0.15, 0.2)
	visor.mesh = vm
	visor.position = Vector3(0, 1.25, -0.4)
	var visor_mat := StandardMaterial3D.new()
	visor_mat.albedo_color = Color(1, 0.85, 0.4)
	visor_mat.emission_enabled = true
	visor_mat.emission = Color(1, 0.8, 0.3)
	visor.material_override = visor_mat
	_visual.add_child(visor)

	# Kılıç
	_sword_pivot = Node3D.new()
	_sword_pivot.position.y = 0.9
	_visual.add_child(_sword_pivot)
	var blade := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.12, 0.06, 1.5)
	blade.mesh = bm
	blade.position = Vector3(0.0, 0.0, -1.05)
	var blade_mat := StandardMaterial3D.new()
	blade_mat.albedo_color = Color(0.85, 0.9, 1.0)
	blade_mat.metallic = 0.8
	blade_mat.roughness = 0.25
	blade.material_override = blade_mat
	_sword_pivot.add_child(blade)
	_sword_pivot.rotation_degrees.y = 60.0
	_sword_pivot.visible = false

	# Guardian Aura görseli: karakteri saran yarı saydam altın küre
	_aura_mesh = MeshInstance3D.new()
	var am := SphereMesh.new()
	am.radius = 1.3
	am.height = 2.2
	_aura_mesh.mesh = am
	_aura_mesh.position.y = 0.9
	_aura_mesh.material_override = _glow_material(Color(1.0, 0.85, 0.3, 0.28))
	_aura_mesh.visible = false
	add_child(_aura_mesh)

	for id in SkillData.ORDER:
		skill_levels[id] = 1
		skill_cooldowns[id] = 0.0


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_dash_cd = max(_dash_cd - delta, 0.0)
	_attack_cd = max(_attack_cd - delta, 0.0)
	_invuln = max(_invuln - delta, 0.0)
	_update_skills(delta)

	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var move_dir := Vector3(input.x, 0, input.y)

	_update_facing(move_dir)

	if Input.is_action_just_pressed("dash") and _dash_cd <= 0.0:
		_dash_dir = move_dir.normalized() if move_dir.length() > 0.1 else facing
		_dash_timer = DASH_TIME
		_dash_cd = DASH_COOLDOWN
		_invuln = max(_invuln, DASH_TIME + 0.05)

	if _dash_timer > 0.0:
		_dash_timer -= delta
		velocity = _dash_dir * DASH_SPEED
	else:
		var target_vel := move_dir * SPEED * (1.0 + (_speed_bonus if speed_timer > 0.0 else 0.0))
		velocity.x = move_toward(velocity.x, target_vel.x, ACCEL * delta)
		velocity.z = move_toward(velocity.z, target_vel.z, ACCEL * delta)
	velocity.y = 0.0
	move_and_slide()
	global_position.y = 0.0

	if Input.is_action_just_pressed("attack") and _attack_cd <= 0.0:
		_attack()

	# Hasar sonrası yanıp sönme
	_visual.visible = not (_invuln > 0.0 and _dash_timer <= 0.0 and int(_invuln * 20) % 2 == 0)


func _update_facing(move_dir: Vector3) -> void:
	var aim: Variant = _mouse_ground_point()
	if aim != null:
		var to: Vector3 = aim - global_position
		to.y = 0
		if to.length() > 0.3:
			facing = to.normalized()
	elif move_dir.length() > 0.1:
		facing = move_dir.normalized()
	_visual.rotation.y = atan2(-facing.x, -facing.z)


func _mouse_ground_point() -> Variant:
	if camera == null:
		return null
	var mp := get_viewport().get_mouse_position()
	var from := camera.project_ray_origin(mp)
	var dir := camera.project_ray_normal(mp)
	if abs(dir.y) < 0.0001:
		return null
	var t := -from.y / dir.y
	if t < 0:
		return null
	return from + dir * t


func _attack() -> void:
	_attack_cd = ATTACK_COOLDOWN
	_swing_visual()
	var half_arc := deg_to_rad(ATTACK_ARC_DEG) / 2.0
	var hit_any := false
	for enemy in get_tree().get_nodes_in_group("enemies"):
		var to: Vector3 = enemy.global_position - global_position
		to.y = 0
		if to.length() > ATTACK_RANGE + enemy.radius:
			continue
		if to.length() > 0.01 and facing.angle_to(to.normalized()) > half_arc:
			continue
		enemy.take_hit(ATTACK_DAMAGE, to.normalized())
		hit_any = true
	if hit_any and camera and camera.has_method("shake"):
		camera.shake(0.12)


func _swing_visual() -> void:
	_sword_pivot.visible = true
	_sword_pivot.rotation_degrees.y = 65.0
	var tw := create_tween()
	tw.tween_property(_sword_pivot, "rotation_degrees:y", -65.0, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.06)
	tw.tween_callback(func(): _sword_pivot.visible = false)


func take_damage(amount: float, from_dir: Vector3) -> void:
	if _dead or _invuln > 0.0:
		return
	if aura_timer > 0.0:
		amount *= 1.0 - _aura_reduction
	health = max(health - amount, 0.0)
	_invuln = 0.8
	velocity += from_dir * 8.0
	health_changed.emit(health, max_health)
	if camera and camera.has_method("shake"):
		camera.shake(0.3)
	if health <= 0.0:
		_dead = true
		_body_mat.albedo_color = Color(0.3, 0.3, 0.35)
		_visual.visible = true
		var tw := create_tween()
		tw.tween_property(_visual, "rotation_degrees:x", -90.0, 0.4)
		died.emit()


# ---------------------------------------------------------------- Yetenekler

func skill_stats(id: String) -> Dictionary:
	return SkillData.SKILLS[id]["levels"][skill_levels[id] - 1]


func _update_skills(delta: float) -> void:
	for id in SkillData.ORDER:
		skill_cooldowns[id] = max(skill_cooldowns[id] - delta, 0.0)
		if Input.is_action_just_pressed(SkillData.SKILLS[id]["action"]) and skill_cooldowns[id] <= 0.0:
			_cast(id)
	# Test kolaylığı: L tüm yetenekleri bir seviye yükseltir (5'ten sonra 1'e döner).
	if Input.is_action_just_pressed("skill_level_up"):
		for id in SkillData.ORDER:
			skill_levels[id] = skill_levels[id] % SkillData.MAX_LEVEL + 1

	if speed_timer > 0.0:
		speed_timer = max(speed_timer - delta, 0.0)
		_body_mat.emission = Color(1.0, 0.85, 0.4) * 0.6 if speed_timer > 0.0 else Color.BLACK
	if aura_timer > 0.0:
		aura_timer = max(aura_timer - delta, 0.0)
		_aura_mesh.visible = aura_timer > 0.0
		_aura_mesh.rotation.y += delta


func _cast(id: String) -> void:
	var st := skill_stats(id)
	skill_cooldowns[id] = st["cooldown"]
	match id:
		"divine_speed":
			_speed_bonus = st["bonus"]
			speed_timer = st["duration"]
			_body_mat.emission_enabled = true
			_ring_effect(Color(1.0, 0.9, 0.5, 0.7), 1.8, 0.35)
		"divine_heal":
			health = min(health + st["heal"], max_health)
			health_changed.emit(health, max_health)
			_ring_effect(Color(0.4, 1.0, 0.5, 0.7), 1.5, 0.5, true)
		"light_burst":
			_light_burst(st["damage"], st["radius"])
		"guardian_aura":
			_aura_reduction = st["reduction"]
			aura_timer = st["duration"]
			_aura_mesh.visible = true
			_ring_effect(Color(1.0, 0.8, 0.3, 0.6), st["radius"], 0.4)
			for enemy in get_tree().get_nodes_in_group("enemies"):
				var to: Vector3 = global_position - enemy.global_position
				to.y = 0
				if to.length() <= st["radius"] and enemy.has_method("pull_toward"):
					enemy.pull_toward(global_position)


func _light_burst(damage: float, radius: float) -> void:
	_ring_effect(Color(0.75, 0.9, 1.0, 0.8), radius, 0.3)
	var flash := OmniLight3D.new()
	flash.light_color = Color(0.8, 0.9, 1.0)
	flash.light_energy = 6.0
	flash.omni_range = radius * 2.0
	flash.position.y = 2.0
	add_child(flash)
	var ftw := flash.create_tween()
	ftw.tween_property(flash, "light_energy", 0.0, 0.3)
	ftw.tween_callback(flash.queue_free)
	var hit_any := false
	for enemy in get_tree().get_nodes_in_group("enemies"):
		var to: Vector3 = enemy.global_position - global_position
		to.y = 0
		if to.length() > radius + enemy.radius:
			continue
		_bolt_effect(enemy.global_position)
		enemy.take_hit(damage, to.normalized() if to.length() > 0.01 else facing)
		hit_any = true
	if camera and camera.has_method("shake"):
		camera.shake(0.35 if hit_any else 0.15)


# ---------------------------------------------------------------- Efektler

func _glow_material(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Yerde genişleyip kaybolan halka. rise = true ise yukarı doğru yükselir (iyileşme).
func _ring_effect(c: Color, radius: float, time: float, rise := false) -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.85
	tm.outer_radius = 1.0
	ring.mesh = tm
	var mat := _glow_material(c)
	ring.material_override = mat
	get_parent().add_child(ring)
	ring.global_position = global_position + Vector3(0, 0.1, 0)
	ring.scale = Vector3.ONE * 0.3
	var tw := ring.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(radius, 1.0, radius), time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(mat, "albedo_color:a", 0.0, time).set_ease(Tween.EASE_IN)
	if rise:
		tw.tween_property(ring, "global_position:y", 1.8, time)
	tw.chain().tween_callback(ring.queue_free)


## Düşmanın üstüne inen yıldırım.
func _bolt_effect(pos: Vector3) -> void:
	var bolt := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.18, 7.0, 0.18)
	bolt.mesh = bm
	var mat := _glow_material(Color(0.85, 0.95, 1.0, 0.95))
	bolt.material_override = mat
	get_parent().add_child(bolt)
	bolt.global_position = pos + Vector3(0, 3.5, 0)
	var tw := bolt.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.3)
	tw.tween_callback(bolt.queue_free)
