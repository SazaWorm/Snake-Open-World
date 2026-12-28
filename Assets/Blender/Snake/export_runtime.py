"""Export lighter deformation templates from the authored Blender surface."""
import math
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
import generate_snake as snake

bpy.ops.wm.open_mainfile(filepath=str(snake.SOURCE / "snake_character.blend"))
materials = list(bpy.data.objects["Snake_Body_Section"].data.materials)
collection = snake.collection("Runtime export")


def body(t, theta):
    x, z = snake.section(theta, .29, .225)
    return (x, -1.2 * t, z)


def tail(t, theta):
    factor = max(.001, (1 - t) ** 1.05 * (1 + 1.05 * t))
    x, z = snake.section(theta, .29 * factor, .225 * factor)
    return (x + .07 * math.sin(math.pi * t) ** 2, -1.6 * t, z - .025 * t * t)


body_obj = snake.loft("Snake_Body_Section", 8, 32, body, lambda t, u: (u, t), materials, collection)
tail_obj = snake.loft("Snake_Tail", 24, 32, tail, lambda t, u: (u, t * 1.6 / 1.2), materials, collection, cap_end=True)
snake.export_selected(snake.MODELS / "snake_body_runtime.glb", [body_obj])
snake.export_selected(snake.MODELS / "snake_tail_runtime.glb", [tail_obj])
print("RUNTIME_TEMPLATES_OK")
