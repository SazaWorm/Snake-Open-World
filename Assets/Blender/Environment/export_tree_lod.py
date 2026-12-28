"""Create optional lower-detail trees from the saved Blender source."""
from pathlib import Path
import sys
import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
import generate_environment as env

bpy.ops.wm.open_mainfile(filepath=str(env.SOURCE / "forest_trees.blend"))
output = env.ROOT / "Assets/Models/EnvironmentLOD/Trees"
output.mkdir(parents=True, exist_ok=True)
for name in ("oak_01", "oak_02", "pine_01", "birch_01", "willow_01"):
    obj = bpy.data.objects[name]
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    modifier = obj.modifiers.new("Distant detail", "DECIMATE")
    modifier.ratio = .24
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    obj.data.validate(verbose=False, clean_customdata=False)
    obj.data.update()
    position = obj.location.copy()
    obj.location = (0, 0, 0)
    env.export_model(obj, output / (name + "_lod1.glb"))
    obj.location = position

scene = bpy.context.scene
scene.render.filepath = str(env.PREVIEWS / "Trees_LOD.png")
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(env.SOURCE / "forest_trees_lod.blend"))
bpy.ops.render.render(write_still=True)
print("TREE_LOD_OK")
