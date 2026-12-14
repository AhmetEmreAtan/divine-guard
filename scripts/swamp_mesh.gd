extends RefCounted
## Bataklık efektleri için basit yer diski ve halka modelleri.

const FX := preload("res://scripts/fx.gd")


static func disc(r: float, c: Color, y := 0.05) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = 0.02
	cm.radial_segments = 24
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = FX.glow_material(c)
	mi.position.y = y
	return mi


static func ring(r: float, c: Color, w := 0.22) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r - w
	tm.outer_radius = r
	tm.rings = 32
	tm.ring_segments = 4
	mi.mesh = tm
	mi.material_override = FX.glow_material(c)
	mi.scale = Vector3(1, 0.1, 1)
	mi.position.y = 0.06
	return mi


