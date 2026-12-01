extends SceneTree
## Esegue tutti i file res://tests/test_*.gd senza bisogno dell'addon GUT.
##   godot --headless --path . -s res://tests/gut_lite/run_tests.gd
## Codice di uscita 0 = tutti verdi, 1 = almeno un test rosso.


func _initialize() -> void:
	var total := 0
	var failed := 0
	var dir := DirAccess.open("res://tests")
	var files: Array[String] = []
	for f in dir.get_files():
		if f.begins_with("test_") and f.ends_with(".gd"):
			files.append(f)
	files.sort()
	for f in files:
		var script: GDScript = load("res://tests/" + f)
		print("== ", f)
		for m in script.get_script_method_list():
			var name: String = m["name"]
			if not name.begins_with("test_"):
				continue
			var t = script.new()
			t.before_each()
			t.call(name)
			t.after_each()
			total += 1
			if t._failures.is_empty():
				print("  OK   ", name)
			else:
				failed += 1
				print("  FAIL ", name)
				for msg in t._failures:
					print("       - ", msg)
	print("")
	print("Test: %d   verdi: %d   rossi: %d" % [total, total - failed, failed])
	quit(1 if failed > 0 else 0)
