extends GutTest
## Test di accettazione della logica (BRIEF sez. 5.3).
## Confrontano drive_logic.gd con il comportamento di GuidaRobot.java.

const DT := 1.0 / 240.0

var L: DriveLogic


func before_each() -> void:
	L = DriveLogic.new()


func _inp(lx := 0.0, ly := 0.0, rx := 0.0, lt := 0.0, rt := 0.0, a := false, b := false) -> Dictionary:
	return {"left_x": lx, "left_y": ly, "right_x": rx, "lt": lt, "rt": rt, "a": a, "b": b}


func _run(inp: Dictionary, seconds: float) -> float:
	# Esegue N cicli; restituisce il massimo di |speed| visto.
	var n := roundi(seconds / DT)
	var mx := 0.0
	for i in n:
		L.step(inp, DT)
		mx = maxf(mx, absf(L.speed))
	return mx


func test_deadzone_riscalata() -> void:
	assert_eq(DriveLogic.deadzone(0.04, 0.05), 0.0)
	assert_eq(DriveLogic.deadzone(-0.049, 0.05), 0.0)
	assert_almost_eq(DriveLogic.deadzone(1.0, 0.05), 1.0, 1e-12)
	assert_almost_eq(DriveLogic.deadzone(-1.0, 0.25), -1.0, 1e-12)
	assert_almost_eq(DriveLogic.deadzone(0.5, 0.05), 0.45 / 0.95, 1e-12)


func test_accelerazione_normal() -> void:
	# Stick SX tutto avanti (su = negativo), NORMAL
	var mx := _run(_inp(0, -1), 1.0)
	assert_almost_eq(L.speed, 0.50, 0.005, "dopo 1,0 s")
	mx = maxf(mx, _run(_inp(0, -1), 0.2))
	assert_almost_eq(L.speed, 0.60, 1e-9, "dopo 1,2 s")
	mx = maxf(mx, _run(_inp(0, -1), 2.0))
	assert_true(mx <= 0.6 + 1e-12, "mai sopra 0,60")
	assert_eq(L.stato, DriveLogic.STATO_DRITTO)


func test_decelerazione_rilascio() -> void:
	_run(_inp(0, -1), 1.5)
	assert_almost_eq(L.speed, 0.6, 1e-9)
	_run(_inp(), 0.55)
	assert_gt(L.speed, 0.0, "a 0,55 s non e' ancora fermo")
	_run(_inp(), 0.05 + DT)
	assert_almost_eq(L.speed, 0.0, 1e-9, "fermo dopo 0,6 s")


func test_conflitto_stop() -> void:
	L.step(_inp(0, -1, 1.0), DT)
	assert_eq(L.stato, DriveLogic.STATO_CONFLITTO)
	assert_eq(L.forward_in, 0.0)
	assert_eq(L.spin_in, 0.0)


func test_slow_rotazione_con_stick_sinistro() -> void:
	_run(_inp(1.0, 0.0, 0.0, 1.0), 1.5)
	assert_eq(L.mode, DriveLogic.Mode.SLOW)
	assert_eq(L.stato, DriveLogic.STATO_ROTAZIONE)
	assert_almost_eq(L.spin, 0.30, 1e-9)
	assert_eq(L.speed, 0.0)


func test_stick_destro_ruota_in_ogni_modalita() -> void:
	# SLOW (L2), NORMALE, FAST (R2): lo stick DX ruota sempre sul posto
	for m in [[1.0, 0.0, 0.30], [0.0, 0.0, 0.60], [0.0, 1.0, 1.00]]:
		L.reset()
		_run(_inp(0.0, 0.0, 1.0, m[0], m[1]), 3.0)
		assert_eq(L.stato, DriveLogic.STATO_ROTAZIONE)
		assert_almost_eq(L.spin, m[2], 1e-9)


func test_normal_rotazione_con_stick_sinistro() -> void:
	# Stick SX con Y quasi al centro: la X ruota sul posto anche in NORMALE
	_run(_inp(1.0, 0.10, 0.0), 2.0)
	assert_eq(L.mode, DriveLogic.Mode.NORMAL)
	assert_eq(L.stato, DriveLogic.STATO_ROTAZIONE)
	assert_almost_eq(L.spin, 0.60, 1e-9)
	assert_eq(L.speed, 0.0)


func test_curva_deadzone_25() -> void:
	L.step(_inp(0.20, -1), DT)
	assert_eq(L.curve_in, 0.0, "X=0,20 sotto il 25%")
	_run(_inp(1.0, -1), 1.0)
	assert_almost_eq(L.curve, 1.0, 1e-9, "X=1 -> curva 1")


func test_curva_non_perde_velocita() -> void:
	_run(_inp(0, -1), 1.5)
	assert_almost_eq(L.speed, 0.6, 1e-9)
	_run(_inp(1.0, -1), 1.0)
	assert_almost_eq(L.speed, 0.6, 1e-9, "la velocita' resta 0,6")
	assert_true(L.left_power >= 0.6, "ruota esterna 0,6+")
	assert_almost_eq(L.right_power, 0.0, 1e-9, "ruota interna rallenta")


func test_inversione() -> void:
	_run(_inp(0, -1), 1.5)
	var t_down := 0.0
	var passed_zero := false
	var steps := 0
	while L.speed > 0.0:
		L.step(_inp(0, 1), DT)
		steps += 1
	t_down = steps * DT
	passed_zero = L.speed == 0.0 or L.speed < 0.0
	assert_true(passed_zero, "passa per 0")
	steps = 0
	while L.speed > -0.6 + 1e-12:
		L.step(_inp(0, 1), DT)
		steps += 1
		if steps > 10000:
			break
	var t_up := steps * DT
	assert_lt(t_down, t_up, "la discesa e' piu' veloce della risalita")
	assert_almost_eq(t_down, 0.6, 2 * DT)
	assert_almost_eq(t_up, 1.2, 2 * DT)


func test_l2_vince_su_r2() -> void:
	L.step(_inp(0, 0, 0, 1.0, 1.0), DT)
	assert_eq(L.mode, DriveLogic.Mode.SLOW)
	assert_eq(L.mode_banner(), "SLOW - precisione (30%)")


func test_vibrazione_non_al_primo_ciclo() -> void:
	L.step(_inp(), DT)
	assert_eq(L.rumble_ms, 0, "primo ciclo")
	L.step(_inp(0, 0, 0, 0, 1.0), DT)
	assert_eq(L.rumble_ms, 150, "cambio modalita'")
	L.step(_inp(0, 0, 0, 0, 1.0), DT)
	assert_eq(L.rumble_ms, 0)


func test_pickup_a_b() -> void:
	L.step(_inp(0, 0, 0, 0, 0, true), DT)
	assert_true(L.pickup_on)
	L.step(_inp(), DT)
	assert_true(L.pickup_on, "resta acceso")
	L.step(_inp(0, 0, 0, 0, 0, false, true), DT)
	assert_false(L.pickup_on)


func test_telemetria_formato_java() -> void:
	L.step(_inp(), DT)
	var t := L.telemetry_lines()
	assert_eq(t[0], "Stato : fermo")
	assert_eq(t[1], "Velocita' :  0.00")
	assert_eq(t[4], "Motori : SX  0.00  DX  0.00")


func test_senza_rampa() -> void:
	L.rampa_attiva = false
	L.step(_inp(0, -1), DT)
	assert_almost_eq(L.speed, 0.6, 1e-9)
