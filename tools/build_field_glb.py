"""Costruisce assets/models/campo_biobuzz.glb dal CAD ufficiale AndyMark am-5850 (BIOBUZZ).

Pipeline:  am-5850 BIOBUZZ.sat --(AutoCAD accoreconsole: ACISIN + STLOUT)--> b<i>.stl
           + nomi/colori dei corpi letti dal SAT (field_bodies.json)
           --(questo script, Blender 5.x in background)--> campo_biobuzz.glb + campo_info.json

Uso:
  blender -b --factory-startup -P build_field_glb.py -- <cartella_stl> <field_bodies.json> <cartella_uscita>

Nota: AutoCAD restituisce i solidi in ordine inverso: b<i>.stl = corpo SAT (992 - i).
"""
import bpy, bmesh, json, math, os, re, sys
from mathutils import Vector, Matrix


def _cull():
    for m in bpy.data.materials:
        m.use_backface_culling = not m.name.startswith("Policarbonato")

argv = sys.argv[sys.argv.index("--") + 1:]
STL_DIR, BODIES_JSON, OUT_DIR = argv[0], argv[1], argv[2]
N_BODIES = 993
OFFSET_MM = 5000.0
os.makedirs(OUT_DIR, exist_ok=True)

bodies = json.load(open(BODIES_JSON))

# --------------------------------------------------------------------------------------
# Classificazione dei pezzi
# --------------------------------------------------------------------------------------
FASTENER = re.compile(r"screw|nut|washer|rivet|Rivnut|Bolt|FHTS|Spacer|Wing Nut|Plug|am-1775", re.I)


def classify(name):
    n = name
    if "Gaffer Tape" in n:
        return "Nastri"
    if n.startswith("am-2499"):
        return "Piastrelle"
    if "am-5851" in n:
        return "POLLEN"
    if "am-5852" in n:
        return "NECTAR_BLU" if "Blue" in n else "NECTAR_ROSSO"
    if re.search(r"am-58(57|58|59|60|61|62|84|92)", n):
        return "FLOWER"
    if re.search(r"am-58(66|67|68|69|71|73|64|65|88)|am-1589|am-4457", n):
        return "HIVE_GOAL"
    if re.search(r"am-58(63|74|75|76|77|78|79|80|81|83)", n):
        return "HIVE_TELAIO"
    if "am-5706" in n:
        return "VASSOI"
    if re.search(r"Side Glass|am-2556|am-2579|am-2580|Corner Hinge|Perimeter Mid|NewStrapClip", n):
        return "PERIMETRO"
    if FASTENER.search(n) or "Under Tile" in n or "Rivnut" in n:
        return "VITERIA"
    return "ALTRO"


# --------------------------------------------------------------------------------------
# Materiali PBR
# --------------------------------------------------------------------------------------
_mats = {}


def material(key, rgb, metallic=0.0, rough=0.5, alpha=1.0, transmission=0.0, ior=1.45, coat=0.0):
    if key in _mats:
        return _mats[key]
    m = bpy.data.materials.new(key)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (rgb[0], rgb[1], rgb[2], 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["IOR"].default_value = ior
    if transmission > 0:
        bsdf.inputs["Transmission Weight"].default_value = transmission
    if coat > 0:
        bsdf.inputs["Coat Weight"].default_value = coat
    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
        try:
            m.surface_render_method = "BLENDED"
        except Exception:
            m.blend_method = "BLEND"
    _mats[key] = m
    return m


def srgb_to_lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def material_for(name, group, rgb):
    lin = [srgb_to_lin(c) for c in rgb]
    if group == "Piastrelle":
        return material("Foam_piastrelle", [0.045, 0.047, 0.05], rough=0.95)
    if "Side Glass" in name or "ACM Panel" in name and False:
        return material("Policarbonato", [0.92, 0.94, 0.95], rough=0.05, alpha=0.18, coat=1.0, ior=1.58)
    if "Gaffer Tape" in name:
        return material("Nastro_" + ("rosso" if rgb[0] > 0.5 else "blu"), lin, rough=0.75)
    if group == "VITERIA":
        if "Nylon" in name or "Plug" in name:
            return material("Nylon_nero", [0.02, 0.02, 0.02], rough=0.6)
        return material("Acciaio_zincato", [0.62, 0.63, 0.65], metallic=1.0, rough=0.35)
    if "am-4457" in name:
        return material("Acciaio_cuscinetti", [0.6, 0.6, 0.62], metallic=1.0, rough=0.25)
    if group == "POLLEN":
        return material("Pollen_giallo", lin, rough=0.45)
    if group.startswith("NECTAR"):
        return material("Nectar_" + group[7:].lower(), lin, rough=0.45)
    if re.search(r"am-2556|Rail|Corner Hinge|A-Frame|Foot|Under Tile Bar|Axle Holder|Panel Link|Strap", name):
        # alluminio anodizzato (chiaro) o verniciato secondo il colore CAD
        if max(rgb) - min(rgb) < 0.08:
            return material("Alluminio_%d" % int(rgb[0] * 100), lin, metallic=0.9, rough=0.38)
    if "HIPS" in name:
        return material("HIPS_%02x%02x%02x" % tuple(int(c * 255) for c in rgb), lin, rough=0.5, coat=0.3)
    if "Churro" in name:
        return material("Alluminio_churro", [0.7, 0.71, 0.73], metallic=0.9, rough=0.35)
    # default: plastica / lamiera verniciata col colore CAD
    key = "Plastica_%02x%02x%02x" % tuple(int(c * 255) for c in rgb)
    return material(key, lin, rough=0.55, coat=0.15)


# --------------------------------------------------------------------------------------
# Import STL
# --------------------------------------------------------------------------------------
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.system = "METRIC"

objs = []
for i in range(N_BODIES):
    path = os.path.join(STL_DIR, "b%d.stl" % i)
    if not os.path.exists(path):
        continue
    info = bodies[N_BODIES - 1 - i]
    name = info.get("ATTRIB_XACIS_NAME", "corpo")
    bpy.ops.wm.stl_import(filepath=path)
    o = bpy.context.selected_objects[0]
    # mm -> m, e togli l'offset di +5000 mm messo in AutoCAD (STLOUT vuole l'ottante positivo)
    o.data.transform(Matrix.Scale(0.001, 4) @ Matrix.Translation((-OFFSET_MM, -OFFSET_MM, -OFFSET_MM)))
    o.matrix_world = Matrix.Identity(4)
    o.name = "%s__%d" % (name[:50], N_BODIES - 1 - i)
    o["cad_name"] = name
    o["group"] = classify(name)
    o["rgb"] = info.get("rgb", [0.7, 0.7, 0.7])
    objs.append(o)
print("Importati", len(objs))
bpy.context.view_layer.update()

# saldatura vertici (gli STL hanno triangoli scollegati)
for o in objs:
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-6)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)   # normali coerenti verso l'esterno
    bm.to_mesh(o.data)
    bm.free()


def world_bbox(o):
    pts = [o.matrix_world @ Vector(c) for c in o.bound_box]
    mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return mn, mx


def center(o):
    mn, mx = world_bbox(o)
    return (mn + mx) / 2


# --------------------------------------------------------------------------------------
# Riferimento: centro del campo e piano del pavimento (piastrelle)
# --------------------------------------------------------------------------------------
tiles = [o for o in objs if o["group"] == "Piastrelle"]
tmn = Vector((1e9, 1e9, 1e9))
tmx = Vector((-1e9, -1e9, -1e9))
for o in tiles:
    a, b = world_bbox(o)
    tmn = Vector((min(tmn.x, a.x), min(tmn.y, a.y), min(tmn.z, a.z)))
    tmx = Vector((max(tmx.x, b.x), max(tmx.y, b.y), max(tmx.z, b.z)))
fc = Vector(((tmn.x + tmx.x) / 2, (tmn.y + tmx.y) / 2, tmn.z))
print("Piastrelle bbox", tmn, tmx, "centro", fc)
T = Matrix.Translation(-fc)
for o in objs:
    o.data.transform(o.matrix_world)
    o.matrix_world = Matrix.Identity(4)
    o.data.transform(T)
    o.data.update()
bpy.context.view_layer.update()
# pezzi rimasti fuori posto nell'export (offset non applicato da AutoCAD): via
for o in list(objs):
    if center(o).length > 20.0:
        print("scarto fuori posto:", o.name)
        bpy.data.objects.remove(o)
        objs.remove(o)
TILE_TOP = tmx.z - tmn.z

# --------------------------------------------------------------------------------------
# Costole blu della HIVE mancanti (STLOUT fallito): specchio delle rosse
# --------------------------------------------------------------------------------------
red_ribs = [o for o in objs if "Red Goal Rib" in o["cad_name"]]
blue_parts = [o for o in objs if o["group"] == "HIVE_GOAL" and "Blue" in o["cad_name"]]
red_parts = [o for o in objs if o["group"] == "HIVE_GOAL" and "Red" in o["cad_name"]]


def mean(vs):
    s = Vector((0, 0, 0))
    for v in vs:
        s += v
    return s / max(1, len(vs))


if red_ribs and blue_parts and red_parts:
    rc = mean([center(o) for o in red_parts])
    bc = mean([center(o) for o in blue_parts])
    d = bc - rc
    d.z = 0
    axis_x = abs(d.x) > abs(d.y)
    # le due HIVE sono simmetriche rispetto al centro della struttura
    mid = (rc + bc) / 2
    print("HIVE rossa", rc, "blu", bc, "specchio su", "X" if axis_x else "Y")
    blue_rgb = [0.086, 0.318, 0.69]
    for o in red_ribs:
        c = o.copy()
        c.data = o.data.copy()
        bpy.context.collection.objects.link(c)
        # la HIVE blu e' quella rossa ruotata di 180 gradi attorno alla verticale del centro
        # (simmetria centrale del campo), NON specchiata
        M = Matrix.Translation((mid.x, mid.y, 0)) @ Matrix.Rotation(math.pi, 4, "Z") @ Matrix.Translation((-mid.x, -mid.y, 0))
        c.data.transform(M)
        c.data.update()
        c.name = "am-5866-blue: Blue Goal Rib (ruotata)"
        c["cad_name"] = "am-5866-blue: Blue Goal Rib"
        c["group"] = "HIVE_GOAL"
        c["rgb"] = blue_rgb
        objs.append(c)
bpy.context.view_layer.update()

# --------------------------------------------------------------------------------------
# Suddivisione: HIVE rossa / blu, 4 FLOWER, viteria al gruppo che la contiene
# --------------------------------------------------------------------------------------
goal = [o for o in objs if o["group"] == "HIVE_GOAL"]
rc = mean([center(o) for o in goal if "Red" in o["cad_name"]])
bc = mean([center(o) for o in goal if "Blue" in o["cad_name"]])
for o in goal:
    c = center(o)
    o["group"] = "HIVE_ROSSA" if (c - rc).length < (c - bc).length else "HIVE_BLU"

flowers = [o for o in objs if o["group"] == "FLOWER"]
for o in flowers:
    c = center(o)
    o["group"] = "FLOWER_%s%s" % ("E" if c.x > 0 else "O", "N" if c.y > 0 else "S")

group_boxes = {}
for o in objs:
    g = o["group"]
    if g in ("VITERIA", "ALTRO", "POLLEN") or g.startswith("NECTAR"):
        continue
    a, b = world_bbox(o)
    if g not in group_boxes:
        group_boxes[g] = [a.copy(), b.copy()]
    else:
        gb = group_boxes[g]
        gb[0] = Vector((min(gb[0].x, a.x), min(gb[0].y, a.y), min(gb[0].z, a.z)))
        gb[1] = Vector((max(gb[1].x, b.x), max(gb[1].y, b.y), max(gb[1].z, b.z)))

PRIORITY = ["HIVE_ROSSA", "HIVE_BLU", "FLOWER_EN", "FLOWER_ES", "FLOWER_ON", "FLOWER_OS",
            "HIVE_TELAIO", "VASSOI", "PERIMETRO", "Piastrelle"]
for o in objs:
    if o["group"] not in ("VITERIA", "ALTRO"):
        continue
    c = center(o)
    best = "PERIMETRO"
    for g in PRIORITY:
        if g not in group_boxes:
            continue
        a, b = group_boxes[g]
        e = 0.01
        if a.x - e <= c.x <= b.x + e and a.y - e <= c.y <= b.y + e and a.z - e <= c.z <= b.z + e:
            best = g
            break
    # viteria sotto le piastrelle (struttura HIVE): invisibile, si scarta
    if c.z < TILE_TOP * 0.5 and best in ("Piastrelle", "PERIMETRO"):
        best = "SCARTA"
    o["group"] = best

# --------------------------------------------------------------------------------------
# Informazioni per Godot (coordinate Blender Z-up -> Godot Y-up: (x, z, -y))
# --------------------------------------------------------------------------------------
def gd(v):
    return [round(v.x, 5), round(v.z, 5), round(-v.y, 5)]


info = {"tile_top": TILE_TOP, "pollen": [], "nectar_rosso": [], "nectar_blu": [],
        "gruppi": {}, "nastri": []}
for o in objs:
    g = o["group"]
    if g == "POLLEN":
        info["pollen"].append(gd(center(o)))
    elif g == "NECTAR_ROSSO":
        info["nectar_rosso"].append(gd(center(o)))
    elif g == "NECTAR_BLU":
        info["nectar_blu"].append(gd(center(o)))
    elif g == "Nastri":
        a, b = world_bbox(o)
        info["nastri"].append({"nome": o["cad_name"], "min": gd(Vector((a.x, b.y, a.z))), "max": gd(Vector((b.x, a.y, b.z)))})
for g, (a, b) in group_boxes.items():
    info["gruppi"][g] = {"min": gd(Vector((a.x, b.y, a.z))), "max": gd(Vector((b.x, a.y, b.z)))}

# perni HIVE (Goal Pivot Bracket)
piv = {"HIVE_ROSSA": [], "HIVE_BLU": []}
for o in objs:
    if "am-5873" in o["cad_name"] and o["group"] in piv:
        piv[o["group"]].append(center(o))
info["perni_hive"] = {k: gd(mean(v)) for k, v in piv.items() if v}


def box_gd(objs, origin):
    """AABB (coordinate Godot, relative a origin) di un insieme di oggetti"""
    xs, ys, zs = [], [], []
    for o in objs:
        a, b = world_bbox(o)
        for c in ((a.x, a.y, a.z), (b.x, b.y, b.z)):
            v = Vector(c) - origin
            g = gd(v)
            xs.append(g[0]); ys.append(g[1]); zs.append(g[2])
    return {"min": [min(xs), min(ys), min(zs)], "max": [max(xs), max(ys), max(zs)]}


# CELL di ogni HIVE (pezzi della cella divisi dai due lati del perno), relative al perno
CELL_PARTS = re.compile(r"am-58(66|67|68|69|71|88)|am-1589")
info["celle"] = {}
for g in ("HIVE_ROSSA", "HIVE_BLU"):
    if not piv.get(g):
        continue
    p = mean(piv[g])
    parts = [o for o in objs if o["group"] == g and CELL_PARTS.search(o["cad_name"])]
    a = [o for o in parts if center(o).y - p.y > 0]
    b = [o for o in parts if center(o).y - p.y <= 0]
    info["celle"][g] = [box_gd(a, p), box_gd(b, p)]
# FLOWER: tubi HIPS (volume di punteggio tra anello medio e anello alto)
info["fiori"] = {}
for g in ("FLOWER_EN", "FLOWER_ES", "FLOWER_ON", "FLOWER_OS"):
    tubi = [o for o in objs if o["group"] == g and "am-5862" in o["cad_name"]]
    if tubi:
        info["fiori"][g] = box_gd(tubi, Vector((0, 0, 0)))

# --------------------------------------------------------------------------------------
# Modelli singoli di POLLEN e NECTAR (si istanziano in Godot come corpi rigidi)
# --------------------------------------------------------------------------------------
def export_single(o, fname, mat):
    c = center(o)
    me = o.data.copy()
    me.transform(Matrix.Translation(-c))
    ob = bpy.data.objects.new(fname, me)
    bpy.context.collection.objects.link(ob)
    ob.data.materials.clear()
    ob.data.materials.append(mat)
    for p in ob.data.polygons:
        p.use_smooth = True
    try:
        ob.data.set_sharp_from_angle(angle=math.radians(40))
    except Exception:
        pass
    dec = ob.modifiers.new("dec", "DECIMATE")
    tri = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    dec.ratio = min(1.0, 3000 / max(1, tri))
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.convert(target="MESH")
    _cull()
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, fname + ".glb"), use_selection=True,
                              export_format="GLB", export_yup=True, export_apply=True)
    bpy.data.objects.remove(ob)


pol = [o for o in objs if o["group"] == "POLLEN"]
if pol:
    export_single(pol[0], "pollen", material_for(pol[0]["cad_name"], "POLLEN", pol[0]["rgb"]))
for g, fn in (("NECTAR_ROSSO", "nectar_rosso"), ("NECTAR_BLU", "nectar_blu")):
    l = [o for o in objs if o["group"] == g]
    if l:
        export_single(l[0], fn, material_for(l[0]["cad_name"], g, l[0]["rgb"]))

# gli elementi di gioco e la viteria invisibile non vanno nel campo statico
for o in list(objs):
    if o["group"] in ("POLLEN", "SCARTA") or o["group"].startswith("NECTAR"):
        bpy.data.objects.remove(o)
        objs.remove(o)

# --------------------------------------------------------------------------------------
# Materiali, smussatura, decimazione
# --------------------------------------------------------------------------------------
def tri_count(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


before = sum(tri_count(o) for o in objs)
for o in objs:
    o.data.materials.clear()
    o.data.materials.append(material_for(o["cad_name"], o["group"], o["rgb"]))
    for p in o.data.polygons:
        p.use_smooth = True
    try:
        o.data.set_sharp_from_angle(angle=math.radians(35))
    except Exception:
        pass
    a, b = world_bbox(o)
    size = (b - a).length
    tri = tri_count(o)
    # budget di triangoli in base alla grandezza del pezzo
    if o["group"] == "Piastrelle":
        budget = 1200
    elif o["group"] == "Nastri":
        budget = 12
    else:
        budget = int(max(40, min(5000, 5000 * size)))
    d1 = o.modifiers.new("planare", "DECIMATE")
    d1.decimate_type = "DISSOLVE"
    d1.angle_limit = math.radians(0.5)
    if tri > budget:
        d2 = o.modifiers.new("collassa", "DECIMATE")
        d2.ratio = max(0.02, budget / tri)
        d2.use_collapse_triangulate = True

bpy.ops.object.select_all(action="DESELECT")
for o in objs:
    o.select_set(True)
bpy.context.view_layer.objects.active = objs[0]
bpy.ops.object.convert(target="MESH")
after = sum(tri_count(o) for o in objs)
print("Triangoli: prima %d, dopo %d" % (before, after))

# --------------------------------------------------------------------------------------
# Unione per gruppo, con origine nel perno per le HIVE (per poterle far ribaltare)
# --------------------------------------------------------------------------------------
NAMES = {
    "Piastrelle": "Piastrelle", "PERIMETRO": "Perimetro", "Nastri": "Nastri",
    "HIVE_TELAIO": "HiveTelaio", "HIVE_ROSSA": "HiveRossa", "HIVE_BLU": "HiveBlu",
    "FLOWER_EN": "FlowerEN", "FLOWER_ES": "FlowerES", "FLOWER_ON": "FlowerON", "FLOWER_OS": "FlowerOS",
    "VASSOI": "Vassoi", "ALTRO": "Altro", "VITERIA": "Viteria",
}
groups = {}
for o in objs:
    groups.setdefault(o["group"], []).append(o)
final = []
for g, lst in groups.items():
    bpy.ops.object.select_all(action="DESELECT")
    for o in lst:
        o.select_set(True)
    bpy.context.view_layer.objects.active = lst[0]
    if len(lst) > 1:
        bpy.ops.object.join()
    j = bpy.context.view_layer.objects.active
    j.name = NAMES.get(g, g)
    j.data.name = j.name
    j.data.validate(clean_customdata=False)
    if g in ("HIVE_ROSSA", "HIVE_BLU") and g in piv and piv[g]:
        p = mean(piv[g])
        j.data.transform(Matrix.Translation(-p))
        j.location = p
    final.append(j)
    print(j.name, tri_count(j))

# --------------------------------------------------------------------------------------
# Export
# --------------------------------------------------------------------------------------
bpy.ops.object.select_all(action="DESELECT")
for o in final:
    o.select_set(True)
_cull()
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, "campo_biobuzz.glb"), use_selection=True,
                          export_format="GLB", export_yup=True, export_apply=True)
json.dump(info, open(os.path.join(OUT_DIR, "campo_info.json"), "w"), indent=1)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_DIR, "..", "..", "tools", "campo_biobuzz.blend"))
print("FATTO")
