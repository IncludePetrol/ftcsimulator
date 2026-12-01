"""STEP (assieme con nomi e colori) -> GLB grezzo, con OpenCascade (pip install cadquery-ocp).

Uso:  python step_to_glb.py <file.step> <uscita.glb> [deflessione_mm]
Mantiene la gerarchia dell'assieme, i nomi dei componenti e i colori del CAD.
"""
import sys, time
from OCP.STEPCAFControl import STEPCAFControl_Reader
from OCP.TDocStd import TDocStd_Document
from OCP.TCollection import TCollection_ExtendedString, TCollection_AsciiString
from OCP.XCAFDoc import XCAFDoc_DocumentTool
from OCP.collections import Sequence_TDF_Label as TDF_LabelSequence
from OCP.BRepMesh import BRepMesh_IncrementalMesh
from OCP.IFSelect import IFSelect_RetDone
from OCP.RWGltf import RWGltf_CafWriter
from OCP.RWMesh import RWMesh_CoordinateSystem
from OCP.collections import IndexedDataMap_TCollection_AsciiString_TCollection_AsciiString as TColStd_IndexedDataMapOfStringString
from OCP.Message import Message_ProgressRange
from OCP.TopoDS import TopoDS_Compound
from OCP.BRep import BRep_Builder

src, dst = sys.argv[1], sys.argv[2]
defl = float(sys.argv[3]) if len(sys.argv) > 3 else 0.25
ang = float(sys.argv[4]) if len(sys.argv) > 4 else 0.35

t0 = time.time()
doc = TDocStd_Document(TCollection_ExtendedString("XmlOcaf"))
r = STEPCAFControl_Reader()
r.SetColorMode(True)
r.SetNameMode(True)
r.SetLayerMode(False)
r.SetPropsMode(False)
st = r.ReadFile(src)
assert st == IFSelect_RetDone, "lettura STEP fallita"
r.Transfer(doc)
print("letto in %.1f s" % (time.time() - t0), flush=True)

st_tool = XCAFDoc_DocumentTool.ShapeTool_s(doc.Main())
labels = TDF_LabelSequence()
st_tool.GetShapes(labels)
n = 0
for i in range(1, labels.Length() + 1):
    lab = labels.Value(i)
    if st_tool.IsAssembly_s(lab) or st_tool.IsReference_s(lab):
        continue
    shp = st_tool.GetShape_s(lab)
    BRepMesh_IncrementalMesh(shp, defl, False, ang, True)
    n += 1
print("tassellate %d forme in %.1f s" % (n, time.time() - t0), flush=True)

w = RWGltf_CafWriter(TCollection_AsciiString(dst), True)
conv = w.ChangeCoordinateSystemConverter()
conv.SetInputLengthUnit(0.001)
conv.SetInputCoordinateSystem(RWMesh_CoordinateSystem.RWMesh_CoordinateSystem_Zup)
conv.SetOutputCoordinateSystem(RWMesh_CoordinateSystem.RWMesh_CoordinateSystem_glTF)
try:
    from OCP.RWGltf import RWGltf_WriterTrsfFormat
    w.SetTransformationFormat(RWGltf_WriterTrsfFormat.RWGltf_WriterTrsfFormat_TRS)
except Exception:
    pass
meta = TColStd_IndexedDataMapOfStringString()
ok = w.Perform(doc, meta, Message_ProgressRange())
print("scritto", dst, ok, "in %.1f s" % (time.time() - t0), flush=True)
