"""Costruisce assets/models/robot_starterbot.glb + robot_info.json dal CAD goBILDA
FTC StarterBot 2026-2027 (3200-2627-0003.step -> step_to_glb.py -> robot_raw.glb).

Uso: blender -b --factory-startup -P build_robot_glb.py -- <robot_raw.glb> <cartella_uscita>

Nel CAD (Blender, Z su): avanti = -Y, ruote con asse a z = 0, raggio 48 mm.
Uscita (Godot): avanti = -Z, pavimento a y = 0.
"""
import bpy, bmesh, json, math, os, re, sys
from mathutils import Vector, Matrix


def _cull():
    for m in bpy.data.materials:
        m.use_backface_culling = not m.name.startswith("Policarbonato")

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT = argv[0], argv[1]
R_WHEEL = 0.048

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
bpy.context.view_layer.update()

root = [o for o in bpy.data.objects if o.parent is None and o.name.startswith("3200-2627")][0]


def comp_of(o):
    """componente di primo livello (figlio diretto della radice)"""
    p = o
    while p.parent is not None and p.parent != root:
        p = p.parent
    return p


meshes = [o for o in bpy.data.objects if o.type == "MESH"]
# dati unici per ogni oggetto (le istanze condividono la mesh) e trasformazioni applicate
for o in meshes:
    o.data = o.data.copy()
mw = {o: o.matrix_world.copy() for o in meshes}
for o in meshes:
    o.data.transform(mw[o])
for o in meshes:
    c = comp_of(o)
    o["comp"] = c.name
    o.parent = None
    o.matrix_world = Matrix.Identity(4)
for o in list(bpy.data.objects):
    if o.type != "MESH":
        bpy.data.objects.remove(o)
bpy.context.view_layer.update()

# saldatura vertici
for o in meshes:
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)   # normali coerenti verso l'esterno
    bm.to_mesh(o.data)
    bm.free()


def bbox(o):
    vs = [v.co for v in o.data.vertices]
    if not vs:
        return Vector(), Vector()
    mn = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    mx = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    return mn, mx


def center(o):
    a, b = bbox(o)
    return (a + b) / 2


def pn(o):
    return o["comp"].split(":")[0].split(" ")[0]


# --------------------------------------------------------------------------------------
# Massa e baricentro stimati (volume x densita' per tipo di pezzo)
# --------------------------------------------------------------------------------------
def volume(o):
    bm = bmesh.new()
    bm.from_mesh(o.data)
    v = abs(bm.calc_volume(signed=True))
    bm.free()
    return v


DENS = [
    (r"^5203|^5000|^5103", 3800.0),   # motori Yellow Jacket (rame, acciaio, alluminio)
    (r"^3100", None),                 # batteria NiMH: massa nota
    (r"^28|^2920|^2106|^1611|^1309|^1310|^Hardware", 7800.0),  # acciaio
    (r"^11|^12|^13|^14|^15|^16|^2302|^2303|^3307", 2700.0),    # alluminio
    (r"^36|^Zip", 1150.0),            # gomma / plastica
    (r"^3217|^2000", 1600.0),         # servo
    (r".*", 1200.0),
]
MASSE_NOTE = {"3100": 0.66}           # batteria 12 V NiMH 3000 mAh goBILDA

tot_m = 0.0
mom = Vector((0, 0, 0))
for o in meshes:
    p = pn(o)
    m = None
    if p in MASSE_NOTE:
        continue
    for rx, d in DENS:
        if re.search(rx, p):
            m = volume(o) * d if d else 0.0
            break
    tot_m += m
    mom += center(o) * m
batt = [o for o in meshes if pn(o) == "3100"]
if batt:
    bc = sum((center(o) for o in batt), Vector()) / len(batt)
    tot_m += MASSE_NOTE["3100"]
    mom += bc * MASSE_NOTE["3100"]
# REV Control Hub (comprato a parte, non e' nel CAD): 0,22 kg
# posizione vista nel video goBILDA "StarterBot BIOBUZZ Match": in verticale sul fianco destro
# della torre, in alto, con il LED verso l'alto (coordinate CAD: x<0 = destra del robot)
HUB_C = Vector((-0.11, 0.10, 0.142))
HUB_S = Vector((0.030, 0.103, 0.143))
tot_m += 0.22
mom += HUB_C * 0.22
com = mom / tot_m
print("MASSA STIMATA %.2f kg  BARICENTRO %s" % (tot_m, com))

# --------------------------------------------------------------------------------------
# Parti mobili
# --------------------------------------------------------------------------------------
def near_axis(o, y, z, tol=0.0045):
    c = center(o)
    return abs(c.y - y) < tol and abs(c.z - z) < tol


wheels = []
for o in meshes:
    p = pn(o)
    if p in ("3626-0014-0096", "3624-0014-0096"):
        c = center(o)
        if abs(c.x) > 0.15:   # escluso il volano del lanciatore
            wheels.append(o)
by_comp = {}
for o in wheels:
    by_comp.setdefault(o["comp"], []).append(o)


def union_center(lst):
    a = Vector((1e9, 1e9, 1e9))
    b = Vector((-1e9, -1e9, -1e9))
    for o in lst:
        x, y = bbox(o)
        a = Vector(map(min, a, x))
        b = Vector(map(max, b, y))
    return (a + b) / 2


axles = {}
for comp, lst in by_comp.items():
    c = union_center(lst)
    key = (1 if c.x > 0 else -1, round(c.y, 2))
    axles.setdefault(key, []).extend(lst)
pivot_info = []
for (sx, y), lst in axles.items():
    # asse ruota: centro dell'ingombro della ruota intera
    uc = union_center(lst)
    y = uc.y
    z = uc.z
    omni = any(pn(o) == "3624-0014-0096" for o in lst)
    # pezzi che girano con la ruota: ruota, assale esagonale, pignone 10T, ingranaggio 30T
    group = list(lst)
    for o in meshes:
        if o in group:
            continue
        c = center(o)
        if (c.x > 0) == (sx > 0) and abs(c.x) > 0.12 and near_axis(o, y, z) \
                and re.match(r"^(2106|3307|2303)", pn(o)):
            group.append(o)
    wc = Vector((uc.x, y, z))
    pivot_info.append({"sx": sx, "y": y, "z": z, "omni": omni, "objs": group, "c": wc})

gecko = [o for o in meshes if re.match(r"^(3613-4008-0048|2920)", pn(o)) or pn(o) == "2106-4008-2400"
         or (pn(o) == "2303-4008-0020")]
gecko = [o for o in gecko if abs(center(o).y + 0.187) < 0.01]
rex = [o for o in meshes if pn(o) in ("3618-4008-0016", "2106-4008-2640")]
# Gecko 72 mm agli angoli anteriori (asse verticale, su servo goBILDA Speed)
gecko72 = {}
for o in meshes:
    if pn(o) == "3613-0014-0072":
        gecko72.setdefault(o["comp"], []).append(o)
moving = set()
for lst in gecko72.values():
    moving.update(lst)
for p in pivot_info:
    moving.update(p["objs"])
moving.update(gecko)
moving.update(rex)

# --------------------------------------------------------------------------------------
# Materiali PBR (colori dal CAD + tipo di materiale dal codice goBILDA)
# --------------------------------------------------------------------------------------
def tune(mat, p):
    if mat is None or not mat.use_nodes:
        return
    b = mat.node_tree.nodes.get("Principled BSDF")
    if b is None:
        return
    col = b.inputs["Base Color"].default_value
    lum = 0.3 * col[0] + 0.59 * col[1] + 0.11 * col[2]
    if re.match(r"^(11|12|13|14|15|1611|2302|2303|3307|1616)", p):
        b.inputs["Metallic"].default_value = 0.9
        b.inputs["Roughness"].default_value = 0.33
    elif re.match(r"^(28|2920|2106|1309|1310)", p) or p.startswith("Hardware"):
        b.inputs["Metallic"].default_value = 1.0
        b.inputs["Roughness"].default_value = 0.3
    elif re.match(r"^36", p):
        b.inputs["Metallic"].default_value = 0.0
        b.inputs["Roughness"].default_value = 0.85 if lum < 0.3 else 0.5
    elif p.startswith("5203") or p.startswith("5000") or p.startswith("5103"):
        b.inputs["Metallic"].default_value = 0.7 if lum > 0.4 else 0.2
        b.inputs["Roughness"].default_value = 0.4
    else:
        b.inputs["Roughness"].default_value = 0.5


def family(p):
    for rx, f in ((r"^(11|12|13|14|15|1611|2302|2303|3307|1616)", "alu"), (r"^(28|2920|2106|1309|1310)|^Hardware", "acc"),
                  (r"^36", "gom"), (r"^(5203|5000|5103)", "mot")):
        if re.search(rx, p):
            return f
    return "pla"


copies = {}
for o in meshes:
    p = pn(o)
    f = family(p)
    for s in o.material_slots:
        m = s.material
        if m is None:
            continue
        key = (m.name, f)
        if key not in copies:
            m2 = m.copy()
            m2.name = "%s_%s" % (m.name, f)
            tune(m2, p)
            copies[key] = m2
        s.material = copies[key]
    for poly in o.data.polygons:
        poly.use_smooth = True
    try:
        o.data.set_sharp_from_angle(angle=math.radians(32))
    except Exception:
        pass

# --------------------------------------------------------------------------------------
# Decimazione: da ~12 M a ~180 k triangoli
# --------------------------------------------------------------------------------------
def tri(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


before = sum(tri(o) for o in meshes)
for o in meshes:
    a, b = bbox(o)
    size = (b - a).length
    p = pn(o)
    budget = int(max(16, min(3000, 4000 * size)))
    if p.startswith("Hardware") or p.startswith("28") or p.startswith("Zip"):
        budget = int(max(8, 1500 * size))
    if re.match(r"^36(26|24)", p):
        budget = 2500      # ruote: si vedono da vicino
    d1 = o.modifiers.new("planare", "DECIMATE")
    d1.decimate_type = "DISSOLVE"
    d1.angle_limit = math.radians(1.0)
    t = tri(o)
    # la tassellazione grossolana viene gia' da OpenCascade (forma esatta): si collassa solo
    # la viteria minuta, mai profilati e piastre (si "accartoccerebbero")
    minuto = p.startswith("Hardware") or p.startswith("28") or p.startswith("Zip") or size < 0.03
    if minuto and t > budget:
        d2 = o.modifiers.new("collassa", "DECIMATE")
        d2.ratio = max(0.01, budget / t)
        d2.use_collapse_triangulate = True
    elif t > budget * 3:
        # collasso moderato: mai sotto il 15 % (oltre le piastre si deformano)
        d2 = o.modifiers.new("collassa", "DECIMATE")
        d2.ratio = max(0.15, budget * 3 / t)
        d2.use_collapse_triangulate = True
bpy.ops.object.select_all(action="DESELECT")
for o in meshes:
    o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
bpy.ops.object.convert(target="MESH")
after = sum(tri(o) for o in meshes)
print("Triangoli: prima %d, dopo %d" % (before, after))

# --------------------------------------------------------------------------------------
# REV Control Hub (non incluso nel CAD goBILDA)
# --------------------------------------------------------------------------------------
bpy.ops.mesh.primitive_cube_add(size=1.0, location=HUB_C)
hub = bpy.context.active_object
hub.scale = HUB_S
bpy.ops.object.transform_apply(scale=True)
hub.name = "ControlHub"
hm = bpy.data.materials.new("ControlHub_nero")
hm.use_nodes = True
hb = hm.node_tree.nodes["Principled BSDF"]
hb.inputs["Base Color"].default_value = (0.02, 0.02, 0.022, 1)
hb.inputs["Roughness"].default_value = 0.45
hub.data.materials.append(hm)
bev = hub.modifiers.new("bev", "BEVEL")
bev.width = 0.004
bev.segments = 2
bpy.ops.object.convert(target="MESH")
bpy.ops.mesh.primitive_cube_add(size=1.0, location=HUB_C + Vector((-HUB_S.x / 2 - 0.0008, 0, HUB_S.z / 2 - 0.015)))
lab = bpy.context.active_object
lab.scale = (0.0015, HUB_S.y * 0.9, 0.02)
bpy.ops.object.transform_apply(scale=True)
lm = bpy.data.materials.new("ControlHub_arancio")
lm.use_nodes = True
lm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.9, 0.3, 0.02, 1)
lab.data.materials.append(lm)
bpy.ops.object.select_all(action="DESELECT")
hub.select_set(True)
lab.select_set(True)
bpy.context.view_layer.objects.active = hub
bpy.ops.object.join()
hub = bpy.context.active_object
static = [o for o in meshes if o not in moving] + [hub]

# --------------------------------------------------------------------------------------
# Gerarchia finale: Telaio (statico, unito) + pivot animati
# --------------------------------------------------------------------------------------
def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    j = bpy.context.view_layer.objects.active
    j.name = name
    j.data.name = name
    return j


def pivot(objs, name, c):
    j = join(objs, name + "_mesh")
    j.data.transform(Matrix.Translation(-c))
    e = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(e)
    e.location = c
    j.parent = e
    j.location = (0, 0, 0)
    return e


telaio = join(static, "Telaio")
nodes = [telaio]
info_ruote = []
# convenzione Godot: lato 0 = sinistra (x Godot < 0) = x CAD > 0 (dopo rotazione di 180 gradi)
ys = sorted(set(round(p["y"], 3) for p in pivot_info))
for p in pivot_info:
    lato = 0 if p["sx"] > 0 else 1
    idx = ys.index(round(p["y"], 3))     # 0 = davanti (y CAD piu' negativa)
    nome = "Ruota_%s%d" % ("S" if lato == 0 else "D", idx)
    nodes.append(pivot(p["objs"], nome, p["c"]))
    c = p["c"]
    info_ruote.append({
        "nome": nome, "lato": lato, "idx": idx, "omni": p["omni"],
        "motrice": not p["omni"],   # le omni anteriori non hanno pignone: girano libere
        "centro": [round(-c.x, 5), round(c.z + R_WHEEL, 5), round(c.y, 5)],
    })
gc = sum((center(o) for o in gecko), Vector()) / len(gecko)
gc.x = 0.0
nodes.append(pivot(gecko, "Asse_Gecko", Vector((0.0, -0.187, 0.045))))
nodes.append(pivot(rex, "Asse_Rulli", Vector((0.0, -0.128, -0.008))))
info_gecko = []
for comp, lst in gecko72.items():
    c = union_center(lst)
    lato = "S" if c.x > 0 else "D"          # x CAD > 0 = sinistra dopo la rotazione di 180 gradi
    nodes.append(pivot(lst, "Gecko72_" + lato, c))
    # girano verso l'interno per convogliare le palline nella bocca (asse verticale Godot)
    info_gecko.append({"nome": "Gecko72_" + lato, "verso": -1.0 if lato == "S" else 1.0})

# --------------------------------------------------------------------------------------
# Rotazione di 180 gradi (avanti -> -Z in Godot) e pavimento a quota 0
# --------------------------------------------------------------------------------------
M = Matrix.Translation((0, 0, R_WHEEL)) @ Matrix.Rotation(math.pi, 4, "Z")
holder = bpy.data.objects.new("StarterBot", None)
bpy.context.collection.objects.link(holder)
for n in nodes:
    n.parent = holder
holder.matrix_world = M
bpy.context.view_layer.update()

# ingombro (coordinate Godot)
allv = []
for o in bpy.data.objects:
    if o.type == "MESH":
        for v in list(o.data.vertices)[::7]:
            allv.append(o.matrix_world @ v.co)
mn = Vector((min(v.x for v in allv), min(v.y for v in allv), min(v.z for v in allv)))
mx = Vector((max(v.x for v in allv), max(v.y for v in allv), max(v.z for v in allv)))


def gd(v):
    return [round(v.x, 5), round(v.z, 5), round(-v.y, 5)]


tmn = gd(Vector((mn.x, mx.y, mn.z)))
tmx = gd(Vector((mx.x, mn.y, mx.z)))
comg = gd(M @ com)
hubg = gd(M @ (HUB_C + Vector((0.0, -0.035, HUB_S.z / 2 + 0.003))))

info = {
    "raggio_ruota": R_WHEEL,
    "ruote": info_ruote,
    "telaio_min": tmn, "telaio_max": tmx,
    "luce_terra": round(R_WHEEL - 0.024, 4),     # fondo dei longheroni da 48 mm
    "baricentro": comg,
    "massa_cad": round(tot_m, 3),
    "omni_davanti": True,
    "intake": {"centro": [0.0, 0.0355, round(-0.212, 4)], "larghezza": 0.22},
    "rulli": [
        {"nome": "Asse_Gecko", "asse": [1, 0, 0], "verso": -1.0, "rapporto": 1.0},
        {"nome": "Asse_Rulli", "asse": [1, 0, 0], "verso": -1.0, "rapporto": 1.0},
    ],
    "led": hubg,
    "gecko": info_gecko,
}
os.makedirs(OUT, exist_ok=True)
json.dump(info, open(os.path.join(OUT, "robot_info.json"), "w"), indent=1)

bpy.ops.object.select_all(action="SELECT")
_cull()
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "robot_starterbot.glb"), export_format="GLB",
                          export_yup=True, export_apply=True, use_selection=True)
print("RUOTE", info_ruote)
print("INGOMBRO", tmn, tmx, "BARICENTRO", comg)
print("FATTO")
