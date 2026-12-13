extends Node
## Oyun içinde hangi parçanın çalacağına karar verir (main.gd'nin çocuğu).
## Öncelik: boss > dövüş (yakında düşman) > zindan > köy (Ocak'ın ışığı) > keşif.
## Dövüşten çıkış gecikmeli: düşman uzaklaştıktan COMBAT_HOLD sn sonra sakin parçaya döner.

const COMBAT_ENTER := 18.0  # bu mesafede canlı düşman varsa dövüş müziği (m)
const COMBAT_LEAVE := 26.0
const COMBAT_HOLD := 4.0
const CHECK_EVERY := 0.25

var main: Node
var _in_combat := false
var _calm_t := 0.0
var _check_t := 0.0


func _process(delta: float) -> void:
	_check_t -= delta
	if _check_t > 0.0 or main == null or not is_instance_valid(main.player):
		return
	_check_t = CHECK_EVERY
	Music.play(_pick(CHECK_EVERY))


func _pick(dt: float) -> String:
	var p: Vector3 = main.player.global_position
	var nearest := INF
	var boss_alive := false
	for e in get_tree().get_nodes_in_group("enemies"):
		if not (e is Node3D) or not is_instance_valid(e):
			continue
		if e.get("is_boss") and e.get("hp") != null and float(e.get("hp")) > 0.0:
			boss_alive = true
		nearest = minf(nearest, p.distance_to(e.global_position))
	if boss_alive and nearest < COMBAT_LEAVE * 1.5:
		_in_combat = true
		_calm_t = COMBAT_HOLD
		return "boss"
	if nearest < COMBAT_ENTER:
		_in_combat = true
		_calm_t = COMBAT_HOLD
	elif _in_combat:
		if nearest > COMBAT_LEAVE:
			_calm_t -= dt
			if _calm_t <= 0.0:
				_in_combat = false
		else:
			_calm_t = COMBAT_HOLD
	if _in_combat:
		return "combat"
	if main.dungeons != null and main.dungeons.active:
		return "dungeon"
	if main.world.is_safe(p):
		return "village"
	return "explore"
