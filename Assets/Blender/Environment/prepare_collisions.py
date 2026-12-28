"""Create optional Godot collision wrappers for the exported environment GLBs."""
from pathlib import Path
import json
import struct

ROOT = Path(__file__).resolve().parents[3]
MODELS = ROOT / "Assets/Models/Environment"
OUTPUT = ROOT / "Assets/Scenes/Environment"
OUTPUT.mkdir(parents=True, exist_ok=True)
TREES = {"oak_01": (.29, 2.8), "oak_02": (.29, 2.8), "pine_01": (.23, 3.0),
         "birch_01": (.16, 3.0), "willow_01": (.29, 2.5)}
PROPS = {"stump_01", "fallen_log_01", "arch_01", "column_01", "barrel_01", "crate_01", "cart_01"}


def bounds(path):
    with path.open("rb") as f:
        f.read(12)
        size, _ = struct.unpack("<II", f.read(8))
        doc = json.loads(f.read(size))
    positions = [doc["accessors"][p["attributes"]["POSITION"]]
                 for mesh in doc["meshes"] for p in mesh["primitives"]]
    return ([min(p["min"][i] for p in positions) for i in range(3)],
            [max(p["max"][i] for p in positions) for i in range(3)])


def vec(values):
    return "Vector3(" + ", ".join(f"{v:.5f}" for v in values) + ")"


def make(path):
    name, category = path.stem, path.parent.name
    shapes = []
    if category == "Trees":
        radius, height = TREES[name]
        shapes.append(("CylinderShape3D", {"radius": radius, "height": height}, (0, height/2, 0)))
    elif name == "arch_01":
        for x in (-.92, .92):
            shapes.append(("BoxShape3D", (.56, 1.72, .67), (x, .86, 0)))
        shapes.append(("BoxShape3D", (1.85, .65, .67), (0, 2.35, 0)))
    else:
        low, high = bounds(path)
        size = tuple(max(.02, high[i]-low[i])*.90 for i in range(3))
        center = tuple((low[i]+high[i])*.5 for i in range(3))
        shapes.append(("BoxShape3D", size, center))
    resource = f"res://Assets/Models/Environment/{category}/{path.name}"
    lines = [f"[gd_scene load_steps={len(shapes)+2} format=3]", "",
             f'[ext_resource type="PackedScene" path="{resource}" id="model"]', ""]
    for i, (kind, size, _) in enumerate(shapes):
        lines.append(f'[sub_resource type="{kind}" id="shape{i}"]')
        if kind == "CylinderShape3D":
            lines.extend(f"{key} = {value}" for key, value in size.items())
        else:
            lines.append("size = " + vec(size))
        lines.append("")
    lines.extend([f'[node name="{name}" type="StaticBody3D"]', "",
                  '[node name="Model" parent="." instance=ExtResource("model")]', ""])
    for i, (_, _, center) in enumerate(shapes):
        lines.extend([f'[node name="Collision{i}" type="CollisionShape3D" parent="."]',
                      "position = " + vec(center), f'shape = SubResource("shape{i}")', ""])
    (OUTPUT / (name + ".tscn")).write_text("\n".join(lines), encoding="utf-8")


for category in ("Trees", "Rocks", "Props"):
    for path in sorted((MODELS / category).glob("*.glb")):
        if category != "Props" or path.stem in PROPS:
            make(path)
print("Collision scenes:", len(list(OUTPUT.glob("*.tscn"))))
