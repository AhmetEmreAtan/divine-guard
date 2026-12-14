extends Node3D
## Sahneyi koddan kurar: açık dünya, oyuncu, kamera, arayüz ve köy dışındaki düşman dalgaları.
## Döngü: köyden çık, dalgalarla savaş, Kül özü topla; her 5. dalgada Kül Ovası'nın komutanı
## Mezar Bekçisi gelir ve Şafak Kristali parçası düşürür. Parçayı Ocak'a sun (E): Ocak seviyesi artar,
## köy büyür, sis geri çekilir. Ocak'ta iksirler dolar; Kül özüyle iksir kapasitesi artar (G).
## Ölünce Ocak'ta uyanırsın: deneyim kalır, taşınan Kül özünün yarısı kaybolur (T).

const PlayerScript := preload("res://scripts/player.gd")
const EnemyScript := preload("res://scripts/enemy.gd")
const CameraScript := preload("res://scripts/top_down_camera.gd")
const HudScript := preload("res://scripts/hud.gd")
const WorldScript := preload("res://scripts/world/world.gd")
const AttackData := preload("res://scripts/attack_data.gd")
const LootScript := preload("res://scripts/loot.gd")
const FX := preload("res://scripts/fx.gd")
const SaveGame := preload("res://scripts/save_game.gd")
const MinimapScript := preload("res://scripts/ui/minimap.gd")
const Villagers := preload("res://scripts/world/villagers.gd")
const DungeonManager := preload("res://scripts/dungeon/dungeon_manager.gd")
const Residents := preload("res://scripts/world/residents.gd")
const SwampEnemy := preload("res://scripts/swamp_enemy.gd")
const MusicDirector := preload("res://scripts/music_director.gd")
const WMap := preload("res://scripts/world/world_map.gd")
const WeaponData := preload("res://scripts/weapon_data.gd")
const WeaponPanel := preload("res://scripts/ui/weapon_panel.gd")
## Mira'nın silah bileme bedelleri (Kül özü), seviye 1..5 (T)
const WEAPON_COSTS := [20, 35, 50, 70, 90]
const GameState := preload("res://scripts/game_state.gd")
const AUTOSAVE_EVERY := 15.0

## Köyün içi güvenli; dalgalar oyuncu köyden çıkınca başlar ve oyuncunun çevresinde doğar.
const SPAWN_MIN := 12.0
const SPAWN_MAX := 18.0
const BOSS_EVERY := 5  # her 5. dalga komutan dalgası (T)
const HEARTH_REACH := 4.5  # Ocak'la etkileşim mesafesi (m)
const POTION_UPGRADE_COST := 30  # Kül özü (T)
const POTION_MAX_CAP := 6

var player: CharacterBody3D
var camera: Camera3D
var world: Node3D
var hud: CanvasLayer
var wave := 0
var score := 0
var boss: Node3D
var _next_wave_timer := 0.0
var _respawning := false
var _was_safe := true
var _autosave_t := AUTOSAVE_EVERY
var villagers: Node3D
var minimap: Control
## Zindanlar (scripts/dungeon/): girişler, iniş/çıkış, içerideyken dalgalar durur.
var dungeons: Node
## Biyom sakinleri (gündüz de dünyada dolaşan sürüler): scripts/world/residents.gd
var residents: Node
var _was_night := false
var weapon_panel: CanvasLayer
var _talk_id := ""
## Yeni oyunun köy girişi: Elara (ve Mira) ile kısa tanışma. Boş değilken oyun bekler.
var _intro_lines: Array = []


func _ready() -> void:
	randomize()
	_setup_input()
	# Açık dünya: ışık, gün/gece, parça akışı ve ilk köy (scripts/world/)
	world = Node3D.new()
	world.set_script(WorldScript)
	add_child(world)

	villagers = Node3D.new()
	villagers.set_script(Villagers)
	add_child(villagers)
	world.hearth_level_changed.connect(func(l): villagers.set_hearth_level(l))

	player = CharacterBody3D.new()
	player.set_script(PlayerScript)
	player.name = "Player"
	add_child(player)
	player.global_position = world.spawn_point()
	world.set_tracked(player)
	Sound.listener = player
	player.health_changed.connect(_on_player_health_changed)
	player.died.connect(_on_player_died)
	player.xp_changed.connect(func(x, n, l): hud.set_xp(x, n, l))
	player.poison_changed.connect(func(a, on): hud.set_poison(a, on))
	player.leveled_up.connect(func(l, unlocked): hud.show_level_up(l, unlocked))
	player.inventory_changed.connect(func(): hud.set_inventory(player))

	camera = Camera3D.new()
	camera.set_script(CameraScript)
	add_child(camera)
	camera.target = player
	player.camera = camera

	hud = CanvasLayer.new()
	hud.set_script(HudScript)
	add_child(hud)
	hud.player = player
	hud.set_health(player.health, player.max_health)
	hud.set_score(score)
	hud.set_xp(player.xp, AttackData.xp_needed(player.level), player.level)
	hud.set_inventory(player)

	# Mini harita (sağ üst) ve M ile dünya haritası: dolaştıkça açılır, kayıtta saklanır
	minimap = Control.new()
	minimap.set_script(MinimapScript)
	minimap.main = self
	hud.add_child(minimap)

	if GameState.continue_save:
		GameState.continue_save = false
		var d: Dictionary = SaveGame.load_data()
		if not d.is_empty() and d.get("class_id", "") == player.class_id:
			player.load_state(d)
			var hl := int(d.get("hearth_level", 1))
			if hl != world.hearth_level:
				world.set_hearth_level(hl)
				villagers.set_hearth_level(hl)
			minimap.load_string(d.get("map", ""))
			hud.toast("Kayıt yüklendi")
		GameState.village_intro = false
	elif GameState.village_intro:
		GameState.village_intro = false
		call_deferred("_start_village_intro")
	player.leveled_up.connect(func(_l, _u): save_now())

	dungeons = Node.new()
	dungeons.set_script(DungeonManager)
	add_child(dungeons)
	dungeons.setup(self)
	residents = Node.new()
	residents.set_script(Residents)
	add_child(residents)
	residents.setup(self)
	# Silah paneli [I]: kuşanma, Mira'nın yanında satın alma
	weapon_panel = CanvasLayer.new()
	weapon_panel.set_script(WeaponPanel)
	weapon_panel.player = player
	add_child(weapon_panel)

	# Müzik: duruma göre köy / keşif / zindan / dövüş / boss parçası (scripts/music_director.gd)
	var director := Node.new()
	director.set_script(MusicDirector)
	director.main = self
	add_child(director)


func _setup_input() -> void:
	var actions := {
		"move_up": [KEY_W, KEY_UP],
		"move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"attack": [KEY_J],
		"jump": [KEY_SPACE],
		"dash": [KEY_CTRL, KEY_Q, KEY_K],
		"heavy_attack": [KEY_U],
		"skill_speed": [KEY_SHIFT],
		"skill_heal": [KEY_C],
		"skill_burst": [KEY_X],
		"skill_aura": [KEY_Z],
		"skill_level_up": [KEY_L],
		"skill_panel": [KEY_T],
		"potion_1": [KEY_1],
		"interact": [KEY_E],
		"upgrade": [KEY_G],
		"mount": [KEY_V],
		"menu": [KEY_ESCAPE],
		"map": [KEY_M],
		"weapons": [KEY_I],
	}
	for action in actions:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key in actions[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("attack", mouse)
	# Sağ tık: ağır saldırı (atılma Ctrl / Q'da)
	var rmouse := InputEventMouseButton.new()
	rmouse.button_index = MOUSE_BUTTON_RIGHT
	InputMap.action_add_event("heavy_attack", rmouse)


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("menu"):
		save_now()
		get_tree().change_scene_to_file("res://menu.tscn")
		return
	if not _intro_lines.is_empty() or _respawning:
		if not _intro_lines.is_empty():
			_update_village_intro()
		return
	_autosave_t -= delta
	if _autosave_t <= 0.0:
		save_now()
	_update_hearth()
	if dungeons.active:
		return  # zindanda dalga yok; odaları crypt.gd yönetir
	# Gece dalgalar gelir; gündüz yalnızca biyom sakinleri dolaşır (residents.gd)
	var night := is_night()
	if night != _was_night:
		_was_night = night
		if night:
			hud.flash("Gece çöktü\nSolgunluk dalga dalga saldırıyor!", 3.0)
			_next_wave_timer = 3.0
		else:
			hud.flash("Şafak söktü\nDalgalar çekildi. Sürüler yuvalarına döndü.", 3.0)
	if not night:
		return
	var safe: bool = world.is_safe(player.global_position)
	if safe != _was_safe:
		_was_safe = safe
		if safe and wave > 0:
			hud.toast("Ocak'ın ışığındasın: dalgalar duraklar")
	if safe:
		return
	if not get_tree().get_nodes_in_group("enemies").any(func(e): return not e.has_meta("resident")):
		_next_wave_timer -= delta
		if _next_wave_timer <= 0.0:
			_start_next_wave()


# ---------------------------------------------------------------- Köy girişi (yalnızca yeni oyun)

func _start_village_intro() -> void:
	player.set_physics_process(false)
	hud.set_prompt("")
	villagers.face("elara", player.global_position)
	villagers.face("mira", player.global_position)
	_intro_lines = [
		["Rahibe Elara", "Demek sana gitti. Aurel son kıvılcımını sana verdi."],
		["Alden", "Ben kimseyim. Bir dakika önce yıkıntıların arasında yatıyordum."],
		["Rahibe Elara", "Muhafızların hepsi öyle başladı. Bu Ocak, Muhafızların ilk tapınağından getirilen bir kıvılcımla yanar. Yandığı sürece sis içeri giremez."],
		["Rahibe Elara", "Ama kristal bölündü ve Ocak aç. Şafak Kristali'nin parçalarını geri getirmezsek birkaç güne kalmaz söner."],
		["Demirci Mira", "Alden! Yaşıyorsun! ...Bununla mı dünyayı kurtaracaksın? O paslı kılıçla?"],
		["Alden", "Başka kılıcım yok."],
		["Demirci Mira", "Şimdilik. Sisten Kül özü getir, örsümde ağzını açarım."],
		["Rahibe Elara", "Parçalardan biri Kül Ovası'ndaki eski mezarlığa düştü. Onu Mezar Bekçisi taşıyor. Gündüz ölüler yuvalarında dolaşır; gece çökünce dalga dalga saldırırlar. Gece savaş, Bekçi er geç ortaya çıkar."],
		["Rahibe Elara", "Düşersen Ocak seni geri çağırır. Yaralanınca buraya dön: ateş iksirlerini doldurur. Git, Alden."],
	]
	_show_intro_line()


func _show_intro_line() -> void:
	var l: Array = _intro_lines[0]
	hud.show_dialog("%s   ·   [E] devam" % l[0], l[1], 9999.0)


func _update_village_intro() -> void:
	if not (Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("jump")
			or Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("ui_accept")):
		return
	_intro_lines.pop_front()
	if not _intro_lines.is_empty():
		_show_intro_line()
		return
	hud.hide_dialog()
	player.set_physics_process(true)
	hud.flash("Görev: Mezar Bekçisi\nKöyden çık, sisin içinde savaş.\nİlk kristal parçasını Ocak'a getir.", 5.0)
	hud.toast("WASD yürü · Sol tık saldır · Sağ tık ağır vuruş · Ctrl/Q atıl · Space zıpla · M harita")
	save_now()


# ---------------------------------------------------------------- Ocak

func _near_hearth() -> bool:
	var p := player.global_position
	return Vector2(p.x, p.z).length() < HEARTH_REACH


func _update_hearth() -> void:
	player.near_hearth = _near_hearth()
	if not _near_hearth():
		_update_villagers()
		return
	var lines := []
	if player.shards > 0:
		lines.append("[E] Şafak Kristali parçasını Ocak'a sun (%d)" % player.shards)
	elif player.potions < player.potion_max:
		lines.append("[E] İksirleri doldur")
	else:
		lines.append("Ocak Sv %d · parça için Kül Ovası'nın komutanını yen (gece, her %d. dalga)" % [world.hearth_level, BOSS_EVERY])
	if player.potion_max < POTION_MAX_CAP:
		lines.append("[G] İksir kapasitesi +1 (%d Kül özü, sende %d)" % [POTION_UPGRADE_COST, player.ash])
	hud.set_prompt("\n".join(lines))

	if Input.is_action_just_pressed("interact"):
		var l: String = villagers.next_line("elara")
		if _try_gift("elara"):
			pass
		elif l != "":
			hud.show_dialog("Rahibe Elara", l)
		if player.shards > 0 and world.hearth_level < 6:
			player.shards -= 1
			world.set_hearth_level(world.hearth_level + 1)
			player.refill_potions()
			player.heal(player.max_health)
			FX.ring(self, Vector3.ZERO, Color(1.0, 0.85, 0.4, 0.9), 10.0, 1.2, true)
			camera.shake(0.3)
			hud.flash("Ocak alevlendi! Ocak Sv %d\nSis geri çekiliyor, köy büyüyor." % world.hearth_level, 3.0)
			save_now()
		else:
			player.refill_potions()
			player.heal(player.max_health)
			FX.ring(self, player.global_position, Color(1.0, 0.6, 0.3, 0.7), 2.0, 0.5, true)
	if Input.is_action_just_pressed("upgrade") and player.potion_max < POTION_MAX_CAP:
		if player.ash >= POTION_UPGRADE_COST:
			player.ash -= POTION_UPGRADE_COST
			player.potion_max += 1
			player.refill_potions()
			hud.toast("İksir kapasitesi %d" % player.potion_max)
			save_now()
		else:
			hud.toast("Yeterli Kül özü yok")


## Hikâye silahı: köylü, Ocak yeterince büyüdüyse silahını bir kez verir (weapon_data.gd source "story").
func _try_gift(giver: String) -> bool:
	for wid in WeaponData.order_for(player.class_id):
		var w: Dictionary = WeaponData.WEAPONS[wid]
		if w["source"] == "story" and w["giver"] == giver and world.hearth_level >= w["hearth"] and player.grant_weapon(wid):
			hud.show_dialog(villagers.display_name(giver) if giver != "elara" else "Rahibe Elara", WeaponData.GIFT_LINES[wid])
			FX.ring(self, player.global_position, Color(1.0, 0.9, 0.55, 0.9), 2.5, 0.6, true)
			hud.flash("Yeni silah: %s!\n[I] Silahlar panelinden kuşan." % w["name"], 3.5)
			save_now()
			return true
	return false


func _update_villagers() -> void:
	var id: String = villagers.nearest(player.global_position)
	if weapon_panel and id != "mira":
		weapon_panel.near_smith = false
	if id == "":
		hud.set_prompt("")
		if _talk_id != "":
			_talk_id = ""
			hud.hide_dialog()
		return
	var lines := ["[E] %s ile konuş" % villagers.display_name(id)]
	if weapon_panel:
		weapon_panel.near_smith = id == "mira"
	if id == "mira":
		if player.class_id == "kutsal_savasci":
			lines.append("[I] Silah tezgâhı: Kül özüyle silah satın al")
		if player.weapon_level < player.WEAPON_MAX:
			lines.append("[G] Silahlarını bile: Sv %d → %d, hasar +%%10 (%d Kül özü, sende %d)" % [
				player.weapon_level, player.weapon_level + 1, WEAPON_COSTS[player.weapon_level], player.ash])
		else:
			lines.append("Silahların en keskin hâlinde (Sv %d)" % player.weapon_level)
	hud.set_prompt("\n".join(lines))
	if Input.is_action_just_pressed("interact"):
		_talk_id = id
		villagers.face(id, player.global_position)
		if not _try_gift(id):
			hud.show_dialog(villagers.display_name(id), villagers.next_line(id))
	if id == "mira" and Input.is_action_just_pressed("upgrade") and player.weapon_level < player.WEAPON_MAX:
		var cost: int = WEAPON_COSTS[player.weapon_level]
		if player.ash >= cost:
			player.ash -= cost
			player.weapon_level += 1
			player.inventory_changed.emit()
			FX.ring(self, player.global_position, Color(1.0, 0.7, 0.3, 0.8), 2.0, 0.5, true)
			hud.show_dialog("Demirci Mira", "Al bakalım. Pas gitti, ışık kaldı. (Silahlar Sv %d)" % player.weapon_level)
			save_now()
		else:
			hud.toast("Yeterli Kül özü yok")


# ---------------------------------------------------------------- Dalgalar

func _start_next_wave() -> void:
	wave += 1
	_next_wave_timer = 2.0
	var pp := player.global_position
	var biome := WMap.biome_at(Vector2(pp.x, pp.z))
	var forest := biome == "fisiltili_orman"
	var swamp := biome == "curuk_bataklik"
	if wave % BOSS_EVERY == 0:
		hud.set_wave(wave, true)
		_spawn_boss("weeping_mother" if forest else ("sunken_king" if swamp else "boss"))
		for i in 2:
			_spawn_enemy("whisper" if forest else ("drowned" if swamp else "skeleton"))
		return
	hud.set_wave(wave)
	if forest:
		_forest_wave()
		return
	if swamp:
		_swamp_wave()
		return
	# Dalga bileşimi (T): iskeletler; 2. dalgadan okçu ve tazı sürüsü; 3. dalgadan leş faresi
	# sürüsü ve Solgun Rahip; 4. dalgadan kül devi
	var count := 2 + wave * 2
	for i in count:
		var k := "skeleton"
		if wave >= 2 and i % 4 == 3:
			k = "brute" if wave >= 4 and i % 8 == 7 else "archer"
		_spawn_enemy(k)
	if wave >= 3:
		var c := _spawn_pos(SPAWN_MIN, SPAWN_MAX)
		for i in 3 + wave / 3:
			_spawn_enemy("rat", c + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5)))
	# Kül Tazısı sürüsü: 2. dalgadan itibaren çift dalgalarda, 6. dalgadan 3'lü
	if wave >= 2 and wave % 2 == 0:
		var hc := _spawn_pos(SPAWN_MIN, SPAWN_MAX)
		for i in (2 if wave < 6 else 3):
			_spawn_enemy("hound", hc + Vector3(randf_range(-2.0, 2.0), 0, randf_range(-2.0, 2.0)))
	# Solgun Rahip: 3. dalgadan 1, 8. dalgadan 2
	if wave >= 3:
		for i in (1 if wave < 8 else 2):
			_spawn_enemy("priest", _spawn_pos(SPAWN_MAX, SPAWN_MAX + 3.0))


## Fısıltılı Orman dalgası (T): Fısıltılar her dalgada; 2. dalgadan Hayalet Avcı ve kuzgun sürüsü;
## 3. dalgadan Kök Ölüsü ve Yas Tutan. Ova dalgalarından bir kademe zor.
func _forest_wave() -> void:
	for i in 1 + wave / 2:
		_spawn_enemy("whisper")
	if wave >= 2:
		for i in 1 + wave / 4:
			_spawn_enemy("ghost_hunter", _spawn_pos(SPAWN_MAX, SPAWN_MAX + 3.0))
		var rc := _spawn_pos(SPAWN_MIN, SPAWN_MAX)
		for i in randi_range(4, 6):
			_spawn_enemy("raven", rc + Vector3(randf_range(-2.0, 2.0), 0, randf_range(-2.0, 2.0)))
	if wave >= 3:
		for i in (1 if wave < 7 else 2):
			_spawn_enemy("rootdead")
		for i in (1 if wave < 8 else 2):
			_spawn_enemy("mourner", _spawn_pos(SPAWN_MAX, SPAWN_MAX + 3.0))
	if wave == 1:
		for i in 3:
			_spawn_enemy("raven")


## Çürük Bataklık dalgası (T): Boğulmuşlar ve Şişkin her dalgada; 2. dalgadan Zıpkıncı ve sülük
## sürüsü; 3. dalgadan Paslı Şövalye, Fenerci ve Balçık Kusan. Ormandan bir kademe zor.
func _swamp_wave() -> void:
	for i in 2 + wave / 2:
		_spawn_enemy("drowned", _water_spot(SPAWN_MIN - 2.0, SPAWN_MAX))
	for i in 1 + wave / 3:
		_spawn_enemy("bloater")
	if wave >= 2:
		for i in 1 + wave / 4:
			_spawn_enemy("harpooner", _spawn_pos(SPAWN_MAX, SPAWN_MAX + 3.0))
		var lc := _spawn_pos(SPAWN_MIN, SPAWN_MAX)
		for i in randi_range(4, 6):
			_spawn_enemy("leech", lc + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5)))
	if wave >= 3:
		for i in (1 if wave < 7 else 2):
			_spawn_enemy("rust_knight")
		var lantern := _spawn_enemy("lantern", _spawn_pos(SPAWN_MAX, SPAWN_MAX + 2.0))
		for i in 1 + wave / 5:
			_spawn_enemy("spitter", _spawn_pos(SPAWN_MAX, SPAWN_MAX + 3.0))
		# Fenerci'nin yanında birkaç Boğulmuş: ışığında korunanlar
		for i in 2:
			_spawn_enemy("drowned", lantern.position + Vector3(randf_range(-2.5, 2.5), 0, randf_range(-2.5, 2.5)))


## Oyuncunun çevresinde mümkünse su birikintisinde bir nokta (Boğulmuşlar sudan çıkar).
func _water_spot(min_d: float, max_d: float) -> Vector3:
	var p := _spawn_pos(min_d, max_d)
	for attempt in 10:
		if WMap.is_water(Vector2(p.x, p.z)):
			return p
		p = _spawn_pos(min_d, max_d)
	return p


## Gece mi? (19:30 - 05:30 arası dalgalar gelir)
func is_night() -> bool:
	var h: float = world.day_night.hour
	return h >= 19.5 or h < 5.5


func _spawn_pos(min_d: float, max_d: float) -> Vector3:
	var pos := Vector3.ZERO
	for attempt in 8:
		var angle := randf() * TAU
		var dist := randf_range(min_d, max_d)
		pos = player.global_position + Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
		pos.y = 0.0
		# Ocak'ın ışığının içinde doğmasınlar: köy sınırının dışına it
		var flat := Vector2(pos.x, pos.z)
		if flat.length() < 32.0:
			flat = flat.normalized() * 32.0 if flat.length() > 0.1 else Vector2(0, -32)
			pos = Vector3(flat.x, 0.0, flat.y)
		if _spot_clear(pos):
			break  # kaya/kule içinde doğmasın
	return pos


## Bu noktada (yerde) dünya çarpışması yok mu?
func _spot_clear(pos: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.8
	q.shape = sph
	q.transform = Transform3D(Basis.IDENTITY, pos + Vector3(0, 0.9, 0))
	q.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _spawn_enemy(kind: String, at := Vector3.INF) -> CharacterBody3D:
	var enemy := CharacterBody3D.new()
	enemy.set_script(SwampEnemy if kind in SwampEnemy.KINDS else EnemyScript)
	enemy.kind = kind
	enemy.is_brute = kind == "brute"
	enemy.target = player
	enemy.position = _spawn_pos(SPAWN_MIN, SPAWN_MAX) if at == Vector3.INF else at
	add_child(enemy)
	enemy.died.connect(_on_enemy_died)
	if kind == "priest":
		enemy.raise_dead.connect(_on_priest_raise)
	return enemy


## Solgun Rahip bir kemik yığınını diriltti: aynı yerde iskelet kalkar (az puan, bir daha dirilmez).
func _on_priest_raise(pos: Vector3) -> void:
	FX.ring(self, pos, Color(0.55, 1.0, 0.75, 0.8), 1.8, 0.5, true)
	var e := _spawn_enemy("skeleton", pos)
	e.raised = true
	e.points = 3


func _spawn_boss(kind := "boss") -> void:
	var b := CharacterBody3D.new()
	b.set_script(SwampEnemy if kind in SwampEnemy.KINDS else EnemyScript)
	b.is_boss = true
	b.kind = kind
	b.target = player
	b.position = _spawn_pos(13.0, 15.0)
	add_child(b)
	b.died.connect(_on_boss_died)
	b.summon.connect(_on_boss_summon)
	boss = b
	hud.set_boss(b)
	FX.ring(self, b.position, Color(0.9, 0.3, 0.2, 0.8), 5.0, 0.8)


func _on_boss_summon(pos: Vector3, count: int) -> void:
	var kind := "skeleton"
	if is_instance_valid(boss):
		kind = boss.summon_kind
		var calls := {"skeleton": "ölüleri uyandırıyor!", "whisper": "Fısıltıları çağırıyor!", "drowned": "boğulmuş muhafızlarını çağırıyor!", "leech": "sülükleri salıyor!"}
		hud.toast("%s %s" % [boss.boss_name, calls.get(kind, "yardım çağırıyor!")])
	for i in count:
		var a := TAU * i / count
		var p := pos + Vector3(cos(a), 0, sin(a)) * 3.0
		FX.ring(self, p, Color(0.6, 0.9, 0.6, 0.7), 1.5, 0.4)
		_spawn_enemy(kind, p)


func _on_enemy_died(points: int, pos: Vector3, brute: bool) -> void:
	player.on_kill()
	score += points
	hud.set_score(score)
	player.add_xp(points)
	if points <= 4 and randf() < 0.5:
		return  # fareler her zaman kül bırakmaz
	_drop("ash", (3 if brute else 1) + (1 if randf() < 0.3 else 0), pos)


func _on_boss_died(points: int, pos: Vector3, _brute: bool) -> void:
	score += points
	hud.set_score(score)
	player.add_xp(points)
	player.on_kill()
	var bname: String = boss.boss_name if is_instance_valid(boss) else "Komutan"
	boss = null
	hud.set_boss(null)
	for i in 4:
		_drop("ash", 3, pos + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5)))
	if world.hearth_level + player.shards < 6:
		_drop("shard", 1, pos)
		hud.flash("%s yenildi!\nŞafak Kristali parçasını al ve Ocak'a götür." % bname, 3.5)
	else:
		hud.flash("%s yenildi!" % bname, 2.5)
	camera.shake(0.5)
	if not player.has_mount:
		player.has_mount = true
		hud.set_inventory(player)
		await get_tree().create_timer(3.8).timeout
		hud.flash("Kül Kısrak Solgunluk'tan kurtuldu!\n[V] bineğe bin / in (savaşta kullanılmaz)", 3.5)
	save_now()


func _drop(kind: String, amount: int, pos: Vector3) -> void:
	var l := Node3D.new()
	l.set_script(LootScript)
	l.kind = kind
	l.amount = amount
	l.target = player
	l.position = Vector3(pos.x, 0, pos.z)
	add_child(l)


# ---------------------------------------------------------------- Oyuncu

func _on_player_health_changed(current: float, maximum: float) -> void:
	hud.set_health(current, maximum)


func _on_player_died() -> void:
	_respawning = true
	hud.show_death()
	await get_tree().create_timer(2.5).timeout
	if dungeons.active:
		await dungeons.force_exit()
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	boss = null
	hud.set_boss(null)
	wave = 0
	_next_wave_timer = 0.0
	var lost: int = player.revive(world.spawn_point())
	camera.global_position = player.global_position + camera.offset
	hud.hide_center()
	hud.set_inventory(player)
	hud.toast("Ocak'ta uyandın" + (" · %d Kül özü kayboldu" % lost if lost > 0 else ""))
	save_now()
	_respawning = false


func save_now() -> void:
	_autosave_t = AUTOSAVE_EVERY
	var d: Dictionary = player.save_state()
	d["hearth_level"] = world.hearth_level
	d["map"] = minimap.save_string()
	SaveGame.save_data(d)
