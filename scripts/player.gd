extends CharacterBody3D
## Oyuncu (Alden): WASD ile hareket, fareye dönme, sol tıkla 3'lü kombo, sağ tıkla ağır saldırı,
## Boşluk ile zıplama, Ctrl/Q ile atılma, can, deneyim/seviye ve seçilen ilahi yolun dört yeteneği (Shift, C, X, Z).
## Sınıfa özel sayılar: scripts/attack_data.gd (saldırılar) ve scripts/skill_data.gd (yetenekler).

signal health_changed(current: float, maximum: float)
signal died
signal xp_changed(xp: int, needed: int, level: int)
signal leveled_up(level: int, unlocked: String)
signal inventory_changed
## Zehir birikimi (Çürük Bataklık): 0..1 sayaç, poisoned = zehirli mi
signal poison_changed(amount: float, poisoned: bool)

const SkillData := preload("res://scripts/skill_data.gd")
const AttackData := preload("res://scripts/attack_data.gd")
const CharacterModel := preload("res://scripts/character_model.gd")
const GameState := preload("res://scripts/game_state.gd")
const ClassData := preload("res://scripts/class_data.gd")
const FX := preload("res://scripts/fx.gd")
const Projectile := preload("res://scripts/projectile.gd")
const WeaponData := preload("res://scripts/weapon_data.gd")
const AreaEffect := preload("res://scripts/area_effect.gd")
const LightBeam := preload("res://scripts/light_beam.gd")
const MountModel := preload("res://scripts/mount_model.gd")
const TreeData := preload("res://scripts/tree_data.gd")
const WMap := preload("res://scripts/world/world_map.gd")
const MOUNT_SPEED := 1.9  # binekteyken hız çarpanı (T)
const MOUNT_SAFE_DIST := 8.0  # bu mesafede düşman varken bineğe binilmez (binekler savaşmaz)

const ACCEL := 40.0
const DASH_SPEED := 22.0
const DASH_TIME := 0.16
const DASH_COOLDOWN := 0.7
# Zıplama ve parkur: oyuncu kendi yerçekimiyle yükselen zemine (kaya, dağ basamağı, çatı) çıkar.
const GRAVITY := 30.0
const JUMP_VELOCITY := 10.5  # ~1,8 m tepe yüksekliği
const STEP_UP := 0.5  # bu kadar yükseğe zıplamadan çıkılır (küçük taşlar, rampalar)
const COYOTE_TIME := 0.1  # kenardan düştükten sonra hâlâ zıplanabilen süre
const JUMP_BUFFER := 0.12  # yere inmeden az önce basılan zıplama sayılır
const FEET_CLEAR := 0.5  # çarpışma kapsülünün tabanı ayaktan bu kadar yukarıda: alçak engellere takılmaz
const COMBO_WINDOW := 0.45  # vuruş bitince bir sonraki adıma geçmek için süre; geçerse kombo 1'e döner
const TARGET_RANGE := 12.0  # fareye en yakın düşmanı seçen yeteneklerin en uzak menzili

var camera: Camera3D
var class_id := "kutsal_savasci"
var accent := Color(1.0, 0.82, 0.35)
var max_health := 100.0
var health := 100.0
var move_speed := 7.0
var base_crit := 0.05
var facing := Vector3.FORWARD

# Deneyim ve seviye
var level := 1
var xp := 0
var skill_points := 0

# Karakter ağacı (TreeData): harcanmamış puan = kazanılan - harcanan
var attrs := {"guc": 0, "dayaniklilik": 0, "ceviklik": 0, "irade": 0}
var virtues := {"cesaret": [], "merhamet": [], "adalet": [], "sabir": []}  # her dalda kademe sırasıyla alınan düğüm kimlikleri
var skill_mods := {}  # yetenek kimliği -> seçilen uzmanlık kimlikleri [Sv3, Sv5]
var perks := {}  # etkin pasiflerin kimlikleri (nitelik eşikleri, erdemler, uzmanlıklar); recalc_stats kurar
var _rage_timer := 0.0  # Öfke
var _cry_timer := 0.0  # Savaş Narası
var _undying_cd := 0.0  # Ölümsüz
var _wind_cd := 0.0  # İkinci Nefes bekleme
var _wind_t := 0.0  # İkinci Nefes süresi
var _scale_timer := 0.0  # Terazi
var _after_dash_t := 0.0  # Sebat
var _storm_t := 0.0  # Kasırga
var _regen_acc := 0.0
var near_hearth := false  # main ayarlar: puan sıfırlama Ocak'ta
var _base_hp := 100.0
var _base_speed := 7.0
var _base_crit := 0.05
var _rush_timer := 0.0  # Kan Ateşi
var _solace_timer := 0.0  # Teselli
var _calm_t := 0.0  # Sükûnet: saldırmadan geçen süre

# Taşınanlar: Kül özü (düşmanlardan), Şafak Kristali parçası (komutandan), can iksiri
var ash := 0
var shards := 0
var potion_max := 3
var weapon_level := 0  # Mira'nın bilediği silah: her seviye +%10 hasar (T)
const WEAPON_MAX := 5
const WEAPON_BONUS := 0.10
## Sınıf silahları (scripts/weapon_data.gd): kuşanılan ve sahip olunanlar (sınıfın başlangıç silahıyla başlar)
var weapon_id := "safak_disi"
var owned_weapons: Array = ["safak_disi"]
var _scale_n := 0  # Terazi Hançerleri: dolan isabet sayısı
var _scale_ready := false
var potions := 3
const POTION_HEAL := 0.4  # en fazla canın %40'ı (T)
const POTION_CD := 1.0
var _potion_cd := 0.0

# Binek (Kül Kısrak): yalnızca keşif aracı, saldırınca veya hasar alınca iner
var has_mount := false
var mounted := false
var _mount_node: Node3D
var _mount_t := 0.0
var _walk_t := 0.0
var _walk_amt := 0.0

var _dash_timer := 0.0
var _vy := 0.0  # dikey hız (zıplama/düşme)
var on_ground := true
var cam_y := 0.0  # kameranın izlediği yükseklik: zıplarken sallanmasın diye yalnızca yere basınca değişir
var _coyote := 0.0
var _jump_buf := 0.0
var _air_dashed := false
var _dash_cd := 0.0
var _dash_dir := Vector3.ZERO
var _dash_speed := DASH_SPEED
var _attack: Dictionary = {}  # şu anki vuruş (boşsa saldırmıyor)
var _attack_t := 0.0  # vuruşun başından beri geçen süre
var _attack_hit_done := false
var _combo_step := 0  # sıradaki kombo adımı (0, 1, 2)
var _combo_timer := 0.0
var _queued := ""  # vuruş sürerken basılan bir sonraki saldırı ("light" / "heavy")
var _heavy_cd := 0.0
var heavy_cooldown := 0.6
var _invuln := 0.0
var _dead := false
var _combo_table: Array = []
var _heavy_table: Dictionary = {}

# Yetenekler: seviye 0 = henüz açılmadı
var skill_order: Array = []
var skill_levels := {}
var skill_cooldowns := {}
var speed_timer := 0.0
## Yavaşlatma (Yas Tutan'ın ağıt halkası): süre dolana kadar hız çarpanı.
var slow_timer := 0.0
var slow_mult := 1.0
## Ruhlar (is_spirit) yeteneklerden gelen ışıktan bu kadar fazla hasar alır (Fısıltılı Orman).
const SPIRIT_LIGHT_BONUS := 0.25
## Bataklık: sığ suda yavaşlama ve zehir birikimi (T değerler)
const WATER_SLOW := 0.75
const POISON_MAX := 100.0
const POISON_DECAY := 7.0  # zehir almadan 2 sn sonra saniyede düşen
const POISON_TIME := 5.0
const POISON_DPS := 3.0
var poison := 0.0
var poisoned_t := 0.0
var _poison_calm := 0.0
var in_water := false
var _pull_timer := 0.0
var _pull_vel := Vector3.ZERO
var aura_timer := 0.0
var shield_timer := 0.0
var shield_hp := 0.0
var crit_timer := 0.0
var step_timer := 0.0  # Işık Adımı'ndan sonra ilk saldırı güçlü
var _speed_bonus := 0.0
var _aura_reduction := 0.0
var _crit_bonus := 0.0
var _step_bonus := 0.0
var _aura_mesh: MeshInstance3D
var _aura_mat: StandardMaterial3D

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

	class_id = GameState.selected_class
	if not AttackData.ATTACKS.has(class_id):
		class_id = "kutsal_savasci"
	accent = ClassData.CLASSES[class_id]["color"]
	var st: Dictionary = AttackData.STATS[class_id]
	_base_hp = st["hp"]
	_base_speed = st["speed"]
	_base_crit = st["crit"]
	recalc_stats()
	health = max_health
	_combo_table = AttackData.ATTACKS[class_id]["combo"]
	_heavy_table = AttackData.ATTACKS[class_id]["heavy"]
	heavy_cooldown = AttackData.ATTACKS[class_id]["heavy_cd"]

	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	# Kapsül ayaktan FEET_CLEAR yukarıda başlar; altındaki basamakları zemin ışını çözer
	capsule.radius = 0.42
	capsule.height = 1.7 - FEET_CLEAR
	shape.shape = capsule
	shape.position.y = FEET_CLEAR + capsule.height / 2.0
	add_child(shape)

	_visual = Node3D.new()
	add_child(_visual)

	# 3D Alden modeli: seçilen ilahi yola göre kıyafet ve silah değişir (yüzü -Z'ye bakar)
	_model = CharacterModel.build(class_id)
	_visual.add_child(_model)
	_arm_r = _model.get_node("ArmR")
	_arm_l = _model.get_node("ArmL")
	if WeaponData.has_weapons(class_id):
		weapon_id = WeaponData.START[class_id]
		owned_weapons = [weapon_id]
		if class_id in ["isik_buyucusu", "isik_okcusu", "ilahi_yargic"]:
			equip_weapon(weapon_id)  # asa sağ ele geçer / yay seçilen modelle değişir

	# Hız güçlendirmesi açıkken karakterin etrafında yanan ışık
	_speed_light = OmniLight3D.new()
	_speed_light.light_color = accent
	_speed_light.light_energy = 1.5
	_speed_light.omni_range = 2.5
	_speed_light.position.y = 1.0
	_speed_light.visible = false
	_visual.add_child(_speed_light)

	# Koruma küresi: Guardian Aura (altın) veya Işık Kalkanı (mavi)
	_aura_mesh = MeshInstance3D.new()
	var am := SphereMesh.new()
	am.radius = 1.3
	am.height = 2.2
	_aura_mesh.mesh = am
	_aura_mesh.position.y = 0.9
	_aura_mat = FX.glow_material(Color(1.0, 0.85, 0.3, 0.28))
	_aura_mesh.material_override = _aura_mat
	_aura_mesh.visible = false
	add_child(_aura_mesh)

	skill_order = SkillData.order_for(class_id)
	for i in skill_order.size():
		var id: String = skill_order[i]
		skill_levels[id] = 1 if level >= SkillData.UNLOCK[i] else 0
		skill_cooldowns[id] = 0.0


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_dash_cd = max(_dash_cd - delta, 0.0)
	_heavy_cd = max(_heavy_cd - delta, 0.0)
	_combo_timer = max(_combo_timer - delta, 0.0)
	_invuln = max(_invuln - delta, 0.0)
	_potion_cd = max(_potion_cd - delta, 0.0)
	_rush_timer = max(_rush_timer - delta, 0.0)
	_solace_timer = max(_solace_timer - delta, 0.0)
	_update_perks(delta)
	_update_poison(delta)
	if _attack.is_empty():
		_calm_t += delta
	else:
		_calm_t = 0.0 if _attack_hit_done else _calm_t
	_update_skills(delta)
	if Input.is_action_just_pressed("potion_1"):
		use_potion()
	if Input.is_action_just_pressed("mount"):
		toggle_mount()
	elif mounted and (Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("heavy_attack")):
		dismount()

	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var move_dir := Vector3(input.x, 0, input.y)
	# İzometrik kamera: W ekranda yukarı gitsin diye girdiyi kameranın yatay açısına çevir
	if camera:
		move_dir = move_dir.rotated(Vector3.UP, camera.global_rotation.y)

	_update_facing(move_dir)

	if Input.is_action_just_pressed("jump"):
		_jump_buf = JUMP_BUFFER
	if Input.is_action_just_pressed("dash") and _dash_cd <= 0.0 and not (not on_ground and _air_dashed):
		dismount()
		if not on_ground:
			_air_dashed = true  # havada bir kez atılınabilir (boşluk geçmek için)
		_start_dash(move_dir.normalized() if move_dir.length() > 0.1 else facing, DASH_SPEED, DASH_TIME)
		_dash_cd = DASH_COOLDOWN * dash_cd_mult()
		if has_perk("sonsuz_sabir"):
			_invuln = max(_invuln, DASH_TIME + 0.3)
		if has_perk("sebat"):
			_after_dash_t = 1.5

	in_water = on_ground and global_position.y < 0.15 and not mounted and WMap.is_water(Vector2(global_position.x, global_position.z))
	if _pull_timer > 0.0:
		# Zıpkıncının zinciri: düşmana doğru sürüklenirsin (atılma zinciri koparır)
		_pull_timer -= delta
		velocity = _pull_vel
		if _dash_timer > 0.0:
			_pull_timer = 0.0
	elif _dash_timer > 0.0:
		_dash_timer -= delta
		velocity = _dash_dir * _dash_speed
	else:
		var move_mul: float = _attack["move"] if not _attack.is_empty() else 1.0
		var target_vel := move_dir * move_speed * move_mul * (1.0 + (_speed_bonus if speed_timer > 0.0 else 0.0) + (0.2 if _rush_timer > 0.0 else 0.0) + (0.3 if _storm_t > 0.0 else 0.0)) * (MOUNT_SPEED if mounted else 1.0)
		if slow_timer > 0.0:
			slow_timer -= delta
			target_vel *= slow_mult
		if in_water:
			target_vel *= WATER_SLOW
		velocity.x = move_toward(velocity.x, target_vel.x, ACCEL * delta)
		velocity.z = move_toward(velocity.z, target_vel.z, ACCEL * delta)
	velocity.y = 0.0
	move_and_slide()
	_update_vertical(delta)
	if mounted:
		_mount_t += delta
		var v := Vector2(velocity.x, velocity.z).length()
		MountModel.animate(_mount_node, _mount_t, clampf(v / move_speed, 0.0, 1.0))
		_model.position.y = 0.78 + abs(sin(_mount_t * 14.0)) * 0.05 * clampf(v / move_speed, 0.0, 1.0)
	_update_walk(delta)

	if Input.is_action_just_pressed("attack"):
		_request_attack("light")
	if Input.is_action_just_pressed("heavy_attack"):
		_request_attack("heavy")
	_update_attack(delta)

	# Hasar sonrası yanıp sönme
	_visual.visible = not (_invuln > 0.0 and _dash_timer <= 0.0 and int(_invuln * 20) % 2 == 0)


## Yerçekimi, zıplama ve zemine basma. Yatay hareket move_and_slide ile, dikey hareket zemin ışınlarıyla.
func _update_vertical(delta: float) -> void:
	_jump_buf = maxf(_jump_buf - delta, 0.0)
	_coyote = maxf(_coyote - delta, 0.0)
	if _jump_buf > 0.0 and (on_ground or _coyote > 0.0) and _attack.is_empty():
		_jump_buf = 0.0
		_coyote = 0.0
		_vy = JUMP_VELOCITY
		on_ground = false
		Sound.play("jump")
		FX.ring(get_parent(), global_position + Vector3(0, 0.05, 0), Color(1, 1, 1, 0.35), 0.9, 0.2)
	var y := global_position.y
	if _dash_timer > 0.0 and not on_ground:
		_vy = maxf(_vy, 0.0) * 0.5  # havada atılma süzülür
	else:
		_vy -= GRAVITY * delta
	var ny := y + _vy * delta
	var ground := ground_height(global_position, y + STEP_UP)
	if ny <= ground:
		if not on_ground and _vy < -12.0:
			Sound.play("land")
			FX.ring(get_parent(), Vector3(global_position.x, ground + 0.05, global_position.z), Color(0.8, 0.75, 0.65, 0.4), 1.2, 0.25)
		ny = ground
		_vy = 0.0
		on_ground = true
		_air_dashed = false
	elif on_ground and _vy <= 0.0 and y - ground <= STEP_UP:
		# Rampa ve küçük basamaktan inerken yere yapışık kal
		ny = ground
		_vy = 0.0
	else:
		if on_ground:
			_coyote = COYOTE_TIME
		on_ground = false
	global_position.y = ny
	if on_ground:
		cam_y = lerpf(cam_y, ny, 1.0 - exp(-8.0 * delta))
	elif ny < cam_y:
		cam_y = ny


## Bir noktanın altındaki en yüksek zemin (dünya katmanı). from_y'den aşağı bakar; dört kenar ışını
## kenarda durmayı kolaylaştırır. Hiçbir şey yoksa düz dünya zemini (y = 0).
func ground_height(p: Vector3, from_y: float) -> float:
	var space := get_world_3d().direct_space_state
	var best := 0.0
	for o in [Vector2.ZERO, Vector2(0.28, 0), Vector2(-0.28, 0), Vector2(0, 0.28), Vector2(0, -0.28)]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x + o.x, from_y, p.z + o.y), Vector3(p.x + o.x, -1.0, p.z + o.y), 1)
		q.collide_with_areas = false
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			best = maxf(best, hit["position"].y)
	return best


## Işınlanmadan sonra yeni yerin zeminine otur.
func snap_to_ground(max_up := 3.0) -> void:
	var g := ground_height(global_position, global_position.y + max_up)
	global_position.y = g
	cam_y = g
	_vy = 0.0
	on_ground = true


func _start_dash(dir: Vector3, spd: float, time: float) -> void:
	_dash_dir = dir
	_dash_speed = spd
	_dash_timer = time
	_invuln = max(_invuln, time + 0.05)
	Sound.play("dash")


## Yürüme animasyonu: hıza göre bacak/kol salınımı ve adım zıplaması. Binekte ve atılırken durur.
func _update_walk(delta: float) -> void:
	var spd := Vector2(velocity.x, velocity.z).length()
	var target := 0.0
	if not mounted and _dash_timer <= 0.0:
		target = clampf(spd / maxf(_base_speed, 0.1), 0.0, 1.25)
	_walk_amt = lerpf(_walk_amt, target, 1.0 - exp(-12.0 * delta))
	_walk_t += delta * (3.0 + spd * 1.35)
	var arms_free := _attack.is_empty() and (_anim == null or not _anim.is_running())
	CharacterModel.animate_walk(_model, _walk_t, _walk_amt, arms_free)
	if not mounted:
		_model.position.y = absf(sin(_walk_t)) * 0.07 * _walk_amt


func _update_facing(move_dir: Vector3) -> void:
	if not _attack.is_empty():
		return  # vuruş sırasında yön kilitli
	if mounted:
		# Binekteyken gidilen yöne bakılır
		if move_dir.length() > 0.1:
			facing = move_dir.normalized()
		_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-facing.x, -facing.z), 0.25)
		return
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
	var t := (global_position.y - from.y) / dir.y  # oyuncunun bastığı yükseklikteki düzlem
	if t < 0:
		return null
	return from + dir * t


## Fare noktası; yoksa karakterin önünde bir nokta. max_dist ile sınırlanır.
func _aim_point(max_dist: float) -> Vector3:
	var aim: Variant = _mouse_ground_point()
	var p: Vector3 = aim if aim != null else global_position + facing * max_dist * 0.6
	var to := p - global_position
	to.y = 0
	if to.length() > max_dist:
		p = global_position + to.normalized() * max_dist
	p.y = 0
	return p


## Fare noktasına en yakın düşman (oyuncuya en fazla max_dist uzaklıkta).
func _enemy_near_aim(max_dist: float) -> Node3D:
	var aim: Variant = _mouse_ground_point()
	var p: Vector3 = aim if aim != null else global_position + facing * 3.0
	var best: Node3D = null
	var best_d := 3.5  # fareden en fazla bu kadar uzaktaki düşman seçilir
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if global_position.distance_to(enemy.global_position) > max_dist:
			continue
		var d := Vector2(enemy.global_position.x - p.x, enemy.global_position.z - p.z).length()
		if d < best_d:
			best_d = d
			best = enemy
	if best == null:
		# Farenin yakınında yoksa önümüzdeki en yakın düşman
		var nearest := max_dist
		for enemy in get_tree().get_nodes_in_group("enemies"):
			var to: Vector3 = enemy.global_position - global_position
			to.y = 0
			if to.length() < nearest and (to.length() < 2.0 or facing.angle_to(to.normalized()) < 0.8):
				nearest = to.length()
				best = enemy
	return best


# ---------------------------------------------------------------- Hasar

func damage_mult() -> float:
	var m: float = (1.0 + AttackData.DMG_PER_LEVEL * (level - 1)) * (1.0 + WEAPON_BONUS * weapon_level)
	m *= 1.0 + TreeData.ATTRS["guc"]["per"]["damage"] * attrs["guc"]
	if has_perk("son_direnis") and health < max_health * 0.35:
		m *= 1.15
	if has_perk("titan"):
		m *= 1.1
	if has_perk("kahraman"):
		m *= 1.1
	if _rage_timer > 0.0:
		m *= 1.12
	if _cry_timer > 0.0:
		m *= 1.15
	if has_perk("hawk_dmg") and crit_timer > 0.0:
		m *= 1.2
	return m


func crit_chance() -> float:
	return base_crit + (_crit_bonus if crit_timer > 0.0 else 0.0)


# ---------------------------------------------------------------- Karakter ağacı

func has_perk(id: String) -> bool:
	return perks.has(id)


func attr_points() -> int:
	var spent := 0
	for k in attrs:
		spent += attrs[k]
	return TreeData.attr_points_total(level) - spent


func virtue_points() -> int:
	var spent := 0
	for k in virtues:
		spent += virtues[k].size()
	return TreeData.virtue_points_total(level) - spent


## Nitelik, erdem ve uzmanlıklardan türeyen değerleri yeniden hesaplar (can oranı korunur).
func recalc_stats() -> void:
	perks.clear()
	for k in attrs:
		for pk in TreeData.ATTR_PERKS[k]:
			if attrs[k] >= pk["at"]:
				perks[pk["id"]] = true
	for b in virtues:
		for nid in virtues[b]:
			perks[nid] = true
	for sid in skill_mods:
		for mid in skill_mods[sid]:
			perks[mid] = true
	var ratio := health / max_health if max_health > 0.0 else 1.0
	max_health = _base_hp + AttackData.HP_PER_LEVEL * (level - 1) + TreeData.ATTRS["dayaniklilik"]["per"]["hp"] * attrs["dayaniklilik"]
	if has_perk("kahraman"):
		max_health *= 1.1
	health = clampf(max_health * ratio, 1.0, max_health)
	var c: Dictionary = TreeData.ATTRS["ceviklik"]["per"]
	move_speed = _base_speed * (1.0 + c["speed"] * attrs["ceviklik"])
	base_crit = _base_crit + c["crit"] * attrs["ceviklik"] + (0.05 if has_perk("hukum") else 0.0) + (0.05 if has_perk("keskin_goz") else 0.0)
	health_changed.emit(health, max_health)


func cooldown_mult() -> float:
	var m: float = 1.0 - TreeData.ATTRS["irade"]["per"]["cooldown"] * attrs["irade"]
	if has_perk("derin_odak"):
		m -= 0.1
	return maxf(m, TreeData.COOLDOWN_FLOOR)


func dash_cd_mult() -> float:
	var m := 1.0
	if has_perk("nefes"):
		m -= 0.2
	if has_perk("hafif_adim"):
		m -= 0.15
	if has_perk("sonsuz_sabir"):
		m -= 0.1
	return m


func spend_attr(id: String) -> bool:
	if attr_points() <= 0 or not attrs.has(id) or attrs[id] >= TreeData.ATTR_MAX:
		return false
	attrs[id] += 1
	recalc_stats()
	return true


## Erdem dalında sıradaki kademeyi alabilir mi? "" = evet, değilse nedeni.
func virtue_block(branch: String) -> String:
	var r: int = virtues[branch].size()
	if r >= TreeData.TIER_LEVEL.size():
		return "tamam"
	if level < TreeData.TIER_LEVEL[r]:
		return "Sv %d" % TreeData.TIER_LEVEL[r]
	if virtue_points() <= 0:
		return "puan yok"
	return ""


## Erdem düğümünü alır: düğüm dalın sıradaki kademesinde olmalı (seçimli kademede ikisinden biri).
func spend_virtue(branch: String, node_id := "") -> bool:
	if not virtues.has(branch) or virtue_block(branch) != "":
		return false
	var opts := TreeData.tier_nodes(branch, virtues[branch].size())
	var pick: Dictionary = opts[0]
	if node_id != "":
		pick = {}
		for o in opts:
			if o["id"] == node_id:
				pick = o
		if pick.is_empty():
			return false
	elif opts.size() > 1:
		return false  # seçimli kademe: hangi düğüm olduğu belirtilmeli
	virtues[branch].append(pick["id"])
	recalc_stats()
	return true


## Yetenek uzmanlığı: tier 0 = Sv 3, tier 1 = Sv 5. "" = seçilebilir, değilse nedeni.
func mod_block(skill_id: String, tier: int) -> String:
	var chosen: Array = skill_mods.get(skill_id, [])
	if chosen.size() > tier:
		return "seçildi"
	if chosen.size() < tier:
		return "önce Sv %d" % SkillData.MOD_LEVELS[tier - 1]
	if skill_levels.get(skill_id, 0) < SkillData.MOD_LEVELS[tier]:
		return "Sv %d" % SkillData.MOD_LEVELS[tier]
	return ""


func choose_mod(skill_id: String, tier: int, opt: int) -> bool:
	if not SkillData.SKILL_MODS.has(skill_id) or mod_block(skill_id, tier) != "":
		return false
	var o: Dictionary = SkillData.SKILL_MODS[skill_id][tier][opt]
	if not skill_mods.has(skill_id):
		skill_mods[skill_id] = []
	skill_mods[skill_id].append(o["id"])
	recalc_stats()
	return true


## Seçilebilir ama seçilmemiş uzmanlık sayısı (arayüz için)
func pending_mods() -> int:
	var n := 0
	for id in skill_order:
		for t in 2:
			if mod_block(id, t) == "":
				n += 1
	return n


func reset_cost() -> int:
	return TreeData.RESET_ASH_PER_LEVEL * level


## Ocak'ta Kül özü karşılığı nitelik, erdem ve yetenek puanlarını (uzmanlıklar dahil) geri verir.
func reset_tree() -> bool:
	if not near_hearth or ash < reset_cost():
		return false
	ash -= reset_cost()
	for k in attrs:
		attrs[k] = 0
	for k in virtues:
		virtues[k] = []
	skill_mods.clear()
	for i in skill_order.size():
		var id: String = skill_order[i]
		if skill_levels[id] > 1:
			skill_points += skill_levels[id] - 1
			skill_levels[id] = 1
	recalc_stats()
	inventory_changed.emit()
	return true


## main çağırır: bir düşman öldü.
func on_kill() -> void:
	if has_perk("kan_atesi"):
		_rush_timer = 2.0
	if has_perk("savas_narasi"):
		_cry_timer = 3.0
	if has_perk("lutuf"):
		heal(3.0)


## Ağaçtan gelen süreli etkiler ve can yenilenmesi.
func _update_perks(delta: float) -> void:
	_rage_timer = max(_rage_timer - delta, 0.0)
	_cry_timer = max(_cry_timer - delta, 0.0)
	_undying_cd = max(_undying_cd - delta, 0.0)
	_wind_cd = max(_wind_cd - delta, 0.0)
	_scale_timer = max(_scale_timer - delta, 0.0)
	_after_dash_t = max(_after_dash_t - delta, 0.0)
	_storm_t = max(_storm_t - delta, 0.0)
	var regen := 0.0
	if has_perk("can_pinari"):
		regen += 0.5
	if has_perk("bereket"):
		regen += 0.6
	if has_perk("meditasyon") and Vector2(velocity.x, velocity.z).length() < 0.3 and _attack.is_empty():
		regen += 2.0
	if _wind_t > 0.0:
		_wind_t -= delta
		regen += 4.0
	if regen > 0.0 and health < max_health:
		_regen_acc += regen * delta
		if _regen_acc >= 1.0:
			heal(floorf(_regen_acc))
			_regen_acc -= floorf(_regen_acc)


## Ağaçtan gelen hasar azaltmaları; -1 dönerse saldırıdan kaçıldı.
func _perk_damage_taken(amount: float) -> float:
	if has_perk("kacinma") and randf() < 0.08:
		FX.float_text(get_parent(), global_position, "kaçtın", Color(0.8, 0.95, 1.0))
		return -1.0
	if has_perk("kalin_deri"):
		amount *= 0.95
	if has_perk("kaya"):
		amount *= 0.9
	if has_perk("yilmaz") and health < max_health * 0.35:
		amount *= 0.8
	if _solace_timer > 0.0:
		amount *= 0.75
	if _scale_timer > 0.0:
		amount *= 0.85
	return amount


## Tüm oyuncu hasarı buradan geçer: seviye çarpanı, kritik vuruş ve hasar sayısı.
func deal_damage(enemy: Node, amount: float, dir: Vector3, knock := 1.0, mult := 1.0, from_skill := false) -> void:
	if not is_instance_valid(enemy) or not enemy.is_in_group("enemies"):
		return
	var dmg := amount * damage_mult() * mult
	if from_skill and enemy.get("is_spirit"):
		dmg *= 1.0 + SPIRIT_LIGHT_BONUS
	if from_skill and has_perk("akis"):
		dmg *= 1.15
	var boss: bool = enemy.get("is_boss") == true
	if has_perk("ceza") and enemy.has_method("hp_ratio") and enemy.hp_ratio() < 0.3:
		dmg *= 1.2
	if has_perk("kefaret") and boss:
		dmg *= 1.15
	var crit := randf() < crit_chance()
	if crit:
		dmg *= AttackData.CRIT_MULT + (0.35 if has_perk("hukum") else 0.0) + (0.2 if has_perk("yikim") else 0.0)
		if has_perk("hak"):
			heal(2.0)
		if has_perk("terazi"):
			_scale_timer = 2.0
	if has_perk("infaz") and not boss and enemy.has_method("hp_ratio") and enemy.hp_ratio() < 0.12 and enemy.get("hp") != null:
		dmg = maxf(dmg, float(enemy.hp) + 1.0)
	enemy.take_hit(dmg, dir * knock, crit)
	if crit and has_perk("adalet_kilici") and not _in_justice:
		_justice_burst(enemy.global_position, enemy)
	_hit_sound(enemy, crit)


## Vuruş sesi: kemik, ruh ya da etli; kritikte metal çınlaması, kalkanlıysa çan.
func _hit_sound(enemy: Node, crit: bool) -> void:
	var pos: Vector3 = enemy.global_position
	if enemy.get("shield") != null and float(enemy.get("shield")) > 0.0:
		Sound.play_at("shield", pos)
	elif crit:
		Sound.play_at("hit_crit", pos)
	elif enemy.get("is_spirit"):
		Sound.play_at("hit_spirit", pos)
	elif str(enemy.get("kind")) in ["skeleton", "archer", "brute", "priest", "archpriest"]:
		Sound.play_at("hit_bone", pos)
		Sound.play_at("hit", pos, -6.0)
	else:
		Sound.play_at("hit", pos)


var _in_justice := false
var _cd_reset := false  # Zincirleme: bu yeteneğin beklemesi başlamasın


## Ağaçtan gelen küçük alan patlaması (Kutsal Işık, Işık İzi, Patlayan Kalkan, Bağışlama).
func _nova(pos: Vector3, radius: float, damage: float, col: Color, knock := 1.0) -> void:
	FX.ring(get_parent(), pos, col, radius, 0.3)
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e):
			continue
		var to: Vector3 = e.global_position - pos
		to.y = 0
		if to.length() <= radius + e.radius:
			deal_damage(e, damage, to.normalized() if to.length() > 0.01 else facing, knock, 1.0, true)


## Adaletin Kılıcı: kritik vuruşta hedefin çevresine küçük ışık patlaması.
func _justice_burst(pos: Vector3, skip: Node) -> void:
	_in_justice = true
	FX.ring(get_parent(), pos, Color(1.0, 0.9, 0.4, 0.7), 2.0, 0.25)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e == skip or not is_instance_valid(e):
			continue
		var to: Vector3 = e.global_position - pos
		to.y = 0
		if to.length() <= 2.0 + e.radius:
			deal_damage(e, 12.0 / damage_mult(), to.normalized() if to.length() > 0.01 else facing, 0.5)
	_in_justice = false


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
		_attack = _heavy_table.duplicate()
		_attack["kind"] = "heavy"
		_combo_step = 0
		_apply_weapon(_attack)
	else:
		if _combo_timer <= 0.0:
			_combo_step = 0
		_attack = _combo_table[_combo_step].duplicate()
		_attack["kind"] = "light"
		_attack["step"] = _combo_step
		_apply_weapon(_attack)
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
	if a.get("beam", false) and _attack_hit_done:
		_aim_beam(delta)
	if not _attack_hit_done and _attack_t >= a["windup"]:
		_attack_hit_done = true
		velocity += facing * a["lunge"]
		if a.get("beam", false):
			_start_beam(a)
		elif a.has("shot"):
			_fire_shot(a)
		else:
			_deal_hit(a)
	if _attack_t >= a["windup"] + a["active"] + a["recover"]:
		var was_heavy: bool = a["kind"] == "heavy"
		_attack = {}
		if was_heavy:
			_heavy_cd = heavy_cooldown
		else:
			_combo_step = (_combo_step + 1) % _combo_table.size()
			_combo_timer = COMBO_WINDOW
		if _queued != "":
			_start_attack(_queued)
		else:
			_rest_pose()


## Işık Adımı'ndan sonraki ilk saldırının ek hasarı (bir kez kullanılır).
func _consume_step_bonus() -> float:
	var m := 1.0
	if has_perk("sukunet") and _calm_t >= 1.2:
		m *= 1.3
		FX.ring(get_parent(), global_position, Color(0.55, 0.75, 1.0, 0.6), 1.2, 0.2)
	if has_perk("sebat") and _after_dash_t > 0.0:
		m *= 1.25
		_after_dash_t = 0.0
	_calm_t = 0.0
	if step_timer > 0.0:
		step_timer = 0.0
		m *= 1.0 + _step_bonus
	return m


func _deal_hit(a: Dictionary) -> void:
	var half_arc := deg_to_rad(a["arc"]) / 2.0
	# Savurma sesi: ağır vuruş daha tok, hançerler (Yargıç) daha ince, kombo adımı perdeyi biraz değiştirir
	var sw_pitch: float = (1.25 if class_id == "ilahi_yargic" else 1.0) * (1.0 + 0.06 * a.get("step", 0))
	Sound.play("swing_heavy" if a["kind"] == "heavy" else "swing", 0.0, sw_pitch)
	var hit_any := false
	var bonus := _consume_step_bonus()
	var hits: Array = []
	var special: String = a.get("special", "")
	if special == "reap" and a["kind"] == "heavy":
		_reap_pull(a["reach"] + 1.5)
	if special == "hook" and a.get("step", -1) == 2:
		_reap_pull(a["reach"] + 0.5)
	var scale_hit := special == "scales" and _scale_ready
	if scale_hit:
		bonus *= 2.0
	var behind_hits: Array = []
	for enemy in get_tree().get_nodes_in_group("enemies"):
		var to: Vector3 = enemy.global_position - global_position
		to.y = 0
		if to.length() > a["reach"] + enemy.radius:
			continue
		if to.length() > 0.01 and facing.angle_to(to.normalized()) > half_arc:
			continue
		var dir := to.normalized() if to.length() > 0.01 else facing
		var mult := bonus
		if a["kind"] == "heavy" and has_perk("agir_el"):
			mult *= 1.2
		# Yargıç arkadan vurursa ek hasar
		if class_id == "ilahi_yargic" and enemy.has_method("is_behind") and enemy.is_behind(global_position):
			mult *= a.get("backstab", AttackData.BACKSTAB)
			behind_hits.append(enemy)
		if special == "spirit" and enemy.get("is_spirit"):
			mult *= 1.5
		deal_damage(enemy, a["dmg"], dir, a["knock"], mult)
		hits.append(enemy)
		hit_any = true
	if special != "":
		a["behind"] = behind_hits
		if scale_hit and hits.size() > 0:
			_scale_ready = false
			_scale_n = 0
			heal(6.0)
			FX.ring(get_parent(), global_position, Color(1.0, 0.95, 0.75, 0.9), 2.0, 0.35, true)
		_weapon_special(a, hits)
	if hit_any:
		# Vuruş duraksaması (hit-stop): belgede 50-80 ms
		hit_stop(0.075 if (a["kind"] == "heavy" or a.get("step", 0) == 2) else 0.045)
	if camera and camera.has_method("shake"):
		var strong: bool = a["kind"] == "heavy" or a.get("step", 0) == 2
		if hit_any or strong:
			camera.shake(0.35 if a["kind"] == "heavy" else (0.2 if strong else 0.1))
	if a["kind"] == "heavy":
		FX.ring(get_parent(), global_position, Color(accent, 0.8), a["reach"], 0.3)


static var _stop_until := 0
static var _stop_id := 0


func hit_stop(sec: float) -> void:
	var until := Time.get_ticks_msec() + int(sec * 1000.0)
	if until <= _stop_until:
		return
	_stop_until = until
	_stop_id += 1
	var my_id := _stop_id
	Engine.time_scale = 0.05
	get_tree().create_timer(sec, true, false, true).timeout.connect(func():
		if my_id == _stop_id:
			Engine.time_scale = 1.0)


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _fire_shot(a: Dictionary) -> void:
	var s: Dictionary = a["shot"]
	if class_id == "isik_okcusu":
		Sound.play("bow", 2.0 if a["kind"] == "heavy" else 0.0, 0.85 if a["kind"] == "heavy" else 1.0)
	else:
		Sound.play("cast", 2.0 if a["kind"] == "heavy" else 0.0, 0.8 if a["kind"] == "heavy" else 1.0)
	var n: int = s.get("spread", 1)
	var spread := deg_to_rad(s.get("spread_deg", 0.0))
	var bonus := _consume_step_bonus()
	if a["kind"] == "heavy" and has_perk("agir_el"):
		bonus *= 1.2
	var sp: String = a.get("special", "")
	for i in n:
		var ang := 0.0 if n == 1 else lerpf(-spread, spread, float(i) / (n - 1))
		var p := _spawn_projectile(facing.rotated(Vector3.UP, ang), a["dmg"] * bonus, s, a["knock"], s.get("color", Color(0, 0, 0, 0)))
		p.from_skill = false
		if sp in ["chain", "ember"]:
			p.on_hit = _staff_hit.bind(a["dmg"] * bonus, sp)
		elif sp in ["fire", "split", "bolt"]:
			p.on_hit = _bow_hit.bind(a["dmg"] * bonus, sp, p)
		if sp == "ghost":
			p.spirit_mult = 1.5
		if sp in ["pool", "ember"]:
			p.on_impact = _staff_impact.bind(a["dmg"] * bonus, sp)
	if camera and camera.has_method("shake") and a["kind"] == "heavy":
		camera.shake(0.12)
	if sp == "rain" and a["kind"] == "heavy":
		_wing_rain(a["dmg"] * bonus)
	if a.get("burst", 0) > 1:
		# Arbalet sert atışı: kalan cıvatalar art arda
		var rest := a.duplicate()
		rest["burst"] = a["burst"] - 1
		get_tree().create_timer(0.16).timeout.connect(func():
			if is_instance_valid(self) and not _dead:
				_set_bow_draw(0.0)
				_fire_shot(rest))


func _spawn_projectile(dir: Vector3, dmg: float, s: Dictionary, knock: float, col := Color(0, 0, 0, 0)) -> Node3D:
	var p := Node3D.new()
	p.set_script(Projectile)
	p.shooter = self
	p.dir = dir
	p.damage = dmg
	p.knock = knock
	p.speed = s.get("speed", 20.0)
	p.max_range = s.get("range", 14.0)
	p.pierce = s.get("pierce", 0)
	p.explode = s.get("explode", 0.0)
	p.shape = s.get("shape", "orb")
	p.size = s.get("size", 0.22)
	p.color = accent.lightened(0.35) if col.a == 0.0 else col
	p.from_skill = col.a != 0.0  # yetenek mermileri kendi rengini verir, temel saldırılar vermez
	p.homing = s.get("homing", 0.0)
	p.position = _shot_origin(dir)
	get_parent().add_child(p)
	return p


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
	match class_id:
		"isik_buyucusu":
			_anim_mage(tw, kind, step, w, act)
		"isik_okcusu":
			_anim_archer(tw, kind, step, w, act)
		"ilahi_yargic":
			_anim_judge(tw, kind, step, w, act)
		_:
			_anim_warrior(tw, kind, step, w, act)
	# Toparlanma: kombo sürerken poz yerinde kalır, sonra _rest_pose dinlenmeye döndürür
	tw.tween_interval(rec * 0.5)


func _anim_warrior(tw: Tween, kind: String, step: int, w: float, act: float) -> void:
	match _attack.get("style", "sword"):
		"mace":
			return _anim_mace(tw, kind, step, w, act)
		"axe":
			return _anim_axe(tw, kind, step, w, act)
		"spear":
			return _anim_spear(tw, kind, step, w, act)
		"hammer":
			return _anim_hammer(tw, kind, step, w, act)
		"light":
			return _anim_light(tw, kind, step, w, act)
		"flail":
			return _anim_flail(tw, kind, step, w, act)
		"scythe":
			return _anim_scythe(tw, kind, step, w, act)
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


# ---------------------------------------------------------------- Silahlar (Kutsal Savaşçı, Işık Büyücüsü)

## Kuşanılan silahın hasar, hız, menzil ve açısını vuruşa uygular.
func _apply_weapon(a: Dictionary) -> void:
	if not WeaponData.has_weapons(class_id):
		return
	var w := WeaponData.info(weapon_id)
	if class_id == "isik_buyucusu":
		_apply_staff(a, w)
		return
	if class_id == "isik_okcusu":
		_apply_bow(a, w)
		return
	a["dmg"] *= w["dmg"]
	for k in ["windup", "active", "recover"]:
		a[k] /= w["speed"]
	if a.has("reach"):
		a["reach"] *= w["reach"] / (2.2 if class_id == "ilahi_yargic" else 2.6)
	if w["special"] == "shadow":
		a["backstab"] = 2.0
	if w.has("arc"):
		a["arc"] = w["arc"][1 if a["kind"] == "heavy" else 0]
	a["style"] = w["style"]
	a["special"] = w["special"]


func owns_weapon(id: String) -> bool:
	return owned_weapons.has(id)


## Büyücü asası: hasar, atış hızı, menzil ve asanın özel etkisi (scripts/weapon_data.gd).
func _apply_staff(a: Dictionary, w: Dictionary) -> void:
	var heavy: bool = a["kind"] == "heavy"
	var third: bool = a.get("step", -1) == 2
	a["dmg"] *= w["dmg"]
	for k in ["windup", "active", "recover"]:
		a[k] /= w["speed"]
	var shot: Dictionary = a["shot"].duplicate()
	shot["range"] = shot.get("range", 14.0) * w["reach"] / 14.0
	a["style"] = w["style"]
	a["special"] = w["special"]
	match w["special"]:
		"prism":
			if third or heavy:
				shot["spread"] = 3
				shot["spread_deg"] = 18.0 if heavy else 13.0
				a["dmg"] *= 0.6
				shot["color"] = Color(0.85, 0.95, 1.0, 1.0)
		"homing":
			shot["homing"] = 5.5
			shot["size"] = shot.get("size", 0.2) * 0.8
			shot["speed"] = shot.get("speed", 18.0) * 1.15
		"chain":
			shot["color"] = Color(1.0, 0.92, 0.5, 1.0)
		"ember":
			if shot.has("explode"):
				shot["explode"] *= 1.4
			shot["color"] = Color(1.0, 0.55, 0.22, 1.0)
		"pool":
			shot["color"] = Color(1.0, 0.88, 0.55, 1.0)
		"beam":
			if heavy:
				a["beam"] = true
				a["recover"] += 1.5
				a["move"] = 0.12
	a["shot"] = shot


## Okçu yayı: hasar, atış hızı, menzil ve yayın özel etkisi (scripts/weapon_data.gd).
func _apply_bow(a: Dictionary, w: Dictionary) -> void:
	var heavy: bool = a["kind"] == "heavy"
	var third: bool = a.get("step", -1) == 2
	a["dmg"] *= w["dmg"]
	for k in ["windup", "active", "recover"]:
		a[k] /= w["speed"]
	var shot: Dictionary = a["shot"].duplicate()
	shot["range"] = shot.get("range", 20.0) * w["reach"] / 20.0
	a["style"] = w["style"]
	a["special"] = w["special"]
	match w["special"]:
		"fan":
			if third:
				shot["spread"] = 5
				shot["spread_deg"] = 26.0
				a["dmg"] *= 0.75
			shot["color"] = Color(0.8, 0.65, 1.0, 1.0)
		"fire":
			shot["color"] = Color(1.0, 0.6, 0.25, 1.0)
		"split":
			shot["color"] = Color(1.0, 0.95, 0.65, 1.0)
		"bolt":
			shot.erase("spread")
			shot["speed"] = shot.get("speed", 30.0) * 1.15
			a["knock"] *= 2.0
			if heavy:
				a["burst"] = 3
				a["dmg"] *= 0.6
				shot.erase("pierce")
		"ghost":
			shot["pierce"] = 99
			shot["color"] = Color(0.7, 1.0, 0.92, 1.0)
		"rain":
			shot["color"] = Color(1.0, 0.9, 0.5, 1.0)
	a["shot"] = shot


## Ok isabeti: Güneş Boynuzu ateş patlaması, Yıldız Kirişi kıvılcımlara bölünür, arbalet sersemletir.
func _bow_hit(enemy: Node, dmg: float, special: String, proj: Node3D) -> void:
	if not is_instance_valid(enemy):
		return
	match special:
		"fire":
			if enemy.has_method("ignite"):
				enemy.ignite(dmg * damage_mult() * 0.12, 3.0)
			var at: Vector3 = enemy.global_position + Vector3(0, 0.8, 0)
			FX.blast(get_parent(), at, Color(1.0, 0.55, 0.2, 0.6), 1.3)
			for e in get_tree().get_nodes_in_group("enemies"):
				if e == enemy:
					continue
				var to: Vector3 = e.global_position - enemy.global_position
				to.y = 0
				if to.length() <= 1.3 + e.radius:
					deal_damage(e, dmg * 0.35, to.normalized() if to.length() > 0.01 else facing, 0.5)
		"split":
			var base: Vector3 = proj.dir if is_instance_valid(proj) else facing
			for k in 3:
				var d: Vector3 = base.rotated(Vector3.UP, deg_to_rad(-40.0 + 40.0 * k))
				var p := _spawn_projectile(d, dmg * 0.35, {"speed": 18.0, "range": 5.0, "shape": "orb", "size": 0.12}, 0.3, Color(1.0, 0.95, 0.6, 1.0))
				p.from_skill = false
				p.position = enemy.global_position + Vector3(0, 0.9, 0) + d * 0.4
				p.set("_hit", {enemy: true})
		"bolt":
			if enemy.has_method("stun"):
				enemy.stun(0.6)


## Aurel'in Kanatları sert atışı: farenin gösterdiği yere 2 sn ışık oku yağmuru.
func _wing_rain(dmg: float) -> void:
	var aim: Variant = _mouse_ground_point()
	var pos: Vector3 = global_position + facing * 8.0
	if aim != null:
		var to: Vector3 = aim - global_position
		to.y = 0
		pos = global_position + to.limit_length(14.0)
	get_tree().create_timer(0.35).timeout.connect(func():
		if is_instance_valid(self):
			_spawn_area(pos, 3.2, dmg * 0.9, 2.0, "rain", Color(1.0, 0.9, 0.5)))


## Asa mermisinin isabeti: Yıldız Değneği sıçrar, Kül Kökü yakar.
func _staff_hit(enemy: Node, dmg: float, special: String) -> void:
	if not is_instance_valid(enemy):
		return
	match special:
		"chain":
			_chain_zap(enemy, dmg * 0.6, 2, [enemy])
		"ember":
			if enemy.has_method("ignite"):
				enemy.ignite(dmg * damage_mult() * 0.15, 3.0)


## Patlayan asa mermisi yere iner: Fener Asası ışık havuzu, Kül Kökü ateş.
func _staff_impact(pos: Vector3, dmg: float, special: String) -> void:
	match special:
		"pool":
			var a := _spawn_area(pos, 2.2, dmg * 0.5, 3.0, "pool", Color(1.0, 0.88, 0.5))
			a.heal_ps = 4.0
		"ember":
			_spawn_area(pos, 1.8, dmg * 0.45, 2.5, "fire", Color(1.0, 0.5, 0.2))


## Işığın bir düşmandan en yakın diğerine sıçraması (en fazla left kez).
func _chain_zap(from: Node3D, dmg: float, left: int, done: Array) -> void:
	var best: Node3D = null
	var best_d := 5.5
	for e in get_tree().get_nodes_in_group("enemies"):
		if done.has(e):
			continue
		var d: float = e.global_position.distance_to(from.global_position)
		if d < best_d:
			best_d = d
			best = e
	if best == null:
		return
	_zap_line(from.global_position + Vector3(0, 0.9, 0), best.global_position + Vector3(0, 0.9, 0))
	var dir: Vector3 = best.global_position - from.global_position
	dir.y = 0
	deal_damage(best, dmg, dir.normalized() if dir.length() > 0.01 else facing, 0.4)
	done.append(best)
	if left > 1:
		var next := best
		get_tree().create_timer(0.08).timeout.connect(func():
			if is_instance_valid(next):
				_chain_zap(next, dmg, left - 1, done))


func _zap_line(a: Vector3, b: Vector3) -> void:
	Sound.play_at("zap", b)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.09, 0.09, a.distance_to(b))
	mi.mesh = bm
	var mat := FX.glow_material(Color(1.0, 0.95, 0.6, 0.95))
	mi.material_override = mat
	get_parent().add_child(mi)
	mi.global_position = (a + b) / 2.0
	if a.distance_to(b) > 0.01:
		mi.look_at(b, Vector3.UP)
	var tw := mi.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.22)
	tw.tween_callback(mi.queue_free)


## Aurel'in Gözü sert atışı: 1,5 sn ışık huzmesi.
func _start_beam(a: Dictionary) -> void:
	Sound.play("cast", 0.0, 0.7)
	var b := Node3D.new()
	b.set_script(LightBeam)
	b.shooter = self
	b.length = a["shot"].get("range", 16.0)
	b.tick_dmg = a["dmg"] * _consume_step_bonus() * 0.22
	b.duration = 1.5
	get_parent().add_child(b)
	if camera and camera.has_method("shake"):
		camera.shake(0.2)


## Huzme sürerken karakter fareye doğru yavaşça döner.
func _aim_beam(delta: float) -> void:
	var aim: Variant = _mouse_ground_point()
	if aim == null:
		return
	var to: Vector3 = aim - global_position
	to.y = 0
	if to.length() < 0.3:
		return
	var ang := facing.signed_angle_to(to.normalized(), Vector3.UP)
	facing = facing.rotated(Vector3.UP, clampf(ang, -2.2 * delta, 2.2 * delta)).normalized()
	_visual.rotation.y = atan2(-facing.x, -facing.z)


## Silahı envantere ekler. Yeni ise true döner.
func grant_weapon(id: String) -> bool:
	if not WeaponData.WEAPONS.has(id) or WeaponData.class_of(id) != class_id or owned_weapons.has(id):
		return false
	owned_weapons.append(id)
	inventory_changed.emit()
	return true


## Elindeki silahı değiştirir (modeldeki silah ve kalkan da değişir).
func equip_weapon(id: String) -> void:
	if WeaponData.class_of(id) != class_id or not owned_weapons.has(id):
		return
	weapon_id = id
	if _arm_r == null:
		return
	for c in _arm_r.get_children():
		if c.name in ["DawnTooth", "Weapon"]:
			_arm_r.remove_child(c)
			c.queue_free()
	var staff := _model.get_node_or_null("Staff")
	if staff:
		_model.remove_child(staff)
		staff.queue_free()
	var w := WeaponData.build(id)
	if class_id == "isik_okcusu":
		# Yay sol elde: eski yayın yerine geçer (yay animasyonları ArmL/Bow'u kullanır)
		var old := _arm_l.get_node_or_null("Bow")
		var at := Vector3(-0.07, -0.48, 0.0)
		if old:
			at = old.position
			_arm_l.remove_child(old)
			old.queue_free()
		w.position = at
		_arm_l.add_child(w)
		CharacterModel.set_bow_node_draw(w, 0.0)
		inventory_changed.emit()
		return
	if class_id == "ilahi_yargic":
		# Çift hançer: sağ ele seçilen, sol ele eşi
		for c in _arm_l.get_children():
			if c.name == "Weapon":
				_arm_l.remove_child(c)
				c.queue_free()
		w.position = Vector3(0, -0.48, -0.02)
		w.rotation_degrees = Vector3(-100, 0, 0)
		_arm_r.add_child(w)
		var lw := WeaponData.build_left(id)
		lw.position = w.position
		lw.rotation_degrees = w.rotation_degrees
		_arm_l.add_child(lw)
		inventory_changed.emit()
		return
	if class_id == "isik_buyucusu":
		# Asa elde dik durur; kol kalkınca asa da öne eğilir
		w.position = Vector3(0, -0.42, -0.04)
	else:
		w.position = Vector3(0, -0.48, -0.02)
		w.rotation_degrees = Vector3(-100, 0, 0)
	_arm_r.add_child(w)
	var sh := _model.get_node_or_null("Shield")
	if sh:
		sh.visible = WeaponData.info(id)["shield"]
	inventory_changed.emit()


func _weapon_special(a: Dictionary, hits: Array) -> void:
	var heavy: bool = a["kind"] == "heavy"
	var third: bool = a.get("step", -1) == 2
	match a["special"]:
		"wave":
			if third:
				_light_wave(a["dmg"] * 0.7)
		"spirit":
			if third or heavy:
				_light_wave(a["dmg"] * 0.6)
		"stun":
			if heavy:
				for e in hits:
					if is_instance_valid(e) and e.has_method("stun"):
						e.stun(1.0)
		"burn":
			for e in hits:
				if is_instance_valid(e) and e.has_method("ignite"):
					e.ignite(a["dmg"] * damage_mult() * 0.12, 3.0)
		"shock":
			if heavy:
				# Yerde şok halkası: çekicin vurduğu yerden yayılır, ilk vuruşu yemeyenlere de çarpar
				var r := 4.5
				FX.ring(get_parent(), global_position + facing * 1.2, Color(1.0, 0.85, 0.4, 0.9), r, 0.4)
				for e in get_tree().get_nodes_in_group("enemies"):
					if hits.has(e):
						continue
					var to: Vector3 = e.global_position - global_position
					to.y = 0
					if to.length() <= r + e.radius:
						deal_damage(e, a["dmg"] * 0.5, to.normalized() if to.length() > 0.01 else facing, 1.2)
		"bleed":
			if third or heavy:
				for e in hits:
					if is_instance_valid(e) and e.has_method("ignite"):
						e.ignite(a["dmg"] * damage_mult() * 0.1, 4.0, Color(0.95, 0.2, 0.25))
		"venom":
			for e in hits:
				if is_instance_valid(e) and e.has_method("envenom"):
					e.envenom(a["dmg"] * damage_mult() * 0.05, 4.0, a["dmg"] * damage_mult() * 0.4)
		"scales":
			if not _scale_ready and hits.size() > 0:
				_scale_n += hits.size()
				if _scale_n >= 8:
					_scale_ready = true
					FX.ring(get_parent(), global_position, Color(1.0, 0.85, 0.4, 0.9), 1.5, 0.4, true)
		"verdict":
			var judged: Array = a.get("behind", []).duplicate()
			if heavy:
				judged = hits
			for e in judged:
				if is_instance_valid(e):
					var target: Node3D = e
					get_tree().create_timer(0.12).timeout.connect(func():
						if is_instance_valid(target):
							FX.bolt(get_parent(), target.global_position, Color(1.0, 0.95, 0.7, 0.95), 0.35)
							deal_damage(target, a["dmg"] * 0.8, facing, 0.4))
		"heal":
			if third and hits.size() > 0:
				heal(3.0 * hits.size())
				FX.ring(get_parent(), global_position, Color(1.0, 0.9, 0.6, 0.6), 1.4, 0.4, true)


## Kılıçtan öne fırlayan, düşmanları delen ışık dalgası.
func _light_wave(dmg: float) -> void:
	_spawn_projectile(facing, dmg, {"speed": 18.0, "range": 9.0, "shape": "orb", "size": 0.4, "pierce": 6}, 0.8, Color(1.0, 0.88, 0.45, 1.0))


## Tırpanın sert vuruşu: çevredeki düşmanları önüne çeker.
func _reap_pull(r: float) -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		var to: Vector3 = e.global_position - global_position
		to.y = 0
		if to.length() <= r and e.has_method("pull_toward"):
			e.pull_toward(global_position + facing * 1.2)
	FX.ring(get_parent(), global_position, Color(accent, 0.6), r, 0.35)


## Sağ kol, sol kol ve gövde pozunu birlikte tween'ler. left/body null ise dokunulmaz.
func _pose(tw: Tween, r: Vector3, l: Variant, body: Variant, t: float, trans := Tween.TRANS_QUAD, ease := Tween.EASE_OUT) -> void:
	tw.tween_property(_arm_r, "rotation_degrees", r, t).set_trans(trans).set_ease(ease)
	if l != null:
		tw.parallel().tween_property(_arm_l, "rotation_degrees", l, t).set_trans(trans).set_ease(ease)
	if body != null:
		tw.parallel().tween_property(_model, "rotation_degrees", body, t).set_trans(trans).set_ease(ease)


## Gürz: ağır çapraz inişler; 3. vuruş iki elle, sert vuruş yere çakar.
func _anim_mace(tw: Tween, kind: String, step: int, w: float, act: float) -> void:
	match [kind, step]:
		["light", 0]:
			_pose(tw, Vector3(150, -40, 30), null, Vector3(6, -20, 0), w)
			tw.tween_callback(_slash_arc.bind(-60.0, 40.0, 2.2, 55.0, act))
			_pose(tw, Vector3(20, 40, -10), null, Vector3(-8, 20, 0), act, Tween.TRANS_QUAD, Tween.EASE_IN)
		["light", 1]:
			_pose(tw, Vector3(10, 70, 0), null, Vector3(0, 30, 0), w)
			tw.tween_callback(_slash_arc.bind(60.0, -50.0, 2.2, -40.0, act))
			_pose(tw, Vector3(120, -50, -20), null, Vector3(4, -25, 0), act, Tween.TRANS_QUAD, Tween.EASE_IN)
		["light", 2]:
			_pose(tw, Vector3(175, 0, 0), Vector3(165, 10, 0), Vector3(12, 0, 0), w)
			tw.tween_callback(_slash_arc.bind(-95.0, 15.0, 2.4, 90.0, act))
			_pose(tw, Vector3(25, 0, 0), Vector3(30, 15, 0), Vector3(-22, 0, 0), act, Tween.TRANS_EXPO, Tween.EASE_IN)
		_:
			_pose(tw, Vector3(178, 20, 0), Vector3(170, 30, 0), Vector3(18, 25, 0), w, Tween.TRANS_SINE)
			tw.parallel().tween_callback(func(): _speed_light.visible = true)
			tw.tween_callback(_slash_arc.bind(-100.0, 10.0, 2.8, 90.0, act))
			_pose(tw, Vector3(15, 0, 0), Vector3(20, 15, 0), Vector3(-26, -10, 0), act, Tween.TRANS_EXPO, Tween.EASE_IN)
			tw.tween_callback(func(): _speed_light.visible = speed_timer > 0.0)


## Balta: geniş yatay savurmalar; 3. vuruş tam tur döner.
func _anim_axe(tw: Tween, kind: String, step: int, w: float, act: float) -> void:
	match [kind, step]:
		["light", 0]:
			_pose(tw, Vector3(55, -100, -30), null, Vector3(0, -40, 0), w)
			tw.tween_callback(_slash_arc.bind(-95.0, 95.0, 2.4, 5.0, act))
			_pose(tw, Vector3(55, 90, 20), null, Vector3(0, 40, 0), act)
		["light", 1]:
			_pose(tw, Vector3(50, 95, 25), null, Vector3(0, 45, 0), w)
			tw.tween_callback(_slash_arc.bind(95.0, -95.0, 2.4, -5.0, act))
			_pose(tw, Vector3(50, -95, -25), null, Vector3(0, -45, 0), act)
		["light", 2]:
			_pose(tw, Vector3(60, -90, -40), null, Vector3(0, -30, 0), w)
			tw.tween_callback(_slash_arc.bind(-180.0, 180.0, 2.6, 0.0, act))
			_pose(tw, Vector3(60, -90, -40), null, Vector3(0, 330, 0), act, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
			tw.tween_callback(func(): _model.rotation_degrees.y = -30.0)
		_:
			# Aşağıdan yukarı kaldırıp tepeden yarma
			_pose(tw, Vector3(-30, 20, 0), Vector3(-20, 0, 0), Vector3(-10, 30, 0), w * 0.5)
			_pose(tw, Vector3(175, 0, 0), Vector3(160, 0, 0), Vector3(16, 0, 0), w * 0.5, Tween.TRANS_SINE)
			tw.tween_callback(_slash_arc.bind(-100.0, 15.0, 3.0, 90.0, act))
			_pose(tw, Vector3(10, 0, 0), Vector3(20, 0, 0), Vector3(-24, 0, 0), act, Tween.TRANS_EXPO, Tween.EASE_IN)


## Mızrak: geri çekip ileri dürtme; 3. vuruş çift dürtüş, sert vuruş uzun hamle.
func _anim_spear(tw: Tween, kind: String, step: int, w: float, act: float) -> void:
	var reach: float = _attack.get("reach", 3.6)
	var back := Vector3(-25, -10, 10)
	var fwd := Vector3(25, 0, 0)
	match [kind, step]:
		["light", 0], ["light", 1]:
			var side := -8.0 if step == 0 else 8.0
			_pose(tw, back, Vector3(60, -30, 0), Vector3(0, side - 20, 0), w)
			tw.tween_callback(_slash_arc.bind(side - 6.0, side + 6.0, reach, 0.0, act))
			_pose(tw, fwd, Vector3(40, -10, 0), Vector3(-6, side, 0), act, Tween.TRANS_EXPO, Tween.EASE_OUT)
		["light", 2]:
			_pose(tw, back, Vector3(60, -30, 0), Vector3(0, -25, 0), w * 0.6)
			tw.tween_callback(_slash_arc.bind(-6.0, 6.0, reach, 0.0, act * 0.5))
			_pose(tw, fwd, null, Vector3(-8, 0, 0), act * 0.5, Tween.TRANS_EXPO)
			_pose(tw, back, null, Vector3(0, -15, 0), w * 0.4)
			tw.tween_callback(_slash_arc.bind(-8.0, 8.0, reach + 0.4, 0.0, act * 0.5))
			_pose(tw, fwd, null, Vector3(-12, 0, 0), act * 0.5, Tween.TRANS_EXPO)
		_:
			_pose(tw, Vector3(-40, -15, 20), Vector3(70, -40, 0), Vector3(10, -40, 0), w, Tween.TRANS_SINE)
			tw.parallel().tween_callback(func(): _speed_light.visible = true)
			tw.tween_callback(_slash_arc.bind(-10.0, 10.0, reach + 0.5, 0.0, act))
			_pose(tw, Vector3(30, 0, 0), Vector3(45, -10, 0), Vector3(-16, 0, 0), act, Tween.TRANS_EXPO)
			tw.tween_callback(func(): _speed_light.visible = speed_timer > 0.0)


## İki elli çekiç: iki kol birlikte, ağır ve geniş; sert vuruşta yere çakış.
func _anim_hammer(tw: Tween, kind: String, step: int, w: float, act: float) -> void:
	match [kind, step]:
		["light", 0]:
			_pose(tw, Vector3(60, -95, -20), Vector3(60, -70, -10), Vector3(0, -45, 0), w)
			tw.tween_callback(_slash_arc.bind(-100.0, 90.0, 2.6, 8.0, act))
			_pose(tw, Vector3(50, 90, 15), Vector3(50, 110, 20), Vector3(0, 45, 0), act, Tween.TRANS_SINE)
		["light", 1]:
			_pose(tw, Vector3(65, 100, 20), Vector3(65, 120, 25), Vector3(0, 45, 0), w)
			tw.tween_callback(_slash_arc.bind(90.0, -100.0, 2.6, -8.0, act))
			_pose(tw, Vector3(45, -90, -20), Vector3(45, -70, -15), Vector3(0, -40, 0), act, Tween.TRANS_SINE)
		["light", 2]:
			_pose(tw, Vector3(178, 0, 0), Vector3(178, 25, 0), Vector3(16, 0, 0), w, Tween.TRANS_SINE)
			tw.tween_callback(_slash_arc.bind(-100.0, 15.0, 2.8, 90.0, act))
			_pose(tw, Vector3(20, 0, 0), Vector3(20, 25, 0), Vector3(-26, 0, 0), act, Tween.TRANS_EXPO, Tween.EASE_IN)
		_:
			# Bir tur dönüp tepeden yere çakma
			_pose(tw, Vector3(70, -90, -20), Vector3(70, -65, -10), Vector3(0, 300, 0), w * 0.55, Tween.TRANS_SINE, Tween.EASE_IN)
			tw.tween_callback(func(): _model.rotation_degrees.y = -60.0)
			tw.parallel().tween_callback(func(): _speed_light.visible = true)
			_pose(tw, Vector3(178, 0, 0), Vector3(178, 25, 0), Vector3(18, 0, 0), w * 0.45, Tween.TRANS_SINE)
			tw.tween_callback(_slash_arc.bind(-110.0, 15.0, 3.2, 90.0, act))
			_pose(tw, Vector3(15, 0, 0), Vector3(15, 25, 0), Vector3(-30, 0, 0), act, Tween.TRANS_EXPO, Tween.EASE_IN)
			tw.tween_callback(func(): _speed_light.visible = speed_timer > 0.0)


## Aurel'in Işını: hızlı, akıcı; 3. vuruş dönerek kesik, sert vuruş çapraz çifte.
func _anim_light(tw: Tween, kind: String, step: int, w: float, act: float) -> void:
	match [kind, step]:
		["light", 0]:
			_pose(tw, Vector3(50, -80, -25), null, Vector3(0, -20, 0), w)
			tw.tween_callback(_slash_arc.bind(-75.0, 75.0, 2.8, 20.0, act))
			_pose(tw, Vector3(35, 80, 15), null, Vector3(0, 20, 0), act, Tween.TRANS_CUBIC)
		["light", 1]:
			_pose(tw, Vector3(25, 85, 25), null, Vector3(0, 25, 0), w)
			tw.tween_callback(_slash_arc.bind(75.0, -75.0, 2.8, -25.0, act))
			_pose(tw, Vector3(95, -80, -25), null, Vector3(0, -25, 0), act, Tween.TRANS_CUBIC)
		["light", 2]:
			_pose(tw, Vector3(60, -90, -35), Vector3(40, 40, 0), Vector3(0, -40, 0), w)
			tw.tween_callback(_slash_arc.bind(-180.0, 180.0, 3.0, 12.0, act))
			_pose(tw, Vector3(60, -90, -35), null, Vector3(0, 320, 0), act, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
			tw.tween_callback(func(): _model.rotation_degrees.y = -40.0)
		_:
			_pose(tw, Vector3(160, -40, 20), Vector3(140, 30, 0), Vector3(12, 20, 0), w, Tween.TRANS_SINE)
			tw.parallel().tween_callback(func(): _speed_light.visible = true)
			tw.tween_callback(_slash_arc.bind(-80.0, 60.0, 3.2, 50.0, act * 0.5))
			_pose(tw, Vector3(30, 60, 0), null, Vector3(-14, -15, 0), act * 0.5, Tween.TRANS_EXPO)
			tw.tween_callback(_slash_arc.bind(80.0, -60.0, 3.2, -50.0, act * 0.5))
			_pose(tw, Vector3(150, -60, -20), null, Vector3(-6, 15, 0), act * 0.5, Tween.TRANS_EXPO)
			tw.tween_callback(func(): _speed_light.visible = speed_timer > 0.0)


## Zincirli topuz: topu başın üstünde döndürüp savurma; sert vuruş iki tur.
func _anim_flail(tw: Tween, kind: String, step: int, w: float, act: float) -> void:
	match [kind, step]:
		["light", 0]:
			_pose(tw, Vector3(150, -60, 20), null, Vector3(0, -15, 0), w)
			tw.tween_callback(_slash_arc.bind(-80.0, 70.0, 2.8, 15.0, act))
			_pose(tw, Vector3(70, 80, 0), null, Vector3(0, 20, 0), act, Tween.TRANS_SINE)
		["light", 1]:
			_pose(tw, Vector3(150, 60, -20), null, Vector3(0, 15, 0), w)
			tw.tween_callback(_slash_arc.bind(80.0, -70.0, 2.8, -15.0, act))
			_pose(tw, Vector3(70, -80, 0), null, Vector3(0, -20, 0), act, Tween.TRANS_SINE)
		["light", 2]:
			# Baş üstünde bir tur, sonra öne çarpma
			_pose(tw, Vector3(170, -60, 0), null, null, w * 0.5)
			_pose(tw, Vector3(170, 60, 0), null, Vector3(10, 0, 0), w * 0.5)
			tw.tween_callback(_slash_arc.bind(-90.0, 20.0, 2.9, 90.0, act))
			_pose(tw, Vector3(30, 0, 0), null, Vector3(-18, 0, 0), act, Tween.TRANS_EXPO, Tween.EASE_IN)
		_:
			_pose(tw, Vector3(110, -90, -40), null, Vector3(0, -30, 0), w * 0.4)
			tw.parallel().tween_callback(func(): _speed_light.visible = true)
			tw.tween_callback(_slash_arc.bind(-180.0, 180.0, 3.0, 0.0, w * 0.6 + act))
			_pose(tw, Vector3(110, -90, -40), null, Vector3(0, 690, 0), w * 0.6 + act, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
			tw.tween_callback(func(): _model.rotation_degrees.y = -30.0)
			tw.tween_callback(func(): _speed_light.visible = speed_timer > 0.0)


## Tırpan: iki elle çok geniş biçme; 3. vuruş tam tur, sert vuruş çekip biçme.
func _anim_scythe(tw: Tween, kind: String, step: int, w: float, act: float) -> void:
	match [kind, step]:
		["light", 0]:
			_pose(tw, Vector3(45, -110, -30), Vector3(55, -80, -10), Vector3(0, -55, 0), w)
			tw.tween_callback(_slash_arc.bind(-110.0, 110.0, 3.0, 4.0, act))
			_pose(tw, Vector3(45, 100, 25), Vector3(55, 120, 25), Vector3(0, 55, 0), act, Tween.TRANS_SINE)
		["light", 1]:
			_pose(tw, Vector3(50, 110, 30), Vector3(60, 130, 25), Vector3(0, 55, 0), w)
			tw.tween_callback(_slash_arc.bind(110.0, -110.0, 3.0, -4.0, act))
			_pose(tw, Vector3(50, -100, -25), Vector3(60, -80, -15), Vector3(0, -55, 0), act, Tween.TRANS_SINE)
		["light", 2]:
			_pose(tw, Vector3(45, -100, -30), Vector3(55, -75, -10), Vector3(0, -40, 0), w)
			tw.tween_callback(_slash_arc.bind(-180.0, 180.0, 3.2, 0.0, act))
			_pose(tw, Vector3(45, -100, -30), Vector3(55, -75, -10), Vector3(0, 320, 0), act, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
			tw.tween_callback(func(): _model.rotation_degrees.y = -40.0)
		_:
			# Tırpanı ileri uzatıp kendine doğru çekerek biçme
			_pose(tw, Vector3(100, 10, 0), Vector3(100, 30, 0), Vector3(-10, 0, 0), w, Tween.TRANS_SINE)
			tw.parallel().tween_callback(func(): _speed_light.visible = true)
			tw.tween_callback(_slash_arc.bind(120.0, -120.0, 3.4, 0.0, act))
			_pose(tw, Vector3(40, -110, -30), Vector3(50, -85, -15), Vector3(10, -60, 0), act, Tween.TRANS_EXPO)
			tw.tween_callback(func(): _speed_light.visible = speed_timer > 0.0)


func _anim_mage(tw: Tween, kind: String, step: int, w: float, act: float) -> void:
	match _attack.get("style", "staff"):
		"lantern":
			return _anim_lantern(tw, kind, step, w, act)
		"prism":
			return _anim_prism(tw, kind, step, w, act)
		"orb":
			return _anim_orb(tw, kind, step, w, act)
		"wand":
			return _anim_wand(tw, kind, step, w, act)
		"root":
			return _anim_root(tw, kind, step, w, act)
		"eye":
			return _anim_eye(tw, kind, step, w, act)
	if kind == "heavy" or step == 2:
		# Asayı iki elle yukarı kaldırıp ileri savurma
		tw.tween_property(_arm_r, "rotation_degrees", Vector3(160, 10, 0), w).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(_arm_l, "rotation_degrees", Vector3(150, -10, 0), w)
		tw.parallel().tween_property(_model, "rotation_degrees:x", 8.0, w)
		tw.parallel().tween_callback(func(): _speed_light.visible = true)
		tw.tween_property(_arm_r, "rotation_degrees", Vector3(85, 0, 0), act).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(_arm_l, "rotation_degrees", Vector3(80, 0, 0), act)
		tw.parallel().tween_property(_model, "rotation_degrees:x", -10.0, act)
		tw.tween_callback(func(): _speed_light.visible = speed_timer > 0.0)
	else:
		var arm := _arm_l if step == 1 else _arm_r
		tw.tween_property(arm, "rotation_degrees", Vector3(60, 0, 0), w).set_ease(Tween.EASE_OUT)
		tw.tween_property(arm, "rotation_degrees", Vector3(95, 0, 0), act)


## Fener Asası: feneri yandan savurup ışığı fırlatır; büyük atışta iki elle tepeden savurur.
func _anim_lantern(tw: Tween, kind: String, step: int, w: float, act: float) -> void:
	if kind == "heavy" or step == 2:
		_pose(tw, Vector3(175, -15, 0), Vector3(160, 15, 0), Vector3(10, 0, 0), w, Tween.TRANS_SINE)
		tw.parallel().tween_callback(func(): _speed_light.visible = true)
		_pose(tw, Vector3(70, 0, 0), Vector3(65, 10, 0), Vector3(-12, 0, 0), act, Tween.TRANS_BACK, Tween.EASE_IN)
		tw.tween_callback(func(): _speed_light.visible = speed_timer > 0.0)
	else:
		var side := 1.0 if step == 0 else -1.0
		_pose(tw, Vector3(70, 60 * side, 25 * side), null, Vector3(0, 25 * side, 0), w)
		_pose(tw, Vector3(95, -45 * side, -15 * side), null, Vector3(-4, -20 * side, 0), act, Tween.TRANS_QUAD, Tween.EASE_IN)


## Prizma Asa: asayı mızrak gibi öne dürter; üçlü ışında iki elle öne uzatıp gövdeyi büker.
func _anim_prism(tw: Tween, kind: String, step: int, w: float, act: float) -> void:
	if kind == "heavy" or step == 2:
		_pose(tw, Vector3(40, 10, 0), Vector3(45, -10, 0), Vector3(6, 0, 0), w, Tween.TRANS_SINE)
		_pose(tw, Vector3(98, 5, 0), Vector3(95, -15, 0), Vector3(-10, 0, 0), act, Tween.TRANS_EXPO, Tween.EASE_OUT)
	else:
		_pose(tw, Vector3(55, 0, 0), null, Vector3(4, 15 if step == 0 else -15, 0), w)
		_pose(tw, Vector3(100, 0, 0), null, Vector3(-6, 0, 0), act, Tween.TRANS_EXPO, Tween.EASE_OUT)


## Kehanet Küresi: tek elle hızlı itişler, iki el sırayla; büyük atışta iki el geriye çekilip birlikte iter.
func _anim_orb(tw: Tween, kind: String, step: int, w: float, act: float) -> void:
	if kind == "heavy" or step == 2:
		_pose(tw, Vector3(25, -20, 0), Vector3(25, 20, 0), Vector3(8, 0, 0), w)
		_pose(tw, Vector3(100, 15, 0), Vector3(100, -15, 0), Vector3(-8, 0, 0), act, Tween.TRANS_BACK, Tween.EASE_OUT)
	else:
		var arm := _arm_r if step == 0 else _arm_l
		var sgn := 1.0 if step == 0 else -1.0
		tw.tween_property(arm, "rotation_degrees", Vector3(45, 10 * sgn, 0), w).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(_model, "rotation_degrees:y", -12.0 * sgn, w)
		tw.tween_property(arm, "rotation_degrees", Vector3(100, -5 * sgn, 0), act).set_trans(Tween.TRANS_EXPO)
		tw.parallel().tween_property(_model, "rotation_degrees:y", 12.0 * sgn, act)


## Yıldız Değneği: bilekten çapraz şaklatmalar; büyük atışta havada yıldız çizip işaret eder.
func _anim_wand(tw: Tween, kind: String, step: int, w: float, act: float) -> void:
	if kind == "heavy" or step == 2:
		_pose(tw, Vector3(150, 40, 0), Vector3(20, 0, 0), null, w * 0.35)
		_pose(tw, Vector3(120, -40, 0), null, null, w * 0.3)
		_pose(tw, Vector3(160, 0, 0), null, null, w * 0.35)
		_pose(tw, Vector3(92, 0, 0), null, Vector3(-6, 0, 0), act, Tween.TRANS_EXPO, Tween.EASE_IN)
	else:
		var sgn := 1.0 if step == 0 else -1.0
		_pose(tw, Vector3(135, 35 * sgn, 0), null, Vector3(0, 10 * sgn, 0), w)
		_pose(tw, Vector3(85, -25 * sgn, 0), null, Vector3(0, -10 * sgn, 0), act, Tween.TRANS_EXPO, Tween.EASE_IN)


## Kül Kökü: asayı yandan savurur; büyük atışta havaya kaldırıp yere vurur.
func _anim_root(tw: Tween, kind: String, step: int, w: float, act: float) -> void:
	if kind == "heavy" or step == 2:
		_pose(tw, Vector3(170, 0, 0), Vector3(160, 0, 0), Vector3(12, 0, 0), w, Tween.TRANS_SINE)
		_pose(tw, Vector3(35, 0, 0), Vector3(40, 0, 0), Vector3(-14, 0, 0), act, Tween.TRANS_EXPO, Tween.EASE_IN)
		tw.tween_callback(func(): FX.ring(get_parent(), global_position + facing * 0.8, Color(1.0, 0.55, 0.2, 0.8), 1.6, 0.3))
	else:
		var sgn := 1.0 if step == 0 else -1.0
		_pose(tw, Vector3(110, 70 * sgn, 0), null, Vector3(0, 30 * sgn, 0), w)
		_pose(tw, Vector3(90, -40 * sgn, 0), null, Vector3(-5, -20 * sgn, 0), act, Tween.TRANS_QUAD, Tween.EASE_IN)


## Aurel'in Gözü: asayı öne doğrultur; huzmede iki elle başının üstünde tutar.
func _anim_eye(tw: Tween, kind: String, step: int, w: float, act: float) -> void:
	if kind == "heavy":
		_pose(tw, Vector3(178, 0, 0), Vector3(170, 10, 0), Vector3(-8, 0, 0), w, Tween.TRANS_SINE)
		tw.parallel().tween_callback(func(): _speed_light.visible = true)
		_pose(tw, Vector3(110, 0, 0), Vector3(105, 10, 0), Vector3(-4, 0, 0), act)
		tw.tween_interval(1.45)
		tw.tween_callback(func(): _speed_light.visible = speed_timer > 0.0)
	elif step == 2:
		_pose(tw, Vector3(160, 0, 0), Vector3(30, 0, 0), Vector3(6, 0, 0), w)
		_pose(tw, Vector3(95, 0, 0), null, Vector3(-8, 0, 0), act, Tween.TRANS_EXPO, Tween.EASE_IN)
	else:
		_pose(tw, Vector3(70, 20 if step == 0 else -20, 0), null, null, w)
		_pose(tw, Vector3(100, 0, 0), null, null, act, Tween.TRANS_EXPO, Tween.EASE_OUT)


func _anim_archer(tw: Tween, kind: String, step: int, w: float, act: float) -> void:
	match _attack.get("style", "bow"):
		"fast":
			return _anim_bow_fast(tw, kind, step, w, act)
		"horn":
			return _anim_bow_horn(tw, kind, step, w, act)
		"star":
			return _anim_bow_star(tw, kind, step, w, act)
		"crossbow":
			return _anim_crossbow(tw, kind, step, w, act)
		"whisper":
			return _anim_bow_whisper(tw, kind, step, w, act)
		"wings":
			return _anim_bow_wings(tw, kind, step, w, act)
	_anim_bow_basic(tw, kind, w, act)


## Yosun Yayı: sol kol yayı öne kaldırır (yay dikleşir), sağ kol kirişi geriye çeker, ok yaydan çıkar.
func _anim_bow_basic(tw: Tween, kind: String, w: float, act: float) -> void:
	var bow: Node3D = _model.get_node_or_null("ArmL/Bow")
	var pull := Vector3(92, -55, 0) if kind == "heavy" else Vector3(90, -45, 0)
	tw.tween_property(_arm_l, "rotation_degrees", Vector3(88, -8, 0), w * 0.45).set_ease(Tween.EASE_OUT)
	if bow:
		tw.parallel().tween_property(bow, "rotation_degrees", Vector3(-90, 0, 0), w * 0.45).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_method(_set_bow_draw, 0.0, 1.0, w).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_arm_r, "rotation_degrees", pull, w).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_model, "rotation_degrees:y", 20.0, w)
	if kind == "heavy":
		tw.parallel().tween_callback(func(): _speed_light.visible = true)
	# Bırakış: kiriş ileri fırlar, sağ el geriye savrulur
	tw.tween_callback(_set_bow_draw.bind(0.0))
	tw.tween_property(_arm_r, "rotation_degrees", Vector3(80, -70, 0), act)
	tw.tween_callback(func(): _speed_light.visible = speed_timer > 0.0)


## Ortak yay kaldırma + çekme. bow_rot: yayın son açısı (z ile yan yatırma), body: gövde pozu.
func _bow_raise(tw: Tween, arm_l: Vector3, bow_rot: Vector3, pull: Vector3, body: Vector3, w: float, draw := 1.0) -> void:
	var bow: Node3D = _model.get_node_or_null("ArmL/Bow")
	tw.tween_property(_arm_l, "rotation_degrees", arm_l, w * 0.45).set_ease(Tween.EASE_OUT)
	if bow:
		tw.parallel().tween_property(bow, "rotation_degrees", bow_rot, w * 0.45).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_method(_set_bow_draw, 0.0, draw, w).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_arm_r, "rotation_degrees", pull, w).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_model, "rotation_degrees", body, w)


## Kuzgun Kanadı: yarım çekişle seri atış; 3. atışta gövde yelpaze gibi süpürür.
func _anim_bow_fast(tw: Tween, kind: String, step: int, w: float, act: float) -> void:
	if kind == "light" and step == 2:
		_bow_raise(tw, Vector3(88, 25, 0), Vector3(-90, 0, 0), Vector3(90, -20, 0), Vector3(0, 45, 0), w, 0.8)
		tw.tween_callback(_set_bow_draw.bind(0.0))
		tw.tween_property(_model, "rotation_degrees:y", -5.0, act * 2.0).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(_arm_r, "rotation_degrees", Vector3(70, -75, 0), act)
		return
	var lean := -6.0 if step == 0 else 6.0
	_bow_raise(tw, Vector3(85, -5, 0), Vector3(-90, 0, 12), Vector3(88, -35, 0), Vector3(4, 15 + lean, 0), w, 0.65 if kind == "light" else 1.0)
	tw.tween_callback(_set_bow_draw.bind(0.0))
	tw.tween_property(_arm_r, "rotation_degrees", Vector3(85, -60, 0), act)


## Güneş Boynuzu: yay yana yatık, tam çekiş, bırakışta gövde geri sarsılır.
func _anim_bow_horn(tw: Tween, kind: String, step: int, w: float, act: float) -> void:
	var cant := -35.0 if kind == "light" and step != 2 else -10.0
	_bow_raise(tw, Vector3(86, -6, 0), Vector3(-90, 0, cant), Vector3(92, -60, 0), Vector3(-6, 25, 0), w)
	if kind == "heavy":
		tw.parallel().tween_callback(func(): _speed_light.visible = true)
	tw.tween_callback(_set_bow_draw.bind(0.0))
	tw.tween_property(_model, "rotation_degrees:x", 8.0, act * 0.5)
	tw.parallel().tween_property(_arm_r, "rotation_degrees", Vector3(95, -85, 0), act)
	tw.tween_property(_model, "rotation_degrees:x", 0.0, act * 0.5)
	tw.tween_callback(func(): _speed_light.visible = speed_timer > 0.0)


## Yıldız Kirişi: yayı biraz yukarı kaldırıp çeker, bırakınca sağ el yıldız gibi yukarı açılır.
func _anim_bow_star(tw: Tween, kind: String, step: int, w: float, act: float) -> void:
	var up := 100.0 if kind == "heavy" or step == 2 else 92.0
	_bow_raise(tw, Vector3(up, -8, 0), Vector3(-90, 0, 0), Vector3(up + 2.0, -50, 0), Vector3(-4, 20, 0), w)
	tw.tween_callback(_set_bow_draw.bind(0.0))
	tw.tween_property(_arm_r, "rotation_degrees", Vector3(150, -60, 20), act)


## Fenn'in Arbaleti: iki elle omuzda, çekiş yok; atışta tepme. Sert atışta üç tepme.
func _anim_crossbow(tw: Tween, kind: String, step: int, w: float, act: float) -> void:
	var bow: Node3D = _model.get_node_or_null("ArmL/Bow")
	tw.tween_property(_arm_l, "rotation_degrees", Vector3(86, -4, 0), w * 0.6).set_ease(Tween.EASE_OUT)
	if bow:
		tw.parallel().tween_property(bow, "rotation_degrees", Vector3(-90, 0, 0), w * 0.6)
	tw.parallel().tween_property(_arm_r, "rotation_degrees", Vector3(80, -28, 0), w * 0.6)
	tw.parallel().tween_property(_model, "rotation_degrees", Vector3(2, 8, 0), w * 0.6)
	tw.tween_interval(w * 0.4)
	var kicks := 3 if kind == "heavy" else 1
	for i in kicks:
		tw.tween_property(_model, "rotation_degrees:x", -9.0, 0.04)
		tw.parallel().tween_property(_arm_l, "rotation_degrees", Vector3(100, -4, 0), 0.04)
		tw.tween_property(_model, "rotation_degrees:x", 2.0, 0.12)
		tw.parallel().tween_property(_arm_l, "rotation_degrees", Vector3(86, -4, 0), 0.12)


## Fısıltı Yayı: uzun, sakin tam çekiş; öne eğilip nişan alır, bırakınca kol geniş açılır.
func _anim_bow_whisper(tw: Tween, kind: String, step: int, w: float, act: float) -> void:
	_bow_raise(tw, Vector3(90, -10, 0), Vector3(-90, 0, -5), Vector3(90, -70, 0), Vector3(8, 28, 0), w, 1.2 if kind == "heavy" else 1.0)
	if kind == "heavy":
		tw.parallel().tween_callback(func(): _speed_light.visible = true)
	tw.tween_callback(_set_bow_draw.bind(0.0))
	tw.tween_property(_arm_r, "rotation_degrees", Vector3(70, -110, 0), act * 1.5).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func(): _speed_light.visible = speed_timer > 0.0)


## Aurel'in Kanatları: kombo normal; sert atışta yay gökyüzüne doğrultulur (ok yağmuru).
func _anim_bow_wings(tw: Tween, kind: String, step: int, w: float, act: float) -> void:
	if kind == "heavy":
		_bow_raise(tw, Vector3(150, -6, 0), Vector3(-90, 0, 0), Vector3(150, -40, 0), Vector3(-14, 15, 0), w)
		tw.parallel().tween_callback(func(): _speed_light.visible = true)
		tw.tween_callback(_set_bow_draw.bind(0.0))
		tw.tween_property(_arm_r, "rotation_degrees", Vector3(120, -80, 0), act)
		tw.tween_callback(func(): _speed_light.visible = speed_timer > 0.0)
		return
	_bow_raise(tw, Vector3(88, -8, 0), Vector3(-90, 0, 0), Vector3(90, -48, 0), Vector3(0, 20 if step != 1 else 10, 0), w)
	tw.tween_callback(_set_bow_draw.bind(0.0))
	tw.tween_property(_arm_r, "rotation_degrees", Vector3(85, -75, 0), act)


func _set_bow_draw(amount: float) -> void:
	CharacterModel.set_bow_draw(_model, amount)


## Okun çıkış noktası: okçuda yayın çentiği, diğerlerinde karakterin önü.
func _shot_origin(dir: Vector3) -> Vector3:
	var bow: Node3D = _model.get_node_or_null("ArmL/Bow") if _model else null
	if bow and _arm_l.rotation_degrees.x > 45.0:
		var p := bow.global_position + dir * 0.3
		return Vector3(p.x, max(p.y, 0.6), p.z)
	return global_position + dir * 0.6 + Vector3(0, 1.0, 0)


func _anim_judge(tw: Tween, kind: String, step: int, w: float, act: float) -> void:
	match _attack.get("style", "oath"):
		"shadow":
			return _anim_judge_shadow(tw, kind, step, w, act)
		"crescent":
			return _anim_judge_crescent(tw, kind, step, w, act)
		"sickle":
			return _anim_judge_sickle(tw, kind, step, w, act)
		"scales":
			return _anim_judge_scales(tw, kind, step, w, act)
		"sunken":
			return _anim_judge_sunken(tw, kind, step, w, act)
		"verdict":
			return _anim_judge_verdict(tw, kind, step, w, act)
	_anim_judge_oath(tw, kind, step, w, act)


## Gölge Dişleri: kesik değil, şimşek gibi düz saplamalar; 3. vuruşta iki el art arda.
func _anim_judge_shadow(tw: Tween, kind: String, step: int, w: float, act: float) -> void:
	match [kind, step]:
		["light", 0], ["light", 1]:
			var arm := _arm_r if step == 0 else _arm_l
			var sgn := 1.0 if step == 0 else -1.0
			tw.tween_property(arm, "rotation_degrees", Vector3(30, 15 * sgn, 0), w)
			tw.parallel().tween_property(_model, "rotation_degrees:y", -15.0 * sgn, w)
			tw.tween_property(arm, "rotation_degrees", Vector3(95, -5 * sgn, 0), act).set_trans(Tween.TRANS_EXPO)
			tw.parallel().tween_property(_model, "rotation_degrees:y", 15.0 * sgn, act)
		["light", 2]:
			_pose(tw, Vector3(30, 10, 0), Vector3(30, -10, 0), Vector3(6, 0, 0), w)
			_pose(tw, Vector3(98, 0, 0), Vector3(25, -10, 0), Vector3(-6, 15, 0), act * 0.5, Tween.TRANS_EXPO)
			_pose(tw, Vector3(30, 10, 0), Vector3(98, 0, 0), Vector3(-6, -15, 0), act * 0.5, Tween.TRANS_EXPO)
		_:
			# Gölgeden atılma: çömel, iki şişi birden sapla
			_pose(tw, Vector3(-30, 10, 0), Vector3(-30, -10, 0), Vector3(20, 0, 0), w, Tween.TRANS_SINE)
			tw.parallel().tween_property(_model, "scale", Vector3(1.0, 0.85, 1.0), w)
			_pose(tw, Vector3(92, 5, 0), Vector3(92, -5, 0), Vector3(-20, 0, 0), act, Tween.TRANS_EXPO)
			tw.parallel().tween_property(_model, "scale", Vector3.ONE, act)
			tw.tween_callback(func(): FX.ring(get_parent(), global_position + facing * 1.5, Color(0.55, 0.4, 1.0, 0.7), 1.0, 0.2))


## Hilal Pençeleri: geniş yay çizen kesikler; 3. vuruşta ve sert vuruşta kendi çevresinde döner.
func _anim_judge_crescent(tw: Tween, kind: String, step: int, w: float, act: float) -> void:
	if kind == "heavy" or step == 2:
		var turns := 2.0 if kind == "heavy" else 1.0
		_pose(tw, Vector3(80, 80, 30), Vector3(80, -80, -30), Vector3(0, -30, 0), w)
		tw.tween_callback(_slash_arc.bind(-180.0, 180.0, 2.6, 5.0, act))
		tw.tween_property(_model, "rotation_degrees:y", 360.0 * turns - 30.0, act * turns).set_trans(Tween.TRANS_QUAD)
		tw.tween_callback(func(): _model.rotation_degrees.y = 0.0)
		return
	var sgn := 1.0 if step == 0 else -1.0
	var arm := _arm_r if step == 0 else _arm_l
	tw.tween_property(arm, "rotation_degrees", Vector3(70, -90 * sgn, -20 * sgn), w)
	tw.parallel().tween_property(_model, "rotation_degrees:y", 25.0 * sgn, w)
	tw.tween_callback(_slash_arc.bind(-80.0 * sgn, 80.0 * sgn, 2.3, 15.0 * sgn, act))
	tw.tween_property(arm, "rotation_degrees", Vector3(70, 80 * sgn, 20 * sgn), act).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_model, "rotation_degrees:y", -25.0 * sgn, act)


## Zincir Orakları: orak zincirle başın üstünde döner, uzağa savrulur; 3. vuruşta iki orak geri çekilir.
func _anim_judge_sickle(tw: Tween, kind: String, step: int, w: float, act: float) -> void:
	match [kind, step]:
		["light", 0], ["light", 1]:
			var sgn := 1.0 if step == 0 else -1.0
			var arm := _arm_r if step == 0 else _arm_l
			tw.tween_property(arm, "rotation_degrees", Vector3(170, -40 * sgn, 0), w)
			tw.tween_callback(_slash_arc.bind(-50.0 * sgn, 50.0 * sgn, 3.4, 60.0 * sgn, act))
			tw.tween_property(arm, "rotation_degrees", Vector3(90, 30 * sgn, 0), act).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		["light", 2]:
			_pose(tw, Vector3(100, 10, 0), Vector3(100, -10, 0), Vector3(-4, 0, 0), w)
			tw.tween_callback(_slash_arc.bind(-40.0, 40.0, 3.6, 0.0, act))
			_pose(tw, Vector3(30, -50, 0), Vector3(30, 50, 0), Vector3(10, 0, 0), act, Tween.TRANS_BACK, Tween.EASE_IN)
		_:
			# İki orak başın üstünde döner, sonra çevreye savrulur
			_pose(tw, Vector3(175, 0, 0), Vector3(175, 0, 0), null, w * 0.5)
			tw.tween_property(_model, "rotation_degrees:y", 180.0, w * 0.5)
			tw.tween_callback(_slash_arc.bind(-180.0, 180.0, 3.6, 0.0, act))
			_pose(tw, Vector3(90, 90, 0), Vector3(90, -90, 0), Vector3(0, 360, 0), act, Tween.TRANS_LINEAR)
			tw.tween_callback(func(): _model.rotation_degrees.y = 0.0)


## Terazi Hançerleri: altın ve gümüş sırayla yukarıdan iner; sert vuruşta iki hançer X çizer.
func _anim_judge_scales(tw: Tween, kind: String, step: int, w: float, act: float) -> void:
	match [kind, step]:
		["light", 0], ["light", 1]:
			var arm := _arm_r if step == 0 else _arm_l
			var sgn := 1.0 if step == 0 else -1.0
			tw.tween_property(arm, "rotation_degrees", Vector3(165, 10 * sgn, 0), w)
			tw.tween_callback(_slash_arc.bind(10.0 * sgn, -10.0 * sgn, 2.2, 90.0, act))
			tw.tween_property(arm, "rotation_degrees", Vector3(45, -10 * sgn, 0), act).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		["light", 2]:
			_pose(tw, Vector3(160, 30, 0), Vector3(40, -20, 0), Vector3(4, 0, 0), w * 0.5)
			_pose(tw, Vector3(40, -20, 0), Vector3(160, -30, 0), null, w * 0.5, Tween.TRANS_EXPO)
			tw.tween_callback(_slash_arc.bind(-20.0, 20.0, 2.4, 90.0, act))
			_pose(tw, Vector3(40, 20, 0), Vector3(40, -20, 0), Vector3(-10, 0, 0), act, Tween.TRANS_EXPO, Tween.EASE_IN)
		_:
			_pose(tw, Vector3(150, -40, 30), Vector3(150, 40, -30), Vector3(8, 0, 0), w)
			tw.tween_callback(_slash_arc.bind(-50.0, 50.0, 2.6, 45.0, act))
			tw.tween_callback(_slash_arc.bind(50.0, -50.0, 2.6, -45.0, act))
			_pose(tw, Vector3(50, 40, -10), Vector3(50, -40, 10), Vector3(-14, 0, 0), act, Tween.TRANS_EXPO, Tween.EASE_IN)


## Batık Dişler: canavar ısırığı gibi; bir el yukarıdan bir el aşağıdan kapanır.
func _anim_judge_sunken(tw: Tween, kind: String, step: int, w: float, act: float) -> void:
	match [kind, step]:
		["light", 0], ["light", 1]:
			var arm := _arm_r if step == 0 else _arm_l
			tw.tween_property(arm, "rotation_degrees", Vector3(170, 0, 0), w)
			tw.parallel().tween_property(_model, "rotation_degrees:x", 8.0, w)
			tw.tween_property(arm, "rotation_degrees", Vector3(55, 0, 0), act).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(_model, "rotation_degrees:x", -10.0, act)
		_:
			# Çene: sağ yukarıdan, sol aşağıdan kapanır
			var big := kind == "heavy"
			_pose(tw, Vector3(170, 10, 0), Vector3(-20, -10, 0), Vector3(12 if big else 6, 0, 0), w, Tween.TRANS_SINE)
			tw.tween_callback(_slash_arc.bind(0.0, 0.0, 2.3, 90.0, act))
			_pose(tw, Vector3(80, 5, 0), Vector3(80, -5, 0), Vector3(-18 if big else -10, 0, 0), act, Tween.TRANS_EXPO, Tween.EASE_IN)
			tw.tween_callback(func(): FX.ring(get_parent(), global_position + facing * 1.4, Color(0.55, 0.95, 0.35, 0.7), 1.1, 0.25))


## Aurel'in Hükmü: zarif, dönerek kesikler; sert vuruşta havaya sıçrayıp iki ışık namlusuyla iner.
func _anim_judge_verdict(tw: Tween, kind: String, step: int, w: float, act: float) -> void:
	match [kind, step]:
		["light", 0], ["light", 1]:
			var sgn := 1.0 if step == 0 else -1.0
			var arm := _arm_r if step == 0 else _arm_l
			tw.tween_property(arm, "rotation_degrees", Vector3(110, -60 * sgn, -20 * sgn), w)
			tw.tween_callback(_slash_arc.bind(-70.0 * sgn, 70.0 * sgn, 2.5, 30.0 * sgn, act))
			tw.tween_property(arm, "rotation_degrees", Vector3(40, 60 * sgn, 20 * sgn), act).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(_model, "rotation_degrees:y", -40.0 * sgn, act)
		["light", 2]:
			_pose(tw, Vector3(90, 90, 0), Vector3(90, -90, 0), Vector3(0, -20, 0), w)
			tw.tween_callback(_slash_arc.bind(-120.0, 120.0, 2.7, 0.0, act))
			_pose(tw, Vector3(90, -60, 0), Vector3(90, 60, 0), Vector3(0, 340, 0), act, Tween.TRANS_QUAD)
			tw.tween_callback(func(): _model.rotation_degrees.y = 0.0)
		_:
			_pose(tw, Vector3(175, 20, 0), Vector3(175, -20, 0), Vector3(-15, 0, 0), w, Tween.TRANS_SINE)
			tw.parallel().tween_callback(func(): _speed_light.visible = true)
			_pose(tw, Vector3(70, 0, 0), Vector3(70, 0, 0), Vector3(22, 0, 0), act, Tween.TRANS_EXPO, Tween.EASE_IN)
			tw.tween_callback(func():
				FX.ring(get_parent(), global_position + facing * 1.6, Color(1.0, 0.92, 0.6, 0.9), 1.8, 0.3)
				_speed_light.visible = speed_timer > 0.0)


func _anim_judge_oath(tw: Tween, kind: String, step: int, w: float, act: float) -> void:
	match [kind, step]:
		["light", 0]:
			tw.tween_property(_arm_r, "rotation_degrees", Vector3(50, -70, -10), w)
			tw.tween_callback(_slash_arc.bind(-60.0, 60.0, 2.0, 10.0, act))
			tw.tween_property(_arm_r, "rotation_degrees", Vector3(50, 60, 10), act).set_ease(Tween.EASE_OUT)
		["light", 1]:
			tw.tween_property(_arm_l, "rotation_degrees", Vector3(50, 70, 10), w)
			tw.tween_callback(_slash_arc.bind(60.0, -60.0, 2.0, -10.0, act))
			tw.tween_property(_arm_l, "rotation_degrees", Vector3(50, -60, -10), act).set_ease(Tween.EASE_OUT)
		["light", 2]:
			tw.tween_property(_arm_r, "rotation_degrees", Vector3(120, 40, 0), w)
			tw.parallel().tween_property(_arm_l, "rotation_degrees", Vector3(120, -40, 0), w)
			tw.tween_callback(_slash_arc.bind(-75.0, 75.0, 2.4, 35.0, act))
			tw.tween_callback(_slash_arc.bind(75.0, -75.0, 2.4, -35.0, act))
			tw.tween_property(_arm_r, "rotation_degrees", Vector3(40, -50, 0), act).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(_arm_l, "rotation_degrees", Vector3(40, 50, 0), act)
		_:
			# Saplama: iki hançer öne, gövde ileri atılır
			tw.tween_property(_arm_r, "rotation_degrees", Vector3(40, 0, 0), w)
			tw.parallel().tween_property(_arm_l, "rotation_degrees", Vector3(40, 0, 0), w)
			tw.parallel().tween_property(_model, "rotation_degrees:x", 10.0, w)
			tw.tween_property(_arm_r, "rotation_degrees", Vector3(95, 0, 0), act).set_trans(Tween.TRANS_EXPO)
			tw.parallel().tween_property(_arm_l, "rotation_degrees", Vector3(95, 0, 0), act)
			tw.parallel().tween_property(_model, "rotation_degrees:x", -16.0, act)
			tw.tween_callback(func(): FX.ring(get_parent(), global_position + facing * 2.0, Color(accent, 0.7), 1.2, 0.2))


func _rest_pose() -> void:
	if _anim:
		_anim.kill()
	_anim = create_tween().set_parallel(true)
	_anim.tween_property(_arm_r, "rotation_degrees", Vector3.ZERO, 0.15)
	_anim.tween_property(_arm_l, "rotation_degrees", Vector3.ZERO, 0.15)
	_anim.tween_property(_model, "rotation_degrees", Vector3.ZERO, 0.15)
	_anim.tween_property(_model, "scale", Vector3.ONE, 0.15)
	var bow: Node3D = _model.get_node_or_null("ArmL/Bow")
	if bow:
		_anim.tween_property(bow, "rotation_degrees", Vector3.ZERO, 0.15)
		_set_bow_draw(0.0)


## Silahın arkasında bıraktığı yarım ay şeklinde ışık izi.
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
		# Silahın ucuna doğru kalınlaşan iz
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
	var col := Color(1.0, 0.9, 0.55, 0.6) if class_id == "kutsal_savasci" else Color(accent.lightened(0.3), 0.6)
	var mat := FX.glow_material(col)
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
	if mounted:
		dismount()
	if aura_timer > 0.0:
		amount *= 1.0 - _aura_reduction
	amount = _perk_damage_taken(amount)
	if amount < 0.0:
		_invuln = 0.4
		return
	if has_perk("ofke"):
		_rage_timer = 3.0
	# Işık Kalkanı önce hasarı emer
	if shield_timer > 0.0 and shield_hp > 0.0:
		var absorbed: float = min(shield_hp, amount)
		shield_hp -= absorbed
		amount -= absorbed
		FX.ring(get_parent(), global_position, Color(0.6, 0.8, 1.0, 0.6), 1.4, 0.2)
		Sound.play("shield", -3.0, 1.3)
		if shield_hp <= 0.0:
			shield_timer = 0.0
			if has_perk("shield_nova"):
				_nova(global_position, 3.0, 30.0, Color(0.6, 0.8, 1.0, 0.8))
	if not has_perk("kaya"):
		velocity += from_dir * 8.0
	if amount <= 0.0:
		_invuln = 0.3
		return
	if health - amount <= 0.0 and has_perk("olumsuz") and _undying_cd <= 0.0:
		amount = health - 1.0
		_undying_cd = 90.0
		FX.float_text(get_parent(), global_position, "Ölümsüz!", Color(1.0, 0.5, 0.3))
		FX.ring(get_parent(), global_position, Color(1.0, 0.5, 0.3, 0.8), 2.5, 0.5, true)
	health = max(health - amount, 0.0)
	if has_perk("ikinci_nefes") and _wind_cd <= 0.0 and health > 0.0 and health < max_health * 0.25:
		_wind_cd = 60.0
		_wind_t = 5.0
		FX.ring(get_parent(), global_position, Color(0.5, 1.0, 0.6, 0.8), 2.0, 0.5, true)
	_invuln = 0.8
	Sound.play("player_death" if health <= 0.0 else "hurt")
	health_changed.emit(health, max_health)
	if camera and camera.has_method("shake"):
		camera.shake(0.3)
	if health <= 0.0:
		_dead = true
		_visual.visible = true
		_dash_timer = 0.0
		velocity = Vector3.ZERO
		var tw := create_tween()
		tw.tween_property(_visual, "rotation_degrees:x", -90.0, 0.4)
		died.emit()


func heal(amount: float) -> void:
	if has_perk("aziz"):
		amount *= 1.3
	health = min(health + amount, max_health)
	health_changed.emit(health, max_health)


# ---------------------------------------------------------------- Ganimet, iksir, yeniden doğma

func add_loot(kind: String, amount: int) -> void:
	Sound.play("pickup", 4.0 if kind == "shard" else 0.0, 0.8 if kind == "shard" else 1.0)
	if kind == "shard":
		shards += amount
	else:
		ash += amount
	inventory_changed.emit()


func use_potion() -> void:
	if _dead or potions <= 0 or _potion_cd > 0.0 or health >= max_health:
		return
	potions -= 1
	_potion_cd = POTION_CD
	Sound.play("potion")
	heal(max_health * POTION_HEAL * (1.25 if has_perk("sifaci_el") else 1.0))
	if has_perk("teselli"):
		_solace_timer = 4.0
	if has_perk("bagislama"):
		_nova(global_position, 3.0, 25.0, Color(0.5, 1.0, 0.6, 0.8), 2.0)
	FX.ring(get_parent(), global_position, Color(1.0, 0.35, 0.4, 0.7), 1.4, 0.5, true)
	inventory_changed.emit()


## Yavaşlatma uygula (en güçlüsü geçerli olur).
func apply_slow(mult: float, time: float) -> void:
	slow_mult = mult if slow_timer <= 0.0 else minf(slow_mult, mult)
	slow_timer = maxf(slow_timer, time)


## Zehir: saldırılar sayacı doldurur; dolunca POISON_TIME sn can kaybı (öldürmez, 1 canda durur).
func add_poison(amount: float) -> void:
	if _dead or poisoned_t > 0.0 or amount <= 0.0:
		return
	poison = minf(poison + amount, POISON_MAX)
	_poison_calm = 2.0
	if poison >= POISON_MAX:
		poison = 0.0
		poisoned_t = POISON_TIME
		FX.float_text(get_parent(), global_position + Vector3(0, 2.2, 0), "Zehirlendin!", Color(0.55, 1.0, 0.35))
	poison_changed.emit(poison / POISON_MAX, poisoned_t > 0.0)


func _update_poison(delta: float) -> void:
	if poisoned_t > 0.0:
		poisoned_t -= delta
		if health > 1.0:
			health = maxf(health - POISON_DPS * delta, 1.0)
			health_changed.emit(health, max_health)
		if poisoned_t <= 0.0:
			poison_changed.emit(0.0, false)
	elif poison > 0.0:
		_poison_calm -= delta
		if _poison_calm <= 0.0:
			poison = maxf(poison - POISON_DECAY * delta, 0.0)
			poison_changed.emit(poison / POISON_MAX, false)


## Zıpkın zinciri: oyuncuyu bir noktaya doğru çeker.
func apply_pull(to_pos: Vector3, speed := 16.0) -> void:
	if _dead:
		return
	var d := to_pos - global_position
	d.y = 0
	var dist := d.length()
	if dist < 1.6:
		return
	dismount()
	_pull_vel = d / dist * speed
	_pull_timer = (dist - 1.4) / speed


## Can emme (Sülük): dokunulmazlık ve sarsıntı olmadan, öldürmez (1 canda durur).
func drain(amount: float) -> void:
	if _dead or health <= 1.0:
		return
	health = maxf(health - amount, 1.0)
	health_changed.emit(health, max_health)


func is_dashing() -> bool:
	return _dash_timer > 0.0


func is_airborne() -> bool:
	return not on_ground


func refill_potions() -> void:
	potions = potion_max
	inventory_changed.emit()


## Ölünce Ocak'ta uyanma: can dolar, taşınan Kül özünün yarısı kaybolur (T). Döndürür: kaybedilen kül.
func revive(pos: Vector3) -> int:
	var lost := ash / 2
	ash -= lost
	dismount()
	_dead = false
	health = max_health
	_invuln = 1.5
	velocity = Vector3.ZERO
	global_position = pos
	_vy = 0.0
	cam_y = pos.y
	_visual.rotation_degrees.x = 0.0
	_visual.visible = true
	_attack = {}
	_rest_pose()
	refill_potions()
	poison = 0.0
	poisoned_t = 0.0
	poison_changed.emit(0.0, false)
	health_changed.emit(health, max_health)
	return lost


# ---------------------------------------------------------------- Kayıt

func save_state() -> Dictionary:
	return {
		"class_id": class_id, "level": level, "xp": xp, "skill_points": skill_points,
		"skill_levels": skill_levels.duplicate(), "ash": ash, "shards": shards,
		"potion_max": potion_max, "has_mount": has_mount, "weapon_level": weapon_level,
		"weapon_id": weapon_id, "owned_weapons": owned_weapons.duplicate(),
		"attrs": attrs.duplicate(), "virtues": virtues.duplicate(true), "skill_mods": skill_mods.duplicate(true),
	}


func load_state(d: Dictionary) -> void:
	level = clampi(int(d.get("level", 1)), 1, AttackData.MAX_CHAR_LEVEL)
	xp = int(d.get("xp", 0))
	skill_points = int(d.get("skill_points", 0))
	var sl: Dictionary = d.get("skill_levels", {})
	for i in skill_order.size():
		var id: String = skill_order[i]
		var v := int(sl.get(id, 0))
		if level >= SkillData.UNLOCK[i]:
			v = max(v, 1)
		skill_levels[id] = clampi(v, 0, SkillData.MAX_LEVEL)
	ash = int(d.get("ash", 0))
	shards = int(d.get("shards", 0))
	potion_max = int(d.get("potion_max", 3))
	potions = potion_max
	has_mount = bool(d.get("has_mount", false))
	weapon_level = clampi(int(d.get("weapon_level", 0)), 0, WEAPON_MAX)
	if WeaponData.has_weapons(class_id):
		var start: String = WeaponData.START[class_id]
		owned_weapons = [start]
		for w in d.get("owned_weapons", []):
			var wid := str(w)
			if WeaponData.WEAPONS.has(wid) and WeaponData.class_of(wid) == class_id and not owned_weapons.has(wid):
				owned_weapons.append(wid)
		var eq := str(d.get("weapon_id", start))
		equip_weapon(eq if owned_weapons.has(eq) else start)
	var sa: Dictionary = d.get("attrs", {})
	for k in attrs:
		attrs[k] = clampi(int(sa.get(k, 0)), 0, TreeData.ATTR_MAX)
	var sv: Dictionary = d.get("virtues", {})
	for k in virtues:
		virtues[k] = []
		var v = sv.get(k, [])
		if v is Array:
			# kademe sırasıyla geçerli düğümler
			for t in mini(v.size(), TreeData.TIER_LEVEL.size()):
				var ok := false
				for n in TreeData.tier_nodes(k, t):
					if n["id"] == str(v[t]):
						ok = true
				if not ok:
					break
				virtues[k].append(str(v[t]))
		else:
			# eski kayıt (düğüm sayısı): her kademede ilk seçenek
			for t in clampi(int(v), 0, 3):
				virtues[k].append(TreeData.tier_nodes(k, t)[0]["id"])
	skill_mods.clear()
	var sm: Dictionary = d.get("skill_mods", {})
	for id in skill_order:
		var arr = sm.get(id, [])
		if not (arr is Array):
			continue
		var keep := []
		for t in mini(arr.size(), 2):
			if skill_levels[id] < SkillData.MOD_LEVELS[t]:
				break
			var ok := false
			for o in SkillData.SKILL_MODS.get(id, [[], []])[t]:
				if o["id"] == str(arr[t]):
					ok = true
			if not ok:
				break
			keep.append(str(arr[t]))
		if not keep.is_empty():
			skill_mods[id] = keep
	if attr_points() < 0 or virtue_points() < 0:  # bozuk kayıt: puanları geri ver
		for k in attrs:
			attrs[k] = 0
		for k in virtues:
			virtues[k] = []
	recalc_stats()
	health = max_health
	health_changed.emit(health, max_health)
	inventory_changed.emit()
	xp_changed.emit(xp, AttackData.xp_needed(level), level)


# ---------------------------------------------------------------- Binek

func toggle_mount() -> void:
	if mounted:
		dismount()
		return
	if _dead:
		return
	if not has_mount:
		FX.float_text(get_parent(), global_position, "Henüz bineğin yok", Color(1, 1, 1, 0.85), 0.0016)
		return
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.global_position.distance_to(global_position) < MOUNT_SAFE_DIST:
			FX.float_text(get_parent(), global_position, "Yakında düşman var", Color(1, 0.7, 0.6), 0.0016)
			return
	if _mount_node == null:
		_mount_node = MountModel.build()
		_mount_node.scale = Vector3.ONE * 1.2
		_visual.add_child(_mount_node)
	_mount_node.visible = true
	mounted = true
	_attack = {}
	_rest_pose()
	_model.position.y = 0.78
	# Bacaklar eyere otursun
	FX.ring(get_parent(), global_position, Color(1.0, 0.55, 0.25, 0.7), 2.2, 0.4)
	if camera:
		camera.create_tween().tween_property(camera, "size", camera.view_size * 1.25, 0.5)


func dismount() -> void:
	if not mounted:
		return
	mounted = false
	if _mount_node:
		_mount_node.visible = false
	_model.position.y = 0.0
	FX.ring(get_parent(), global_position, Color(1.0, 0.55, 0.25, 0.5), 1.6, 0.3)
	if camera:
		camera.create_tween().tween_property(camera, "size", camera.view_size, 0.4)


# ---------------------------------------------------------------- Deneyim ve seviye

func add_xp(amount: int) -> void:
	if level >= AttackData.MAX_CHAR_LEVEL:
		return
	xp += amount
	while level < AttackData.MAX_CHAR_LEVEL and xp >= AttackData.xp_needed(level):
		xp -= AttackData.xp_needed(level)
		_level_up()
	if level >= AttackData.MAX_CHAR_LEVEL:
		xp = 0
	xp_changed.emit(xp, AttackData.xp_needed(level), level)


func _level_up() -> void:
	level += 1
	Sound.play("level_up")
	recalc_stats()
	health = max_health
	health_changed.emit(health, max_health)
	skill_points += 1
	var unlocked := ""
	for i in skill_order.size():
		var id: String = skill_order[i]
		if skill_levels[id] == 0 and level >= SkillData.UNLOCK[i]:
			skill_levels[id] = 1
			unlocked = SkillData.SKILLS[id]["name"]
	FX.ring(get_parent(), global_position, Color(1.0, 0.9, 0.5, 0.8), 3.0, 0.6, true)
	FX.float_text(get_parent(), global_position, "Seviye %d!" % level, Color(1.0, 0.88, 0.4))
	leveled_up.emit(level, unlocked)


## Yetenek puanı harcayarak yeteneği bir seviye yükseltir (açılmış olmalı, en fazla 5).
func spend_point(id: String) -> bool:
	if skill_points <= 0 or not skill_levels.has(id):
		return false
	var l: int = skill_levels[id]
	if l <= 0 or l >= SkillData.MAX_LEVEL:
		return false
	skill_levels[id] = l + 1
	skill_points -= 1
	return true


## Test: bir sonraki seviyeye atla.
func debug_level_up() -> void:
	add_xp(AttackData.xp_needed(level) - xp)


# ---------------------------------------------------------------- Yetenekler

func skill_stats(id: String) -> Dictionary:
	var base: Dictionary = SkillData.SKILLS[id]["levels"][max(skill_levels[id], 1) - 1]
	return SkillData.apply_mods(id, base, skill_mods.get(id, []))


## HUD için etkin güçlendirmeler: [{icon, time}]
func active_buffs() -> Array:
	var out := []
	if speed_timer > 0.0:
		out.append({"icon": "speed", "time": speed_timer})
	if aura_timer > 0.0:
		out.append({"icon": "aura", "time": aura_timer})
	if shield_timer > 0.0:
		out.append({"icon": "shield", "time": shield_timer})
	if crit_timer > 0.0:
		out.append({"icon": "eye", "time": crit_timer})
	if step_timer > 0.0:
		out.append({"icon": "step", "time": step_timer})
	return out


func _update_skills(delta: float) -> void:
	for i in skill_order.size():
		var id: String = skill_order[i]
		skill_cooldowns[id] = max(skill_cooldowns[id] - delta, 0.0)
		if Input.is_action_just_pressed(SkillData.ACTIONS[i]) and skill_cooldowns[id] <= 0.0 and skill_levels[id] > 0:
			dismount()
			if _cast(id):
				Sound.play("holy", 0.0, 1.0 + 0.08 * i)
				skill_cooldowns[id] = skill_stats(id)["cooldown"] * cooldown_mult()
				if _cd_reset:
					_cd_reset = false
					skill_cooldowns[id] = 0.0
				if has_perk("bilge") and randf() < 0.15:
					skill_cooldowns[id] = 0.0
					FX.float_text(get_parent(), global_position, "Bilge!", Color(0.8, 0.85, 1.0))
				if has_perk("odak"):
					heal(3.0)
				if has_perk("zaman_bukumu"):
					for other in skill_order:
						if other != id:
							skill_cooldowns[other] = max(skill_cooldowns[other] - 1.5, 0.0)
	if Input.is_action_just_pressed("skill_level_up"):
		debug_level_up()

	if speed_timer > 0.0:
		speed_timer = max(speed_timer - delta, 0.0)
		_speed_light.visible = speed_timer > 0.0
	if aura_timer > 0.0:
		aura_timer = max(aura_timer - delta, 0.0)
	if shield_timer > 0.0:
		shield_timer = max(shield_timer - delta, 0.0)
	crit_timer = max(crit_timer - delta, 0.0)
	step_timer = max(step_timer - delta, 0.0)
	_aura_mesh.visible = aura_timer > 0.0 or shield_timer > 0.0
	if _aura_mesh.visible:
		_aura_mesh.rotation.y += delta
		_aura_mat.albedo_color = Color(0.55, 0.78, 1.0, 0.3) if shield_timer > 0.0 else Color(1.0, 0.85, 0.3, 0.28)


## Yeteneği kullanır. false dönerse (ör. hedef yok) bekleme süresi başlamaz.
func _cast(id: String) -> bool:
	var st := skill_stats(id)
	var root := get_parent()
	match id:
		# ---------------- Kutsal Savaşçı
		"divine_speed":
			_speed_bonus = st["bonus"]
			speed_timer = st["duration"]
			_speed_light.visible = true
			FX.ring(root, global_position, Color(1.0, 0.9, 0.5, 0.7), 1.8, 0.35)
			if has_perk("speed_invuln"):
				_invuln = max(_invuln, 1.0)
		"divine_heal":
			heal(st["heal"])
			FX.ring(root, global_position, Color(0.4, 1.0, 0.5, 0.7), 1.5, 0.5, true)
			if has_perk("heal_burst"):
				_nova(global_position, 3.0, 20.0, Color(0.5, 1.0, 0.6, 0.8))
			if has_perk("heal_ward"):
				_solace_timer = 4.0
		"light_burst":
			_light_burst(st["damage"], st["radius"])
			if has_perk("burst_double"):
				var d2: float = st["damage"] * 0.5
				var r2: float = st["radius"]
				get_tree().create_timer(0.6).timeout.connect(func():
					if is_instance_valid(self) and not _dead:
						_light_burst(d2, r2))
		"guardian_aura":
			_aura_reduction = st["reduction"]
			aura_timer = st["duration"]
			FX.ring(root, global_position, Color(1.0, 0.8, 0.3, 0.6), st["radius"], 0.4)
			for enemy in get_tree().get_nodes_in_group("enemies"):
				var to: Vector3 = global_position - enemy.global_position
				to.y = 0
				if to.length() <= st["radius"] and enemy.has_method("pull_toward"):
					enemy.pull_toward(global_position)
		# ---------------- Işık Büyücüsü
		"holy_blink":
			var target := _aim_point(st["distance"])
			var motion := target - global_position
			motion.y = 0
			if motion.length() < 0.5:
				motion = facing * st["distance"]
			FX.blast(root, global_position + Vector3(0, 0.9, 0), Color(accent, 0.45), 0.9)
			if has_perk("blink_burst"):
				_nova(global_position, 2.5, 25.0, Color(accent, 0.8))
			if has_perk("blink_haste"):
				_speed_bonus = 0.25
				speed_timer = 3.0
			move_and_collide(motion)  # duvarın içine ışınlanmasın
			snap_to_ground(2.0)
			_invuln = max(_invuln, 0.25)
			FX.ring(root, global_position, Color(accent, 0.7), 1.6, 0.3)
		"light_shield":
			shield_hp = st["absorb"]
			shield_timer = st["duration"]
			FX.ring(root, global_position, Color(0.6, 0.8, 1.0, 0.7), 1.8, 0.35, true)
		"holy_fireball":
			var dir := facing
			var aim := _aim_point(14.0) - global_position
			aim.y = 0
			if aim.length() > 0.5:
				dir = aim.normalized()
			facing = dir
			for ang in ([-0.3, 0.0, 0.3] if has_perk("fireball_triple") else [0.0]):
				_spawn_projectile(dir.rotated(Vector3.UP, ang), st["damage"], {"speed": 15.0, "range": 14.0, "shape": "orb", "size": 0.4, "explode": st["radius"]}, 1.8, Color(1.0, 0.65, 0.25))
			_cast_pose()
		"sky_rain":
			_spawn_area(_aim_point(12.0), st["radius"], st["dps"], st["duration"], "rain", Color(0.7, 0.85, 1.0))
			_cast_pose()
		# ---------------- Işık Okçusu
		"wind_step":
			var back := -facing
			_start_dash(back, st["distance"] / 0.18, 0.18)
			if has_perk("step_volley"):
				for ang in [-0.25, 0.0, 0.25]:
					_spawn_projectile(facing.rotated(Vector3.UP, ang), 15.0, {"speed": 34.0, "range": 18.0, "shape": "arrow"}, 0.8, Color(1.0, 0.95, 0.6))
			if st["speed"] > 0.0:
				_speed_bonus = st["speed"]
				speed_timer = 2.0
			FX.ring(root, global_position, Color(accent, 0.6), 1.5, 0.3)
		"holy_arrow":
			for ang in ([-0.2, 0.0, 0.2] if has_perk("arrow_multi") else [0.0]):
				_spawn_projectile(facing.rotated(Vector3.UP, ang), st["damage"], {"speed": 40.0, "range": 24.0, "shape": "arrow", "pierce": st["pierce"]}, 1.5, Color(1.0, 0.95, 0.6))
			_cast_pose()
		"arrow_rain":
			_spawn_area(_aim_point(14.0), st["radius"], st["dps"], st["duration"], "rain", accent)
			_cast_pose()
		"hawk_eye":
			_crit_bonus = st["crit"]
			crit_timer = st["duration"]
			FX.ring(root, global_position, Color(accent, 0.7), 2.0, 0.4, true)
		# ---------------- İlahi Yargıç
		"light_step":
			var e := _enemy_near_aim(st["range"])
			if e == null:
				FX.float_text(root, global_position, "Hedef yok", Color(1, 1, 1, 0.8), 0.0016)
				return false
			FX.blast(root, global_position + Vector3(0, 0.9, 0), Color(accent, 0.45), 0.9)
			var fwd: Vector3 = e.forward() if e.has_method("forward") else (global_position - e.global_position).normalized()
			global_position = e.global_position - fwd * (e.radius + 0.9)
			snap_to_ground(2.0)
			var to: Vector3 = e.global_position - global_position
			to.y = 0
			if to.length() > 0.01:
				facing = to.normalized()
				_visual.rotation.y = atan2(-facing.x, -facing.z)
			_step_bonus = st["bonus"]
			step_timer = 3.0
			_invuln = max(_invuln, 1.0 if has_perk("step_invuln") else 0.3)
			FX.ring(root, global_position, Color(accent, 0.7), 1.4, 0.3)
		"judgment_mark":
			var e := _enemy_near_aim(TARGET_RANGE)
			if e == null:
				FX.float_text(root, global_position, "Hedef yok", Color(1, 1, 1, 0.8), 0.0016)
				return false
			e.apply_mark(st["amp"], st["duration"])
			FX.bolt(root, e.global_position, Color(accent, 0.8), 0.12)
			if has_perk("mark_spread"):
				var near := []
				for o in get_tree().get_nodes_in_group("enemies"):
					if o != e and o.has_method("apply_mark") and o.global_position.distance_to(e.global_position) < 6.0:
						near.append(o)
				near.sort_custom(func(x, y): return x.global_position.distance_to(e.global_position) < y.global_position.distance_to(e.global_position))
				for o in near.slice(0, 2):
					o.apply_mark(st["amp"], st["duration"])
					FX.bolt(root, o.global_position, Color(accent, 0.8), 0.12)
		"blade_storm":
			var a := _spawn_area(global_position, st["radius"], st["dps"], st["duration"], "storm", accent)
			a.follow = self
			if has_perk("storm_haste"):
				_storm_t = st["duration"]
		"final_verdict":
			var e := _enemy_near_aim(8.0)
			if e == null:
				FX.float_text(root, global_position, "Hedef yok", Color(1, 1, 1, 0.8), 0.0016)
				return false
			var dir: Vector3 = e.global_position - global_position
			dir.y = 0
			FX.bolt(root, e.global_position, Color(0.95, 0.8, 1.0, 0.95), 0.5)
			if e.hp_ratio() <= st["threshold"] and not e.is_boss:
				FX.float_text(root, e.global_position, "HÜKÜM", Color(0.9, 0.7, 1.0))
				e.take_hit(e.hp + 1.0, dir.normalized() * 2.0, true)
				if has_perk("verdict_reset"):
					_cd_reset = true
			else:
				deal_damage(e, st["damage"], dir.normalized(), 1.5, 1.0, true)
			if camera and camera.has_method("shake"):
				camera.shake(0.35)
	return true


func _cast_pose() -> void:
	if not _attack.is_empty():
		return
	if _anim:
		_anim.kill()
	_anim = create_tween()
	var bow: Node3D = _model.get_node_or_null("ArmL/Bow")
	if bow:
		# Okçu: yayı kaldırıp kirişi bırakma pozu
		_anim.tween_property(_arm_l, "rotation_degrees", Vector3(88, -8, 0), 0.06)
		_anim.parallel().tween_property(bow, "rotation_degrees", Vector3(-90, 0, 0), 0.06)
		_anim.parallel().tween_property(_arm_r, "rotation_degrees", Vector3(80, -70, 0), 0.06)
		_anim.tween_interval(0.2)
		_anim.tween_callback(_rest_pose)
		return
	_anim.tween_property(_arm_r, "rotation_degrees", Vector3(100, 0, 0), 0.08)
	_anim.tween_interval(0.15)
	_anim.tween_callback(_rest_pose)


func _spawn_area(pos: Vector3, radius: float, dps: float, duration: float, kind: String, col: Color) -> Node3D:
	var a := Node3D.new()
	a.set_script(AreaEffect)
	a.shooter = self
	a.radius = radius
	a.dps = dps
	a.duration = duration
	a.kind = kind
	a.color = col
	a.position = Vector3(pos.x, 0, pos.z)
	get_parent().add_child(a)
	return a


func _light_burst(damage: float, radius: float) -> void:
	FX.ring(get_parent(), global_position, Color(0.75, 0.9, 1.0, 0.8), radius, 0.3)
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
		FX.bolt(get_parent(), enemy.global_position)
		deal_damage(enemy, damage, to.normalized() if to.length() > 0.01 else facing, 1.0, 1.0, true)
		hit_any = true
	if camera and camera.has_method("shake"):
		camera.shake(0.35 if hit_any else 0.15)
