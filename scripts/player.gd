extends CharacterBody3D
## Oyuncu (Alden): WASD ile hareket, fareye dönme, sol tıkla 1-2-3 kombo, sağ tıkla sert vuruş,
## atılma (dash), can ve dört ilahi yetenek (Shift, C, X, Z).

signal health_changed(current: float, maximum: float)
signal died

const SkillData := preload("res://scripts/skill_data.gd")
const CharacterModel := preload("res://scripts/character_model.gd")
const GameState := preload("res://scripts/game_state.gd")

const SPEED := 7.0
const ACCEL := 40.0
const DASH_SPEED := 22.0
const DASH_TIME := 0.16
const DASH_COOLDOWN := 0.7

## Vuruş tablosu. Denge için sadece bu sayıları değiştirmek yeterli.
## windup: hazırlık (sn), active: vuruş anı, recover: toparlanma, dmg: hasar, reach: menzil (m),
## arc: vuruş açısı (derece), knock: geri itme çarpanı, lunge: öne atılma hızı, move: saldırırken hız çarpanı
const COMBO := [
	{"name": "Yatay kesik", "windup": 0.07, "active": 0.12, "recover": 0.12, "dmg": 10.0, "reach": 2.6, "arc": 120.0, "knock": 1.0, "lunge": 3.0, "move": 0.45},
	{"name": "Ters kesik", "windup": 0.07, "active": 0.12, "recover": 0.12, "dmg": 12.0, "reach": 2.6, "arc": 120.0, "knock": 1.0, "lunge": 3.0, "move": 0.45},
	{"name": "Tepeden vuruş", "windup": 0.16, "active": 0.1, "recover": 0.24, "dmg": 20.0, "reach": 3.0, "arc": 70.0, "knock": 1.6, "lunge": 7.0, "move": 0.2},
]
const HEAVY := {"name": "Sert vuruş", "windup": 0.45, "active": 0.1, "recover": 0.35, "dmg": 35.0, "reach": 3.2, "arc": 160.0, "knock": 2.2, "lunge": 4.0, "move": 0.15}
const COMBO_WINDOW := 0.45  # vuruş bitince bir sonraki adıma geçmek için süre; geçerse kombo 1'e döner
const HEAVY_COOLDOWN := 0.6

var camera: Camera3D
var max_health := 100.0
var health := 100.0
var facing := Vector3.FORWARD

var _dash_timer := 0.0
var _dash_cd := 0.0
var _dash_dir := Vector3.ZERO
var _attack: Dictionary = {}  # şu anki vuruş (boşsa saldırmıyor)
var _attack_t := 0.0  # vuruşun başından beri geçen süre
var _attack_hit_done := false
var _combo_step := 0  # sıradaki kombo adımı (0, 1, 2)
var _combo_timer := 0.0
var _queued := ""  # vuruş sürerken basılan bir sonraki saldırı ("light" / "heavy")
var _heavy_cd := 0.0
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
var _speed_light: OmniLight3D
var _model: Node3D
var _arm_r: Node3D
var _arm_l: Node3D
var _anim: Tween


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

	# 3D Alden modeli: seçilen ilahi yola göre kıyafet ve silah değişir (yüzü -Z'ye bakar)
	_model = CharacterModel.build(GameState.selected_class)
	_visual.add_child(_model)
	_arm_r = _model.get_node("ArmR")
	_arm_l = _model.get_node("ArmL")

	# Divine Speed açıkken karakterin etrafında yanan altın ışık
	_speed_light = OmniLight3D.new()
	_speed_light.light_color = Color(1.0, 0.85, 0.4)
	_speed_light.light_energy = 1.5
	_speed_light.omni_range = 2.5
	_speed_light.position.y = 1.0
	_speed_light.visible = false
	_visual.add_child(_speed_light)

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
	_heavy_cd = max(_heavy_cd - delta, 0.0)
	_combo_timer = max(_combo_timer - delta, 0.0)
	_invuln = max(_invuln - delta, 0.0)
	_update_skills(delta)

	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var move_dir := Vector3(input.x, 0, input.y)
	# İzometrik kamera: W ekranda yukarı gitsin diye girdiyi kameranın yatay açısına çevir
	if camera:
		move_dir = move_dir.rotated(Vector3.UP, camera.global_rotation.y)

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
		var move_mul: float = _attack["move"] if not _attack.is_empty() else 1.0
		var target_vel := move_dir * SPEED * move_mul * (1.0 + (_speed_bonus if speed_timer > 0.0 else 0.0))
		velocity.x = move_toward(velocity.x, target_vel.x, ACCEL * delta)
		velocity.z = move_toward(velocity.z, target_vel.z, ACCEL * delta)
	velocity.y = 0.0
	move_and_slide()
	global_position.y = 0.0

	if Input.is_action_just_pressed("attack"):
		_request_attack("light")
	if Input.is_action_just_pressed("heavy_attack"):
		_request_attack("heavy")
	_update_attack(delta)

	# Hasar sonrası yanıp sönme
	_visual.visible = not (_invuln > 0.0 and _dash_timer <= 0.0 and int(_invuln * 20) % 2 == 0)


func _update_facing(move_dir: Vector3) -> void:
	if not _attack.is_empty():
		return  # vuruş sırasında yön kilitli
	var aim: Variant = _mouse_ground_point()
	if aim != null:
		var to: Vector3 = aim - global_position
		to.y = 0
		if to.length() > 0.3:
			facing = to.normalized()
	elif move_dir.length() > 0.1:
		facing = move_dir.normalized()
	if _attack.is_empty():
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


# ---------------------------------------------------------------- Vuruşlar

func _request_attack(kind: String) -> void:
	if _dead or _dash_timer > 0.0:
		return
	if not _attack.is_empty():
		_queued = kind  # vuruş bitince sıradaki saldırı hemen başlar
		return
	_start_attack(kind)


func _start_attack(kind: String) -> void:
	if kind == "heavy":
		if _heavy_cd > 0.0:
			return
		_attack = HEAVY.duplicate()
		_attack["kind"] = "heavy"
		_combo_step = 0
	else:
		if _combo_timer <= 0.0:
			_combo_step = 0
		_attack = COMBO[_combo_step].duplicate()
		_attack["kind"] = "light"
		_attack["step"] = _combo_step
	_attack_t = 0.0
	_attack_hit_done = false
	_queued = ""
	# Fareye dön, sonra vuruş boyunca yön kilitli
	var aim: Variant = _mouse_ground_point()
	if aim != null:
		var to: Vector3 = aim - global_position
		to.y = 0
		if to.length() > 0.3:
			facing = to.normalized()
	_visual.rotation.y = atan2(-facing.x, -facing.z)
	_play_attack_anim(kind)


func _update_attack(delta: float) -> void:
	if _attack.is_empty():
		return
	_attack_t += delta
	var a := _attack
	if not _attack_hit_done and _attack_t >= a["windup"]:
		_attack_hit_done = true
		velocity += facing * a["lunge"]
		_deal_hit(a)
	if _attack_t >= a["windup"] + a["active"] + a["recover"]:
		var was_heavy: bool = a["kind"] == "heavy"
		_attack = {}
		if was_heavy:
			_heavy_cd = HEAVY_COOLDOWN
		else:
			_combo_step = (_combo_step + 1) % COMBO.size()
			_combo_timer = COMBO_WINDOW
		if _queued != "":
			_start_attack(_queued)
		else:
			_rest_pose()


func _deal_hit(a: Dictionary) -> void:
	var half_arc := deg_to_rad(a["arc"]) / 2.0
	var hit_any := false
	for enemy in get_tree().get_nodes_in_group("enemies"):
		var to: Vector3 = enemy.global_position - global_position
		to.y = 0
		if to.length() > a["reach"] + enemy.radius:
			continue
		if to.length() > 0.01 and facing.angle_to(to.normalized()) > half_arc:
			continue
		var dir := to.normalized() if to.length() > 0.01 else facing
		enemy.take_hit(a["dmg"], dir * a["knock"])
		hit_any = true
	if camera and camera.has_method("shake"):
		var strong: bool = a["kind"] == "heavy" or a.get("step", 0) == 2
		if hit_any or strong:
			camera.shake(0.35 if a["kind"] == "heavy" else (0.2 if strong else 0.1))
	if a["kind"] == "heavy":
		_ring_effect(Color(1.0, 0.85, 0.4, 0.8), a["reach"], 0.3)


## Kol ve gövde animasyonu. Kol ekleminde X+ kolu öne kaldırır, Y+ kolu sola (karakterin solu) çevirir.
func _play_attack_anim(kind: String) -> void:
	if _anim:
		_anim.kill()
	_anim = create_tween()
	var a := _attack
	var w: float = a["windup"]
	var act: float = a["active"]
	var rec: float = a["recover"]
	var step: int = a.get("step", -1)
	var tw := _anim
	match [kind, step]:
		["light", 0]:
			# 1: sağdan sola yatay kesik
			tw.tween_property(_arm_r, "rotation_degrees", Vector3(40, -85, -20), w).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_model, "rotation_degrees:y", -25.0, w)
			tw.tween_callback(_slash_arc.bind(-70.0, 70.0, 2.4, 0.0, act))
			tw.tween_property(_arm_r, "rotation_degrees", Vector3(40, 75, 10), act).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_model, "rotation_degrees:y", 25.0, act)
		["light", 1]:
			# 2: soldan sağa yükselen ters kesik
			tw.tween_property(_arm_r, "rotation_degrees", Vector3(30, 80, 20), w).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_model, "rotation_degrees:y", 30.0, w)
			tw.tween_callback(_slash_arc.bind(70.0, -70.0, 2.4, -15.0, act))
			tw.tween_property(_arm_r, "rotation_degrees", Vector3(70, -80, -25), act).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_model, "rotation_degrees:y", -30.0, act)
		["light", 2]:
			# 3: kılıcı başın üstüne kaldırıp tepeden indirme
			tw.tween_property(_arm_r, "rotation_degrees", Vector3(165, 15, 0), w).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_arm_l, "rotation_degrees", Vector3(120, -20, 0), w)
			tw.parallel().tween_property(_model, "rotation_degrees:x", 8.0, w)
			tw.tween_callback(_slash_arc.bind(-95.0, 20.0, 2.6, 90.0, act))
			tw.tween_property(_arm_r, "rotation_degrees", Vector3(15, 5, 0), act).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(_arm_l, "rotation_degrees", Vector3(20, 0, 0), act)
			tw.parallel().tween_property(_model, "rotation_degrees:x", -14.0, act)
		_:
			# Sert vuruş: uzun hazırlık (kılıç parlar, gövde geriye yaslanır), sonra yere çakma
			tw.tween_property(_arm_r, "rotation_degrees", Vector3(175, -30, 0), w).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_arm_l, "rotation_degrees", Vector3(140, 20, 0), w)
			tw.parallel().tween_property(_model, "rotation_degrees", Vector3(14, 35, 0), w)
			tw.parallel().tween_callback(func(): _speed_light.visible = true)
			tw.tween_callback(_slash_arc.bind(-80.0, 80.0, 3.2, 0.0, act))
			tw.tween_property(_arm_r, "rotation_degrees", Vector3(10, 60, 0), act).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(_arm_l, "rotation_degrees", Vector3(30, 0, 0), act)
			tw.parallel().tween_property(_model, "rotation_degrees", Vector3(-18, -35, 0), act)
			tw.tween_callback(func(): _speed_light.visible = speed_timer > 0.0)
	# Toparlanma: kombo sürerken poz yerinde kalır, sonra _rest_pose dinlenmeye döndürür
	tw.tween_interval(rec * 0.5)


func _rest_pose() -> void:
	if _anim:
		_anim.kill()
	_anim = create_tween().set_parallel(true)
	_anim.tween_property(_arm_r, "rotation_degrees", Vector3.ZERO, 0.15)
	_anim.tween_property(_arm_l, "rotation_degrees", Vector3.ZERO, 0.15)
	_anim.tween_property(_model, "rotation_degrees", Vector3.ZERO, 0.15)


## Kılıcın arkasında bıraktığı yarım ay şeklinde ışık izi.
## from/to: karakterin önüne göre açı (derece, + sol), tilt: izin eğimi (90 = dikey), time: süpürme süresi.
func _slash_arc(from_deg: float, to_deg: float, radius: float, tilt: float, time: float) -> void:
	var holder := Node3D.new()
	holder.position = Vector3(0, 0.9, 0)
	holder.rotation_degrees = Vector3(0, 0, tilt)
	_visual.add_child(holder)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 16
	var inner := radius * 0.45
	for i in n:
		var t0 := float(i) / n
		var t1 := float(i + 1) / n
		var a0 := deg_to_rad(lerp(from_deg, to_deg, t0))
		var a1 := deg_to_rad(lerp(from_deg, to_deg, t1))
		var p0 := Vector3(-sin(a0), 0, -cos(a0))
		var p1 := Vector3(-sin(a1), 0, -cos(a1))
		# Kılıcın ucuna doğru kalınlaşan iz
		var w0 := lerpf(inner, radius * 0.8, t0)
		var w1 := lerpf(inner, radius * 0.8, t1)
		st.add_vertex(p0 * w0)
		st.add_vertex(p0 * radius)
		st.add_vertex(p1 * radius)
		st.add_vertex(p0 * w0)
		st.add_vertex(p1 * radius)
		st.add_vertex(p1 * w1)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := _glow_material(Color(1.0, 0.9, 0.55, 0.6))
	mi.material_override = mat
	holder.add_child(mi)
	holder.scale = Vector3(0.6, 1, 0.6)
	var tw := holder.create_tween()
	tw.tween_property(holder, "scale", Vector3.ONE, time).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.15)
	tw.tween_callback(holder.queue_free)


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
		_speed_light.visible = speed_timer > 0.0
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
			_speed_light.visible = true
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
