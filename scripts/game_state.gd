extends RefCounted
## Sahneler arasında taşınan oyun durumu (seçilen sınıf, kayıttan devam).

static var selected_class := "kutsal_savasci"
## true ise main.tscn açılınca kayıt yüklenir (menüdeki "Devam et").
static var continue_save := false
## Hikâye girişi (intro.tscn) bitince menü doğrudan ilahi yol (sınıf) seçimini açar.
static var intro_to_select := false
## Yeni oyunda köyde Rahibe Elara'yla tanışma konuşması oynasın mı (main.gd).
static var village_intro := false
