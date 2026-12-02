extends SceneTree
## Profilo del muso del robot dal CAD: altezza minima e massima dei vertici per fascia di z
## (z negativo = davanti), e per x (centro / lati).
var main: Node
var n := 0
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _physics_process(_dt: float) -> bool:
	n += 1
	if n < 5:
		return false
	var r: Node3D = main.robot
	var inv := r.global_transform.affine_inverse()
	var fasce := {}
	for mi in r.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = mi.mesh
		if m == null:
			continue
		var xf: Transform3D = inv * mi.global_transform
		for s in m.get_surface_count():
			var a: Array = m.surface_get_arrays(s)
			for v in a[Mesh.ARRAY_VERTEX]:
				var p: Vector3 = xf * v
				if p.z > -0.05:
					continue
				var kz := int(floor(p.z / 0.02))
				var kx := 0 if absf(p.x) < 0.11 else 1
				var k := Vector2i(kz, kx)
				if not fasce.has(k):
					fasce[k] = [9.0, -9.0, mi.name]
				fasce[k][0] = minf(fasce[k][0], p.y)
				if p.y > fasce[k][1]:
					fasce[k][1] = p.y
					fasce[k][2] = mi.name
	var ks := fasce.keys()
	ks.sort()
	print("robot y ", r.global_position.y, "   (altezze sopra l'origine del robot, m)")
	for k in ks:
		print("z %+.2f..%+.2f  %s  y %.3f .. %.3f  (%s)" % [k.x * 0.02, k.x * 0.02 + 0.02, "centro" if k.y == 0 else "lati  ", fasce[k][0], fasce[k][1], fasce[k][2]])
	quit()
	return false
