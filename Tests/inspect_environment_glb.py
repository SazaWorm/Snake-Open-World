"""Check the exported environment GLB files without loading Godot."""
from pathlib import Path
import json
import struct

ROOT = Path(__file__).resolve().parents[1] / "Assets/Models/Environment"
files = sorted(ROOT.glob("*/*.glb")) + sorted((ROOT.parent / "EnvironmentLOD").glob("*/*.glb"))
if not files:
    raise SystemExit("No environment GLB files found")
errors = []
for path in files:
    with path.open("rb") as f:
        magic, version, size = struct.unpack("<4sII", f.read(12))
        length, kind = struct.unpack("<II", f.read(8))
        if magic != b"glTF" or version != 2 or size != path.stat().st_size or kind != 0x4E4F534A:
            errors.append(f"{path.name}: invalid GLB header")
            continue
        doc = json.loads(f.read(length))
    primitives = [p for mesh in doc.get("meshes", []) for p in mesh["primitives"]]
    if len(primitives) != 1:
        errors.append(f"{path.name}: expected one primitive")
        continue
    p = primitives[0]
    attrs = p["attributes"]
    if not {"POSITION", "NORMAL", "TEXCOORD_0", "COLOR_0"} <= attrs.keys():
        errors.append(f"{path.name}: missing attributes {attrs.keys()}")
    material = doc["materials"][p["material"]]
    if "normalTexture" not in material:
        errors.append(f"{path.name}: missing normal map")
    triangles = doc["accessors"][p["indices"]]["count"] // 3
    print(f"{path.parent.name}/{path.name}: {triangles} triangles")
print(f"Files: {len(files)}, errors: {len(errors)}")
for error in errors:
    print(error)
raise SystemExit(bool(errors))
