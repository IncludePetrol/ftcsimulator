extends SceneTree
## Collaudo della classifica online contro il vero Firebase (serve internet).
## Scrive voci di prova "TEST" nella sfida raccolta: poi vanno cancellate con
##   npx firebase-tools firestore:delete sfide/raccolta/voci/<uid> --project ftcsimulator-biobuzz -f
##   Godot_v4.6.2-stable_win64_console.exe --headless --path . -s res://tests/online_check.gd
var ok := 0
var ko := 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		ok += 1
		print("  OK   ", msg)
	else:
		ko += 1
		print("  KO   ", msg)


func _initialize() -> void:
	_prova.call_deferred()


func _prova() -> void:
	var co: Node = root.get_node("ClassificaOnline")
	_check(co.pulisci_nome('  Ma"rio  <b>  Rossi\n ') == "Mario b Rossi", "nickname ripulito: '%s'" % co.pulisci_nome('  Ma"rio  <b>  Rossi\n '))
	_check(co.pulisci_nome("   ") == "Pilota", "nickname vuoto -> Pilota")
	_check(await co._login(), "account anonimo")
	var uid: String = co.uid
	print("     uid ", uid)
	_check(await co._scrivi("raccolta", "TEST", 5.0) == 200, "primo risultato accettato")
	_check(await co._scrivi("raccolta", "TEST", 3.0) == 403, "risultato peggiore rifiutato")
	_check(await co._scrivi("raccolta", "TEST", 7.0) == 200, "risultato migliore accettato")
	_check(await co._scrivi("raccolta", "TEST", 500.0) == 403, "valore impossibile rifiutato")
	_check(await co._scrivi("percorso", "TEST", 1.0) == 403, "percorso sotto 3 s rifiutato")
	_check(await co._scrivi("trucco", "TEST", 1.0) == 403, "sfida inesistente rifiutata")
	co.uid = "qualcunAltro"
	_check(await co._scrivi("raccolta", "TEST", 9.0) == 403, "documento di un altro rifiutato")
	co.uid = uid
	await co.scarica("raccolta")
	_check(co.posizione("raccolta") > 0, "voce scaricata (posizione %d)" % co.posizione("raccolta"))
	print(co.testo("raccolta"))
	co._token = ""
	_check(await co._login() and co.uid == uid, "token rinnovato, stesso account")
	print("Test: %d   verdi: %d   rossi: %d" % [ok + ko, ok, ko])
	print("UID_TEST=", uid)
	quit(1 if ko > 0 else 0)
