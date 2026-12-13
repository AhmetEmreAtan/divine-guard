extends RefCounted
## Karakter ağacı (T paneli): Nitelikler, Yetenekler, Erdemler.
## Puanlar ayrı havuzlardan gelir. Tüm sayılar taslak (T): denge için yalnızca bu dosyayı değiştirmek yeterli.

## Her seviye atlamada kazanılan nitelik puanı
const ATTR_PER_LEVEL := 3
## Erdem puanı her ERDEM_EVERY seviyede bir gelir (Sv 2, 4, 6 ... 20 → toplam 10)
const VIRTUE_EVERY := 2
## En fazla kaç puan bir niteliğe verilebilir
const ATTR_MAX := 30

## Nitelikler: per = puan başına etki
const ATTRS := {
	"guc": {"name": "Güç", "icon": "heavy", "desc": "Tüm saldırı ve yetenek hasarı", "per": {"damage": 0.03}},
	"dayaniklilik": {"name": "Dayanıklılık", "icon": "shield", "desc": "En yüksek can", "per": {"hp": 6.0}},
	"ceviklik": {"name": "Çeviklik", "icon": "dash", "desc": "Kritik şansı ve koşu hızı", "per": {"crit": 0.01, "speed": 0.015}},
	"irade": {"name": "İrade", "icon": "aura", "desc": "Yetenek bekleme süreleri (mana gelince mana da)", "per": {"cooldown": 0.025}},
}
const ATTR_ORDER := ["guc", "dayaniklilik", "ceviklik", "irade"]
## İrade ile bekleme süresi en fazla bu kadar kısalır
const COOLDOWN_FLOOR := 0.5

## Erdemler: Alden'in kişiliği. Her dalda 3 düğüm sırayla alınır; düğüm i en erken TIER_LEVEL[i]'de.
const TIER_LEVEL := [2, 6, 12]
const VIRTUES := {
	"cesaret": {"name": "Cesaret", "color": Color(1.0, 0.45, 0.3), "nodes": [
		{"id": "son_direnis", "name": "Son Direniş", "desc": "Canın %35'in altındayken +%15 hasar."},
		{"id": "kan_atesi", "name": "Kan Ateşi", "desc": "Düşman öldürünce 2 sn +%20 koşu hızı."},
		{"id": "yilmaz", "name": "Yılmaz", "desc": "Canın %35'in altındayken alınan hasar -%20."},
	]},
	"merhamet": {"name": "Merhamet", "color": Color(0.5, 1.0, 0.6), "nodes": [
		{"id": "sifaci_el", "name": "Şifacı El", "desc": "İksirler %25 daha fazla iyileştirir."},
		{"id": "sukun", "name": "Teselli", "desc": "İksir içince 4 sn alınan hasar -%25."},
		{"id": "lutuf", "name": "Lütuf", "desc": "Her öldürdüğün düşman 3 can verir."},
	]},
	"adalet": {"name": "Adalet", "color": Color(1.0, 0.85, 0.35), "nodes": [
		{"id": "hak", "name": "Hak", "desc": "Kritik vuruşlar 2 can verir."},
		{"id": "ceza", "name": "Ceza", "desc": "Canı %30'un altındaki düşmanlara +%20 hasar."},
		{"id": "hukum", "name": "Hüküm", "desc": "+%5 kritik şansı, kritik hasarı +%35."},
	]},
	"sabir": {"name": "Sabır", "color": Color(0.55, 0.75, 1.0), "nodes": [
		{"id": "nefes", "name": "Nefes", "desc": "Atılma bekleme süresi -%20."},
		{"id": "sukunet", "name": "Sükûnet", "desc": "1,2 sn saldırmazsan sonraki vuruşun +%30 hasar."},
		{"id": "derin_odak", "name": "Derin Odak", "desc": "Yetenek bekleme süreleri -%10."},
	]},
}
const VIRTUE_ORDER := ["cesaret", "merhamet", "adalet", "sabir"]

## Ocak'ta puanları sıfırlama bedeli: seviye başına Kül özü
const RESET_ASH_PER_LEVEL := 10


static func attr_points_total(level: int) -> int:
	return ATTR_PER_LEVEL * (level - 1)


static func virtue_points_total(level: int) -> int:
	return level / VIRTUE_EVERY


static func node_name(branch: String, rank: int) -> String:
	return VIRTUES[branch]["nodes"][rank - 1]["name"]
