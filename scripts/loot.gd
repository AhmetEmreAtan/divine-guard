extends Node3D
## Yerdeki ganimet. Oyuncu yaklaşınca kendine çeker ve toplar.
## kind: "ash" (Kül özü: düşmanlardan, köyde harcanır) veya "shard" (Şafak Kristali parçası: komutandan, Ocak'a sunulur).

const FX := preload("res://scripts/fx.gd")

const MAGNET := {"ash": 4.0, "shard": 2.5}
const NAMES := {"ash": "Kül özü", "shard": "Şafak Kristali parçası"}

var kind := "ash"
var amount := 1
var target: Node3D
## Tepe ödülleri: kendiliğinden kaybolmaz, ancak aynı yüksekliğe çıkınca toplanır.
var persist := false
var need_height := false
var on_pick: Callable

var _t := 0.0
var _mesh: MeshInstance3D
var _pulled := false


func _ready() -> void:
	if target == null:
		target = get_tree().get_first_node_in_group("player")
	_mesh = MeshInstance3D.new()
	if kind == "shard":
		var pm := PrismMesh.new()
		pm.size = Vector3(0.45, 0.9, 0.45)
		_mesh.mesh = pm
		_mesh.material_override = FX.glow_material(Color(1.0, 0.85, 0.4, 0.95))
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.8, 0.4)
		l.light_energy = 2.0
		l.omni_range = 4.0
		l.position.y = 1.0
		add_child(l)
		FX.ring(self, global_position, Color(1.0, 0.85, 0.4, 0.8), 3.0, 0.8, true)
	else:
		var sm := SphereMesh.new()
		sm.radius = 0.16
		sm.height = 0.32
		sm.radial_segments = 6
		sm.rings = 3
		_mesh.mesh = sm
		_mesh.material_override = FX.glow_material(Color(0.75, 0.9, 1.0, 0.95))
	_mesh.position.y = 0.6
	if amount >= 4 and kind == "ash":
		_mesh.scale = Vector3.ONE * 2.2  # tırmanma ödülü: büyük Kül özü yığını
	add_child(_mesh)


func _physics_process(delta: float) -> void:
	_t += delta
	_mesh.position.y = 0.6 + sin(_t * 3.0) * 0.12
	_mesh.rotation.y += delta * 2.0
	if not is_instance_valid(target):
		target = get_tree().get_first_node_in_group("player")  # dünya parçası oyuncudan önce kurulmuş olabilir
	if not is_instance_valid(target) or _t < 0.35:
		return
	if target.get("_dead"):
		return
	var to := target.global_position - global_position
	if need_height and absf(to.y) > 0.7:
		return  # aşağıdan toplanamaz: tepeye tırmanmak gerek
	to.y = 0
	var d := to.length()
	if d < (1.0 if need_height else 0.7):
		if on_pick.is_valid():
			on_pick.call()
		if target.has_method("add_loot"):
			target.add_loot(kind, amount)
		FX.float_text(get_parent(), global_position, "+%d %s" % [amount, NAMES[kind]],
			Color(1.0, 0.85, 0.4) if kind == "shard" else Color(0.75, 0.9, 1.0), 0.0018 if kind == "shard" else 0.0014)
		queue_free()
	elif _pulled or d < MAGNET[kind]:
		_pulled = true
		global_position += to.normalized() * min(d, (6.0 + _t * 4.0) * delta)
	if _t > 90.0 and kind == "ash" and not persist:
		queue_free()  # uzun süre toplanmayan kül dağılır
