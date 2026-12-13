extends RefCounted
## Tek yuvalı kayıt: user://divine_guard_save.json (web'de tarayıcının IndexedDB'sinde kalır).
## Kaydedilen: sınıf, seviye, deneyim, yetenekler, Kül özü, kristal parçası, iksir kapasitesi, binek, Ocak seviyesi.

const PATH := "user://divine_guard_save.json"
const VERSION := 1


static func has_save() -> bool:
	return FileAccess.file_exists(PATH) and not load_data().is_empty()


static func load_data() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return {}
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(d) != TYPE_DICTIONARY or int(d.get("version", 0)) != VERSION:
		return {}
	return d


static func save_data(d: Dictionary) -> void:
	d["version"] = VERSION
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		push_warning("Kayıt yazılamadı: %s" % PATH)
		return
	f.store_string(JSON.stringify(d))
	f.close()


static func clear() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
