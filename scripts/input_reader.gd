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

## Etichette dei pulsanti per famiglia di controller (per POSIZIONE)
const ETICHETTE := {
	"playstation": {"pickup": "✕", "espelli": "◯", "volano": "□", "vista": "△", "gecko": "L1", "tira": "R1",
			"l2": "L2", "r2": "R2", "start": "Options", "menu": "Share/PS", "zoom": "L3", "ricentra": "R3"},
	"xbox": {"pickup": "A", "espelli": "B", "volano": "X", "vista": "Y", "gecko": "LB", "tira": "RB",
			"l2": "LT", "r2": "RT", "start": "Menu", "menu": "View/Guide", "zoom": "LS", "ricentra": "RS"},
	"nintendo": {"pickup": "B", "espelli": "A", "volano": "Y", "vista": "X", "gecko": "L", "tira": "R",
			"l2": "ZL", "r2": "ZR", "start": "+", "menu": "−/Home", "zoom": "L-stick", "ricentra": "R-stick"},
	"tastiera": {"pickup": "J", "espelli": "K", "volano": "F", "vista": "V", "gecko": "Q", "tira": "E",
			"l2": "Shift", "r2": "Spazio", "start": "R", "menu": "Esc", "zoom": "Z", "ricentra": "C"},
}

var device := -1
var nome_controller := ""
var guid := ""
var mappa: Dictionary = PREDEFINITA.duplicate(true)
var _prev := {}
var _prev_pickup := false
var _prev_gecko := false


func _init() -> void:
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


func etichetta(azione: String) -> String:
	var t := tipo_controller()
	return ETICHETTE.get(t, ETICHETTE["xbox"]).get(azione, azione)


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


func _key(k: Key) -> float:
	return 1.0 if Input.is_physical_key_pressed(k) else 0.0


## Dopo aver chiuso un menu col controller: il tasto ancora premuto non deve contare come
## pressione (es. il tasto in basso accenderebbe il pick up).
func ignora_tasti_premuti() -> void:
	_prev_pickup = true
	_prev_gecko = true


## Ingressi di guida (ogni passo di fisica). pickup_on = stato attuale (per il comando a levetta).
func leggi(pickup_on := false) -> Dictionary:
	var inp := {
		"left_x": _key(KEY_D) - _key(KEY_A),
		"left_y": _key(KEY_S) - _key(KEY_W),
		"right_x": _key(KEY_RIGHT) - _key(KEY_LEFT),
		"lt": _key(KEY_SHIFT),
		"rt": _key(KEY_SPACE),
		"lancia": Input.is_physical_key_pressed(KEY_E),
		"espelli": Input.is_physical_key_pressed(KEY_K),
	}
	var gecko_btn := Input.is_physical_key_pressed(KEY_Q)
	var pickup_btn := Input.is_physical_key_pressed(KEY_J)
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
	var stato := {
		"menu": k.call(KEY_ESCAPE),
		"start": k.call(KEY_R),
		"vista": k.call(KEY_V),
		"volano": k.call(KEY_F) and not meta,
		"pannelli": k.call(KEY_H),
		"mirino": k.call(KEY_T),
		"post_sx": false, "post_dx": false,
		"post_1": k.call(KEY_1), "post_2": k.call(KEY_2), "post_3": k.call(KEY_3),
		"zoom": k.call(KEY_Z),
		"ricentra": k.call(KEY_C),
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
