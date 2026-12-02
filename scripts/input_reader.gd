class_name InputReader
extends RefCounted
## Controller universale: PlayStation, Xbox, Nintendo Switch (Pro, Joy-Con in coppia), 8BitDo,
## Logitech, generici. Usa il database SDL integrato in Godot: i pulsanti sono per POSIZIONE
## (JOY_BUTTON_A = quello in BASSO: ✕ su PlayStation, A su Xbox, B su Nintendo).
## Ogni azione e' assegnabile a un pulsante o a un asse; la rimappatura si salva per modello
## di controller (GUID) in user://controller.cfg. Controller non riconosciuti: rimappa dal menu.
## Per aggiornare il database SDL senza ricompilare: metti gamecontrollerdb.txt in user://
## (o accanto all'eseguibile).
##
## Tastiera: i tasti si cambiano da Menu -> Comandi (user://comandi.cfg, tasti FISICI: vanno bene
## con qualsiasi layout). Esc, F1-F5, F11 e 1 2 3 restano fissi.
##
## Valori GREZZI, senza deadzone (le deadzone le applica la logica Java).
## Restituisce il formato di DriveLogic.step(): left_y con su = negativo, come l'SDK FTC.

const FILE_MAPPA := "user://controller.cfg"

## Nomi leggibili delle azioni (ordine = ordine dell'assistente di rimappatura)
const AZIONI := {
	"sx_y": "Stick SX: avanti (spingi IN ALTO)",
	"sx_x": "Stick SX: curva (spingi a DESTRA)",
	"dx_x": "Stick DX: rotazione (spingi a DESTRA)",
	"l2": "SLOW (grilletto sinistro L2/LT/ZL)",
	"r2": "FAST (grilletto destro R2/RT/ZR)",
	"pickup": "Pick up acceso/spento",
	"espelli": "Espelli (tenuto)",
	"volano": "Volano acceso/spento",
	"vista": "Cambia vista",
	"gecko": "Ruote Gecko laterali (accese/spente)",
	"tira": "Tira (tenuto)",
	"start": "Ricomincia",
	"menu": "Menu",
	"pannelli": "Pannelli",
	"mirino": "Linea di mira",
	"post_sx": "Postazione a sinistra",
	"post_dx": "Postazione a destra",
	"zoom": "Zoom vista",
	"ricentra": "Ricentra vista",
}

## Mappa standard (posizionale, database SDL di Godot)
const PREDEFINITA := {
	"sx_x": {"t": "a", "i": JOY_AXIS_LEFT_X, "s": 1.0},
	"sx_y": {"t": "a", "i": JOY_AXIS_LEFT_Y, "s": 1.0},
	"dx_x": {"t": "a", "i": JOY_AXIS_RIGHT_X, "s": 1.0},
	"l2": {"t": "a", "i": JOY_AXIS_TRIGGER_LEFT, "s": 1.0},
	"r2": {"t": "a", "i": JOY_AXIS_TRIGGER_RIGHT, "s": 1.0},
	"pickup": {"t": "b", "i": JOY_BUTTON_A},          # in basso
	"espelli": {"t": "b", "i": JOY_BUTTON_B},         # a destra
	"volano": {"t": "b", "i": JOY_BUTTON_X},          # a sinistra
	"vista": {"t": "b", "i": JOY_BUTTON_Y},           # in alto
	"gecko": {"t": "b", "i": JOY_BUTTON_LEFT_SHOULDER},
	"tira": {"t": "b", "i": JOY_BUTTON_RIGHT_SHOULDER},
	"start": {"t": "b", "i": JOY_BUTTON_START},
	"menu": {"t": "b", "i": JOY_BUTTON_BACK},
	"pannelli": {"t": "b", "i": JOY_BUTTON_DPAD_UP},
	"mirino": {"t": "b", "i": JOY_BUTTON_DPAD_DOWN},
	"post_sx": {"t": "b", "i": JOY_BUTTON_DPAD_LEFT},
	"post_dx": {"t": "b", "i": JOY_BUTTON_DPAD_RIGHT},
	"zoom": {"t": "b", "i": JOY_BUTTON_LEFT_STICK},
	"ricentra": {"t": "b", "i": JOY_BUTTON_RIGHT_STICK},
}

## Nomi dei pulsanti per famiglia di controller (per POSIZIONE: indice JOY_BUTTON_*)
const NOMI_PULSANTI := {
	"playstation": {0: "✕", 1: "◯", 2: "□", 3: "△", 4: "Share", 5: "PS", 6: "Options", 7: "L3", 8: "R3",
			9: "L1", 10: "R1", 15: "Mic", 20: "Touchpad"},
	"xbox": {0: "A", 1: "B", 2: "X", 3: "Y", 4: "View", 5: "Guide", 6: "Menu", 7: "LS", 8: "RS",
			9: "LB", 10: "RB", 15: "Share"},
	"nintendo": {0: "B", 1: "A", 2: "Y", 3: "X", 4: "−", 5: "Home", 6: "+", 7: "L-stick", 8: "R-stick",
			9: "L", 10: "R", 15: "Cattura"},
}
const NOMI_CROCE := {11: "croce ↑", 12: "croce ↓", 13: "croce ←", 14: "croce →"}
const NOMI_ASSI := {
	"playstation": {0: "stick SX ↔", 1: "stick SX ↕", 2: "stick DX ↔", 3: "stick DX ↕", 4: "L2", 5: "R2"},
	"xbox": {0: "stick SX ↔", 1: "stick SX ↕", 2: "stick DX ↔", 3: "stick DX ↕", 4: "LT", 5: "RT"},
	"nintendo": {0: "stick SX ↔", 1: "stick SX ↕", 2: "stick DX ↔", 3: "stick DX ↕", 4: "ZL", 5: "ZR"},
}

const FILE_TASTI := "user://comandi.cfg"
## Tastiera: azione -> tasto fisico (KEY_NONE = nessuno)
const TASTI_PREDEFINITI := {
	"avanti": KEY_W, "indietro": KEY_S, "sinistra": KEY_A, "destra": KEY_D,
	"ruota_sx": KEY_LEFT, "ruota_dx": KEY_RIGHT, "l2": KEY_SHIFT, "r2": KEY_SPACE,
	"pickup": KEY_J, "espelli": KEY_K, "gecko": KEY_Q, "volano": KEY_F, "tira": KEY_E,
	"vista": KEY_V, "zoom": KEY_Z, "ricentra": KEY_C, "start": KEY_R,
	"pannelli": KEY_H, "mirino": KEY_T, "post_sx": KEY_NONE, "post_dx": KEY_NONE,
}
## Tasti che non si possono assegnare (menu, pannelli, schermo intero, postazioni)
const TASTI_FISSI := [KEY_ESCAPE, KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F11, KEY_1, KEY_2, KEY_3]
const NOMI_TASTI_SPECIALI := {
	KEY_SPACE: "Spazio", KEY_SHIFT: "Shift", KEY_CTRL: "Ctrl", KEY_ALT: "Alt", KEY_META: "Cmd",
	KEY_LEFT: "←", KEY_RIGHT: "→", KEY_UP: "↑", KEY_DOWN: "↓", KEY_ENTER: "Invio", KEY_KP_ENTER: "Invio",
	KEY_TAB: "Tab", KEY_BACKSPACE: "Backspace", KEY_CAPSLOCK: "Bloc Maiusc", KEY_ESCAPE: "Esc",
}

var device := -1
var nome_controller := ""
var guid := ""
var mappa: Dictionary = PREDEFINITA.duplicate(true)
var tasti: Dictionary = TASTI_PREDEFINITI.duplicate()
var _prev := {}
var _prev_pickup := false
var _prev_gecko := false


func _init() -> void:
	_carica_tasti()
	_carica_database_sdl()
	Input.joy_connection_changed.connect(_on_joy_changed)
	_scegli_device()


func _carica_database_sdl() -> void:
	for p in ["user://gamecontrollerdb.txt", OS.get_executable_path().get_base_dir().path_join("gamecontrollerdb.txt")]:
		if not FileAccess.file_exists(p):
			continue
		var f := FileAccess.open(p, FileAccess.READ)
		while f and not f.eof_reached():
			var riga := f.get_line().strip_edges()
			if riga.is_empty() or riga.begins_with("#"):
				continue
			Input.add_joy_mapping(riga, true)


func _on_joy_changed(dev: int, connected: bool) -> void:
	if connected and device < 0:
		device = dev
	_scegli_device()


func _scegli_device() -> void:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		device = -1
		nome_controller = ""
		guid = ""
		return
	if not pads.has(device):
		device = pads[0]
	nome_controller = Input.get_joy_name(device)
	guid = Input.get_joy_guid(device)
	_carica_mappa()


## Il controller attivo e' quello usato per ultimo (piu' controller collegati).
func evento(ev: InputEvent) -> void:
	var dev := -1
	if ev is InputEventJoypadButton and ev.pressed:
		dev = ev.device
	elif ev is InputEventJoypadMotion and absf(ev.axis_value) > 0.6:
		dev = ev.device
	if dev >= 0 and dev != device:
		device = dev
		nome_controller = Input.get_joy_name(device)
		guid = Input.get_joy_guid(device)
		_carica_mappa()


func tipo_controller() -> String:
	if device < 0:
		return "tastiera"
	var n := nome_controller.to_lower()
	if n.contains("nintendo") or n.contains("switch") or n.contains("joy-con") or n.contains("joycon") \
			or n.contains("pro controller"):
		return "nintendo"
	if n.contains("ps3") or n.contains("ps4") or n.contains("ps5") or n.contains("dualshock") or n.contains("dualsense") \
			or n.contains("playstation") or n.contains("sony") or n == "wireless controller":
		return "playstation"
	return "xbox"


## Nome del comando sul dispositivo in uso: il tasto del controller se ce n'e' uno, se no la tastiera.
func etichetta(azione: String) -> String:
	return etichetta_controller(azione) if device >= 0 else etichetta_tasto(azione)


func etichetta_controller(azione: String) -> String:
	var m: Dictionary = mappa.get(azione, {})
	if m.is_empty():
		return "—"
	var t := tipo_controller()
	if t == "tastiera":
		t = "xbox"
	var n: String = nome_pulsante(t, int(m["i"])) if m["t"] == "b" else NOMI_ASSI[t].get(int(m["i"]), "asse %d" % int(m["i"]))
	if azione == "menu" and not (m["t"] == "b" and int(m["i"]) == JOY_BUTTON_GUIDE):
		n += " / " + str(NOMI_PULSANTI[t][JOY_BUTTON_GUIDE])
	return n


static func nome_pulsante(famiglia: String, i: int) -> String:
	if NOMI_CROCE.has(i):
		return NOMI_CROCE[i]
	return NOMI_PULSANTI.get(famiglia, NOMI_PULSANTI["xbox"]).get(i, "tasto %d" % i)


func etichetta_tasto(azione: String) -> String:
	match azione:
		"menu":
			return "Esc"
		"sx_y":
			return etichetta_tasto("avanti") + " / " + etichetta_tasto("indietro")
		"sx_x":
			return etichetta_tasto("sinistra") + " / " + etichetta_tasto("destra")
		"dx_x":
			return etichetta_tasto("ruota_sx") + " / " + etichetta_tasto("ruota_dx")
	return nome_tasto(tasti.get(azione, KEY_NONE))


static func nome_tasto(k: int) -> String:
	if k == KEY_NONE:
		return "—"
	if NOMI_TASTI_SPECIALI.has(k):
		return NOMI_TASTI_SPECIALI[k]
	# nome nel layout della tastiera (sulla tastiera italiana il tasto fisico ";" e' "ò")
	var kc := k
	if DisplayServer.get_name() != "headless":
		kc = DisplayServer.keyboard_get_keycode_from_physical(k)
	var n := OS.get_keycode_string(kc if kc != KEY_NONE else k)
	return n.to_upper() if n.length() == 1 else n


# ---------------------------------------------------------------- tastiera

func _carica_tasti() -> void:
	tasti = TASTI_PREDEFINITI.duplicate()
	var cfg := ConfigFile.new()
	if cfg.load(FILE_TASTI) != OK:
		return
	for k in tasti:
		var v = cfg.get_value("tastiera", k, null)
		if typeof(v) == TYPE_INT:
			tasti[k] = v


func _salva_tasti() -> void:
	var cfg := ConfigFile.new()
	cfg.load(FILE_TASTI)
	for k in tasti:
		cfg.set_value("tastiera", k, tasti[k])
	cfg.save(FILE_TASTI)


## Assegna un tasto a un'azione. Se era gia' di un'altra azione, le due si scambiano i tasti:
## restituisce quell'azione ("" se nessuna).
func imposta_tasto(azione: String, k: int) -> String:
	var vecchio: int = tasti.get(azione, KEY_NONE)
	var altra := ""
	for a in tasti:
		if a != azione and tasti[a] == k and k != KEY_NONE:
			altra = a
			tasti[a] = vecchio
	tasti[azione] = k
	_salva_tasti()
	return altra


func ripristina_tasti() -> void:
	tasti = TASTI_PREDEFINITI.duplicate()
	_salva_tasti()


func _tk(azione: String) -> bool:
	var k: int = tasti.get(azione, KEY_NONE)
	return k != KEY_NONE and Input.is_physical_key_pressed(k)


func _tkf(azione: String) -> float:
	return 1.0 if _tk(azione) else 0.0


# ---------------------------------------------------------------- mappa e rimappatura

func _carica_mappa() -> void:
	mappa = PREDEFINITA.duplicate(true)
	var cfg := ConfigFile.new()
	if guid != "" and cfg.load(FILE_MAPPA) == OK and cfg.has_section(guid):
		for k in cfg.get_section_keys(guid):
			if mappa.has(k):
				mappa[k] = cfg.get_value(guid, k)


func salva_mappa(nuova: Dictionary) -> void:
	mappa = PREDEFINITA.duplicate(true)
	mappa.merge(nuova, true)
	if guid == "":
		return
	var cfg := ConfigFile.new()
	cfg.load(FILE_MAPPA)
	if cfg.has_section(guid):
		cfg.erase_section(guid)
	for k in nuova:
		cfg.set_value(guid, k, nuova[k])
	cfg.set_value(guid, "_nome", nome_controller)
	cfg.save(FILE_MAPPA)


## Assegna un pulsante/asse del controller a un'azione; se era di un'altra azione si scambiano.
func imposta_controller(azione: String, m: Dictionary) -> String:
	var vecchio: Dictionary = mappa.get(azione, {})
	var altra := ""
	for a in mappa:
		var x: Dictionary = mappa[a]
		if a != azione and not x.is_empty() and x["t"] == m["t"] and int(x["i"]) == int(m["i"]):
			altra = a
			mappa[a] = vecchio
	mappa[azione] = m
	if guid != "":
		var cfg := ConfigFile.new()
		cfg.load(FILE_MAPPA)
		for k in mappa:
			cfg.set_value(guid, k, mappa[k])
		cfg.set_value(guid, "_nome", nome_controller)
		cfg.save(FILE_MAPPA)
	return altra


func ripristina_mappa() -> void:
	mappa = PREDEFINITA.duplicate(true)
	var cfg := ConfigFile.new()
	if cfg.load(FILE_MAPPA) == OK and cfg.has_section(guid):
		cfg.erase_section(guid)
		cfg.save(FILE_MAPPA)


func _val(azione: String) -> float:
	if device < 0:
		return 0.0
	var m: Dictionary = mappa.get(azione, {})
	if m.is_empty():
		return 0.0
	if m["t"] == "b":
		return 1.0 if Input.is_joy_button_pressed(device, m["i"]) else 0.0
	var v := Input.get_joy_axis(device, m["i"]) * float(m.get("s", 1.0))
	if azione == "l2" or azione == "r2" or m.get("pieno", false):
		# grilletti: alcuni controller danno -1..1 a riposo -1 (DirectInput): riporta a 0..1
		if m.get("bipolare", false):
			v = (v + 1.0) * 0.5
		return clampf(v, 0.0, 1.0)
	if azione in ["pickup", "espelli", "volano", "vista", "gecko", "tira", "start", "menu", "pannelli",
			"mirino", "post_sx", "post_dx", "zoom", "ricentra"]:
		return 1.0 if v > 0.5 else 0.0
	return clampf(v, -1.0, 1.0)


func _btn(azione: String) -> bool:
	return _val(azione) > 0.5


## Dopo aver chiuso un menu col controller: il tasto ancora premuto non deve contare come
## pressione (es. il tasto in basso accenderebbe il pick up).
func ignora_tasti_premuti() -> void:
	_prev_pickup = true
	_prev_gecko = true


## Ingressi di guida (ogni passo di fisica). pickup_on = stato attuale (per il comando a levetta).
func leggi(pickup_on := false) -> Dictionary:
	var inp := {
		"left_x": _tkf("destra") - _tkf("sinistra"),
		"left_y": _tkf("indietro") - _tkf("avanti"),
		"right_x": _tkf("ruota_dx") - _tkf("ruota_sx"),
		"lt": _tkf("l2"),
		"rt": _tkf("r2"),
		"lancia": _tk("tira"),
		"espelli": _tk("espelli"),
	}
	var gecko_btn := _tk("gecko")
	var pickup_btn := _tk("pickup")
	if device >= 0:
		inp["left_x"] = clampf(inp["left_x"] + _val("sx_x"), -1, 1)
		inp["left_y"] = clampf(inp["left_y"] + _val("sx_y"), -1, 1)
		inp["right_x"] = clampf(inp["right_x"] + _val("dx_x"), -1, 1)
		inp["lt"] = maxf(inp["lt"], _val("l2"))
		inp["rt"] = maxf(inp["rt"], _val("r2"))
		inp["lancia"] = inp["lancia"] or _btn("tira")
		inp["espelli"] = inp["espelli"] or _btn("espelli")
		gecko_btn = gecko_btn or _btn("gecko")
		pickup_btn = pickup_btn or _btn("pickup")
	# pick up a levetta su UN tasto: alla pressione invia "a" (accendi) o "b" (spegni)
	# alla logica Java, che resta identica
	# Gecko a levetta: ogni pressione accende/spegne
	inp["gecko_scatto"] = gecko_btn and not _prev_gecko
	_prev_gecko = gecko_btn
	var premuto := pickup_btn and not _prev_pickup
	_prev_pickup = pickup_btn
	inp["a"] = premuto and not pickup_on
	inp["b"] = premuto and pickup_on
	inp["pickup_tasto"] = pickup_btn
	return inp


## Tasti "a scatto" del simulatore (fronte di salita).
func leggi_sistema() -> Dictionary:
	var k := func(c: Key) -> bool: return Input.is_physical_key_pressed(c)
	var meta := Input.is_physical_key_pressed(KEY_META)
	# con Cmd premuto (scorciatoie del Mac, es. Ctrl+Cmd+F) i tasti dei comandi non contano
	var tk := func(a: String) -> bool: return _tk(a) and not meta
	var stato := {
		"menu": k.call(KEY_ESCAPE),
		"start": tk.call("start"),
		"vista": tk.call("vista"),
		"volano": tk.call("volano"),
		"pannelli": tk.call("pannelli"),
		"mirino": tk.call("mirino"),
		"post_sx": tk.call("post_sx"), "post_dx": tk.call("post_dx"),
		"post_1": k.call(KEY_1), "post_2": k.call(KEY_2), "post_3": k.call(KEY_3),
		"zoom": tk.call("zoom"),
		"ricentra": tk.call("ricentra"),
		"schermo": k.call(KEY_F11) or (k.call(KEY_ENTER) and Input.is_physical_key_pressed(KEY_ALT)) \
				or (k.call(KEY_F) and meta and Input.is_physical_key_pressed(KEY_CTRL)),
		"f1": k.call(KEY_F1), "f2": k.call(KEY_F2), "f3": k.call(KEY_F3), "f4": k.call(KEY_F4), "f5": k.call(KEY_F5),
	}
	if device >= 0:
		for a in ["start", "vista", "volano", "pannelli", "mirino", "post_sx", "post_dx", "zoom", "ricentra"]:
			stato[a] = stato[a] or _btn(a)
		# menu: tasto assegnato + Home/PS/Guide + touchpad PS + tasto "cattura" Switch
		stato["menu"] = stato["menu"] or _btn("menu") or Input.is_joy_button_pressed(device, JOY_BUTTON_GUIDE) \
				or Input.is_joy_button_pressed(device, JOY_BUTTON_TOUCHPAD) or Input.is_joy_button_pressed(device, JOY_BUTTON_MISC1)
	var out := {}
	for key in stato:
		out[key] = stato[key] and not _prev.get(key, false)
		_prev[key] = stato[key]
	return out


func vibra(ms: int, forza := 0.5) -> void:
	if device >= 0:
		Input.start_joy_vibration(device, forza * 0.7, forza, ms / 1000.0)


func led(colore: Color) -> void:
	# Barra luminosa PS4/PS5 (se la versione di Godot lo permette)
	if device >= 0 and Input.has_method("set_joy_light"):
		Input.call("set_joy_light", device, colore)
