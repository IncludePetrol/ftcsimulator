extends SceneTree
## Aggiornamento automatico: confronto delle versioni, note della release, risposta di GitHub,
## finestra nel menu principale (focus, Esc, "Salta questa versione") e voce nel menu di pausa.
##   Godot_v4.6.2-stable_win64.exe --path . -s res://tests/aggiornamento_check.gd -- C:/cartella/foto
## Non va in rete. Salva e rimette a posto user://aggiornamento.cfg.
## La prova completa (download, sostituzione dell'exe, riavvio) si fa con due build esportate:
## vedi il commento in cima a scripts/aggiornamento.gd (--aggiornamento-da).

var main: Node
var ok := true
var cartella := ""
var _backup = null
const FILE := "user://aggiornamento.cfg"
const CORPO := """FTC Simulator BIOBUZZ 2026-2027, di Andrea Parolini.

## Download
| Sistema | File |
|---|---|
| Windows | `FTCSimulator_Windows.exe`. Se compare "PC protetto": *Ulteriori informazioni*. |

## Novità della 1.2.5
- Aggiornamento **automatico** da GitHub.
- Il campo "Angolo di lancio" mostra il [valore giusto](https://example.com).

Al primo avvio i volumi ripartono dai nuovi valori predefiniti.

Istruzioni complete nel [README](https://github.com/IncludePetrol/ftcsimulator#readme)."""


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	cartella = a[0] if a.size() > 0 else ""
	_backup = FileAccess.get_file_as_bytes(FILE) if FileAccess.file_exists(FILE) else null
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	DisplayServer.window_set_size(Vector2i(1600, 900))
	_continua.call_deferred()


func _verifica(cond: bool, msg: String) -> void:
	print(("OK    " if cond else "ERRORE ") + msg)
	ok = ok and cond


func _attendi(s: float) -> void:
	await create_timer(s).timeout


func _foto(nome: String) -> void:
	if cartella == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(cartella + "/" + nome + ".png")


func _tasto(k: Key) -> void:
	for premuto in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		ev.keycode = k
		ev.pressed = premuto
		Input.parse_input_event(ev)
		await process_frame


func _continua() -> void:
	await _attendi(0.5)
	var A = root.get_node("Aggiornamento")
	var S = load("res://scripts/aggiornamento.gd").Stato   # non FinestraAggiornamento: qui gli autoload non ci sono ancora

	# --- versioni
	_verifica(A.confronta("v1.2.5", "1.2.4") == 1, "v1.2.5 > 1.2.4")
	_verifica(A.confronta("v1.2", "1.2.0") == 0, "v1.2 = 1.2.0")
	_verifica(A.confronta("1.2.10", "1.2.9") == 1, "1.2.10 > 1.2.9 (numeri, non testo)")
	_verifica(A.confronta("v1.3.0-beta", "1.2.9") == 1, "v1.3.0-beta > 1.2.9")
	_verifica(A.confronta("1.2.4", "v1.2.4") == 0, "1.2.4 = v1.2.4")
	_verifica(A.versione_locale() == ProjectSettings.get_setting("application/config/version"), "versione da project.godot (%s)" % A.versione_locale())

	# --- note: solo la parte "Novita'", senza markdown
	var note: String = A.estrai_note(CORPO)
	print(note)
	_verifica(note.begins_with("•  Aggiornamento automatico da GitHub."), "note: elenco puntato senza **")
	_verifica(note.contains("mostra il valore giusto.") and not note.contains("http"), "note: link tolti")
	_verifica(not note.contains("Download") and not note.contains("README") and not note.contains("|"), "note: niente tabella download ne' link al README")
	_verifica(note.ends_with("valori predefiniti."), "note: finisce prima di 'Istruzioni complete'")

	# --- risposta di GitHub: si tiene solo il file per Windows
	var r: Dictionary = A._riduci({"tag_name": "v99.0.0", "body": CORPO, "html_url": "https://github.com/IncludePetrol/ftcsimulator/releases/tag/v99.0.0",
			"assets": [{"name": "FTCSimulator_macOS.zip", "browser_download_url": "x", "size": 1},
				{"name": "FTCSimulator_Windows.exe", "size": 141410064, "digest": "sha256:ABC123",
				"browser_download_url": "https://github.com/IncludePetrol/ftcsimulator/releases/download/v99.0.0/FTCSimulator_Windows.exe"},
				{"name": "FTCSimulator_Setup.exe", "size": 62437199, "digest": "sha256:DEF456",
				"browser_download_url": "https://github.com/IncludePetrol/ftcsimulator/releases/download/v99.0.0/FTCSimulator_Setup.exe"}]})
	_verifica(r["file"].size() == 2 and r["file"]["FTCSimulator_Setup.exe"]["sha256"] == "def456", "release: tiene exe portatile e setup, non lo zip del Mac")
	A._usa(r, false)
	_verifica(not A.installato() and not A.release["setup"], "dall'editor non risulta installato: niente setup")
	_verifica(A.release["url"].ends_with("/v99.0.0/FTCSimulator_Windows.exe") and A.release["dimensione"] == 141410064 and A.release["sha256"] == "abc123", "release: url, dimensione e sha256 del file Windows")
	_verifica(A._url_attendibile(r["file"]["FTCSimulator_Setup.exe"]["url"]) and not A._url_attendibile("https://example.com/FTCSimulator_Windows.exe"), "si scarica solo dalle release del repository")
	_verifica(A._riduci({"tag_name": "v9.9", "prerelease": true})["tag"] == "", "le pre-release si ignorano")

	A._usa(r, false)
	_verifica(A.stato == S.DISPONIBILE and A.release["versione"] == "99.0.0", "release piu' nuova: disponibile")
	A._usa(A._riduci({"tag_name": "v" + A.versione_locale()}), false)
	_verifica(A.stato == S.NIENTE and A.release.is_empty() and A.esito == "ultima", "stessa versione: niente da fare")
	_verifica(A.motivo_manuale() != "", "dall'editor non si installa da solo (%s)" % A.motivo_manuale())

	# --- finestra nel menu principale
	A.versione_saltata = ""
	A._proposta = false
	A._usa(r, false)
	var titolo = main.titolo
	var fin = main.finestra_aggiornamento
	titolo.apri()
	await _attendi(0.3)
	_verifica(fin.visible and fin.aperta, "il menu principale propone l'aggiornamento")
	var f = root.gui_get_focus_owner()
	_verifica(f != null and fin.is_ancestor_of(f), "focus nella finestra (%s)" % (f.text if f is Button else str(f)))
	_verifica(fin._note.text.contains("Aggiornamento automatico"), "nella finestra ci sono le novita'")
	await _foto("aggiornamento_finestra")
	await _tasto(KEY_DOWN)
	f = root.gui_get_focus_owner()
	_verifica(f != null and fin.is_ancestor_of(f), "freccia giu': il focus non esce dalla finestra")
	await _tasto(KEY_ESCAPE)
	await _attendi(0.1)
	_verifica(not fin.visible and titolo.aperta, "Esc = Piu' tardi: finestra chiusa, menu principale aperto")
	f = root.gui_get_focus_owner()
	_verifica(f != null and titolo.is_ancestor_of(f), "il focus torna al menu principale")
	titolo.apri()
	await _attendi(0.2)
	_verifica(not fin.visible, "una sola proposta per avvio")

	# --- "Salta questa versione"
	fin.apri()
	await _attendi(0.2)
	var salta: Button = fin._pulsanti.get_children().filter(func(b): return b.text == "Salta questa versione")[0]
	salta.pressed.emit()
	_verifica(not fin.visible and A.versione_saltata == "99.0.0", "Salta questa versione: chiusa e ricordata")
	var cfg := ConfigFile.new()
	cfg.load(FILE)
	_verifica(cfg.get_value("opzioni", "versione_saltata", "") == "99.0.0", "versione saltata salvata")
	A._proposta = false
	_verifica(not A.da_proporre(), "la versione saltata non si propone piu'")
	A._usa(A._riduci({"tag_name": "v99.0.1"}), false)
	await _attendi(0.2)
	_verifica(fin.visible and fin._versioni.text.begins_with("Versione 99.0.1"), "la versione dopo invece si' propone subito")
	fin.chiudi()

	# --- menu di pausa
	main.get_tree().paused = true
	main.ui.apri_menu("libera")   # menu di pausa: ci sono tutte le voci
	main.ui._scegli("aggiornamenti")
	await _attendi(0.2)
	_verifica(main.ui._lbl_aggiornamento.text.contains("99.0.1"), "menu: 'E' disponibile la versione 99.0.1'")
	var vs: Vector2 = root.get_visible_rect().size
	var ultima: Control = main.ui._voci_menu["esci"]
	_verifica(ultima.get_global_rect().end.y <= vs.y, "menu di pausa: tutte le voci stanno nello schermo (%d <= %d)" % [ultima.get_global_rect().end.y, vs.y])
	await _foto("aggiornamento_menu")
	main.ui.chiudi_menu()

	if _backup == null:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))
	else:
		var fa := FileAccess.open(FILE, FileAccess.WRITE)
		fa.store_buffer(_backup)
		fa.close()
	print("TUTTO OK" if ok else "CI SONO ERRORI")
	quit(0 if ok else 1)
