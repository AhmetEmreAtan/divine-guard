extends RefCounted
## Karakter ağacı (T paneli): Nitelikler, Yetenekler, Erdemler.
## Puanlar ayrı havuzlardan gelir. Tüm sayılar taslak (T): denge için yalnızca bu dosyayı değiştirmek yeterli.
## Yetenek uzmanlıkları (Sv 3 ve Sv 5 seçimleri) scripts/skill_data.gd içinde: SKILL_MODS.

## Her seviye atlamada kazanılan nitelik puanı (Sv 30'da toplam 87)
const ATTR_PER_LEVEL := 3
## Erdem puanı her VIRTUE_EVERY seviyede bir gelir (Sv 2, 4 ... 30 → toplam 15; ağaçta 20 düğüm var)
const VIRTUE_EVERY := 2
## En fazla kaç puan bir niteliğe verilebilir
const ATTR_MAX := 30

## Nitelikler: per = puan başına etki
const ATTRS := {
	"guc": {"name": "Güç", "icon": "heavy", "desc": "Tüm saldırı ve yetenek hasarı", "per": {"damage": 0.03}},
	"dayaniklilik": {"name": "Dayanıklılık", "icon": "shield", "desc": "En yüksek can", "per": {"hp": 6.0}},
	"ceviklik": {"name": "Çeviklik", "icon": "dash", "desc": "Kritik şansı ve koşu hızı", "per": {"crit": 0.01, "speed": 0.015}},
	"irade": {"name": "İrade", "icon": "aura", "desc": "Yetenek bekleme süreleri", "per": {"cooldown": 0.02}},
}
const ATTR_ORDER := ["guc", "dayaniklilik", "ceviklik", "irade"]
## İrade ile bekleme süresi en fazla bu kadar kısalır
const COOLDOWN_FLOOR := 0.5

## Nitelik eşikleri: niteliğe bu kadar puan verince pasif açılır.
const ATTR_PERKS := {
	"guc": [
		{"at": 10, "id": "agir_el", "name": "Ağır El", "desc": "Ağır saldırı +%20 hasar."},
		{"at": 20, "id": "yikim", "name": "Yıkım", "desc": "Kritik hasarı +%20."},
		{"at": 30, "id": "titan", "name": "Titan", "desc": "Tüm hasar +%10."},
	],
	"dayaniklilik": [
		{"at": 10, "id": "kalin_deri", "name": "Kalın Deri", "desc": "Alınan hasar -%5."},
		{"at": 20, "id": "can_pinari", "name": "Can Pınarı", "desc": "Saniyede 0,5 can yenilenir."},
		{"at": 30, "id": "kaya", "name": "Kaya", "desc": "Alınan hasar -%10, geri itilmezsin."},
	],
	"ceviklik": [
		{"at": 10, "id": "hafif_adim", "name": "Hafif Adım", "desc": "Atılma bekleme süresi -%15."},
		{"at": 20, "id": "kacinma", "name": "Kaçınma", "desc": "%8 ihtimalle saldırıdan kaçarsın."},
		{"at": 30, "id": "keskin_goz", "name": "Keskin Göz", "desc": "Kritik şansı +%5."},
	],
	"irade": [
		{"at": 10, "id": "odak", "name": "Odak", "desc": "Yetenek kullanınca 3 can."},
		{"at": 20, "id": "akis", "name": "Akış", "desc": "Yetenek hasarı +%15."},
		{"at": 30, "id": "bilge", "name": "Bilge", "desc": "%15 ihtimalle bekleme başlamaz."},
	],
}

## Erdemler: Alden'in kişiliği. 5 kademe; kademe i en erken TIER_LEVEL[i]'de alınır ve sırayla gider.
## Bir kademe ya tek düğümdür ya da "choice": iki düğümden yalnızca biri seçilir (sıfırlamadan değişmez).
const TIER_LEVEL := [2, 6, 10, 15, 20]
const VIRTUES := {
	"cesaret": {"name": "Cesaret", "color": Color(1.0, 0.45, 0.3), "tiers": [
		{"id": "son_direnis", "name": "Son Direniş", "desc": "Canın %35'in altındayken +%15 hasar."},
		{"choice": [
			{"id": "kan_atesi", "name": "Kan Ateşi", "desc": "Düşman öldürünce 2 sn +%20 koşu hızı."},
			{"id": "ofke", "name": "Öfke", "desc": "Hasar alınca 3 sn +%12 hasar."},
		]},
		{"id": "yilmaz", "name": "Yılmaz", "desc": "Canın %35'in altındayken alınan hasar -%20."},
		{"choice": [
			{"id": "savas_narasi", "name": "Savaş Narası", "desc": "Düşman öldürünce 3 sn +%15 hasar."},
			{"id": "olumsuz", "name": "Ölümsüz", "desc": "Ölümcül darbede 1 canla kalırsın (90 sn'de bir)."},
		]},
		{"id": "kahraman", "name": "Kahraman", "desc": "Tüm hasar +%10, en yüksek can +%10."},
	]},
	"merhamet": {"name": "Merhamet", "color": Color(0.5, 1.0, 0.6), "tiers": [
		{"id": "sifaci_el", "name": "Şifacı El", "desc": "İksirler %25 daha fazla iyileştirir."},
		{"choice": [
			{"id": "teselli", "name": "Teselli", "desc": "İksir içince 4 sn alınan hasar -%25."},
			{"id": "bereket", "name": "Bereket", "desc": "Saniyede 0,6 can yenilenir."},
		]},
		{"id": "lutuf", "name": "Lütuf", "desc": "Her öldürdüğün düşman 3 can verir."},
		{"choice": [
			{"id": "ikinci_nefes", "name": "İkinci Nefes", "desc": "Canın %25'in altına düşünce 5 sn saniyede 4 can (60 sn'de bir)."},
			{"id": "bagislama", "name": "Bağışlama", "desc": "İksir içince 3 m içindeki düşmanlara 25 hasar, geri iter."},
		]},
		{"id": "aziz", "name": "Aziz", "desc": "Tüm iyileşmeler +%30."},
	]},
	"adalet": {"name": "Adalet", "color": Color(1.0, 0.85, 0.35), "tiers": [
		{"id": "hak", "name": "Hak", "desc": "Kritik vuruşlar 2 can verir."},
		{"choice": [
			{"id": "ceza", "name": "Ceza", "desc": "Canı %30'un altındaki düşmanlara +%20 hasar."},
			{"id": "kefaret", "name": "Kefaret", "desc": "Komutanlara ve zindan efendilerine +%15 hasar."},
		]},
		{"id": "hukum", "name": "Hüküm", "desc": "+%5 kritik şansı, kritik hasarı +%35."},
		{"choice": [
			{"id": "infaz", "name": "İnfaz", "desc": "Canı %12'nin altındaki sıradan düşmanı vuruşun öldürür."},
			{"id": "terazi", "name": "Terazi", "desc": "Kritik vuruştan sonra 2 sn alınan hasar -%15."},
		]},
		{"id": "adalet_kilici", "name": "Adaletin Kılıcı", "desc": "Kritik vuruşlar 2 m çevreye 12 hasarlık ışık saçar."},
	]},
	"sabir": {"name": "Sabır", "color": Color(0.55, 0.75, 1.0), "tiers": [
		{"id": "nefes", "name": "Nefes", "desc": "Atılma bekleme süresi -%20."},
		{"choice": [
			{"id": "sukunet", "name": "Sükûnet", "desc": "1,2 sn saldırmazsan sonraki vuruşun +%30 hasar."},
			{"id": "sebat", "name": "Sebat", "desc": "Atılmadan sonraki 1,5 sn içindeki ilk vuruş +%25 hasar."},
		]},
		{"id": "derin_odak", "name": "Derin Odak", "desc": "Yetenek bekleme süreleri -%10."},
		{"choice": [
			{"id": "meditasyon", "name": "Meditasyon", "desc": "Hareketsiz dururken saniyede 2 can yenilenir."},
			{"id": "zaman_bukumu", "name": "Zaman Bükümü", "desc": "Bir yetenek kullanınca diğerlerinin beklemesi 1,5 sn azalır."},
		]},
		{"id": "sonsuz_sabir", "name": "Sonsuz Sabır", "desc": "Atılma bekleme -%10, atılmada 0,25 sn daha hasar almazsın."},
	]},
}
const VIRTUE_ORDER := ["cesaret", "merhamet", "adalet", "sabir"]

## Ocak'ta puanları sıfırlama bedeli: seviye başına Kül özü
const RESET_ASH_PER_LEVEL := 10


static func attr_points_total(level: int) -> int:
	return ATTR_PER_LEVEL * (level - 1)


static func virtue_points_total(level: int) -> int:
	return level / VIRTUE_EVERY


## Kademedeki seçilebilir düğümler (tek düğümse bir elemanlı dizi).
static func tier_nodes(branch: String, tier: int) -> Array:
	var t: Dictionary = VIRTUES[branch]["tiers"][tier]
	return t["choice"] if t.has("choice") else [t]


static func find_node(branch: String, node_id: String) -> Dictionary:
	for t in VIRTUES[branch]["tiers"].size():
		for n in tier_nodes(branch, t):
			if n["id"] == node_id:
				return n
	return {}
