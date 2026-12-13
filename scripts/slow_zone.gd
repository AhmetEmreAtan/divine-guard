extends Node3D
## Yas Tutan'ın ağıt halkası: yerde sarı halka; içinde duran oyuncu yavaşlar. Kısa süre sonra söner.

const FX := preload("res://scripts/fx.gd")
const RADIUS := 2.6
const LIFE := 4.0
const SLOW := 0.55

var target: Node3D
var _t := 0.0
var _mat: StandardMaterial3D


func _ready() -> void:
	var m := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = RADIUS - 0.25
	tm.outer_radius = RADIUS
	tm.rings = 28
	tm.ring_segments = 4
	m.mesh = tm
	_mat = FX.glow_material(Color(1.0, 0.82, 0.2, 0.0))
	m.material_override = _mat
	m.position.y = 0.06
	m.scale = Vector3(1, 0.1, 1)
	add_child(m)
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = RADIUS
	cm.bottom_radius = RADIUS
	cm.height = 0.01
	cm.radial_segments = 24
	cm.rings = 1
	disc.mesh = cm
	disc.material_override = FX.glow_material(Color(0.7, 0.85, 1.0, 0.12))
	disc.position.y = 0.04
	add_child(disc)


func _process(delta: float) -> void:
	_t += delta
	_mat.albedo_color.a = clampf(_t * 4.0, 0.0, 0.8) * clampf((LIFE - _t) * 2.0, 0.0, 1.0)
	if is_instance_valid(target):
		var to := target.global_position - global_position
		to.y = 0
		if to.length() < RADIUS and target.has_method("apply_slow"):
			target.apply_slow(SLOW, 0.2)
	if _t >= LIFE:
		queue_free()
