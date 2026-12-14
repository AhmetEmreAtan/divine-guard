extends Node3D
## Mermi: ışık topu, ok, ateş topu. Fizik gövdesi yok; her karede düşmanlara uzaklığı ölçer (WebGL'de ucuz).
## Hasarı sahibine (oyuncu) bildirir, böylece kritik vuruş ve seviye çarpanları tek yerde hesaplanır.

const FX := preload("res://scripts/fx.gd")

var shooter: Node  # deal_damage(enemy, amount, dir, knock) yöntemi olan oyuncu
var dir := Vector3.FORWARD
var speed := 20.0
var max_range := 14.0
var damage := 10.0
var pierce := 0  # kaç düşmanı delip geçer (0 = ilk çarptığında durur)
var explode := 0.0  # > 0 ise çarptığı yerde bu yarıçapta patlar
var hit_radius := 0.35
var knock := 1.0
var color := Color(1, 0.9, 0.5)
var shape := "orb"  # orb / arrow
var size := 0.22
## Yetenekten çıktıysa true: ruhlar (Fısıltılı Orman) yetenek ışığından fazla hasar alır.
var from_skill := false
## Büyücü asaları (player.gd _apply_staff): hedefe dönme hızı (rad/sn), isabette / patlamada çağrılanlar
var homing := 0.0
var on_hit: Callable  # (enemy)
var on_impact: Callable  # (konum) yalnızca patlayan mermilerde
var spirit_mult := 1.0  # ruh düşmanlara hasar çarpanı (Fısıltı Yayı)

var _travelled := 0.0
var _hit := {}


func _ready() -> void:
	var mi := MeshInstance3D.new()
	if shape == "arrow":
		var bm := BoxMesh.new()
		bm.size = Vector3(0.06, 0.06, 0.9)
		mi.mesh = bm
	else:
		var sm := SphereMesh.new()
		sm.radius = size
		sm.height = size * 2.0
		sm.radial_segments = 8
		sm.rings = 4
		mi.mesh = sm
		# Arkasında uzayan ışık izi
		var trail := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = size * 0.2
		tm.bottom_radius = size * 0.8
		tm.height = size * 5.0
		tm.radial_segments = 6
		trail.mesh = tm
		trail.rotation_degrees.x = -90.0
		trail.position.z = size * 2.5
		trail.material_override = FX.glow_material(Color(color, 0.35))
		add_child(trail)
	mi.material_override = FX.glow_material(color)
	add_child(mi)
	look_at(global_position + dir, Vector3.UP)


func _physics_process(delta: float) -> void:
	var step := speed * delta
	if homing > 0.0:
		_steer(delta)
	global_position += dir * step
	_travelled += step
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if _hit.has(enemy):
			continue
		var to: Vector3 = enemy.global_position - global_position
		to.y = 0
		if to.length() > hit_radius + enemy.radius:
			continue
		_hit[enemy] = true
		if explode > 0.0:
			_explode()
			return
		if is_instance_valid(shooter):
			shooter.deal_damage(enemy, damage, dir, knock, spirit_mult if enemy.get("is_spirit") else 1.0, from_skill)
			if on_hit.is_valid():
				on_hit.call(enemy)
		if pierce <= 0:
			_end()
			return
		pierce -= 1
	if _travelled >= max_range:
		if explode > 0.0:
			_explode()
		else:
			_end()


func _explode() -> void:
	Sound.play_at("blast" if explode >= 1.5 else "hit", global_position, 0.0 if explode >= 1.5 else -3.0)
	FX.blast(get_parent(), global_position, Color(color, 0.55), explode)
	if is_instance_valid(shooter):
		for enemy in get_tree().get_nodes_in_group("enemies"):
			var to: Vector3 = enemy.global_position - global_position
			to.y = 0
			if to.length() <= explode + enemy.radius:
				shooter.deal_damage(enemy, damage, to.normalized() if to.length() > 0.01 else dir, knock, 1.0, from_skill)
				if on_hit.is_valid():
					on_hit.call(enemy)
		if on_impact.is_valid():
			on_impact.call(global_position)
		if shooter.camera and shooter.camera.has_method("shake"):
			shooter.camera.shake(0.18)
	queue_free()


func _end() -> void:
	set_physics_process(false)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3.ONE * 0.01, 0.08)
	tw.tween_callback(queue_free)


## Önündeki en yakın düşmana doğru yavaşça döner (Kehanet Küresi).
func _steer(delta: float) -> void:
	var best: Node3D = null
	var best_d := 8.0
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if _hit.has(enemy):
			continue
		var to: Vector3 = enemy.global_position - global_position
		to.y = 0
		var d := to.length()
		if d < best_d and d > 0.01 and dir.dot(to / d) > 0.3:
			best_d = d
			best = enemy
	if best == null:
		return
	var want: Vector3 = best.global_position - global_position
	want.y = 0
	var ang := dir.signed_angle_to(want.normalized(), Vector3.UP)
	dir = dir.rotated(Vector3.UP, clampf(ang, -homing * delta, homing * delta)).normalized()
	look_at(global_position + dir, Vector3.UP)
