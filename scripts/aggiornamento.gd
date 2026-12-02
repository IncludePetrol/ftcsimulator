extends Node
## Aggiornamento automatico (autoload "Aggiornamento") dalle release di GitHub.
##
## - All'avvio chiede a GitHub l'ultima release, al massimo una volta all'ora per computer:
##   GitHub accetta 60 richieste all'ora per indirizzo IP e in un laboratorio i PC escono tutti
##   dallo stesso indirizzo. Se GitHub non risponde (o rifiuta) non succede niente.
## - Se la release e' piu' nuova, il menu principale chiede se aggiornare (FinestraAggiornamento).
## - Windows, gioco esportato, cartella scrivibile. Ogni file scaricato si controlla con dimensione
##   e SHA-256 dati da GitHub; l'exe in uso si rinomina in ".old" (Windows lo permette anche
##   mentre gira) e al primo avvio la nuova versione lo cancella.
##   - Gioco installato col setup (accanto all'exe c'e' unins000.exe): scarica FTCSimulator_Setup.exe,
##     lo avvia in silenzio e si chiude; il setup scrive il nuovo exe, aggiorna la voce in "App
##     installate" e riapre il gioco (installer/ftcsimulator.iss).
##   - Exe portatile: scarica il nuovo exe accanto a quello in uso (".new"), lo mette al suo
##     posto, lo avvia e chiude questo.
## - Negli altri casi (macOS, gioco avviato dall'editor, cartella protetta) apre la pagina della
##   release nel browser.
## La versione del gioco e' una sola: application/config/version in project.godot.
## Per provarlo senza pubblicare una release: -- --aggiornamento-da=http://127.0.0.1:8765/release.json

signal stato_cambiato
## C'e' una versione piu' nuova. manuale = trovata con "Controlla ora" dal menu.
signal disponibile(manuale: bool)
signal avanzamento(fatti: int, totale: int)

const REPO := "IncludePetrol/ftcsimulator"
const API := "https://api.github.com/repos/%s/releases/latest" % REPO
const PAGINA_VERSIONI := "https://github.com/%s/releases" % REPO
const FILE_WINDOWS := "FTCSimulator_Windows.exe"
const FILE_SETUP := "FTCSimulator_Setup.exe"
const FILE := "user://aggiornamento.cfg"
const SECONDI_TRA_CONTROLLI := 3600.0
const TIMEOUT := 10.0
const FERMO_MAX := 30.0   # s senza ricevere dati: il download si considera interrotto

enum Stato { NIENTE, CONTROLLO, DISPONIBILE, SCARICAMENTO, VERIFICA, INSTALLAZIONE, ERRORE }

var stato := Stato.NIENTE
var errore := ""
## Ultimo controllo: "" = mai, "ultima" = hai gia' l'ultima versione, "nuova" = c'e' una
## release piu' nuova, "errore" = GitHub non ha risposto (il perche' e' in "errore")
var esito := ""
## release piu' nuova di questa: {tag, versione, note, pagina, file, url, dimensione, sha256, setup}
## (url, dimensione e sha256 sono del file da scaricare: il setup se il gioco e' installato)
var release := {}
var controllo_automatico := true
var versione_saltata := ""
## Non vuota al primo avvio dopo un aggiornamento: la versione da cui si e' aggiornato.
var aggiornato_da := ""
var fatti := 0
var totale := 0
var _cfg := ConfigFile.new()
var _proposta := false
var _download: HTTPRequest
var _fermo_da := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # funziona anche a gioco in pausa
	_cfg.load(FILE)
	controllo_automatico = _cfg.get_value("opzioni", "controllo_automatico", true)
	versione_saltata = _cfg.get_value("opzioni", "versione_saltata", "")
	var da: String = _cfg.get_value("installazione", "da", "")
	if da != "":
		_cfg.erase_section("installazione")
		_cfg.save(FILE)
		if confronta(versione_locale(), da) > 0:
			aggiornato_da = da
	if _in_test():
		return
	_pulisci()
	if controllo_automatico:
		controlla.call_deferred(false)


static func versione_locale() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0"))


## -1, 0, 1 come a <, =, > b. Accetta "v1.2.4", "1.2", "1.3.0-beta".
static func confronta(a: String, b: String) -> int:
	var pa := _numeri(a)
	var pb := _numeri(b)
	for i in maxi(pa.size(), pb.size()):
		var x: int = pa[i] if i < pa.size() else 0
		var y: int = pb[i] if i < pb.size() else 0
		if x != y:
			return 1 if x > y else -1
	return 0


static func _numeri(v: String) -> Array[int]:
	var s := v.strip_edges().trim_prefix("v").trim_prefix("V").split("-")[0].split("+")[0]
	var out: Array[int] = []
	for p in s.split("."):
		if not p.is_valid_int():
			break
		out.append(p.to_int())
	return out


## Dal testo della release (markdown) tiene la parte "Novita'", in testo semplice.
static func estrai_note(corpo: String) -> String:
	var righe := corpo.replace("\r", "").split("\n")
	var inizio := -1
	for i in righe.size():
		if righe[i].strip_edges().to_lower().begins_with("## novit"):
			inizio = i + 1
			break
	var link := RegEx.create_from_string("\\[([^\\]]*)\\]\\([^)]*\\)")
	var out := PackedStringArray()
	for i in range(maxi(inizio, 0), righe.size()):
		var s := righe[i].strip_edges()
		if inizio >= 0 and (s.begins_with("#") or s.begins_with("---") or s.begins_with("Istruzioni complete")):
			break
		if s.begins_with("|") or s.begins_with("#") or s.begins_with("---"):
			continue
		s = link.sub(s, "$1", true).replace("**", "").replace("`", "").replace("*", "")
		if s.begins_with("- "):
			s = "•  " + s.substr(2)
		if s == "" and (out.is_empty() or out[out.size() - 1] == ""):
			continue
		out.append(s)
	while not out.is_empty() and out[out.size() - 1] == "":
		out.resize(out.size() - 1)
	var t := "\n".join(out)
	return t.substr(0, 1500) + "…" if t.length() > 1500 else t


# --- controllo ----------------------------------------------------------------

## Chiede a GitHub l'ultima release. manuale = dal pulsante "Controlla ora": ignora l'intervallo
## e la versione saltata, e dice com'e' andata anche se non c'e' niente di nuovo.
func controlla(manuale := false) -> void:
	if stato in [Stato.CONTROLLO, Stato.SCARICAMENTO, Stato.VERIFICA, Stato.INSTALLAZIONE]:
		return
	var ora := Time.get_unix_time_from_system()
	var dati: Dictionary = _cfg.get_value("cache", "release", {})
	if _cfg.get_value("cache", "api", "") != _url_api() or not dati.has("file"):
		dati = {}   # altra fonte, o cache della 1.2.5 (senza l'elenco dei file)
	if not manuale and not dati.is_empty() and ora - float(_cfg.get_value("cache", "quando", 0.0)) < SECONDI_TRA_CONTROLLI:
		_usa(dati, false)
		return
	_imposta(Stato.CONTROLLO)
	var intest := PackedStringArray(["Accept: application/vnd.github+json", "X-GitHub-Api-Version: 2022-11-28", _user_agent()])
	var h := HTTPRequest.new()
	h.timeout = TIMEOUT
	add_child(h)
	if h.request(_url_api(), intest) != OK:
		h.queue_free()
		_fallito("Non riesco a contattare GitHub.")
		return
	var res: Array = await h.request_completed
	h.queue_free()
	if res[0] != HTTPRequest.RESULT_SUCCESS:
		_fallito("GitHub non raggiungibile: manca internet o la rete lo blocca.")
		return
	var codice: int = res[1]
	if codice == 200:
		var p = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
		if not (p is Dictionary):
			_fallito("Risposta di GitHub non valida.")
			return
		dati = _riduci(p)
		_cfg.set_value("cache", "release", dati)
		_cfg.set_value("cache", "api", _url_api())
	else:
		_fallito("GitHub ha risposto %d%s." % [codice, ": troppe richieste da questa rete, riprova piu' tardi" if codice in [403, 429] else ""])
		return
	_cfg.set_value("cache", "quando", ora)
	_cfg.save(FILE)
	_usa(dati, manuale)


## Tiene solo quello che serve della risposta di GitHub (finisce in aggiornamento.cfg).
func _riduci(p: Dictionary) -> Dictionary:
	var r := {"tag": str(p.get("tag_name", "")), "note": str(p.get("body", "")),
			"pagina": str(p.get("html_url", PAGINA_VERSIONI)), "file": {}}
	if p.get("draft", false) or p.get("prerelease", false):
		r["tag"] = ""
	var assets = p.get("assets", [])
	for a in (assets if assets is Array else []):
		if a is Dictionary and a.get("name", "") in [FILE_WINDOWS, FILE_SETUP]:
			var d := str(a.get("digest", ""))
			r["file"][a["name"]] = {"url": str(a.get("browser_download_url", "")), "dimensione": int(a.get("size", 0)),
					"sha256": d.substr(7).to_lower() if d.begins_with("sha256:") else ""}
	return r


func _usa(dati: Dictionary, manuale: bool) -> void:
	var tag := str(dati.get("tag", ""))
	if _numeri(tag).is_empty() or confronta(tag, versione_locale()) <= 0:
		release = {}
		esito = "ultima"
		_imposta(Stato.NIENTE)
		return
	release = dati.duplicate()
	release["versione"] = tag.trim_prefix("v").trim_prefix("V")
	release["note"] = estrai_note(str(dati.get("note", "")))
	# gioco installato: si aggiorna col setup (aggiorna anche "App installate"); senza setup
	# nella release si sostituisce l'exe come per la versione portatile
	var file: Dictionary = dati.get("file", {})
	release["setup"] = installato() and file.has(FILE_SETUP)
	var scelto: Dictionary = file.get(FILE_SETUP if release["setup"] else FILE_WINDOWS, {})
	release["url"] = str(scelto.get("url", ""))
	release["dimensione"] = int(scelto.get("dimensione", 0))
	release["sha256"] = str(scelto.get("sha256", ""))
	esito = "nuova"
	_imposta(Stato.DISPONIBILE)
	disponibile.emit(manuale)


## Il controllo non e' riuscito: l'errore resta in "errore" (lo mostra il menu) ma non si apre
## nessuna finestra. Se prima era stata trovata una release, resta disponibile.
func _fallito(msg: String) -> void:
	errore = msg
	esito = "errore"
	_imposta(Stato.DISPONIBILE if not release.is_empty() else Stato.NIENTE)


## Da proporre nel menu principale: una volta per avvio, se non e' la versione saltata.
func da_proporre() -> bool:
	return stato == Stato.DISPONIBILE and not _proposta and release.get("versione", "") != versione_saltata


func proposta_fatta() -> void:
	_proposta = true


func salta() -> void:
	versione_saltata = release.get("versione", "")
	_cfg.set_value("opzioni", "versione_saltata", versione_saltata)
	_cfg.save(FILE)


func imposta_controllo_automatico(si: bool) -> void:
	controllo_automatico = si
	_cfg.set_value("opzioni", "controllo_automatico", si)
	_cfg.save(FILE)


func apri_pagina() -> void:
	OS.shell_open(release.get("pagina", PAGINA_VERSIONI))


## "" se l'aggiornamento si installa da solo, altrimenti perche' no (si apre la pagina).
func motivo_manuale() -> String:
	if OS.get_name() == "macOS":
		return "Su Mac per ora l'aggiornamento si scarica dalla pagina della release."
	if OS.get_name() != "Windows":
		return "Su questo sistema l'aggiornamento si scarica dalla pagina della release."
	if OS.has_feature("editor"):
		return "Il gioco e' avviato dall'editor di Godot: si aggiorna col codice, non da qui."
	if str(release.get("url", "")) == "":
		return "Questa versione non ha il file per Windows: scaricalo dalla pagina della release."
	if not _cartella_scrivibile():
		if installato():
			return "Il simulatore e' installato per tutti gli utenti: per aggiornarlo serve un amministratore, " \
					+ "che scarica e avvia FTCSimulator_Setup.exe dalla pagina della release."
		return "La cartella del gioco e' protetta: scarica il nuovo file dalla pagina della release."
	return ""


func puo_installare() -> bool:
	return motivo_manuale() == ""


# --- download e installazione (solo Windows) --------------------------------------

## "Aggiorna ora": scarica e installa, oppure apre la pagina della release.
func aggiorna() -> void:
	if stato in [Stato.SCARICAMENTO, Stato.VERIFICA, Stato.INSTALLAZIONE] or release.is_empty():
		return
	if not puo_installare():
		apri_pagina()
		return
	if not _url_attendibile(release["url"]):
		_errore("L'indirizzo del file non e' quello delle release del gioco: non lo scarico.")
		return
	var nuovo := _scaricato_in()
	DirAccess.remove_absolute(nuovo)
	fatti = 0
	totale = int(release.get("dimensione", 0))
	_download = HTTPRequest.new()
	_download.download_file = nuovo
	_download.use_threads = true
	_download.download_chunk_size = 256 * 1024
	_download.timeout = 0.0   # puo' durare minuti: se si blocca ci pensa _process
	add_child(_download)
	_download.request_completed.connect(_scaricato.bind(_download, nuovo))
	if _download.request(release["url"], PackedStringArray([_user_agent()])) != OK:
		_ferma_download()
		_errore("Non riesco a iniziare il download.")
		return
	_fermo_da = _ora()
	_imposta(Stato.SCARICAMENTO)


## Chiude un errore di download: la release resta disponibile.
func chiudi_errore() -> void:
	if stato == Stato.ERRORE:
		_imposta(Stato.DISPONIBILE if not release.is_empty() else Stato.NIENTE)


func annulla() -> void:
	if stato == Stato.SCARICAMENTO:
		_ferma_download()
		DirAccess.remove_absolute(_scaricato_in())
		_imposta(Stato.DISPONIBILE)
	elif stato == Stato.VERIFICA:
		_imposta(Stato.DISPONIBILE)   # la verifica se ne accorge e cancella il file


func _process(_delta: float) -> void:
	if stato != Stato.SCARICAMENTO or _download == null:
		return
	var b := _download.get_downloaded_bytes()
	if b != fatti:
		fatti = b
		_fermo_da = _ora()
		if totale <= 0:
			totale = maxi(_download.get_body_size(), 0)
		avanzamento.emit(fatti, totale)
	elif _ora() - _fermo_da > FERMO_MAX:
		_ferma_download()
		DirAccess.remove_absolute(_scaricato_in())
		_errore("Download fermo da %d secondi: la connessione si e' interrotta." % int(FERMO_MAX))


func _ferma_download() -> void:
	if _download:
		_download.cancel_request()
		_download.queue_free()
		_download = null


func _scaricato(risultato: int, codice: int, _intest: PackedStringArray, _corpo: PackedByteArray, h: HTTPRequest, nuovo: String) -> void:
	if h != _download:
		return   # annullato
	_download = null
	h.queue_free()
	if risultato != HTTPRequest.RESULT_SUCCESS or codice != 200:
		DirAccess.remove_absolute(nuovo)
		_errore("Download non riuscito (%s)." % ("codice %d" % codice if risultato == HTTPRequest.RESULT_SUCCESS else "errore di rete %d" % risultato))
		return
	_imposta(Stato.VERIFICA)
	var esito_verifica := await _verifica(nuovo)
	if stato != Stato.VERIFICA:
		DirAccess.remove_absolute(nuovo)   # annullato durante la verifica
		return
	if esito_verifica != "":
		DirAccess.remove_absolute(nuovo)
		_errore(esito_verifica)
		return
	if release.get("setup", false):
		await _installa_setup(nuovo)
	else:
		await _installa(nuovo)


## "" se il file e' quello della release, altrimenti il problema.
func _verifica(percorso: String) -> String:
	var f := FileAccess.open(percorso, FileAccess.READ)
	if f == null:
		return "Non riesco a leggere il file scaricato."
	var lunghezza := f.get_length()
	var attesa := int(release.get("dimensione", 0))
	if attesa > 0 and lunghezza != attesa:
		return "Il file scaricato e' incompleto (%d byte invece di %d)." % [lunghezza, attesa]
	if lunghezza < 1024 * 1024:
		return "Il file scaricato e' troppo piccolo per essere il gioco."
	var sha := str(release.get("sha256", ""))
	if sha == "":
		return ""   # release senza impronta: basta la dimensione
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	var t0 := Time.get_ticks_msec()
	while f.get_position() < lunghezza:
		hc.update(f.get_buffer(4 * 1024 * 1024))
		if Time.get_ticks_msec() - t0 > 12:
			avanzamento.emit(f.get_position(), lunghezza)
			await get_tree().process_frame   # il menu resta fluido
			t0 = Time.get_ticks_msec()
			if stato != Stato.VERIFICA:
				return "annullato"
	f.close()
	if hc.finish().hex_encode() != sha:
		return "Il file scaricato non corrisponde a quello della release: non l'ho installato."
	return ""


func _installa(nuovo: String) -> void:
	_imposta(Stato.INSTALLAZIONE)
	var exe := _exe()
	var vecchio := exe + ".old"
	if FileAccess.file_exists(vecchio) and DirAccess.remove_absolute(vecchio) != OK:
		vecchio = "%s.%d.old" % [exe, int(Time.get_unix_time_from_system())]
	if await _rinomina(exe, vecchio) != OK:
		DirAccess.remove_absolute(nuovo)
		_errore("Non riesco a sostituire il gioco (l'antivirus lo blocca?). Scaricalo dalla pagina della release.")
		return
	if await _rinomina(nuovo, exe) != OK:
		DirAccess.rename_absolute(vecchio, exe)
		DirAccess.remove_absolute(nuovo)
		_errore("Non riesco a mettere al suo posto la nuova versione: resta quella di prima.")
		return
	_cfg.set_value("installazione", "da", versione_locale())
	_cfg.save(FILE)
	var arg := Array(OS.get_cmdline_args())
	var utente := OS.get_cmdline_user_args()
	if not utente.is_empty():
		arg.append("--")
		arg.append_array(Array(utente))
	if OS.create_process(exe, PackedStringArray(arg)) <= 0:
		# la nuova non parte: rimetto la vecchia
		DirAccess.rename_absolute(exe, nuovo)
		DirAccess.rename_absolute(vecchio, exe)
		DirAccess.remove_absolute(nuovo)
		_cfg.erase_section("installazione")
		_cfg.save(FILE)
		_errore("La nuova versione non si avvia: resta quella di prima.")
		return
	get_tree().quit()


## Gioco installato: l'exe in uso va da parte (".old"), il setup parte in silenzio e scrive il
## nuovo exe nella stessa cartella, aggiorna "App installate" e riapre il gioco (/AVVIA=1).
## Se il setup non va a buon fine rimette l'exe di prima (/CARTELLA=..., installer/ftcsimulator.iss).
func _installa_setup(setup: String) -> void:
	_imposta(Stato.INSTALLAZIONE)
	var exe := _exe()
	var vecchio := exe + ".old"
	if FileAccess.file_exists(vecchio) and DirAccess.remove_absolute(vecchio) != OK:
		vecchio = "%s.%d.old" % [exe, int(Time.get_unix_time_from_system())]
	if await _rinomina(exe, vecchio) != OK:
		DirAccess.remove_absolute(setup)
		_errore("Non riesco a sostituire il gioco (l'antivirus lo blocca?). Scarica il setup dalla pagina della release.")
		return
	_cfg.set_value("installazione", "da", versione_locale())
	_cfg.save(FILE)
	var arg := PackedStringArray(["/VERYSILENT", "/SUPPRESSMSGBOXES", "/NORESTART", "/AVVIA=1",
			"/CARTELLA=" + exe.get_base_dir().replace("/", "\\")])
	if OS.create_process(setup, arg) <= 0:
		DirAccess.rename_absolute(vecchio, exe)
		_cfg.erase_section("installazione")
		_cfg.save(FILE)
		_errore("Non riesco ad avviare l'installazione: resta la versione di prima.")
		return
	get_tree().quit()


## Rinomina riprovando per qualche secondo (l'antivirus tiene aperti i file appena scritti).
func _rinomina(da: String, a: String) -> Error:
	var err := ERR_CANT_OPEN
	for i in 15:
		err = DirAccess.rename_absolute(da, a)
		if err == OK:
			return OK
		await get_tree().create_timer(0.3).timeout
	return err


## Al primo avvio dopo un aggiornamento: via il ".old" (la versione vecchia puo' metterci un
## attimo a chiudersi) e un eventuale ".new" rimasto da un download interrotto.
func _pulisci() -> void:
	if OS.get_name() != "Windows" or OS.has_feature("editor"):
		return
	var exe := _exe()
	var cartella := exe.get_base_dir()
	var da_togliere: Array[String] = [_cartella_setup().path_join(FILE_SETUP)]
	for f in DirAccess.get_files_at(cartella):
		var p := cartella.path_join(f)
		if p == exe + ".new" or (p.begins_with(exe + ".") and p.ends_with(".old")):
			da_togliere.append(p)
	for i in 20:
		da_togliere = da_togliere.filter(func(p): return DirAccess.remove_absolute(p) != OK and FileAccess.file_exists(p))
		if da_togliere.is_empty():
			return
		await get_tree().create_timer(1.0).timeout


# --- utilita' -------------------------------------------------------------------

func _imposta(s: Stato) -> void:
	stato = s
	stato_cambiato.emit()


func _errore(msg: String) -> void:
	errore = msg
	_imposta(Stato.ERRORE)


func _exe() -> String:
	return OS.get_executable_path()


## Installato col setup (Inno Setup mette il disinstallatore accanto all'exe).
func installato() -> bool:
	return OS.get_name() == "Windows" and not OS.has_feature("editor") \
			and FileAccess.file_exists(_exe().get_base_dir().path_join("unins000.exe"))


## Dove finisce il download: il setup nei dati dell'utente, l'exe portatile accanto a quello in uso.
func _scaricato_in() -> String:
	if release.get("setup", false):
		return _cartella_setup().path_join(FILE_SETUP)
	return _exe() + ".new"


func _cartella_setup() -> String:
	return OS.get_user_data_dir()


func _ora() -> float:
	return Time.get_ticks_msec() / 1000.0


func _user_agent() -> String:
	return "User-Agent: FTCSimulator/" + versione_locale()


func _cartella_scrivibile() -> bool:
	var prova := _exe().get_base_dir().path_join(".prova_scrittura_ftc")
	var f := FileAccess.open(prova, FileAccess.WRITE)
	if f == null:
		return false
	f.close()
	DirAccess.remove_absolute(prova)
	return true


func _url_api() -> String:
	for a in Array(OS.get_cmdline_user_args()) + Array(OS.get_cmdline_args()):
		if a.begins_with("--aggiornamento-da="):
			return a.trim_prefix("--aggiornamento-da=")
	return API


## Il file deve venire dalle release di questo repository (salvo prove con --aggiornamento-da).
func _url_attendibile(url: String) -> bool:
	if _url_api() != API:
		return true
	return url.begins_with("https://github.com/%s/releases/download/" % REPO)


func _in_test() -> bool:
	for a in OS.get_cmdline_args():
		if a.contains("res://tests/") or a == "--senza-online":
			return true
	return false
