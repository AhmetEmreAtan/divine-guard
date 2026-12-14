extends Node3D
## Süreli alan hasarı: Gök Yağmuru, Ok Yağmuru (yerde sabit), Kılıç Fırtınası (oyuncuyu izler).
## Her 0,25 sn'de alandaki düşmanlara dps * 0,25 hasar verir.

const FX := preload("res://scripts/fx.gd")
const TICK := 0.25

var shooter: Node
var follow: Node3D  # doluysa alan onu izler (Kılıç Fırtınası)
var radius := 5.0
var dps := 15.0
var duration := 4.0
var color := Color(1, 0.9, 0.5)
var kind := "rain"  # rain / storm / pool (Fener Asası ışık havuzu) / fire (Kül Kökü)
var heal_ps := 0.0  # > 0 ise alandaki oyuncuya saniyede bu kadar can

var _t := 0.0
var _tick := 0.0
var _disc_mat: StandardMaterial3D
var _streaks: Array[MeshInstance3D] = []
var _spin: Node3D


func _ready() -> void:
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.03
	cm.radial_segments = 24
	cm.rings = 1
	disc.mesh = cm
	disc.position.y = 0.05
	_disc_mat = FX.glow_material(Color(color, 0.0))
	disc.material_override = _disc_mat
	add_child(disc)
	var tw := create_tween()
	tw.tween_property(_disc_mat, "albedo_color:a", 0.22, 0.2)

	if kind == "rain":
		# Düşen ışık çizgileri: az sayıda model, sürekli yeniden konumlanır
		var mat := FX.glow_material(Color(color.lightened(0.3), 0.85))
		for i in 8:
			var s := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.07, 1.6, 0.07)
			s.mesh = bm
			s.material_override = mat
			s.rotation_degrees = Vector3(0, 0, 12)
			add_child(s)
			_reset_streak(s, randf() * 6.0)
			_streaks.append(s)
	elif kind == "storm":
		_spin = Node3D.new()
		_spin.position.y = 0.9
		add_child(_spin)
		var mat := FX.glow_material(Color(color, 0.55))
		for k in 3:
			var blade := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(radius * 0.9, 0.05, 0.18)
			blade.mesh = bm
			blade.material_override = mat
			blade.position = Vector3(radius * 0.45, 0, 0).rotated(Vector3.UP, TAU * k / 3.0)
			blade.rotation.y = TAU * k / 3.0
			_spin.add_child(blade)


func _reset_streak(s: MeshInstance3D, h: float) -> void:
	var a := randf() * TAU
	var r := sqrt(randf()) * radius
	s.position = Vector3(cos(a) * r, h, sin(a) * r)


func _physics_process(delta: float) -> void:
	_t += delta
	if is_instance_valid(follow):
		global_position = Vector3(follow.global_position.x, 0, follow.global_position.z)
	for s in _streaks:
		s.position.y -= 18.0 * delta
		s.position.x -= 3.8 * delta
		if s.position.y < 0.0:
			_reset_streak(s, randf_range(4.0, 7.0))
	if _spin:
		_spin.rotation.y += 14.0 * delta

	_tick -= delta
	if _tick <= 0.0 and _t < duration:
		_tick = TICK
		var hit_any := false
		if is_instance_valid(shooter):
			for enemy in get_tree().get_nodes_in_group("enemies"):
				var to: Vector3 = enemy.global_position - global_position
				to.y = 0
				if to.length() <= radius + enemy.radius:
					shooter.deal_damage(enemy, dps * TICK, to.normalized() if to.length() > 0.01 else Vector3.FORWARD, 0.15, 1.0, true)
					hit_any = true
		if heal_ps > 0.0 and is_instance_valid(shooter):
			var tp: Vector3 = shooter.global_position - global_position
			tp.y = 0
			if tp.length() <= radius:
				shooter.heal(heal_ps * TICK)
		if kind in ["pool", "fire"] and randf() < 0.45:
			var off := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * radius * 0.5
			FX.ring(get_parent(), global_position + off, Color(color, 0.5), radius * 0.35, 0.4, true)
		if hit_any and kind in ["rain", "fire"]:
			FX.ring(get_parent(), global_position, Color(color, 0.4), radius * 0.6, 0.25)

	if _t >= duration:
		set_physics_process(false)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_disc_mat, "albedo_color:a", 0.0, 0.25)
		tw.tween_property(self, "scale", Vector3(1.1, 0.01, 1.1), 0.25)
		tw.chain().tween_callback(queue_free)
