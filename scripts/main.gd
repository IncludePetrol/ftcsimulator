extends Node3D
## Scena principale: palestra, campo BIOBUZZ, robot, telecamere, interfaccia, audio, sfide.
## La logica di guida gira a passo fisso in _physics_process (240 Hz), come un ciclo del
## TeleOp: niente dipendenza dal framerate.

var logica := DriveLogic.new()
var input_reader := InputReader.new()
var campo: Campo
var robot: Robot
var robot_cad: RobotCad
var cam: Telecamere
var ui: Interfaccia
var audio: AudioRobot
var audio_campo: AudioCampo
var musica: Musica
var titolo: SchermataIniziale
var finestra_aggiornamento: FinestraAggiornamento
var tutorial: Tutorial
var lanci := 0             # POLLEN lanciate (serve al tutorial)
var _opzioni_da_titolo := false
var _yaw_titolo := 0.0
var sfide: Sfide
var env: WorldEnvironment
var sole: DirectionalLight3D
var probe: ReflectionProbe
var ombra_robot: Decal
var _inp := {}
var input_override := {}   # solo per i test automatici (tests/sim_check.gd)
var sistema_override := {} # idem, per i tasti "a scatto"
# Catena: aumento di |speed| / |spin| negli ultimi 0,1 s (rampa troppo rapida = strappo)
var _aumenti := PackedFloat64Array()
var _aum_i := 0
var _prev_speed := 0.0
var _prev_spin := 0.0
var _fine_t := -1.0
var _ultimo_led := Color.BLACK
var _catena_msg := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # per aprire/chiudere il menu anche in pausa
	_ambiente()
	campo = Campo.new()
	campo.name = "Campo"
	campo.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(campo)

	robot = Robot.new()
	robot.name = "Robot"
	robot.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(robot)
	robot_cad = RobotCad.new()
	robot_cad.costruisci(robot)
	ombra_robot = _ombra_contatto(Vector3(0.62, 0.5, 0.66))
	robot.add_child(ombra_robot)
	robot.urto.connect(_on_urto)
	robot.catena_rotta.connect(_on_catena)

	cam = Telecamere.new()
	cam.robot = robot
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # la muovo io a ogni frame
	cam.near = 0.02
	cam.far = 80.0
	add_child(cam)
	cam.make_current()

	audio = AudioRobot.new()
	audio.robot = robot
	audio.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(audio)

	ui = Interfaccia.new()
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(ui)
	ui.richiesta_sfida.connect(func(id): Parametri.sfida = id; Parametri.salva(); ricomincia())
	ui.richiesta_alleanza.connect(func(a, p): Parametri.alleanza = a; Parametri.posizione = p; Parametri.salva(); ricomincia())
	ui.menu_chiuso.connect(_on_menu_chiuso)
	ui.qualita_cambiata.connect(_qualita)
	ui.esci.connect(func(): get_tree().quit())
	ui.schermo_cambiato.connect(func(x): Parametri.schermo_intero = x; Parametri.salva(); applica_schermo())
	ui.input_reader = input_reader
	ui.menu_principale.connect(torna_al_titolo)
	ClassificaOnline.risultato.connect(func(sf, pos):
		if pos > 0:
			ui.mostra_avviso("Classifica online %s: sei %d°!" % [Classifica.SFIDE[sf]["nome"], pos], 5.0))

	sfide = Sfide.new()
	sfide.process_mode = Node.PROCESS_MODE_PAUSABLE
	sfide.campo = campo
	sfide.robot = robot
	sfide.logica = logica
	add_child(sfide)

	audio_campo = AudioCampo.new()
	audio_campo.campo = campo
	audio_campo.sfide = sfide
	audio_campo.robot = robot
	add_child(audio_campo)
	musica = Musica.new()
	add_child(musica)
	ui.musica = musica
	sfide.messaggio.connect(ui.mostra_messaggio)
	sfide.testo.connect(func(p, t, c): _testo(p, t, c))
	sfide.vibra.connect(func(ms, f): input_reader.vibra(ms, f))

	Parametri.cambiati.connect(_applica_parametri)
	_applica_parametri()
	if not Parametri.qualita_salvata:
		# primo avvio: grafica integrata (Mac M1/M2, Intel, AMD integrata) -> "Bassa"
		var gpu := RenderingServer.get_video_adapter_name().to_lower()
		var integrata := gpu.contains("apple") or gpu.contains("intel") or gpu.contains("radeon(tm) graphics") 				or gpu.contains("vega") or gpu.contains("llvmpipe") or gpu.contains("mali") or gpu.contains("adreno")
		Parametri.qualita = 1 if integrata else 2
	_qualita(Parametri.qualita)
	applica_schermo()

	titolo = SchermataIniziale.new()
	titolo.ui = ui
	titolo.visible = false
	add_child(titolo)
	titolo.gioca.connect(_on_gioca)
	titolo.tutorial.connect(_avvia_tutorial)
	titolo.opzioni.connect(func(): _opzioni_da_titolo = true; titolo.chiudi(); ui.visible = true; get_tree().paused = true; ui.apri_menu(Parametri.sfida, true))
	titolo.esci.connect(func(): get_tree().quit())
	finestra_aggiornamento = FinestraAggiornamento.new()
	add_child(finestra_aggiornamento)
	titolo.finestra_aggiornamento = finestra_aggiornamento
	tutorial = Tutorial.new()
	tutorial.main = self
	tutorial.ui = ui
	add_child(tutorial)
	tutorial.finito.connect(torna_al_titolo)
	ricomincia()
	if not in_test():
		# animazione di avvio, poi il menu di apertura
		var intro := Intro.new()
		add_child(intro)
		_apri_titolo()
		intro.finita.connect(func(): titolo.apri())
		titolo.visible = false


## Test automatici (tests/*.gd): niente intro, menu di apertura ne' classifica online.
static func in_test() -> bool:
	for a in OS.get_cmdline_args():
		if a.contains("res://tests/"):
			return true
	return false


func _apri_titolo() -> void:
	tutorial.ferma()
	musica.imposta_contesto("menu")
	ui.visible = false
	titolo.apri()
	cam.vista = "libera"
	cam._inizializzata = true
	cam._orbit_target = Vector3(0, 0.35, 0)
	cam._orbit_dist = 5.4
	cam._orbit_pitch = 0.5


func torna_al_titolo() -> void:
	get_tree().paused = false
	if Parametri.sfida == "tutorial":
		Parametri.sfida = "libera"
	if ui.menu_aperto:
		ui.menu.visible = false
		ui.menu_aperto = false
	ricomincia()
	_apri_titolo()


func _on_menu_chiuso() -> void:
	get_tree().paused = false
	if _opzioni_da_titolo:
		_opzioni_da_titolo = false
		_apri_titolo()


func _esci_dal_titolo() -> void:
	titolo.chiudi()
	musica.imposta_contesto("gioco")
	ui.visible = true
	cam.vista = "pilota"
	cam._inizializzata = false
	input_reader.ignora_tasti_premuti()


func _on_gioca(id: String) -> void:
	Parametri.sfida = id
	Parametri.salva()
	_esci_dal_titolo()
	ricomincia()


func _avvia_tutorial() -> void:
	Parametri.sfida = "tutorial"    # campo vuoto: le palline le mette il tutorial quando servono
	_esci_dal_titolo()
	ricomincia()
	tutorial.avvia()


func applica_schermo() -> void:
	if Parametri.schermo_intero:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	ui.aggiorna_schermo()


func commuta_schermo() -> void:
	Parametri.schermo_intero = not Parametri.schermo_intero
	Parametri.salva()
	applica_schermo()


# ------------------------------------------------------------------ ambiente

func _ambiente() -> void:
	env = WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var ps := ProceduralSkyMaterial.new()
	ps.sky_top_color = Color(0.62, 0.64, 0.66)
	ps.sky_horizon_color = Color(0.78, 0.77, 0.74)
	ps.ground_bottom_color = Color(0.35, 0.34, 0.32)
	ps.ground_horizon_color = Color(0.6, 0.59, 0.56)
	ps.sun_angle_max = 1.0
	sky.sky_material = ps
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.55
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.05
	e.ssao_enabled = true
	e.ssao_radius = 0.6
	e.ssao_intensity = 1.6
	e.ssil_enabled = false
	e.ssr_enabled = false
	e.glow_enabled = true
	e.glow_intensity = 0.25
	e.glow_hdr_threshold = 1.4
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.02
	env.environment = e
	add_child(env)

	# Luce da palestra: plafoniere a LED in alto (luce morbida dall'alto) + riempimento
	sole = DirectionalLight3D.new()
	sole.light_energy = 1.15
	sole.light_color = Color(1.0, 0.97, 0.92)
	sole.rotation_degrees = Vector3(-68, 28, 0)
	sole.shadow_enabled = true
	sole.shadow_blur = 1.6
	sole.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sole.directional_shadow_max_distance = 14.0
	sole.shadow_bias = 0.02
	sole.shadow_normal_bias = 1.2
	sole.light_angular_distance = 2.5
	add_child(sole)
	for p in [Vector3(-3, 5.5, -3), Vector3(3, 5.5, -3), Vector3(-3, 5.5, 3), Vector3(3, 5.5, 3)]:
		var o := OmniLight3D.new()
		o.position = p
		o.omni_range = 11.0
		o.light_energy = 0.55
		o.light_color = Color(1.0, 0.98, 0.95)
		o.shadow_enabled = false
		add_child(o)
	probe = ReflectionProbe.new()
	probe.size = Vector3(9, 4, 9)
	probe.position = Vector3(0, 1.2, 0)
	probe.box_projection = true
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.interior = false
	add_child(probe)

	# Palestra: pavimento in linoleum, pareti, plafoniere visibili
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(26, 26)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.56, 0.52, 0.45)
	fm.roughness = 0.42
	fm.uv1_scale = Vector3(13, 13, 1)
	fm.albedo_texture = _texture_pavimento()
	floor_mi.material_override = fm
	floor_mi.position.y = -0.0005
	add_child(floor_mi)
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.86, 0.84, 0.79)
	wm.roughness = 0.9
	for t in [[Vector3(0, 4, -13), 0.0], [Vector3(0, 4, 13), PI], [Vector3(-13, 4, 0), PI / 2], [Vector3(13, 4, 0), -PI / 2]]:
		var w := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(26, 8)
		w.mesh = q
		w.material_override = wm
		w.position = t[0]
		w.rotation.y = t[1]
		add_child(w)
	var lm := StandardMaterial3D.new()
	lm.albedo_color = Color(1, 1, 1)
	lm.emission_enabled = true
	lm.emission = Color(1, 0.98, 0.94)
	lm.emission_energy_multiplier = 3.0
	for x in [-4.5, -1.5, 1.5, 4.5]:
		for z in [-4.5, -1.5, 1.5, 4.5]:
			var l := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(1.2, 0.05, 0.3)
			l.mesh = b
			l.material_override = lm
			l.position = Vector3(x, 6.0, z)
			l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(l)


## Ombra morbida "di contatto" (costa quasi niente): per i livelli grafici senza ombre.
func _ombra_contatto(dim: Vector3) -> Decal:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2((x - 31.5) / 31.5, (y - 31.5) / 31.5)
			var r := maxf(absf(d.x), absf(d.y)) * 0.55 + d.length() * 0.45
			var a := clampf(1.0 - r, 0.0, 1.0)
			img.set_pixel(x, y, Color(0, 0, 0, a * a * 0.75))
	var dec := Decal.new()
	dec.texture_albedo = ImageTexture.create_from_image(img)
	dec.size = dim
	dec.position = Vector3(0, 0.05, 0)
	dec.cull_mask = 1
	dec.visible = false
	return dec


func _texture_pavimento() -> Texture2D:
	var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for y in 256:
		for x in 256:
			var v := 0.9 + rng.randf() * 0.1
			if x < 2 or y < 2:
				v = 0.72
			img.set_pixel(x, y, Color(v, v, v))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Livelli grafici. "Minima" e' per PC lenti e Mac con grafica integrata (es. MacBook Air M1):
## mezza risoluzione con FSR, niente ombre ne' effetti, LOD aggressivi, fisica a 120 Hz.
func _qualita(q: int) -> void:
	var e := env.environment
	var vp := get_viewport()
	q = clampi(q, 0, 3)
	var fisica := 240
	match q:
		0:  # Minima
			e.ssao_enabled = false
			e.ssil_enabled = false
			e.glow_enabled = false
			e.adjustment_enabled = false
			sole.shadow_enabled = false
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
			vp.scaling_3d_scale = 0.5
			vp.mesh_lod_threshold = 8.0
			probe.visible = false
			fisica = 120
		1:  # Bassa
			e.ssao_enabled = false
			e.ssil_enabled = false
			e.glow_enabled = false
			e.adjustment_enabled = true
			sole.shadow_enabled = false
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
			vp.scaling_3d_scale = 0.7
			vp.mesh_lod_threshold = 4.0
			probe.visible = false
			fisica = 120
		2:  # Media
			e.ssao_enabled = true
			e.ssil_enabled = false
			e.glow_enabled = true
			e.adjustment_enabled = true
			sole.shadow_enabled = true
			sole.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			RenderingServer.directional_shadow_atlas_set_size(2048, true)
			vp.msaa_3d = Viewport.MSAA_2X
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			vp.scaling_3d_scale = 1.0
			vp.mesh_lod_threshold = 1.5
			probe.visible = true
		3:  # Alta
			e.ssao_enabled = true
			e.ssil_enabled = true
			e.ssil_intensity = 0.6
			e.glow_enabled = true
			e.adjustment_enabled = true
			sole.shadow_enabled = true
			sole.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			RenderingServer.directional_shadow_atlas_set_size(4096, true)
			vp.msaa_3d = Viewport.MSAA_4X
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			vp.scaling_3d_scale = 1.0
			vp.mesh_lod_threshold = 1.0
			probe.visible = true
	# senza ombre dinamiche: ombra di contatto (decalcomania) sotto il robot
	if ombra_robot:
		ombra_robot.visible = not sole.shadow_enabled
	if Engine.physics_ticks_per_second != fisica:
		Engine.physics_ticks_per_second = fisica
		_aumenti.resize(maxi(1, roundi(0.1 * fisica)))
		_aumenti.fill(0.0)
		_aum_i = 0


# ------------------------------------------------------------------ parametri

func _applica_parametri() -> void:
	logica.p = Parametri.parametri_java()
	logica.rampa_attiva = Parametri.get_v("RAMPA_ATTIVA")
	robot.vmax = maxf(0.1, float(Parametri.get_v("VMAX")))
	robot.configura_massa(maxf(1.0, float(Parametri.get_v("MASSA"))))
	robot.mu_hogback = float(Parametri.get_v("ATTRITO_ROTAZIONE"))
	robot.rigidezza_deriva = maxf(0.2, float(Parametri.get_v("DERIVA_RUOTE")))
	robot.tempo_min_catena = maxf(0.01, float(Parametri.get_v("TEMPO_MIN_CATENA")))
	robot.rottura_catena = Parametri.get_v("ROTTURA_CATENA")
	robot.capacita_pollen = int(Parametri.get_v("CAPACITA_POLLEN"))


func ricomincia() -> void:
	get_tree().paused = false
	ui.nascondi_messaggio()
	logica.reset()
	robot.reset_stato()
	robot_cad.svuota()
	_catena_msg = false
	_fine_t = -1.0
	_aumenti = PackedFloat64Array()
	_aumenti.resize(maxi(1, roundi(0.1 * Engine.physics_ticks_per_second)))
	_aum_i = 0
	_prev_speed = 0.0
	_prev_spin = 0.0
	sfide.alleanza = Parametri.alleanza
	var t := sfide.posizione_partenza(Parametri.sfida)
	robot.global_transform = t
	robot.reset_physics_interpolation()
	sfide.avvia(Parametri.sfida)
	cam.lato = campo.lato_alleanza(Parametri.alleanza)
	cam.posizione = Parametri.posizione
	if sfide.descrizione() != "":
		ui.mostra_avviso(sfide.descrizione(), 5.0)
	if probe:
		probe.update_mode = ReflectionProbe.UPDATE_ONCE


# ------------------------------------------------------------------ ciclo

func _physics_process(dt: float) -> void:
	if get_tree().paused:
		return
	_inp = input_override if not input_override.is_empty() else input_reader.leggi(logica.pickup_on)
	if titolo and titolo.aperta and input_override.is_empty():
		_inp = {}   # nel menu di apertura il robot sta fermo
	# tasti di sistema (anche a menu aperto vengono letti in _process)
	logica.step(_inp, dt)
	if logica.rumble_ms > 0:
		input_reader.vibra(logica.rumble_ms, 0.5)
	if logica.led_color != _ultimo_led:
		_ultimo_led = logica.led_color
		input_reader.led(_ultimo_led)
		robot.set_meta("led", _ultimo_led)   # LED del Control Hub del colore della modalita'
	robot.power_left = logica.left_power
	robot.power_right = logica.right_power
	robot.pickup_power = logica.pickup_power
	if _inp.get("gecko_scatto", false):
		robot.gecko_on = not robot.gecko_on
		ui.mostra_avviso("Ruote Gecko " + ("accese" if robot.gecko_on else "spente"), 1.2)
	elif _inp.has("gecko"):
		robot.gecko_on = _inp["gecko"]   # comando diretto (test)
	_controlla_catena()
	robot_cad.intake(campo, sfide)
	if robot_cad.lanciatore(dt, campo, _inp.get("lancia", false), _inp.get("espelli", false),
			float(Parametri.get_v("LANCIO_VELOCITA")), float(Parametri.get_v("LANCIO_ANGOLO"))):
		input_reader.vibra(60, 0.35)
		audio.lancio()
		lanci += 1
	sfide.aggiorna(dt)
	if tutorial:
		tutorial.aggiorna(dt)
	if sfide.id == "partita" and sfide.finita and _fine_t < 0.0:
		_fine_t = 0.0
	if _fine_t >= 0.0:
		_fine_t += dt
		if _fine_t > 2.5 and _fine_t < 1000.0:   # valutazione a elementi fermi
			_fine_t = 1000.0
			sfide.fine_partita()


## La catena si rompe solo se la potenza sale da 0 a 100% in meno di TEMPO_MIN_CATENA:
## conta di quanto sono aumentati |speed| e |spin| (rampe del Java) negli ultimi 0,1 s.
## Con ACCEL_TIME = 2 s l'aumento e' 0,05 contro un limite di 0,2: non si rompe mai.
func _controlla_catena() -> void:
	if _aumenti.is_empty():
		return
	var inc := maxf(0.0, maxf(absf(logica.speed) - absf(_prev_speed), absf(logica.spin) - absf(_prev_spin)))
	_prev_speed = logica.speed
	_prev_spin = logica.spin
	_aumenti[_aum_i] = inc
	_aum_i = (_aum_i + 1) % _aumenti.size()
	var somma := 0.0
	for x in _aumenti:
		somma += x
	var limite := (_aumenti.size() / float(Engine.physics_ticks_per_second)) / robot.tempo_min_catena
	if somma > limite + 1e-6:
		robot.strappa_catena()
		_aumenti.fill(0.0)


func _input(ev: InputEvent) -> void:
	# assistente di rimappatura del controller: cattura il prossimo tasto/asse
	# cambio dei comandi: il prossimo tasto/asse va all'assistente, non al menu ne' al robot
	if ui and ui.rimappa_attiva():
		ui.cattura_rimappa(ev)
		if ev is InputEventKey or ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
			get_viewport().set_input_as_handled()
		return
	input_reader.evento(ev)


func _process(dt: float) -> void:
	var tasti := input_reader.leggi_sistema()
	if ui.rimappa_attiva():
		tasti = {}
	if titolo and titolo.aperta and not ui.menu_aperto:
		# menu di apertura (o intro): la telecamera gira piano attorno al campo
		cam._orbit_yaw += dt * 0.07
		tasti = {"schermo": tasti.get("schermo", false)}
	for k in sistema_override:
		tasti[k] = sistema_override[k]
	sistema_override = {}
	if tasti.get("schermo"):
		commuta_schermo()
	if tasti.get("menu"):
		if ui.menu_aperto:
			ui.chiudi_menu()
		else:
			get_tree().paused = true
			ui.apri_menu(Parametri.sfida)
	if not get_tree().paused:
		if tasti.get("start"):
			if tutorial.attivo:
				tutorial.avanti()
			else:
				ricomincia()
		if tasti.get("vista"):
			ui.mostra_avviso(cam.prossima(), 1.5)
		if tasti.get("volano"):
			robot.volano_on = not robot.volano_on
			ui.mostra_avviso("Lanciatore " + ("acceso" if robot.volano_on else "spento"), 1.2)
		if tasti.get("pannelli"):
			ui.commuta_tutti()
		for i in 5:
			if tasti.get("f%d" % (i + 1)):
				ui.commuta_pannello(["hud", "driver_hub", "controller", "punteggio", "barra"][i])
		if tasti.get("mirino"):
			Parametri.mirino = not Parametri.mirino
			Parametri.salva()
			ui.applica_pannelli()
			ui.mostra_avviso("Linea di mira " + ("accesa" if Parametri.mirino else "spenta"), 1.2)
		var posti := ["sinistra", "centro", "destra"]
		var nuovo_posto := ""
		if tasti.get("post_1"):
			nuovo_posto = "sinistra"
		elif tasti.get("post_2"):
			nuovo_posto = "centro"
		elif tasti.get("post_3"):
			nuovo_posto = "destra"
		elif tasti.get("post_sx") or tasti.get("post_dx"):
			var i2 := posti.find(Parametri.posizione) + (-1 if tasti.get("post_sx") else 1)
			nuovo_posto = posti[clampi(i2, 0, 2)]
		if nuovo_posto != "":
			Parametri.posizione = nuovo_posto
			Parametri.salva()
			cam.posizione = nuovo_posto
			ui.mostra_avviso("Postazione del pilota: " + nuovo_posto, 1.2)
		if tasti.get("zoom"):
			ui.mostra_avviso(cam.zoom_successivo(), 1.0)
		if tasti.get("ricentra"):
			cam.ricentra()
	if tutorial:
		tutorial.visible = tutorial.attivo and not ui.menu_aperto
	cam.aggiorna(dt)
	robot_cad.anima(dt)
	var pad_inp := _inp.duplicate()
	pad_inp["volano_on"] = robot.volano_on
	pad_inp["pickup_on"] = logica.pickup_on
	pad_inp["gecko"] = robot.gecko_on
	ui.pad.etichette = input_reader
	ui.aggiorna(logica, robot, sfide.righe_hud(), pad_inp, input_reader.nome_controller, sfide.tempo_hub())
	var nota := "finale" if (sfide.id == "partita" and _fine_t >= 1000.0) else "provvisorio"
	ui.aggiorna_punteggio(sfide.ultimo_punteggio, Parametri.alleanza, nota)
	robot_cad.aggiorna_mirino(Parametri.mirino, float(Parametri.get_v("LANCIO_VELOCITA")),
			float(Parametri.get_v("LANCIO_ANGOLO")), campo.tile_top)


func _testo(p: Vector3, t: String, cattivo: bool) -> void:
	if cam.is_position_behind(p):
		return
	ui.testo_flottante(cam.unproject_position(p + Vector3(0, 0.25, 0)), t, cattivo)


func _on_urto(v: float) -> void:
	input_reader.vibra(110, clampf(0.3 + v * 0.4, 0.3, 0.9))
	audio.urto(v)


func _on_catena(lato: String) -> void:
	audio.catena()
	input_reader.vibra(350, 1.0)
	if not _catena_msg:
		_catena_msg = true
		ui.mostra_messaggio("Catena rotta!", "Lato " + lato + ": la potenza e' salita da 0 a 100%% in meno di %.1f s." % robot.tempo_min_catena,
				"La ruota centrale ora gira in folle. La rampa (ACCEL_TIME = 2 s) serve a questo · R / Options per riparare")
