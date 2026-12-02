extends Node
## Autoload "Parametri": costanti del Java + parametri di taratura del simulatore,
## salvati in user://parametri.cfg. Record delle sfide in user://record.cfg.

signal cambiati

const FILE_PARAMETRI := "user://parametri.cfg"
const FILE_RECORD := "user://record.cfg"
## Aumentala quando cambiano i valori di default dei parametri: al primo avvio della nuova
## versione i parametri salvati vengono rimessi ai valori del codice (le opzioni restano).
const VERSIONE_PARAMETRI := 5

## Parametri del simulatore (sez. 6.4 del brief) + opzioni.
const SIM_DEFAULTS := {
	"VMAX": 1.568,              # m/s a potenza 1 (312 RPM x pi x 0,096 m / 60)
	"MASSA": 7.0,               # kg  (DA PESARE)
	"ATTRITO_ROTAZIONE": 1.0,   # mu laterale delle ruote Hogback su foam (limite massimo)
	"DERIVA_RUOTE": 2.0,        # rigidezza di deriva delle Hogback (1/rad): piu' bassa = gira piu' facilmente
	"TEMPO_MIN_CATENA": 0.5,    # s: accelerare da 0 a 100% piu' in fretta di cosi' rompe la catena
	"ROTTURA_CATENA": true,     # la catena si puo' rompere
	"RAMPA_ATTIVA": true,       # false = "Disattiva rampa (per vedere perche' serve)"
	"LANCIO_VELOCITA": 5.8,     # m/s della POLLEN all'uscita del lanciatore (DA TARARE)
	"LANCIO_ANGOLO": 71.0,      # gradi: misurato sul video goBILDA (rampa del CAD: 65 e in aumento)
	"CAPACITA_POLLEN": 4,       # 4 = capacita' reale dello StarterBot (scelta del team); 0 = infinita
}

const ETICHETTE := {
	"SLOW_MAX": "Velocita' max SLOW",
	"NORMAL_MAX": "Velocita' max NORMALE",
	"FAST_MAX": "Velocita' max FAST",
	"ACCEL_TIME": "Secondi da 0 a 1",
	"DECEL_TIME": "Secondi da 1 a 0",
	"CURVE_TIME": "Secondi per la curva",
	"DEADZONE": "Deadzone stick",
	"CURVE_DEADZONE": "Deadzone curva",
	"SLOW_STOP_ZONE": "Stick SX: zona Y in cui la X ruota sul posto",
	"TRIGGER_THRESHOLD": "Soglia L2 / R2",
	"PICKUP_POWER": "Potenza pick up",
	"VMAX": "VMAX robot (m/s)",
	"MASSA": "Massa robot (kg)",
	"ATTRITO_ROTAZIONE": "Attrito laterale ruote (max)",
	"DERIVA_RUOTE": "Rigidezza laterale ruote (gira se bassa)",
	"TEMPO_MIN_CATENA": "Tempo minimo 0-100% senza rompere la catena (s)",
	"LANCIO_VELOCITA": "Velocita' di lancio (m/s)",
	"LANCIO_ANGOLO": "Angolo di lancio (gradi)",
	"ROTTURA_CATENA": "La catena si puo' rompere",
	"RAMPA_ATTIVA": "Rampa attiva (togli per vedere perche' serve)",
	"CAPACITA_POLLEN": "Capacita' POLLEN (0 = infinita)",
}

var valori: Dictionary = {}

# Opzioni (non sono parametri del robot)
var alleanza := "rossa"        # "rossa" | "blu"
var posizione := "centro"      # "sinistra" | "centro" | "destra"
# Volumi (0..1, il guadagno e' il quadrato: 0,5 = -12 dB). Ognuno regola un bus audio.
var volume := 0.9              # Generale (bus Master)
var volume_musica := 0.7       # bus Musica
var volume_effetti := 0.9      # bus Effetti: urti, palline, sirene, intro
var volume_motori := 0.7       # bus Motori: trazione, pick up, lanciatore del robot
var qualita := 2               # 0 minima, 1 bassa, 2 media, 3 alta
var qualita_salvata := false   # false al primo avvio: main sceglie in base alla scheda video
var sfida := "libera"
var pannelli := {"hud": true, "urti": true, "driver_hub": true, "controller": true, "punteggio": true, "barra": true}
var mirino := false
var schermo_intero := true
var nome_pilota := ""
var posizioni_pannelli := {}   # nome pannello -> Vector2 (spostati col mouse)


func _ready() -> void:
	ripristina_codice()
	carica()
	prepara_audio()
	_tasti_menu_controller()


## Bus audio: Master <- Musica, Master <- Effetti <- Palestra (riverbero) <- Motori.
## Ogni bus manda solo a uno precedente, come vuole l'AudioServer.
func prepara_audio() -> void:
	for b in [["Musica", "Master"], ["Effetti", "Master"], ["Palestra", "Effetti"], ["Motori", "Palestra"]]:
		if AudioServer.get_bus_index(b[0]) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b[0])
		AudioServer.set_bus_send(AudioServer.get_bus_index(b[0]), b[1])
	var i := AudioServer.get_bus_index("Palestra")
	if AudioServer.get_bus_effect_count(i) == 0:
		# il campo sta in una palestra: un po' di riverbero
		var rv := AudioEffectReverb.new()
		rv.room_size = 0.55
		rv.damping = 0.6
		rv.wet = 0.12
		rv.dry = 1.0
		rv.predelay_msec = 25.0
		AudioServer.add_bus_effect(i, rv)
	applica_audio()


## Applica subito i volumi ai bus (anche a gioco in pausa).
func applica_audio() -> void:
	for c in [["Master", volume], ["Musica", volume_musica], ["Effetti", volume_effetti], ["Motori", volume_motori]]:
		var i := AudioServer.get_bus_index(c[0])
		if i < 0:
			continue
		var x := clampf(float(c[1]), 0.0, 1.0)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(x * x, 0.00001)))
		AudioServer.set_bus_mute(i, x <= 0.001)


## Nei menu: tasto in basso (✕ / A / B Nintendo) conferma, tasto a destra (◯ / B / A) torna
## indietro. Godot di suo non associa nessun tasto del controller a "conferma".
func _tasti_menu_controller() -> void:
	for coppia in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = coppia[1]
		ev.device = -1    # qualsiasi controller
		InputMap.action_add_event(coppia[0], ev)


func defaults() -> Dictionary:
	var d: Dictionary = DriveLogic.DEFAULTS.duplicate()
	d.merge(SIM_DEFAULTS)
	return d


func ripristina_codice() -> void:
	valori = defaults()
	cambiati.emit()


func get_v(nome: String) -> Variant:
	return valori.get(nome, defaults().get(nome))


func set_v(nome: String, v: Variant) -> void:
	valori[nome] = v
	salva()
	cambiati.emit()


func parametri_java() -> Dictionary:
	var d := {}
	for k in DriveLogic.DEFAULTS:
		d[k] = float(valori.get(k, DriveLogic.DEFAULTS[k]))
	return d


func carica() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(FILE_PARAMETRI) != OK:
		return
	var def := defaults()
	var aggiornati: bool = cfg.get_value("opzioni", "versione_parametri", 0) == VERSIONE_PARAMETRI
	for k in def:
		if not aggiornati:
			break
		if cfg.has_section_key("parametri", k):
			var v = cfg.get_value("parametri", k)
			if typeof(v) == typeof(def[k]) or (typeof(v) in [TYPE_INT, TYPE_FLOAT] and typeof(def[k]) in [TYPE_INT, TYPE_FLOAT]):
				valori[k] = v
	alleanza = cfg.get_value("opzioni", "alleanza", alleanza)
	posizione = cfg.get_value("opzioni", "posizione", posizione)
	# sezione "audio" dalla 1.2.4 (prima un volume solo per tutto, con un'altra scala)
	volume = cfg.get_value("audio", "generale", volume)
	volume_musica = cfg.get_value("audio", "musica", volume_musica)
	volume_effetti = cfg.get_value("audio", "effetti", volume_effetti)
	volume_motori = cfg.get_value("audio", "motori", volume_motori)
	# dalla versione con 4 livelli la chiave e' "grafica" (prima "qualita" 0..2 = bassa..alta)
	if cfg.has_section_key("opzioni", "grafica"):
		qualita = cfg.get_value("opzioni", "grafica", qualita)
		qualita_salvata = true
	elif cfg.has_section_key("opzioni", "qualita"):
		qualita = int(cfg.get_value("opzioni", "qualita", 1)) + 1
		qualita_salvata = true
	sfida = cfg.get_value("opzioni", "sfida", sfida)
	var pn = cfg.get_value("opzioni", "pannelli", {})
	if pn is Dictionary:
		for k in pn:
			if pannelli.has(k):
				pannelli[k] = bool(pn[k])
	mirino = cfg.get_value("opzioni", "mirino", mirino)
	schermo_intero = cfg.get_value("opzioni", "schermo_intero", schermo_intero)
	nome_pilota = cfg.get_value("opzioni", "nome_pilota", nome_pilota)
	posizioni_pannelli = cfg.get_value("opzioni", "posizioni_pannelli", {})
	cambiati.emit()


func salva() -> void:
	var cfg := ConfigFile.new()
	for k in valori:
		cfg.set_value("parametri", k, valori[k])
	cfg.set_value("opzioni", "versione_parametri", VERSIONE_PARAMETRI)
	cfg.set_value("opzioni", "alleanza", alleanza)
	cfg.set_value("opzioni", "posizione", posizione)
	cfg.set_value("audio", "generale", volume)
	cfg.set_value("audio", "musica", volume_musica)
	cfg.set_value("audio", "effetti", volume_effetti)
	cfg.set_value("audio", "motori", volume_motori)
	cfg.set_value("opzioni", "grafica", qualita)
	cfg.set_value("opzioni", "sfida", "libera" if sfida == "tutorial" else sfida)
	cfg.set_value("opzioni", "pannelli", pannelli)
	cfg.set_value("opzioni", "mirino", mirino)
	cfg.set_value("opzioni", "schermo_intero", schermo_intero)
	cfg.set_value("opzioni", "nome_pilota", nome_pilota)
	cfg.set_value("opzioni", "posizioni_pannelli", posizioni_pannelli)
	cfg.save(FILE_PARAMETRI)


# ---------------- Record ----------------

func record(sfida_id: String) -> Variant:
	var cfg := ConfigFile.new()
	if cfg.load(FILE_RECORD) != OK:
		return null
	return cfg.get_value("record", sfida_id, null)


func salva_record(sfida_id: String, valore: float) -> void:
	var cfg := ConfigFile.new()
	cfg.load(FILE_RECORD)
	cfg.set_value("record", sfida_id, valore)
	cfg.save(FILE_RECORD)


func azzera_record() -> void:
	var cfg := ConfigFile.new()
	cfg.save(FILE_RECORD)
