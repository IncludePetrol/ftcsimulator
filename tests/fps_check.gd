extends SceneTree
## Misura gli fps nei 4 livelli grafici (serve una finestra; V-Sync spento durante la misura).
##   Godot_v4.6.2-stable_win64.exe --path . -s res://tests/fps_check.gd
var main: Node
var livello := 0
var t := 0.0
var frames := 0
var peggiore := 0.0
const NOMI := ["Minima", "Bassa", "Media", "Alta"]


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.get_node("Parametri").sfida = "partita"


func _process(dt: float) -> bool:
	t += dt
	if t < 1.5:
		return false
	if absf(t - 1.5) < dt:
		main.ricomincia()
		main._qualita(livello)
		frames = 0
		peggiore = 0.0
		return false
	if t > 2.5:
		frames += 1
		peggiore = maxf(peggiore, dt)
	if t > 6.5:
		print("GRAFICA %-7s  media %5.0f fps   frame peggiore %5.1f ms   (fisica %d Hz)" % [NOMI[livello], frames / 4.0, peggiore * 1000.0, Engine.physics_ticks_per_second])
		livello += 1
		t = 1.4
		if livello >= 4:
			quit(0)
	return false
