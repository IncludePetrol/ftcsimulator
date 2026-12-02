extends Node
## Classifica online (autoload "ClassificaOnline") su Firebase, piano gratuito.
##
## - Ogni computer ha un account ANONIMO (nessuna email o password): Identity Toolkit
##   "signUp" la prima volta, poi si rinnova il token col refresh token salvato.
## - Firestore: sfide/{sfida}/voci/{uid} = {nome, valore, data, versione}. Un documento per
##   computer e per sfida, che si puo' solo migliorare (lo impongono le regole del database,
##   vedi firebase/firestore.rules).
## - Se la rete non c'e' (o la scuola blocca Firebase) il risultato resta in coda in
##   user://online.cfg e si riprova al prossimo avvio o al prossimo risultato; nel frattempo
##   vale la classifica locale.
##
## La chiave qui sotto NON e' segreta: identifica solo il progetto (e' cosi' per tutte le app
## Firebase). La sicurezza la fanno le regole del database.

signal aggiornata(sfida: String)
signal risultato(sfida: String, posizione: int)

const API_KEY := "AIzaSyDp1R3kEFn-ljqs00PpPQBmRLti37vlFEw"
const PROGETTO := "ftcsimulator-biobuzz"
## versione del gioco: si cambia solo in project.godot (application/config/version)
var VERSIONE: String = ProjectSettings.get_setting("application/config/version", "")
const FILE := "user://online.cfg"
const N_VOCI := 10
const N_SCARICA := 30   # ne scarico di piu' per togliere i doppioni dello stesso pilota
const TIMEOUT := 8.0
const DOCS := "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents" % PROGETTO

var uid := ""
var _refresh := ""
var _token := ""
var _scadenza := 0.0
## sfida -> Array di {nome, valore, uid}
var voci := {}
## "" = mai provato, "ok", "offline"
var stato := ""
var _occupato := false
var _cfg := ConfigFile.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # funziona anche col menu aperto (gioco in pausa)
	_cfg.load(FILE)
	uid = _cfg.get_value("account", "uid", "")
	_refresh = _cfg.get_value("account", "refresh", "")
	for s in Classifica.SFIDE:
		voci[s] = _cfg.get_value("cache", s, [])
	if not _in_test():
		_avvio.call_deferred()


## Disattivata nei test automatici (non devono finire risultati finti online).
func _in_test() -> bool:
	for a in OS.get_cmdline_args():
		if a.contains("res://tests/") or a == "--senza-online":
			return true
	return false


func _avvio() -> void:
	await _svuota_coda()
	await scarica_tutte()


## Pulisce il nickname: niente caratteri di controllo, spazi doppi o simboli strani, max 20.
static func pulisci_nome(n: String) -> String:
	var out := ""
	for c in n.strip_edges():
		var u := c.unicode_at(0)
		if u < 32 or u == 127 or "\"\\<>{}".contains(c):
			continue
		out += c
	while out.contains("  "):
		out = out.replace("  ", " ")
	out = out.strip_edges().substr(0, 20)
	return out if not out.is_empty() else "Pilota"


## Registra un risultato: va in coda e si prova a inviarlo subito.
func invia(sfida: String, nome: String, valore: float) -> void:
	if not Classifica.SFIDE.has(sfida) or _in_test():
		return
	var basso: bool = Classifica.SFIDE[sfida]["basso_vince"]
	var inviato = _cfg.get_value("inviati", sfida, null)
	if inviato != null and (valore >= inviato if basso else valore <= inviato):
		return   # online c'e' gia' un mio risultato migliore
	var in_coda = _cfg.get_value("coda", sfida, null)
	if in_coda != null and (valore >= in_coda["valore"] if basso else valore <= in_coda["valore"]):
		return
	_cfg.set_value("coda", sfida, {"nome": pulisci_nome(nome), "valore": valore})
	_cfg.save(FILE)
	await _svuota_coda()


func _svuota_coda() -> void:
	if _occupato or not _cfg.has_section("coda"):
		return
	_occupato = true
	for sfida in _cfg.get_section_keys("coda"):
		if not await _login():
			break
		var v: Dictionary = _cfg.get_value("coda", sfida)
		var r := await _scrivi(sfida, v["nome"], float(v["valore"]))
		if r == 200 or r == 403 or r == 400:
			# 403 = online c'e' gia' un risultato migliore (o valore non plausibile): lo tolgo
			_cfg.erase_section_key("coda", sfida)
			if r == 200:
				_cfg.set_value("inviati", sfida, v["valore"])
			_cfg.save(FILE)
			if r == 200:
				await scarica(sfida)
				risultato.emit(sfida, posizione(sfida))
		elif r == 401:
			_token = ""
		else:
			break   # rete assente: riprovo piu' tardi
	_occupato = false


func _scrivi(sfida: String, nome: String, valore: float) -> int:
	var doc := "projects/%s/databases/(default)/documents/sfide/%s/voci/%s" % [PROGETTO, sfida, uid]
	var corpo := {"writes": [{
		"update": {"name": doc, "fields": {
			"nome": {"stringValue": nome},
			"valore": {"doubleValue": valore},
			"versione": {"stringValue": VERSIONE}}},
		"updateTransforms": [{"fieldPath": "data", "setToServerValue": "REQUEST_TIME"}]}]}
	var r := await _http(DOCS + ":commit", HTTPClient.METHOD_POST, corpo, true)
	return r[0]


## Scarica le prime N voci di una sfida: una per pilota (stesso nickname da piu' computer o
## dopo una reinstallazione = stessa persona, resta il risultato migliore).
func scarica(sfida: String) -> void:
	var basso: bool = Classifica.SFIDE[sfida]["basso_vince"]
	var q := {"structuredQuery": {
		"from": [{"collectionId": "voci"}],
		"orderBy": [{"field": {"fieldPath": "valore"}, "direction": "ASCENDING" if basso else "DESCENDING"}],
		"limit": N_SCARICA}}
	var r := await _http(DOCS + "/sfide/%s:runQuery" % sfida, HTTPClient.METHOD_POST, q, false)
	if r[0] != 200 or not (r[1] is Array):
		stato = "offline"
		aggiornata.emit(sfida)
		return
	var l: Array = []
	for riga in r[1]:
		if not (riga is Dictionary) or not riga.has("document"):
			continue
		var f: Dictionary = riga["document"].get("fields", {})
		var val: Dictionary = f.get("valore", {})
		var num := float(val.get("doubleValue", val.get("integerValue", 0)))
		l.append({"nome": str(f.get("nome", {}).get("stringValue", "?")), "valore": num,
				"uid": str(riga["document"]["name"]).get_file()})
	l = Classifica.migliori_per_pilota(l, basso)
	if l.size() > N_VOCI:
		l.resize(N_VOCI)
	voci[sfida] = l
	stato = "ok"
	_cfg.set_value("cache", sfida, l)
	_cfg.save(FILE)
	aggiornata.emit(sfida)


func scarica_tutte() -> void:
	for s in Classifica.SFIDE:
		await scarica(s)


## Mia posizione nella classifica scaricata (0 = fuori dai primi N).
func posizione(sfida: String) -> int:
	var l: Array = voci.get(sfida, [])
	for i in l.size():
		if l[i]["uid"] == uid and uid != "":
			return i + 1
	return 0


func testo(sfida: String) -> String:
	var l: Array = voci.get(sfida, [])
	if l.is_empty():
		return "  (nessun risultato online)" if stato == "ok" else "  (non raggiungibile: niente internet?)"
	var righe := PackedStringArray()
	for i in l.size():
		var v: Dictionary = l[i]
		var tu := "  ← tu" if v["uid"] == uid and uid != "" else ""
		righe.append("  %2d. %-20s %s%s" % [i + 1, v["nome"], Classifica.formatta(sfida, v["valore"]), tu])
	return "\n".join(righe)


# --- account anonimo ---------------------------------------------------------

func _login() -> bool:
	if _token != "" and Time.get_unix_time_from_system() < _scadenza - 60.0:
		return true
	if _refresh != "":
		var r := await _http("https://securetoken.googleapis.com/v1/token?key=" + API_KEY,
				HTTPClient.METHOD_POST, {"grant_type": "refresh_token", "refresh_token": _refresh}, false)
		if r[0] == 200 and r[1] is Dictionary:
			_salva_account(r[1].get("user_id", uid), r[1]["refresh_token"], r[1]["id_token"], r[1]["expires_in"])
			return true
		if r[0] == 0 or r[0] >= 500:
			return false   # rete assente
	var s := await _http("https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=" + API_KEY,
			HTTPClient.METHOD_POST, {"returnSecureToken": true}, false)
	if s[0] == 200 and s[1] is Dictionary:
		_salva_account(s[1]["localId"], s[1]["refreshToken"], s[1]["idToken"], s[1]["expiresIn"])
		if _cfg.has_section("inviati"):
			_cfg.erase_section("inviati")
		return true
	return false


func _salva_account(id: String, refresh: String, token: String, durata) -> void:
	uid = id
	_refresh = refresh
	_token = token
	_scadenza = Time.get_unix_time_from_system() + float(durata)
	_cfg.set_value("account", "uid", uid)
	_cfg.set_value("account", "refresh", _refresh)
	_cfg.save(FILE)


# --- HTTP ---------------------------------------------------------------------

## Restituisce [codice HTTP (0 = rete assente), JSON della risposta].
func _http(url: String, metodo: int, corpo: Dictionary, autenticato: bool) -> Array:
	var h := HTTPRequest.new()
	h.timeout = TIMEOUT
	add_child(h)
	var intest := PackedStringArray(["Content-Type: application/json"])
	if autenticato:
		intest.append("Authorization: Bearer " + _token)
	if h.request(url, intest, metodo, JSON.stringify(corpo)) != OK:
		h.queue_free()
		return [0, null]
	var res: Array = await h.request_completed
	h.queue_free()
	if res[0] != HTTPRequest.RESULT_SUCCESS:
		return [0, null]
	return [res[1], JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())]
