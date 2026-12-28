"""Build the snake asset library with Blender 5.3.

Run with blender --background --python-exit-code 1 --python generate_snake.py.
The body and tail start at the origin and run along Blender's negative Y axis.
The head faces positive Y. glTF's Y-up export maps this to Godot's -Z forward.
"""
from pathlib import Path
import math
import random
import bpy
import numpy as np
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[3]
SOURCE = ROOT / "Assets/Blender/Snake"
MODELS = ROOT / "Assets/Models/Snake"
TEXTURES = ROOT / "Assets/Textures/Snake"
PREVIEWS = ROOT / "Assets/Previews/Snake"
for folder in (SOURCE, MODELS, TEXTURES, PREVIEWS):
    folder.mkdir(parents=True, exist_ok=True)
TAU = math.tau


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def hash2(x, y, nx, ny, seed):
    x = np.mod(x, nx).astype(np.uint32)
    y = np.mod(y, ny).astype(np.uint32)
    h = x * np.uint32(374761393) + y * np.uint32(668265263) + np.uint32(seed)
    h = (h ^ (h >> np.uint32(13))) * np.uint32(1274126177)
    h = h ^ (h >> np.uint32(16))
    return (h & np.uint32(0x00ffffff)).astype(np.float32) / 16777215.0


def save_image(name, rgb, color_space):
    height, width = rgb.shape[:2]
    image = bpy.data.images.new(name, width=width, height=height, alpha=False)
    image.colorspace_settings.name = color_space
    rgba = np.ones((height, width, 4), dtype=np.float32)
    rgba[:, :, :3] = np.clip(rgb, 0, 1)
    image.pixels.foreach_set(rgba.ravel())
    image.filepath_raw = str(TEXTURES / (name + ".png"))
    image.file_format = "PNG"
    image.save()
    bpy.data.images.remove(image)
    image = bpy.data.images.load(str(TEXTURES / (name + ".png")), check_existing=False)
    image.colorspace_settings.name = color_space
    image.pack()
    return image


def surface_maps(prefix, width, height, cols, rows, belly=False, crisp=False):
    # Periodic, staggered cells form overlapping scales. Low-frequency bands
    # and per-cell variation keep the pigmentation from looking uniform.
    u = (np.arange(width, dtype=np.float32)[None, :] + .5) / width
    v = (np.arange(height, dtype=np.float32)[:, None] + .5) / height
    if belly:
        phase = np.mod(v * 12 + .19 * np.cos(TAU * u * 2), 1)
        edge = smooth(.02, .18, phase) * (1 - smooth(.83, .99, phase))
        fine = .5 + .5 * np.cos(TAU * (u * 19 + v * 3))
        relief = (.8 * edge + .06 * fine).astype(np.float32)
        rgb = np.stack(np.broadcast_arrays(
            .43 + .27 * edge + .025 * fine,
            .31 + .23 * edge + .018 * fine,
            .17 + .16 * edge + .012 * fine), axis=-1)
        rough = .49 - .08 * edge
    else:
        # Small periodic warps make rows flow organically while preserving seams.
        gx = u * cols + .11 * np.sin(TAU * (v * 3 + u * 2))
        gy = v * rows + .10 * np.sin(TAU * (u * 4 - v * 2))
        base_y = np.floor(gy).astype(np.int32)
        first = np.full((height, width), 1e6, dtype=np.float32)
        second = first.copy()
        cell = np.zeros_like(first)
        if crisp:
            cell_u, cell_v = np.zeros_like(first), np.zeros_like(first)
        for oy in (-1, 0, 1):
            cy = base_y + oy
            stagger = np.mod(cy, 2) * .5
            base_x = np.floor(gx - stagger).astype(np.int32)
            for ox in (-1, 0, 1):
                cx = base_x + ox
                rnd = hash2(cx, cy, cols, rows, 37)
                jitter = hash2(cx, cy, cols, rows, 719)
                dx = gx - (cx + .5 + stagger + (rnd - .5) * .22)
                dy = gy - (cy + .5 + (jitter - .5) * .20)
                dist = (dx * dx + dy * dy).astype(np.float32)
                closer = dist < first
                second = np.where(closer, first, np.minimum(second, dist))
                cell = np.where(closer, rnd, cell)
                if crisp:
                    cell_u = np.where(closer, (cx + .5 + stagger + (rnd - .5) * .22) / cols, cell_u)
                    cell_v = np.where(closer, (cy + .5 + (jitter - .5) * .20) / rows, cell_v)
                first = np.minimum(first, dist)
        gap = np.sqrt(second) - np.sqrt(first)
        bevel = smooth(.012, .21, gap)
        dome = 1 - smooth(.08, .80, np.sqrt(first))
        relief = (.72 * bevel + .25 * dome).astype(np.float32)
        pu, pv = (cell_u, cell_v) if crisp else (u, v)
        pattern = (np.sin(TAU * (pu * 3 + pv * 2) + 1.2 * np.sin(TAU * pv * 3))
                   + .62 * np.cos(TAU * (pu * 7 - pv * 3))
                   + .35 * np.sin(TAU * (pu * 11 + pv * 7)))
        gold = smooth(-.25, 1.0, pattern + (cell - .5) * .75)
        fleck = smooth(.78, .98, cell) * .16
        tone = np.clip(gold * .85 + fleck, 0, 1)
        shade = (.65 + .27 * bevel + .08 * dome) * (.86 + .20 * cell)
        rgb = np.stack(np.broadcast_arrays(
            (.105 + .52 * tone) * shade,
            (.073 + .33 * tone) * shade,
            (.045 + .14 * tone) * shade), axis=-1)
        rough = .48 - .12 * bevel + .035 * (cell - .5)
    # Tangent-space normals derived from the same relief as the color.
    dx = (np.roll(relief, -1, axis=1) - np.roll(relief, 1, axis=1)) * width / 180
    dy = (np.roll(relief, -1, axis=0) - np.roll(relief, 1, axis=0)) * height / 180
    normal = np.stack((-dx, -dy, np.ones_like(dx)), axis=-1)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    return (
        save_image(prefix + "_basecolor", rgb, "sRGB"),
        save_image(prefix + "_normal", normal * .5 + .5, "Non-Color"),
        save_image(prefix + "_roughness", np.repeat(rough[:, :, None], 3, axis=2), "Non-Color"),
        relief, rgb, rough, cell if crisp else None, cell_v if crisp else None,
    )


def transition_maps(dorsal, mid, head):
    # Head UV runs towards the snout; body UV runs towards the tail.
    height, width = head[3].shape
    u = (np.arange(width, dtype=np.float32)[None, :] + .5) / width
    t = (np.arange(height, dtype=np.float32)[:, None] + .5) / height
    bh, bw = dorsal[3].shape
    ix = np.floor(u * bw).astype(np.int32) % bw
    iy = np.floor(np.mod(-t * .925 / 1.2, 1) * bh).astype(np.int32) % bh
    # Introduce intermediate scales before the larger head shields.
    middle = (smooth(.02, .39, mid[7]) > (.10 + .80 * mid[6])).astype(np.float32)
    middle = np.where(t < .02, 0, np.where(t > .39, 1, middle))
    body_rgb = dorsal[4][iy, ix] * (1 - middle[:, :, None]) + mid[4] * middle[:, :, None]
    body_relief = dorsal[3][iy, ix] * (1 - middle) + mid[3] * middle
    body_rough = dorsal[5][iy, ix] * (1 - middle) + mid[5] * middle
    blend = (smooth(.28, .78, head[7]) > (.10 + .80 * head[6])).astype(np.float32)
    blend = np.where(t < .28, 0, np.where(t > .78, 1, blend))
    rgb = body_rgb * (1 - blend[:, :, None]) + head[4] * blend[:, :, None]
    relief = body_relief * (1 - blend) + head[3] * blend
    rough = body_rough * (1 - blend) + head[5] * blend
    dx = (np.roll(relief, -1, axis=1) - np.roll(relief, 1, axis=1)) * width / 180
    dy = (np.roll(relief, -1, axis=0) - np.roll(relief, 1, axis=0)) * height / 180
    normal = np.stack((-dx, -dy, np.ones_like(dx)), axis=-1)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    return (save_image("snake_neck_transition_basecolor", rgb, "sRGB"),
            save_image("snake_neck_transition_normal", normal * .5 + .5, "Non-Color"),
            save_image("snake_neck_transition_roughness", np.repeat(rough[:, :, None], 3, axis=2), "Non-Color"), relief, rgb, rough)


def head_ventral_maps(belly):
    height, width = belly[3].shape
    t = (np.arange(height, dtype=np.float32)[:, None] + .5) / height
    iy = np.floor(np.mod(-t[:, 0] * .925 / 1.2, 1) * height).astype(np.int32) % height
    relief = belly[3][iy, :]
    rgb = belly[4][iy, :, :]
    rough = belly[5][iy, :]
    dx = (np.roll(relief, -1, axis=1) - np.roll(relief, 1, axis=1)) * width / 180
    dy = (np.roll(relief, -1, axis=0) - np.roll(relief, 1, axis=0)) * height / 180
    normal = np.stack((-dx, -dy, np.ones_like(dx)), axis=-1)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    return (save_image("snake_head_ventral_basecolor", rgb, "sRGB"),
            save_image("snake_head_ventral_normal", normal * .5 + .5, "Non-Color"),
            save_image("snake_head_ventral_roughness", np.repeat(rough[:, :, None], 3, axis=2), "Non-Color"))


def snout_maps(transition, nose):
    # Sample a frontal projection on the curved snout into the head UV map.
    # The projection stays finite at the tip of the cylindrical UV layout.
    height, width = transition[3].shape
    u = (np.arange(width, dtype=np.float32)[None, :] + .5) / width
    t = (np.arange(height, dtype=np.float32)[:, None] + .5) / height
    y = t * .925
    ys = [p[0] for p in PROFILE]
    w = np.interp(y, ys, [p[1] for p in PROFILE])
    h = np.interp(y, ys, [p[2] for p in PROFILE])
    zc = np.interp(y, ys, [p[3] for p in PROFILE])
    sine = np.sin(TAU * u)
    x = w * np.cos(TAU * u) * (1 - .035 * np.maximum(-sine, 0))
    z = zc + h * np.where(sine >= 0, sine, -np.maximum(-sine, 0) ** .78)
    nh, nw = nose[3].shape
    ix = np.floor((.5 + x / .64) * nw).astype(np.int32) % nw
    iy = np.floor((.5 + (z + .018) / .42) * nh).astype(np.int32) % nh
    blend = smooth(-.05, .05, smooth(.69, .88, y) - (.22 + .56 * transition[3]))
    blend = np.where(y < .69, 0, np.where(y > .88, 1, blend))
    rgb = transition[4] * (1 - blend[:, :, None]) + nose[4][iy, ix] * blend[:, :, None]
    relief = transition[3] * (1 - blend) + nose[3][iy, ix] * blend
    rough = transition[5] * (1 - blend) + nose[5][iy, ix] * blend
    for center in (.55, math.pi - .55):
        angle = np.arctan2(np.sin(TAU * u - center), np.cos(TAU * u - center))
        d = np.sqrt(((y - .775) / .023) ** 2 + (angle / .105) ** 2)
        recess = 1 - smooth(.70, 1.02, d)
        rgb = rgb * (1 - recess[:, :, None]) + np.array([.045, .022, .012]) * recess[:, :, None]
        relief = relief - .35 * recess
        rough = rough * (1 - recess) + .65 * recess
    dx = (np.roll(relief, -1, axis=1) - np.roll(relief, 1, axis=1)) * width / 180
    dy = (np.roll(relief, -1, axis=0) - np.roll(relief, 1, axis=0)) * height / 180
    normal = np.stack((-dx, -dy, np.ones_like(dx)), axis=-1)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    return (save_image("snake_head_surface_basecolor", rgb, "sRGB"),
            save_image("snake_head_surface_normal", normal * .5 + .5, "Non-Color"),
            save_image("snake_head_surface_roughness", np.repeat(rough[:, :, None], 3, axis=2), "Non-Color"), relief)


def iris_material():
    size = 512
    x, y = np.meshgrid((np.arange(size, dtype=np.float32) + .5) / size * 2 - 1,
                       (np.arange(size, dtype=np.float32) + .5) / size * 2 - 1)
    r = np.sqrt(x*x + y*y)
    a = np.arctan2(y, x)
    streak = .5 + .25 * np.sin(a * 73 + r * 13) + .25 * np.sin(a * 121 - r * 21)
    rim = 1 - smooth(.72, .98, r)
    ring = smooth(.16, .43, r) * rim
    rgb = np.stack((.035 + .17 * ring + .055 * streak * rim,
                    .021 + .115 * ring + .038 * streak * rim,
                    .010 + .045 * ring + .016 * streak * rim), axis=-1)
    pupil = 1 - smooth(.88, 1.05, np.sqrt((x / .16) ** 2 + (y / .72) ** 2))
    rgb = rgb * (1 - pupil[:, :, None]) + np.array([.009, .006, .003]) * pupil[:, :, None]
    image = save_image("snake_iris_basecolor", rgb, "sRGB")
    mat = bpy.data.materials.new("Iris | radial amber fibres")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = .29
    bsdf.inputs["IOR"].default_value = 1.38
    tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = image
    mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


def textured_material(name, maps, normal_strength):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = 0
    color = nodes.new("ShaderNodeTexImage")
    color.image = maps[0]
    color.location = (-600, 260)
    rough = nodes.new("ShaderNodeTexImage")
    rough.image = maps[2]
    rough.location = (-600, 0)
    normal = nodes.new("ShaderNodeTexImage")
    normal.image = maps[1]
    normal.location = (-600, -260)
    normal_map = nodes.new("ShaderNodeNormalMap")
    normal_map.inputs["Strength"].default_value = normal_strength
    normal_map.location = (-280, -180)
    links.new(color.outputs["Color"], bsdf.inputs["Base Color"])
    links.new(rough.outputs["Color"], bsdf.inputs["Roughness"])
    links.new(normal.outputs["Color"], normal_map.inputs["Color"])
    links.new(normal_map.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def plain_material(name, color, roughness):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def collection(name):
    c = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(c)
    return c


def link_object(name, mesh, coll):
    obj = bpy.data.objects.new(name, mesh)
    coll.objects.link(obj)
    return obj


def section(theta, width, height):
    c, s = math.cos(theta), math.sin(theta)
    x = width * c * (1 - .035 * max(-s, 0))
    z = height * (s if s >= 0 else -((-s) ** .78))
    return x, z


def loft(name, rings, sides, point_fn, uv_fn, materials, coll, reverse=False, cap_end=False):
    vertices = []
    for i in range(rings + 1):
        t = i / rings
        for j in range(sides):
            vertices.append(point_fn(t, TAU * j / sides))
    faces, uv_faces, slots = [], [], []
    for i in range(rings):
        for j in range(sides):
            j2 = (j + 1) % sides
            face = [i * sides + j, i * sides + j2,
                    (i + 1) * sides + j2, (i + 1) * sides + j]
            coords = [uv_fn(i / rings, j / sides), uv_fn(i / rings, (j + 1) / sides),
                      uv_fn((i + 1) / rings, (j + 1) / sides), uv_fn((i + 1) / rings, j / sides)]
            if reverse:
                face.reverse()
                coords.reverse()
            faces.append(face)
            uv_faces.append(coords)
            slots.append(1 if len(materials) > 1 and .59 <= (j + .5) / sides <= .91 else 0)
    if cap_end:
        face = [rings * sides + j for j in range(sides)]
        coords = [(.5 + .01 * math.cos(TAU * j / sides),
                   .5 + .01 * math.sin(TAU * j / sides)) for j in range(sides)]
        if reverse:
            face.reverse()
            coords.reverse()
        faces.append(face)
        uv_faces.append(coords)
        slots.append(0)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    for mat in materials:
        mesh.materials.append(mat)
    uv = mesh.uv_layers.new(name="UVMap")
    for poly, coords, slot in zip(mesh.polygons, uv_faces, slots):
        poly.use_smooth = True
        poly.material_index = slot
        for loop, coord in zip(poly.loop_indices, coords):
            uv.data[loop].uv = coord
    return link_object(name, mesh, coll)


PROFILE = [
    (0.00, .290, .225, .000), (.13, .290, .225, .000),
    (.26, .332, .235, .018), (.40, .395, .247, .028),
    (.55, .405, .240, .032), (.70, .345, .205, .018),
    (.81, .260, .164, .000), (.885, .142, .104, -.012),
    (.918, .050, .048, -.018), (.925, .002, .004, -.018)]


def profile(y):
    k = next((i for i in range(len(PROFILE) - 1) if y <= PROFILE[i + 1][0]), len(PROFILE) - 2)
    p0, p1 = PROFILE[max(0, k - 1)], PROFILE[k]
    p2, p3 = PROFILE[k + 1], PROFILE[min(len(PROFILE) - 1, k + 2)]
    t = max(0, min(1, (y - p1[0]) / (p2[0] - p1[0])))
    values = []
    for col in (1, 2, 3):
        a, b, c, d = p0[col], p1[col], p2[col], p3[col]
        values.append(.5 * ((2*b) + (-a+c)*t + (2*a-5*b+4*c-d)*t*t + (-a+3*b-3*c+d)*t*t*t))
    return values


def head_surface(y, theta, sockets=True):
    w, h, z = profile(y)
    x, dz = section(theta, max(.001, w), max(.001, h))
    # A shallow lateral indentation defines the jaw line.
    groove = math.exp(-((dz / max(h, .01) + .28) / .12) ** 2)
    strength = max(0, min(1, (y - .24) / .18))
    x *= 1 - .035 * groove * strength
    z += dz
    if sockets:
        for center in (.34, math.pi - .34):
            angle = math.atan2(math.sin(theta - center), math.cos(theta - center))
            d2 = ((y - .52) / .103) ** 2 + (angle / .31) ** 2
            dent = .032 * (1 - float(smooth(.20, 1.12, d2)))
            brow = .006 * math.exp(-((math.sqrt(d2) - 1.12) / .19) ** 2)
            x += (brow - dent) * math.cos(theta)
            z += (brow - dent) * math.sin(theta)
        for center in (.55, math.pi - .55):
            angle = math.atan2(math.sin(theta - center), math.cos(theta - center))
            d2 = ((y - .775) / .032) ** 2 + (angle / .15) ** 2
            dent = .014 * math.exp(-d2 * 1.6)
            x -= dent * math.cos(theta)
            z -= dent * math.sin(theta)
    return (x, y, z)


def unwrap_head(head, sides):
    # Cut along the underside, then unwrap the entire organic surface as one island.
    for edge in head.data.edges:
        a, b = edge.vertices
        if a % sides == int(sides * .75) and b % sides == int(sides * .75):
            edge.use_seam = True
    bpy.ops.object.select_all(action="DESELECT")
    head.select_set(True)
    bpy.context.view_layer.objects.active = head
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.unwrap(method="ANGLE_BASED", margin=.02)
    bpy.ops.object.mode_set(mode="OBJECT")


def make_tongue(coll, mat):
    def stem(t, theta):
        radius = .020 * (1 - .25 * t)
        return (radius * math.cos(theta), .87 + .23 * t,
                -.058 - .035 * t * t + .008 * math.sin(theta))
    parts = [loft("Tongue_Stem", 24, 12, stem, lambda t, u: (u, t),
                  [mat], coll, reverse=True, cap_end=True)]
    for side in (-1, 1):
        def fork(t, theta, side=side):
            radius = .013 * max(.02, (1 - t) ** .8)
            return (side * (.065 * t * t + .018 * t) + radius * math.cos(theta),
                    1.085 + .19 * t, -.09 - .052 * t + radius * .55 * math.sin(theta))
        parts.append(loft("Tongue_Fork_" + str(side), 20, 12, fork, lambda t, u: (u, t),
                          [mat], coll, reverse=True, cap_end=True))
    return parts


def make_head_shields(coll, head_material):
    # Individually shaped, shallow shields follow the head's curved surface.
    rng = random.Random(53)
    mats = [head_material]
    vertices, texcoords, faces, slots = [], [], [], []
    outline = [(0, -.63), (.49, -.32), (.49, .32), (0, .63), (-.49, .32), (-.49, -.32)]

    def surface(theta, y, offset):
        p = Vector(head_surface(y, theta))
        dy = Vector(head_surface(min(.924, y + .0001), theta)) - Vector(head_surface(max(0, y - .0001), theta))
        dt = Vector(head_surface(y, theta + .0001)) - Vector(head_surface(y, theta - .0001))
        n = dy.cross(dt).normalized()
        return p + n * offset, n

    row_sizes = [(8, .045), (7, .065), (6, .090), (5, .115), (5, .135)]
    row_start = .25
    for row, (cols, row_height) in enumerate(row_sizes):
        for col in range(cols):
            u = (col + .5 + (row % 2) * .35) / cols
            theta = .22 + u * (math.pi - .44)
            y = row_start + row_height * .5
            if .34 < y < .70 and (theta < .90 or theta > math.pi - .90):
                continue
            start = len(vertices)
            coords = [(x * rng.uniform(.94, 1.01), z * rng.uniform(.94, 1.01)) for x, z in outline]
            relief = min(1, (y - .20) / .35)
            for scale, lift in ((1.0, .0005), (.75, .006 * relief)):
                for x, z in coords:
                    th = theta + x * scale * (math.pi - .44) / cols
                    yy = y + z * scale * row_height
                    p, _ = surface(th, yy, lift)
                    vertices.append(tuple(p))
                    texcoords.append(((th / TAU) % 1, yy / .925))
            p, normal = surface(theta, y, .010 * relief)
            vertices.append(tuple(p))
            texcoords.append((theta / TAU, y / .925))
            material = rng.randrange(len(mats))
            for j in range(6):
                j2 = (j + 1) % 6
                for face in ([start + j, start + j2, start + 6 + j2, start + 6 + j],
                             [start + 6 + j, start + 6 + j2, start + 12]):
                    a, b, c = (Vector(vertices[k]) for k in face[:3])
                    if (b - a).cross(c - a).dot(normal) < 0:
                        face.reverse()
                    faces.append(face)
                    slots.append(material)
        row_start += row_height
    mesh = bpy.data.meshes.new("Head shield relief")
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    for mat in mats:
        mesh.materials.append(mat)
    uv = mesh.uv_layers.new(name="UVMap")
    for poly, slot in zip(mesh.polygons, slots):
        poly.use_smooth = True
        poly.material_index = slot
        for loop in poly.loop_indices:
            uv.data[loop].uv = texcoords[mesh.loops[loop].vertex_index]
    return link_object("Head_Shields", mesh, coll)


def surface_normal(y, theta):
    dy = Vector(head_surface(y + .0001, theta, False)) - Vector(head_surface(y - .0001, theta, False))
    dt = Vector(head_surface(y, theta + .0001, False)) - Vector(head_surface(y, theta - .0001, False))
    return dy.cross(dt).normalized()


def eye_rim(coll, theta, skin, edge):
    vertices, coords, faces, slots = [], [], [], []
    rings = [(1.10, -.001), (1.00, .003), (.92, .001), (.78, -.015)]
    sides = 64
    for radius, lift in rings:
        for j in range(sides):
            a = TAU * j / sides
            y = .52 + math.cos(a) * .132 * radius
            th = theta + math.sin(a) * .42 * radius
            p = Vector(head_surface(y, th, False)) + surface_normal(y, th) * lift
            vertices.append(tuple(p))
            coords.append((th / TAU, y / .925))
    for i in range(len(rings) - 1):
        for j in range(sides):
            k = (j + 1) % sides
            face = [i*sides+j, i*sides+k, (i+1)*sides+k, (i+1)*sides+j]
            a, b, c = (Vector(vertices[k]) for k in face[:3])
            if (b-a).cross(c-a).dot(surface_normal(.52, theta)) < 0:
                face.reverse()
            faces.append(face)
            slots.append(1 if i == 2 else 0)
    mesh = bpy.data.meshes.new("Integrated eyelid rim")
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    mesh.materials.append(skin)
    mesh.materials.append(edge)
    uv = mesh.uv_layers.new(name="UVMap")
    for poly, slot in zip(mesh.polygons, slots):
        poly.use_smooth = True
        poly.material_index = slot
        for loop in poly.loop_indices:
            uv.data[loop].uv = coords[mesh.loops[loop].vertex_index]
    return link_object("Eyelid_Rim_" + str(round(theta, 2)), mesh, coll)


def eye_globe(coll, theta, iris):
    normal = surface_normal(.52, theta)
    base = Vector(head_surface(.52, theta, False))
    scale = (.088, .055, .040)
    globe = ellipsoid("Eye_Globe_" + str(round(theta, 2)), base - normal * .033,
                      scale, iris, coll, normal)
    uv = globe.data.uv_layers.active.data
    for loop in globe.data.loops:
        p = globe.data.vertices[loop.vertex_index].co
        uv[loop.index].uv = (.5 + p.x / (2 * scale[0]), .5 + p.y / (2 * scale[1]))
    return globe


def nostril_patch(coll, theta, material):
    vertices, faces = [], []
    sides = 40
    for radius in (1.0, .72, .35, .001):
        for j in range(sides):
            a = TAU * j / sides
            y = .775 + .023 * radius * math.cos(a)
            th = theta + .105 * radius * math.sin(a)
            p = Vector(head_surface(y, th)) + surface_normal(y, th) * .0008
            vertices.append(tuple(p))
    for i in range(3):
        for j in range(sides):
            k = (j + 1) % sides
            face = [i*sides+j, i*sides+k, (i+1)*sides+k, (i+1)*sides+j]
            a, b, c = (Vector(vertices[v]) for v in face[:3])
            if (b-a).cross(c-a).dot(surface_normal(.775, theta)) < 0:
                face.reverse()
            faces.append(face)
    mesh = bpy.data.meshes.new("Nostril recess")
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    mesh.materials.append(material)
    for poly in mesh.polygons:
        poly.use_smooth = True
    return link_object("Nostril_Recess_" + str(round(theta, 2)), mesh, coll)


def make_rostral_shield(coll, point_fn, material):
    # A front-facing UV patch covers the cylindrical pole at the snout.
    vertices, uvs, faces = [], [], []
    rings, sides = 32, 56
    for i in range(rings + 1):
        y = .795 + (.9245 - .795) * i / rings
        for j in range(sides + 1):
            theta = -.24 + (math.pi + .48) * j / sides
            t = y / .925
            p = Vector(point_fn(t, theta))
            dy = Vector(point_fn(min(.9999, t + .0001), theta)) - Vector(point_fn(t - .0001, theta))
            dt = Vector(point_fn(t, theta + .0001)) - Vector(point_fn(t, theta - .0001))
            normal = dy.cross(dt).normalized()
            p += normal * .0018
            vertices.append(tuple(p))
            uvs.append((.5 + p.x * 1.15, .5 + p.z * 2.0))
    for i in range(rings):
        for j in range(sides):
            a = i * (sides + 1) + j
            faces.append([a, a + sides + 1, a + sides + 2, a + 1])
    mesh = bpy.data.meshes.new("Rostral shield surface")
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    mesh.materials.append(material)
    uv = mesh.uv_layers.new(name="UVMap")
    for poly in mesh.polygons:
        poly.use_smooth = True
        for loop in poly.loop_indices:
            uv.data[loop].uv = uvs[mesh.loops[loop].vertex_index]
    return link_object("Rostral_Shield", mesh, coll)


def ellipsoid(name, location, scale, mat, coll, normal=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=20, location=location)
    obj = bpy.context.object
    obj.name = name
    for old in list(obj.users_collection):
        old.objects.unlink(obj)
    coll.objects.link(obj)
    obj.scale = scale
    if normal is not None:
        obj.rotation_mode = "QUATERNION"
        obj.rotation_quaternion = Vector(normal).normalized().to_track_quat("Z", "Y")
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(mat)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj


def tube(name, points, radius, mat, coll):
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = 12
    curve.bevel_depth = radius
    curve.bevel_resolution = 3
    spline = curve.splines.new("POLY")
    spline.points.add(len(points) - 1)
    for p, co in zip(spline.points, points):
        p.co = (*co, 1)
    obj = link_object(name, curve, coll)
    obj.data.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.convert(target="MESH")
    return bpy.context.object


def export_selected(path, objects, offset=(0, 0, 0)):
    bpy.ops.object.select_all(action="DESELECT")
    old = [obj.location.copy() for obj in objects]
    for obj in objects:
        obj.location += Vector(offset)
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.export_scene.gltf(
        filepath=str(path), export_format="GLB", use_selection=True,
        export_yup=True, export_texcoords=True, export_normals=True,
        export_tangents=True, export_materials="EXPORT", export_apply=True)
    for obj, pos in zip(objects, old):
        obj.location = pos


def camera_at(camera, location, target, lens):
    camera.location = location
    camera.rotation_euler = (Vector(target) - camera.location).to_track_quat("-Z", "Y").to_euler()
    camera.data.lens = lens


def studio_light(coll, name, location, target, energy, size, color):
    data = bpy.data.lights.new(name, "AREA")
    data.energy, data.shape, data.size, data.color = energy, "DISK", size, color
    obj = link_object(name, data, coll)
    obj.location = location
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    dorsal = surface_maps("snake_dorsal", 2048, 1024, 48, 20)
    head_maps = surface_maps("snake_head", 1024, 1024, 18, 12, crisp=True)
    mid_maps = surface_maps("snake_neck_mid", 1024, 1024, 30, 16, crisp=True)
    transition = transition_maps(dorsal, mid_maps, head_maps)
    nose_maps = surface_maps("snake_rostral", 1024, 1024, 5, 4, crisp=True)
    head_surface_maps = snout_maps(transition, nose_maps)
    belly_maps = surface_maps("snake_ventral", 1024, 1024, 1, 12, belly=True)
    skin = textured_material("Dorsal | umber and gold", dorsal, .27)
    head_skin = textured_material("Head | graduated scales", head_surface_maps, .20)
    belly = textured_material("Ventral | warm scutes", belly_maps, .45)
    head_belly = textured_material("Ventral | head transition", head_ventral_maps(belly_maps), .45)
    mouth = plain_material("Mouth and nostril recess", (.022, .009, .006), .74)
    iris = iris_material()
    tongue_mat = plain_material("Tongue | muted rose", (.30, .045, .055), .38)
    head_coll = collection("01 Head")
    templates = collection("02 Deformation templates")
    preview = collection("03 Curved preview body")
    studio = collection("04 Studio")

    def head_point(t, theta):
        x, y, z = head_surface(t * .925, theta)
        w, h, cz = profile(t * .925)
        u = (theta / TAU) % 1
        ix = int(u * (transition[3].shape[1] - 1))
        iy = int(t * (transition[3].shape[0] - 1))
        relief = float(head_surface_maps[3][iy, ix]) - .5
        fade = min(1, t * 18, (1 - t) * 20)
        x += math.cos(theta) * relief * .003 * fade
        z += math.sin(theta) * relief * .003 * fade
        return (x, y, z)

    head = loft("Snake_Head", 80, 128, head_point, lambda t, u: (u, t),
                [head_skin, head_belly], head_coll, reverse=True, cap_end=True)
    head_parts = [head]
    for side in (-1, 1):
        theta = .34 if side == 1 else math.pi - .34
        head_parts.append(eye_globe(head_coll, theta, iris))
        nt = .55 if side == 1 else math.pi - .55
        angle = -.28 if side == 1 else math.pi + .28
        line = []
        for i in range(44):
            y = .31 + (.90 - .31) * i / 43
            x, _, z = head_surface(y, angle)
            line.append((x + side * .002, y, z))
        head_parts.append(tube("Jaw_seam_" + str(side), line, .0045, mouth, head_coll))
    head_parts.extend(make_tongue(head_coll, tongue_mat))

    def body_point(t, theta):
        x, z = section(theta, .29, .225)
        return (x, -1.2 * t, z)

    body = loft("Snake_Body_Section", 48, 64, body_point, lambda t, u: (u, t),
                [skin, belly], templates)

    def tail_point(t, theta):
        f = (1 - t) ** 1.05 * (1 + 1.05 * t)
        x, z = section(theta, .29 * max(.001, f), .225 * max(.001, f))
        return (x + .07 * math.sin(math.pi * t) ** 2, -1.6 * t, z - .025 * t * t)

    tail = loft("Snake_Tail", 64, 64, tail_point, lambda t, u: (u, t * 1.6 / 1.2),
                [skin, belly], templates, cap_end=True)
    tail.location.y = -1.2
    export_selected(MODELS / "snake_head.glb", head_parts)
    export_selected(MODELS / "snake_body_section.glb", [body])
    export_selected(MODELS / "snake_tail.glb", [tail], (0, 1.2, 0))

    # A separate curved surface shows the intended appearance without changing
    # the reusable straight section or implementing game movement.
    def curved_point(t, theta):
        s = t * 5.2
        x0 = .85 * (1 - math.cos(s * 1.05))
        z0 = .045 * (1 - math.cos(s * 1.7))
        tangent = Vector((.85 * 1.05 * math.sin(s * 1.05), -1,
                          .045 * 1.7 * math.sin(s * 1.7))).normalized()
        right = Vector((1, .85 * 1.05 * math.sin(s * 1.05), 0)).normalized()
        up = tangent.cross(right).normalized()
        f = 1 if s <= 3.6 else (1 - (s - 3.6) / 1.6) ** 1.05 * (1 + 1.05 * (s - 3.6) / 1.6)
        x, z = section(theta, .29 * max(.001, f), .225 * max(.001, f))
        pos = Vector((x0, -s, z0)) + right * x + up * z
        return tuple(pos)

    loft("Preview_curved_body_and_tail", 208, 64, curved_point,
         lambda t, u: (u, t * 5.2 / 1.2), [skin, belly], preview, cap_end=True)
    templates.hide_render = True
    templates.hide_viewport = True
    camera_data = bpy.data.cameras.new("Studio camera")
    camera = link_object("Studio camera", camera_data, studio)
    bpy.context.scene.camera = camera
    studio_light(studio, "Key softbox", (1, 1, 4), (0, -.5, 0), 650, 3.0, (1, .83, .63))
    studio_light(studio, "Cool fill", (-3, .5, 2), (0, -.5, 0), 420, 2.8, (.65, .78, 1))
    studio_light(studio, "Rim", (1, -4, 2.5), (0, -2, 0), 800, 2.2, (1, .78, .49))
    studio_light(studio, "Ventral fill", (0, -1, -3), (0, -1, 0), 240, 3.0, (1, .90, .75))
    scene = bpy.context.scene
    scene.world = bpy.data.worlds.new("Studio world")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs["Color"].default_value = (.045, .055, .07, 1)
    scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = .55
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 24
    scene.cycles.use_denoising = True
    scene.render.resolution_x, scene.render.resolution_y = 1200, 850
    scene.render.resolution_percentage = 100
    scene.view_settings.view_transform = "AgX"
    camera_at(camera, (2.0, 2.4, 1.45), (0, .40, 0), 53)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE / "snake_character.blend"))
    for name, loc, target, lens in [
        ("snake_head_three_quarter", (2, 2.4, 1.45), (0, .40, 0), 53),
        ("snake_head_side", (2.7, .35, .75), (0, .30, 0), 58),
        ("snake_neck_top", (0, .30, 3.0), (0, .30, 0), 44),
        ("snake_full_dorsal", (5.6, -1.4, 6.1), (.7, -2.1, 0), 43),
        ("snake_ventral", (5, 1, -7), (.7, -2.1, 0), 43)]:
        camera_at(camera, loc, target, lens)
        scene.render.filepath = str(PREVIEWS / (name + ".png"))
        bpy.ops.render.render(write_still=True)
    print("SNAKE_ASSET_BUILD_OK", flush=True)


if __name__ == "__main__":
    main()
