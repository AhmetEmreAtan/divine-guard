extends RefCounted
## Sınıf silahları (Kutsal Savaşçı, Işık Büyücüsü): veriler, nasıl elde edildikleri ve 3D modelleri.
## Büyücü asalarının modelleri scripts/mage_weapons.gd'de.
## build(id) -> Node3D: kabza orijinde, silah +Y yönüne uzanır (Şafak Dişi ile aynı düzen).
## Oyuncu mantığı player.gd (equip_weapon, owned_weapons), satın alma/kuşanma ui/weapon_panel.gd.

const CM := preload("res://scripts/character_model.gd")
const MW := preload("res://scripts/mage_weapons.gd")
const AW := preload("res://scripts/archer_weapons.gd")
const JW := preload("res://scripts/judge_weapons.gd")

const GOLD := Color("ffc93c")
const IRON := Color("7d7f86")
const STEEL := Color("c9ccd3")
const WOOD := Color("6b4a2f")
const LEATHER := Color("d9c9a0")

## Silah tablosu (T: sayılar taslak, denge için yalnızca burayı değiştir).
## dmg: hasar çarpanı, speed: vuruş hızı çarpanı (süreler buna bölünür), reach: menzil (m),
## arc: kombo/sert vuruş açısı (boşsa sınıfın değeri), shield: kalkan taşınır mı,
## style: vuruş animasyonu, special: özel etki (player.gd _weapon_special),
## class: hangi sınıfın silahı (yoksa kutsal_savasci). Büyücüde reach = mermi menzili (m),
## style asa animasyonu, special: pool / prism / homing / chain / ember / beam (player.gd _mage_*).
## source: start / shop (Mira, cost Kül özü) / dungeon (zindan sandığı) / story (köylü verir, Ocak seviyesinde)
const WEAPONS := {
	"safak_disi": {"name": "Şafak Dişi", "kind": "Kılıç", "dmg": 1.0, "speed": 1.0, "reach": 2.6, "shield": true,
		"style": "sword", "special": "", "source": "start",
		"desc": "Seren'in paslı kılıcı. Dengeli, kalkanla."},
	"safak_disi_arinmis": {"name": "Arınmış Şafak Dişi", "kind": "Kılıç", "dmg": 1.35, "speed": 1.05, "reach": 2.8, "shield": true,
		"style": "sword", "special": "wave", "source": "shop", "cost": 120,
		"desc": "Pası Ocak ateşinde dökülmüş hâli. 3. kombo vuruşu ışık dalgası fırlatır."},
	"muhafiz_gurzu": {"name": "Muhafız Gürzü", "kind": "Gürz", "dmg": 1.3, "speed": 0.8, "reach": 2.3, "shield": true,
		"style": "mace", "special": "stun", "source": "shop", "cost": 70,
		"desc": "Ağır ve yavaş. Sert vuruş düşmanı 1 sn sersemletir."},
	"kul_baltasi": {"name": "Kül Baltası", "kind": "Balta", "dmg": 1.2, "speed": 0.9, "reach": 2.5, "shield": true,
		"style": "axe", "special": "burn", "source": "shop", "cost": 80,
		"desc": "Kül Ovası demircisinin işi. Vuruşlar 3 sn yanma bırakır."},
	"gunes_mizragi": {"name": "Güneş Mızrağı", "kind": "Mızrak", "dmg": 1.1, "speed": 1.0, "reach": 3.6, "shield": true,
		"arc": [55.0, 70.0], "style": "spear", "special": "", "source": "shop", "cost": 95,
		"desc": "Uzun menzil, dar açı. Kombo öne doğru delici dürtüşler."},
	"seren_cekici": {"name": "Seren'in Savaş Çekici", "kind": "İki elli çekiç", "dmg": 1.8, "speed": 0.65, "reach": 2.8, "shield": false,
		"style": "hammer", "special": "shock", "source": "dungeon", "dungeon": "unutulmus_mahzen",
		"desc": "Kalkansız, iki elle. Sert vuruş yerde şok halkası açar."},
	"aurel_isini": {"name": "Aurel'in Işını", "kind": "Efsanevi kılıç", "dmg": 1.6, "speed": 1.15, "reach": 3.0, "shield": true,
		"style": "light", "special": "spirit", "source": "dungeon", "dungeon": "kovuk_agaci",
		"desc": "Saf ışıktan namlu. Ruh düşmanlarına +%50 hasar, 3. kombo ışık dalgası."},
	"elara_yemini": {"name": "Elara'nın Yemini", "kind": "Zincirli topuz", "dmg": 1.25, "speed": 0.9, "reach": 2.9, "shield": true,
		"arc": [150.0, 200.0], "style": "flail", "special": "heal", "source": "story", "giver": "elara", "hearth": 3,
		"desc": "Elara'nın muhafız yemini ettiği gün taşıdığı topuz. 3. kombo isabet başına 3 can verir."},
	"bram_tirpani": {"name": "Bram'ın Hasat Tırpanı", "kind": "İki elli tırpan", "dmg": 1.4, "speed": 0.8, "reach": 3.2, "shield": false,
		"arc": [200.0, 300.0], "style": "scythe", "special": "reap", "source": "story", "giver": "bram", "hearth": 4,
		"desc": "Bram'ın tarlasından, Aurel'in ışığıyla kutsanmış. Çok geniş biçer, sert vuruş düşmanları çeker."},
	# ---- Işık Büyücüsü
	"cirak_asasi": {"class": "isik_buyucusu", "name": "Çırak Asası", "kind": "Asa", "dmg": 1.0, "speed": 1.0, "reach": 14.0, "shield": false,
		"style": "staff", "special": "", "source": "start",
		"desc": "Elara'nın ilk derste verdiği asa. Dengeli ışık kıvılcımları."},
	"fener_asasi": {"class": "isik_buyucusu", "name": "Elara'nın Fener Asası", "kind": "Asa", "dmg": 1.15, "speed": 0.95, "reach": 14.0, "shield": false,
		"style": "lantern", "special": "pool", "source": "story", "giver": "elara", "hearth": 2,
		"desc": "Küre patladığı yerde 3 sn ışık havuzu kalır: içindeyken can dolar, düşman yanar."},
	"prizma_asasi": {"class": "isik_buyucusu", "name": "Prizma Asa", "kind": "Asa", "dmg": 0.9, "speed": 1.1, "reach": 15.0, "shield": false,
		"style": "prism", "special": "prism", "source": "shop", "cost": 90,
		"desc": "3. kombo ve sert atış ışığı üç ışına böler, yelpaze gibi saçılır."},
	"kehanet_kuresi": {"class": "isik_buyucusu", "name": "Kehanet Küresi", "kind": "Tek el küre", "dmg": 0.75, "speed": 1.4, "reach": 12.0, "shield": false,
		"style": "orb", "special": "homing", "source": "shop", "cost": 70,
		"desc": "Avucunda süzülen küre. Çok hızlı, hedefe hafifçe dönen kıvılcımlar."},
	"yildiz_degnegi": {"class": "isik_buyucusu", "name": "Yıldız Değneği", "kind": "Değnek", "dmg": 0.85, "speed": 1.2, "reach": 13.0, "shield": false,
		"style": "wand", "special": "chain", "source": "shop", "cost": 110,
		"desc": "Kısa değnek. Vurduğu ışık yakındaki 2 düşmana daha sıçrar."},
	"kul_koku": {"class": "isik_buyucusu", "name": "Kül Kökü", "kind": "Asa", "dmg": 1.35, "speed": 0.85, "reach": 13.0, "shield": false,
		"style": "root", "special": "ember", "source": "dungeon", "dungeon": "unutulmus_mahzen",
		"desc": "Yanmış ağaç kökü, içinde köz. Küreler büyük patlar, yakar ve yerde ateş bırakır."},
	# ---- Işık Okçusu (reach = ok menzili, m)
	"yosun_yayi": {"class": "isik_okcusu", "name": "Yosun Yayı", "kind": "Yay", "dmg": 1.0, "speed": 1.0, "reach": 20.0, "shield": false,
		"style": "bow", "special": "", "source": "start",
		"desc": "Okçunun ilk yayı, sarmaşıkla sarılı. Dengeli."},
	"kuzgun_kanadi": {"class": "isik_okcusu", "name": "Kuzgun Kanadı", "kind": "Kısa yay", "dmg": 0.8, "speed": 1.35, "reach": 16.0, "shield": false,
		"style": "fast", "special": "fan", "source": "shop", "cost": 75,
		"desc": "Hafif ve çok hızlı. 3. kombo 5 oklu yelpaze olur."},
	"gunes_boynuzu": {"class": "isik_okcusu", "name": "Güneş Boynuzu", "kind": "Boynuz yay", "dmg": 1.2, "speed": 0.9, "reach": 20.0, "shield": false,
		"style": "horn", "special": "fire", "source": "shop", "cost": 90,
		"desc": "Oklar isabette küçük ateş patlaması yapar, düşman yanar."},
	"yildiz_kirisi": {"class": "isik_okcusu", "name": "Yıldız Kirişi", "kind": "Yay", "dmg": 0.95, "speed": 1.1, "reach": 20.0, "shield": false,
		"style": "star", "special": "split", "source": "shop", "cost": 110,
		"desc": "İsabet eden ok 3 yıldız kıvılcımına bölünüp yakındakilere saçılır."},
	"fenn_arbaleti": {"class": "isik_okcusu", "name": "Fenn'in Arbaleti", "kind": "Arbalet", "dmg": 1.5, "speed": 0.7, "reach": 22.0, "shield": false,
		"style": "crossbow", "special": "bolt", "source": "story", "giver": "fenn", "hearth": 4,
		"desc": "Ağır cıvata geri iter, sersemletir. Sert atış 3 cıvatayı art arda atar."},
	"fisilti_yayi": {"class": "isik_okcusu", "name": "Fısıltı Yayı", "kind": "Uzun yay", "dmg": 1.3, "speed": 1.0, "reach": 26.0, "shield": false,
		"style": "whisper", "special": "ghost", "source": "dungeon", "dungeon": "kovuk_agaci",
		"desc": "Oklar her şeyi deler, ruhlara +%50 hasar. En uzun menzil."},
	"aurel_kanatlari": {"class": "isik_okcusu", "name": "Aurel'in Kanatları", "kind": "Efsanevi yay", "dmg": 1.6, "speed": 1.05, "reach": 24.0, "shield": false,
		"style": "wings", "special": "rain", "source": "dungeon", "dungeon": "batik_kule",
		"desc": "Sert atış hedef bölgeye 2 sn ışık oku yağdırır."},
	# ---- İlahi Yargıç (çift hançer; reach m, temel 2,2)
	"yemin_hancerleri": {"class": "ilahi_yargic", "name": "Yemin Hançerleri", "kind": "Çift hançer", "dmg": 1.0, "speed": 1.0, "reach": 2.2, "shield": false,
		"style": "oath", "special": "", "source": "start",
		"desc": "Yargıcın yemin ettiği gün aldığı hançerler. Dengeli, arkadan vuruş x1,5."},
	"golge_disleri": {"class": "ilahi_yargic", "name": "Gölge Dişleri", "kind": "Çift şiş", "dmg": 0.85, "speed": 1.3, "reach": 2.0, "shield": false,
		"style": "shadow", "special": "shadow", "source": "shop", "cost": 70,
		"desc": "İnce ve çok hızlı. Arkadan vuruş x1,5 yerine x2."},
	"hilal_pencesi": {"class": "ilahi_yargic", "name": "Hilal Pençeleri", "kind": "Kıvrık bıçak", "dmg": 1.05, "speed": 1.05, "reach": 2.3, "shield": false,
		"arc": [160.0, 200.0], "style": "crescent", "special": "bleed", "source": "shop", "cost": 85,
		"desc": "Geniş kesik. 3. kombo ve sert vuruş 4 sn kanatır."},
	"zincir_oraklari": {"class": "ilahi_yargic", "name": "Zincir Orakları", "kind": "Zincirli orak", "dmg": 1.1, "speed": 0.85, "reach": 3.4, "shield": false,
		"style": "sickle", "special": "hook", "source": "shop", "cost": 100,
		"desc": "Zincirle uzağa savrulur. 3. kombo düşmanları yanına çeker."},
	"terazi_hancerleri": {"class": "ilahi_yargic", "name": "Terazi Hançerleri", "kind": "Altın + gümüş hançer", "dmg": 1.2, "speed": 1.0, "reach": 2.2, "shield": false,
		"style": "scales", "special": "scales", "source": "story", "giver": "tobi", "hearth": 3,
		"desc": "Her isabet teraziyi doldurur; dolunca sonraki vuruş x2 vurur ve 6 can verir."},
	"batik_disler": {"class": "ilahi_yargic", "name": "Batık Dişler", "kind": "Diş hançer", "dmg": 1.35, "speed": 1.0, "reach": 2.3, "shield": false,
		"style": "sunken", "special": "venom", "source": "dungeon", "dungeon": "batik_kule",
		"desc": "Deniz canavarının dişleri. Her isabet zehir biriktirir."},
	"aurel_hukmu": {"class": "ilahi_yargic", "name": "Aurel'in Hükmü", "kind": "Efsanevi hançer", "dmg": 1.6, "speed": 1.1, "reach": 2.5, "shield": false,
		"style": "verdict", "special": "verdict", "source": "dungeon", "dungeon": "kovuk_agaci",
		"desc": "Arkadan vuruş ve sert vuruşta hedefin üstüne ışık kılıcı iner."},
	"aurel_gozu": {"class": "isik_buyucusu", "name": "Aurel'in Gözü", "kind": "Efsanevi asa", "dmg": 1.6, "speed": 1.0, "reach": 16.0, "shield": false,
		"style": "eye", "special": "beam", "source": "dungeon", "dungeon": "kovuk_agaci",
		"desc": "Güneş halkasında süzülen kristal göz. Sert atış 1,5 sn süren, her şeyi delen ışık huzmesi."},
}
const ORDER := ["safak_disi", "safak_disi_arinmis", "muhafiz_gurzu", "kul_baltasi", "gunes_mizragi",
	"elara_yemini", "bram_tirpani", "seren_cekici", "aurel_isini"]
const MAGE_ORDER := ["cirak_asasi", "kehanet_kuresi", "prizma_asasi", "yildiz_degnegi", "fener_asasi", "kul_koku", "aurel_gozu"]
## Her sınıfın başlangıç silahı (silahı olmayan sınıflar listede yok).
const ARCHER_ORDER := ["yosun_yayi", "kuzgun_kanadi", "gunes_boynuzu", "yildiz_kirisi", "fenn_arbaleti", "fisilti_yayi", "aurel_kanatlari"]
const JUDGE_ORDER := ["yemin_hancerleri", "golge_disleri", "hilal_pencesi", "zincir_oraklari", "terazi_hancerleri", "batik_disler", "aurel_hukmu"]
const START := {"kutsal_savasci": "safak_disi", "isik_buyucusu": "cirak_asasi", "isik_okcusu": "yosun_yayi", "ilahi_yargic": "yemin_hancerleri"}


## Sınıfın silah listesi (panel sırası). Silahı olmayan sınıf için boş.
static func order_for(class_id: String) -> Array:
	match class_id:
		"kutsal_savasci":
			return ORDER
		"isik_buyucusu":
			return MAGE_ORDER
		"isik_okcusu":
			return ARCHER_ORDER
		"ilahi_yargic":
			return JUDGE_ORDER
	return []


static func class_of(id: String) -> String:
	return WEAPONS.get(id, {}).get("class", "kutsal_savasci")


static func has_weapons(class_id: String) -> bool:
	return START.has(class_id)

## Köylünün silahı verirken söylediği söz.
const GIFT_LINES := {
	"elara_yemini": "Bunu Seren'in yanında muhafız olduğum gün taşırdım. Artık benim değil, Ocak'ın. Al, Alden.",
	"fener_asasi": "Varkas'ın çırağıyken bu fenerle gece çalışırdım. Işığı hiç sönmedi. Artık senin yolunu aydınlatsın.",
	"fenn_arbaleti": "Bunu denizin öbür yakasından getirdim, satarım diye. Kimse alamadı. Sende dursun, sis dağılınca ödersin.",
	"terazi_hancerleri": "Kuyunun dibinde buldum! Biri altın biri gümüş, ikisi de parlıyor. Sen yargıçsın, sen tartarsın. Al!",
	"bram_tirpani": "Tarlada ot biçerdim, sis geldi, tarla kalmadı. Elara kutsadı bunu. Sen daha iyi biçersin.",
}


static func info(id: String) -> Dictionary:
	return WEAPONS.get(id, WEAPONS["safak_disi"])


## Elde etme yolunu anlatan kısa metin.
static func source_text(id: String) -> String:
	var w := info(id)
	match w["source"]:
		"shop":
			return "Demirci Mira'dan %d Kül özü" % w["cost"]
		"dungeon":
			return "Zindan ödülü: %s" % {"unutulmus_mahzen": "Unutulmuş Mahzen", "kovuk_agaci": "Kovuk Ağacı", "batik_kule": "Batık Çan Kulesi"}.get(w["dungeon"], "zindan")
		"story":
			return "%s verir (Ocak Sv %d)" % [{"elara": "Rahibe Elara", "bram": "Bram", "fenn": "Tüccar Fenn", "tobi": "Tobi"}.get(w["giver"], w["giver"]), w["hearth"]]
	return "Başlangıç silahı"




## Yargıcın sol elindeki eş hançer (bazı çiftler aynalı ya da farklı renkte).
static func build_left(id: String) -> Node3D:
	var n := JW.build(id, true)
	n.name = "Weapon"
	return n


static func build(id: String) -> Node3D:
	var n := _build(id)
	n.name = "Bow" if class_of(id) == "isik_okcusu" else "Weapon"  # yay kodda ArmL/Bow olarak aranır
	return n


static func _build(id: String) -> Node3D:
	if class_of(id) == "isik_buyucusu":
		return MW.build(id)
	if class_of(id) == "isik_okcusu":
		return AW.build(id)
	if class_of(id) == "ilahi_yargic":
		return JW.build(id, false)
	match id:
		"safak_disi":
			return CM._dawn_tooth(GOLD)
		"safak_disi_arinmis":
			return _purified()
		"muhafiz_gurzu":
			return _mace()
		"kul_baltasi":
			return _axe()
		"gunes_mizragi":
			return _spear()
		"seren_cekici":
			return _hammer()
		"aurel_isini":
			return _light_blade()
		"elara_yemini":
			return _flail()
		"bram_tirpani":
			return _scythe()
	return CM._dawn_tooth(GOLD)


static func _grip(n: Node3D, length := 0.18, col := LEATHER) -> void:
	CM._add(n, CM._box(0.045, length, 0.045), CM._mat(col), Vector3(0, 0, 0))
	CM._add(n, CM._sphere(0.04), CM._mat(GOLD.darkened(0.3)), Vector3(0, -length / 2 - 0.03, 0))


static func _purified() -> Node3D:
	var n := Node3D.new()
	_grip(n)
	# Güneş kulplu balçak
	CM._add(n, CM._box(0.32, 0.05, 0.06), CM._mat(GOLD.darkened(0.15)), Vector3(0, 0.11, 0))
	var disc := CM._add(n, CM._cyl(0.07, 0.03, 10), CM._glow(GOLD, 1.5), Vector3(0, 0.11, 0))
	disc.rotation_degrees.x = 90
	CM._add(n, CM._box(0.11, 0.95, 0.025), CM._mat(STEEL), Vector3(0, 0.62, 0))
	var tip := PrismMesh.new()
	tip.size = Vector3(0.11, 0.14, 0.025)
	CM._add(n, tip, CM._mat(STEEL), Vector3(0, 1.16, 0))
	# Namlu ortasında altın oluk
	CM._add(n, CM._box(0.025, 0.85, 0.03), CM._glow(GOLD, 1.8), Vector3(0, 0.6, 0))
	return n


static func _mace() -> Node3D:
	var n := Node3D.new()
	_grip(n, 0.2)
	CM._add(n, CM._cyl(0.035, 0.6, 6), CM._mat(WOOD), Vector3(0, 0.38, 0))
	CM._add(n, CM._cyl(0.05, 0.05, 8), CM._mat(GOLD.darkened(0.2)), Vector3(0, 0.66, 0))
	CM._add(n, CM._sphere(0.11), CM._mat(IRON), Vector3(0, 0.8, 0))
	# Altı kanatlı demir baş
	for k in 6:
		var f := CM._add(n, CM._box(0.03, 0.22, 0.1), CM._mat(IRON.lightened(0.15)), Vector3(0, 0.8, 0))
		f.rotation_degrees.y = k * 60
		f.position += Vector3(sin(deg_to_rad(k * 60)), 0, cos(deg_to_rad(k * 60))) * 0.1
	CM._add(n, CM._sphere(0.035), CM._glow(GOLD, 1.5), Vector3(0, 0.95, 0))
	return n


static func _axe() -> Node3D:
	var n := Node3D.new()
	_grip(n, 0.2, Color("4a3424"))
	CM._add(n, CM._cyl(0.032, 0.75, 6), CM._mat(Color("3a2a1f")), Vector3(0, 0.45, 0))
	# Hilal biçimli ağız: üst üste kutular, kenarında kor ışığı
	var head := Node3D.new()
	head.position = Vector3(0.0, 0.72, 0)
	n.add_child(head)
	CM._add(head, CM._box(0.1, 0.16, 0.05), CM._mat(Color("4b4b50")), Vector3(0.05, 0, 0))
	CM._add(head, CM._box(0.16, 0.3, 0.035), CM._mat(Color("5c5c62")), Vector3(0.17, 0, 0))
	CM._add(head, CM._box(0.06, 0.38, 0.03), CM._mat(Color("6c6c72")), Vector3(0.27, 0, 0))
	CM._add(head, CM._box(0.02, 0.36, 0.035), CM._glow(Color("ff7a2e"), 2.0), Vector3(0.305, 0, 0))
	CM._add(head, CM._box(0.06, 0.06, 0.04), CM._mat(Color("4b4b50")), Vector3(-0.06, 0, 0))
	return n


static func _spear() -> Node3D:
	var n := Node3D.new()
	CM._add(n, CM._cyl(0.03, 1.7, 6), CM._mat(WOOD.lightened(0.1)), Vector3(0, 0.45, 0))
	CM._add(n, CM._box(0.05, 0.22, 0.05), CM._mat(LEATHER), Vector3(0, 0.0, 0))
	# Güneş halkası ve yaprak uç
	var ring := TorusMesh.new()
	ring.inner_radius = 0.07
	ring.outer_radius = 0.1
	ring.rings = 12
	ring.ring_segments = 4
	var r := CM._add(n, ring, CM._glow(GOLD, 1.4), Vector3(0, 1.32, 0))
	r.rotation_degrees.x = 90
	var blade := SphereMesh.new()
	blade.radius = 0.07
	blade.height = 0.42
	blade.radial_segments = 4
	blade.rings = 3
	var b := CM._add(n, blade, CM._mat(STEEL), Vector3(0, 1.52, 0))
	b.scale = Vector3(1, 1, 0.35)
	CM._add(n, CM._box(0.015, 0.34, 0.03), CM._glow(GOLD, 1.6), Vector3(0, 1.52, 0))
	# Kırmızı kurdele
	CM._add(n, CM._box(0.05, 0.25, 0.01), CM._mat(Color("c9452e")), Vector3(0.05, 1.2, 0), Vector3(0, 0, -20))
	return n


static func _hammer() -> Node3D:
	var n := Node3D.new()
	_grip(n, 0.35)
	CM._add(n, CM._cyl(0.035, 0.95, 6), CM._mat(WOOD), Vector3(0, 0.55, 0))
	var head := Node3D.new()
	head.position = Vector3(0, 1.08, 0)
	n.add_child(head)
	CM._add(head, CM._box(0.42, 0.22, 0.22), CM._mat(IRON), Vector3(0.05, 0, 0))
	CM._add(head, CM._box(0.08, 0.26, 0.26), CM._mat(GOLD.darkened(0.25)), Vector3(0.05, 0, 0))
	var sun := CM._add(head, CM._cyl(0.075, 0.02, 10), CM._glow(GOLD, 1.8), Vector3(0.05, 0, 0.12))
	sun.rotation_degrees.x = 90
	var spike := PrismMesh.new()
	spike.size = Vector3(0.12, 0.2, 0.08)
	CM._add(head, spike, CM._mat(IRON.lightened(0.2)), Vector3(-0.25, 0, 0), Vector3(0, 0, 90))
	CM._add(head, CM._box(0.2, 0.05, 0.05), CM._mat(IRON.lightened(0.1)), Vector3(0.05, 0.14, 0))
	return n


static func _light_blade() -> Node3D:
	var n := Node3D.new()
	_grip(n, 0.18, Color("f3e3c0"))
	# Kanat biçimli balçak
	for side in [-1, 1]:
		CM._add(n, CM._box(0.18, 0.05, 0.05), CM._mat(GOLD), Vector3(side * 0.1, 0.12, 0), Vector3(0, 0, side * 20))
	var core := CM._add(n, CM._box(0.06, 1.05, 0.03), CM._glow(Color("fff4c8"), 3.0), Vector3(0, 0.68, 0))
	var halo_m := CM._glow(Color(1.0, 0.85, 0.4, 1.0), 1.2)
	halo_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_m.albedo_color.a = 0.35
	CM._add(n, CM._box(0.14, 1.12, 0.05), halo_m, Vector3(0, 0.68, 0))
	var tip := PrismMesh.new()
	tip.size = Vector3(0.14, 0.18, 0.04)
	CM._add(n, tip, CM._glow(Color("fff4c8"), 3.0), Vector3(0, 1.32, 0))
	# Namlunun etrafında süzülen üç rün halkası
	for i in 3:
		var t := TorusMesh.new()
		t.inner_radius = 0.1
		t.outer_radius = 0.12
		t.rings = 14
		t.ring_segments = 3
		CM._add(n, t, CM._glow(GOLD, 1.5), Vector3(0, 0.4 + i * 0.32, 0))
	return core.get_parent() as Node3D


static func _flail() -> Node3D:
	var n := Node3D.new()
	_grip(n, 0.22, Color("e8e0cc"))
	CM._add(n, CM._cyl(0.04, 0.3, 6), CM._mat(Color("d9a63c")), Vector3(0, 0.25, 0))
	CM._add(n, CM._sphere(0.05), CM._mat(GOLD), Vector3(0, 0.42, 0))
	# Zincir halkaları ve güneş topu
	for i in 5:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.025
		ring.outer_radius = 0.045
		ring.rings = 8
		ring.ring_segments = 4
		var r := CM._add(n, ring, CM._mat(IRON.lightened(0.2)), Vector3(0, 0.5 + i * 0.07, 0))
		r.rotation_degrees = Vector3(90 if i % 2 == 0 else 0, 0, 0)
	CM._add(n, CM._sphere(0.14), CM._mat(Color("e8e0cc")), Vector3(0, 0.98, 0))
	for k in 8:
		var a := TAU * k / 8.0
		var sp := PrismMesh.new()
		sp.size = Vector3(0.06, 0.1, 0.06)
		var m := CM._add(n, sp, CM._mat(GOLD), Vector3(0, 0.98, 0) + Vector3(cos(a), sin(a), 0) * 0.15)
		m.rotation.z = a - PI / 2
	CM._add(n, CM._sphere(0.06), CM._glow(GOLD, 2.0), Vector3(0, 0.98, -0.12))
	return n


static func _scythe() -> Node3D:
	var n := Node3D.new()
	_grip(n, 0.3)
	CM._add(n, CM._cyl(0.032, 1.3, 6), CM._mat(WOOD.lightened(0.15)), Vector3(0, 0.6, 0))
	# Orta tutamak
	CM._add(n, CM._box(0.16, 0.04, 0.04), CM._mat(WOOD), Vector3(0.06, 0.55, 0), Vector3(0, 0, 10))
	# Kavisli ağız: uçtan yana doğru incelen kutular
	var head := Node3D.new()
	head.position = Vector3(0, 1.22, 0)
	n.add_child(head)
	for i in 6:
		var t := float(i) / 5.0
		var seg := CM._add(head, CM._box(0.14, 0.05 - t * 0.025, 0.02), CM._mat(STEEL), Vector3(-0.07 - i * 0.12, -t * t * 0.22, 0))
		seg.rotation_degrees.z = -t * 35.0
	CM._add(head, CM._box(0.7, 0.012, 0.025), CM._glow(GOLD, 1.6), Vector3(-0.36, -0.06, 0), Vector3(0, 0, -14))
	CM._add(head, CM._box(0.08, 0.1, 0.05), CM._mat(IRON), Vector3(0, 0, 0))
	return n
