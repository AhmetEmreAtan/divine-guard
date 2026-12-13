extends CharacterBody3D
## Düşman: oyuncuyu kovalar, yaklaşınca uyarı rengiyle hazırlanır ve vurur.
## "is_brute" iri, yavaş, dayanıklı ve daha sert vuran bir türdür.
## "is_boss" Mezar Bekçisi: Kül Ovası'nın komutanı. Yere vurma (kırmızı daire uyarısı) yapar,
## canı yarıya ve çeyreğe inince iskelet çağırır, ölünce Şafak Kristali parçası düşürür.

signal died(points: int, pos: Vector3, brute: bool)
signal summon(pos: Vector3, count: int)

const FX := preload("res://scripts/fx.gd")
const EnemyModel := preload("res://scripts/enemy_model.gd")
const EnemyArrow := preload("res://scripts/enemy_arrow.gd")

enum State { CHASE, WINDUP, RECOVER, STAGGER, DEAD, SLAM }

var target: Node3D
## skeleton (iskelet savaşçı), archer (iskelet okçu), rat (kül faresi), brute (kül devi), boss
var kind := "skeleton"
var is_brute := false
var radius := 0.5

var speed := 3.6
var max_hp := 30.0
var hp := 30.0
var damage := 6.0
var attack_range := 1.5
var windup_time := 0.45
var points := 10
var is_boss := false
var _shot_cd := 1.5
var _strafe := 1.0
var boss_name := "Mezar Bekçisi"
var _slam_cd := 4.0
var _slam_disc: MeshInstance3D
var _slam_mat: StandardMaterial3D
var _summons_left := [0.5, 0.25]
const SLAM_RADIUS := 4.2
const SLAM_WINDUP := 1.0

# Yargı Mührü: işaretli düşman fazla hasar alır
var mark_timer := 0.0
var mark_amp := 0.0
var _mark_mesh: MeshInstance3D

var _state := State.CHASE
var _timer := 0.0
var _knock := Vector3.ZERO
var _mat: StandardMaterial3D
var _base_color := Color(0.85, 0.3, 0.3)
var _visual: Node3D
var _hp_bar: MeshInstance3D


func _ready() -> void:
	add_to_group("enemies")
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	if is_brute:
		kind = "brute"
	if is_boss:
		kind = "boss"
	_base_color = Color(0.86, 0.83, 0.74)  # kemik
	if kind == "archer":
		speed = randf_range(3.0, 3.6)
		max_hp = 22.0
		damage = 8.0
		attack_range = 11.0
		windup_time = 0.7
		points = 12
	elif kind == "rat":
		radius = 0.32
		speed = randf_range(5.2, 6.0)
		max_hp = 12.0
		damage = 3.0
		attack_range = 1.0
		windup_time = 0.3
		points = 4
		_base_color = Color(0.55, 0.5, 0.48)
	elif is_brute:
		radius = 0.85
		speed = 2.4
		max_hp = 80.0
		damage = 12.0
		attack_range = 2.1
		windup_time = 0.7
		points = 30
	elif is_boss:
		radius = 1.3
		speed = 2.7
		max_hp = 650.0
		damage = 16.0
		attack_range = 2.9
		windup_time = 0.75
		points = 200
	elif kind == "skeleton":
		speed = randf_range(3.2, 4.2)
	hp = max_hp

	var h := radius * 2.6
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = h
	shape.shape = cyl
	shape.position.y = h / 2.0
	add_child(shape)

	_visual = Node3D.new()
	add_child(_visual)
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = _base_color
	_mat.emission_enabled = true
	_mat.emission = Color.BLACK
	var h_model := 1.6 * (radius / 0.5) if kind != "rat" else 0.9
	if kind == "boss":
		h_model = 3.4
	elif kind == "brute":
		h_model = 2.3
	_visual.add_child(EnemyModel.build(kind, h_model, _mat))

	# Can barı (kameraya dönük)
	_hp_bar = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(radius * 2.0, 0.12)
	_hp_bar.mesh = qm
	var bar_mat := StandardMaterial3D.new()
	bar_mat.albedo_color = Color(0.3, 1.0, 0.4)
	bar_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bar_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_bar.material_override = bar_mat
	_hp_bar.position.y = maxf(h, h_model) + 0.3
	_hp_bar.visible = false
	add_child(_hp_bar)

	if is_boss:
		# Yere vurma uyarısı (kırmızı daire)
		_slam_disc = MeshInstance3D.new()
		var cm2 := CylinderMesh.new()
		cm2.top_radius = SLAM_RADIUS
		cm2.bottom_radius = SLAM_RADIUS
		cm2.height = 0.02
		cm2.radial_segments = 28
		cm2.rings = 1
		_slam_disc.mesh = cm2
		_slam_mat = FX.glow_material(Color(1.0, 0.15, 0.1, 0.0))
		_slam_disc.material_override = _slam_mat
		_slam_disc.position.y = 0.06
		_slam_disc.visible = false
		add_child(_slam_disc)
		_hp_bar.visible = false  # boss can barı ekranın üstünde (HUD)

	# Yargı Mührü simgesi: başın üstünde dönen mor halka
	_mark_mesh = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius * 0.6
	tm.outer_radius = radius * 0.8
	tm.rings = 16
	tm.ring_segments = 4
	_mark_mesh.mesh = tm
	_mark_mesh.material_override = FX.glow_material(Color(0.85, 0.6, 1.0, 0.85))
	_mark_mesh.position.y = h + 0.7
	_mark_mesh.visible = false
	add_child(_mark_mesh)


func _physics_process(delta: float) -> void:
	if _state == State.DEAD:
		return
	if mark_timer > 0.0:
		mark_timer -= delta
		_mark_mesh.rotation.y += delta * 3.0
		_mark_mesh.visible = mark_timer > 0.0
	if not is_instance_valid(target):
		return
	var to: Vector3 = target.global_position - global_position
	to.y = 0
	var dist := to.length()
	var dir := to.normalized() if dist > 0.01 else Vector3.FORWARD

	var move := Vector3.ZERO
	if is_boss:
		_slam_cd -= delta
	match _state:
		State.CHASE:
			_visual.rotation.y = atan2(-dir.x, -dir.z)
			if is_boss and _slam_cd <= 0.0 and dist < 7.0:
				_state = State.SLAM
				_timer = SLAM_WINDUP
				_slam_disc.visible = true
			elif kind == "archer":
				# Mesafeyi korur: çok yakınsa geri çekilir, uzaksa yaklaşır, arada yan yana kayıp ok atar
				_shot_cd -= delta
				if dist > 10.0:
					move = dir * speed
				elif dist < 5.5:
					move = -dir * speed * 0.85
				else:
					move = dir.cross(Vector3.UP) * _strafe * speed * 0.4
					if _shot_cd <= 0.0:
						_state = State.WINDUP
						_timer = windup_time
			elif dist <= attack_range:
				_state = State.WINDUP
				_timer = windup_time
			else:
				move = dir * speed
		State.WINDUP:
			_timer -= delta
			var k := 1.0 - _timer / windup_time
			_mat.emission = Color(1.0, 0.6, 0.1) * k * 1.5
			_visual.scale = Vector3.ONE * (1.0 + 0.12 * k)
			if _timer <= 0.0:
				_strike(dist, dir)
		State.SLAM:
			_timer -= delta
			var k := 1.0 - _timer / SLAM_WINDUP
			_slam_mat.albedo_color.a = 0.15 + 0.35 * k
			_visual.scale = Vector3(1.0 + 0.1 * k, 1.0 + 0.25 * k, 1.0 + 0.1 * k)
			if _timer <= 0.0:
				_slam(dist, dir)
		State.RECOVER, State.STAGGER:
			_timer -= delta
			if _timer <= 0.0:
				_state = State.CHASE
				_mat.emission = Color.BLACK

	_knock = _knock.move_toward(Vector3.ZERO, 30.0 * delta)
	velocity = move + _knock
	velocity.y = 0
	move_and_slide()
	global_position.y = 0.0


func _strike(dist: float, dir: Vector3) -> void:
	_visual.scale = Vector3.ONE
	_mat.emission = Color.BLACK
	if kind == "archer":
		var a := Node3D.new()
		a.set_script(EnemyArrow)
		a.dir = dir
		a.damage = damage
		a.target = target
		a.position = global_position + dir * 0.6 + Vector3(0, 1.0, 0)
		get_parent().add_child(a)
		_shot_cd = randf_range(1.8, 2.6)
		_strafe = -_strafe if randf() < 0.4 else _strafe
		_state = State.RECOVER
		_timer = 0.3
		return
	# Hamle: biraz ileri atıl
	_knock = dir * (6.0 if not is_brute else 4.0)
	if dist <= attack_range + 0.4 and target.has_method("take_damage"):
		target.take_damage(damage, dir)
	_state = State.RECOVER
	_timer = 1.0 if not is_brute else 1.2


func _slam(dist: float, dir: Vector3) -> void:
	_visual.scale = Vector3.ONE
	_slam_disc.visible = false
	_slam_cd = randf_range(5.0, 7.0)
	FX.ring(get_parent(), global_position, Color(1.0, 0.5, 0.3, 0.8), SLAM_RADIUS, 0.35)
	FX.blast(get_parent(), global_position + Vector3(0, 0.3, 0), Color(0.9, 0.75, 0.6, 0.4), SLAM_RADIUS * 0.8)
	if dist <= SLAM_RADIUS and target.has_method("take_damage"):
		target.take_damage(damage * 1.6, dir)
	if target.get("camera") and target.camera.has_method("shake"):
		target.camera.shake(0.45)
	_state = State.RECOVER
	_timer = 1.1


func take_hit(amount: float, from_dir: Vector3, crit := false) -> void:
	if _state == State.DEAD:
		return
	if mark_timer > 0.0:
		amount *= 1.0 + mark_amp
	hp -= amount
	FX.damage_number(get_parent(), global_position, amount, crit, Color(1, 0.75, 1.0) if mark_timer > 0.0 else Color.WHITE)
	_knock = from_dir * (1.2 if is_boss else (9.0 if not is_brute else 4.0))
	_hp_bar.visible = not is_boss
	_hp_bar.scale.x = max(hp / max_hp, 0.0)
	_flash()
	if hp <= 0.0:
		_die()
		return
	if is_boss and not _summons_left.is_empty() and hp_ratio() <= _summons_left[0]:
		_summons_left.pop_front()
		summon.emit(global_position, 3)
	# Sıradan düşmanlar vurulunca saldırısı bozulur, iri olanlar ve boss bozulmaz.
	if not is_brute and not is_boss:
		_state = State.STAGGER
		_timer = 0.25
		_visual.scale = Vector3.ONE


func hp_ratio() -> float:
	return clampf(hp / max_hp, 0.0, 1.0)


## Düşmanın baktığı yön (yatay).
func forward() -> Vector3:
	var r := _visual.rotation.y
	return Vector3(-sin(r), 0, -cos(r))


## Verilen nokta düşmanın arkasında mı? (İlahi Yargıç arkadan vuruşu)
func is_behind(pos: Vector3) -> bool:
	var to := pos - global_position
	to.y = 0
	if to.length() < 0.01:
		return false
	return forward().dot(to.normalized()) < -0.3


func apply_mark(amp: float, duration: float) -> void:
	mark_amp = amp
	mark_timer = duration
	_mark_mesh.visible = true


## Guardian Aura: düşmanı oyuncuya doğru çeker ve saldırısını bozup kovalamaya döndürür.
func pull_toward(pos: Vector3) -> void:
	if _state == State.DEAD or is_boss:
		return
	var to := pos - global_position
	to.y = 0
	_knock = to.normalized() * min(to.length() * 4.0, 14.0)
	_state = State.STAGGER
	_timer = 0.3
	_visual.scale = Vector3.ONE
	_mat.emission = Color(1.0, 0.8, 0.3) * 0.8


func _flash() -> void:
	_mat.albedo_color = Color.WHITE
	var tw := create_tween()
	tw.tween_property(_mat, "albedo_color", _base_color, 0.15)


func _die() -> void:
	_state = State.DEAD
	remove_from_group("enemies")
	collision_layer = 0
	collision_mask = 0
	_hp_bar.visible = false
	_mark_mesh.visible = false
	if _slam_disc:
		_slam_disc.visible = false
	died.emit(points, global_position, is_brute)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_visual, "scale", Vector3(1.4, 0.05, 1.4), 0.25)
	tw.tween_property(_mat, "albedo_color", Color(0.2, 0.05, 0.05), 0.25)
	tw.chain().tween_interval(0.5)
	tw.chain().tween_callback(queue_free)
