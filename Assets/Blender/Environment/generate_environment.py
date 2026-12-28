"""Build independent, vertex-coloured environment assets for Snake Open World.

Run with Blender 5.3 in background. All dimensions are in metres.
"""
from pathlib import Path
import math
import random
import bpy
import numpy as np
from mathutils import Vector, noise

ROOT = Path(__file__).resolve().parents[3]
SOURCE = ROOT / "Assets/Blender/Environment"
MODELS = ROOT / "Assets/Models/Environment"
PREVIEWS = ROOT / "Assets/Previews/Environment"
TEXTURES = ROOT / "Assets/Textures/Environment"
for directory in (SOURCE, MODELS, PREVIEWS, TEXTURES):
    directory.mkdir(parents=True, exist_ok=True)
TAU = math.tau


def linear(v):
    return v / 12.92 if v < .04045 else ((v + .055) / 1.055) ** 2.4


def colour(hex_value):
    h = hex_value.lstrip("#")
    return tuple(linear(int(h[i:i+2], 16) / 255) for i in (0, 2, 4))


def mix(a, b, t):
    t = max(0, min(1, t))
    return tuple(x * (1-t) + y*t for x, y in zip(a, b))


def tint(a, k):
    return tuple(max(0, min(1, x*k)) for x in a)


def unit(v):
    v = Vector(v)
    return v.normalized() if v.length > 1e-8 else Vector((0, 0, 1))


def bezier(a, b, c, d, count):
    a, b, c, d = map(Vector, (a, b, c, d))
    return [a*(1-t)**3 + b*3*(1-t)**2*t + c*3*(1-t)*t*t + d*t**3
            for t in (i/(count-1) for i in range(count))]


class Builder:
    def __init__(self):
        self.v, self.f, self.c = [], [], []
        self.flat_faces = set()

    def vertex(self, p, c):
        self.v.append(tuple(p))
        self.c.append((*c, 1))
        return len(self.v)-1

    def face(self, *indices):
        self.f.append(indices)

    def flat(self, *indices):
        self.flat_faces.add(len(self.f))
        self.f.append(indices)

    def tube(self, path, r0, r1, dark, light, sides=7, ridges=.12, taper=1):
        start = len(self.v)
        previous_right = None
        for i, p in enumerate(path):
            t = i / (len(path)-1)
            tangent = unit(path[min(i+1, len(path)-1)] - path[max(i-1, 0)])
            if previous_right is None:
                right = unit(tangent.cross(Vector((0, 1, .13))))
            else:
                right = unit(previous_right - tangent * previous_right.dot(tangent))
            up = unit(tangent.cross(right))
            previous_right = right
            radius = r1 + (r0-r1)*(1-t)**taper
            for j in range(sides):
                a = TAU*j/sides
                groove = .5 + .5*math.cos(a*3 + t*1.3)
                r = radius * (1 + ridges*(groove-.5))
                self.vertex(p + r*(right*math.cos(a)+up*math.sin(a)),
                            mix(dark, light, .2 + .55*groove + .12*t))
            if i:
                for j in range(sides):
                    a = start+(i-1)*sides+j
                    b = start+(i-1)*sides+(j+1)%sides
                    c = start+i*sides+(j+1)%sides
                    d = start+i*sides+j
                    self.face(a, b, c, d)
        self.face(*reversed(range(start, start+sides)))
        end = start+(len(path)-1)*sides
        self.face(*range(end, end+sides))

    def leaf(self, base, direction, length, width, base_col, tip_col, normal=(0, 0, 1), shape="oval"):
        base, direction, normal = Vector(base), unit(direction), unit(normal)
        side = unit(direction.cross(normal))
        normal = unit(side.cross(direction))
        first = self.vertex(base, base_col)
        rows = []
        profile = {"oak": ((.17, .43), (.32, .92), (.46, .57), (.62, 1), (.79, .53)),
                   "birch": ((.19, .83), (.36, 1), (.57, .77), (.78, .43))}
        for t, w in profile.get(shape, ((.25, .72), (.53, 1.0), (.78, .62))):
            center = base + direction*length*t + normal*length*.11*math.sin(math.pi*t)
            col = mix(base_col, tip_col, t)
            rows.append([self.vertex(center-side*width*w, tint(col, .82)),
                         self.vertex(center+normal*width*.12, tint(col, 1.13)),
                         self.vertex(center+side*width*w, col)])
        last = self.vertex(base+direction*length, tip_col)
        self.face(first, rows[0][0], rows[0][1])
        self.face(first, rows[0][1], rows[0][2])
        for a, b in zip(rows, rows[1:]):
            self.face(a[0], b[0], b[1], a[1])
            self.face(a[1], b[1], b[2], a[2])
        self.face(rows[-1][0], last, rows[-1][1])
        self.face(rows[-1][1], last, rows[-1][2])

    def blade(self, base, tip, width, low, high, bend=(0, 0, 0)):
        base, tip, bend = Vector(base), Vector(tip), Vector(bend)
        side = unit((tip-base).cross(Vector((0.31, .87, .19))))
        a = self.vertex(base-side*width, low)
        b = self.vertex(base+side*width, low)
        mid = base.lerp(tip, .55)+bend
        c = self.vertex(mid-side*width*.58, mix(low, high, .6))
        d = self.vertex(mid+side*width*.58, mix(low, high, .6))
        e = self.vertex(tip, high)
        self.face(a, b, d, c)
        self.face(c, d, e)

    def object(self, name, material):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.v, [], self.f)
        mesh.update()
        attr = mesh.color_attributes.new(name="Col", type="FLOAT_COLOR", domain="POINT")
        attr.data.foreach_set("color", [n for c in self.c for n in c])
        for poly in mesh.polygons:
            poly.use_smooth = poly.index not in self.flat_faces
        # Box projection supplies a consistent metre-scale UV for surface grain.
        uv = mesh.uv_layers.new(name="UVMap")
        for poly in mesh.polygons:
            axis = max(range(3), key=lambda i: abs(poly.normal[i]))
            axes = ((1, 2), (0, 2), (0, 1))[axis]
            for loop in poly.loop_indices:
                p = mesh.vertices[mesh.loops[loop].vertex_index].co
                uv.data[loop].uv = (p[axes[0]]*.8, p[axes[1]]*.8)
        mesh.materials.append(material)
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        return obj


BARK = colour("58402c")
BARK_L = colour("91704d")
OAK_D, OAK_L = colour("294725"), colour("779943")
PINE_D, PINE_L = colour("193b32"), colour("487650")
BIRCH_D, BIRCH_L = colour("4b473c"), colour("d8ccb0")
WILLOW_D, WILLOW_L = colour("3a5128"), colour("9aab56")


def material():
    mat = bpy.data.materials.new("Forest | vertex colours")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = .78
    col = mat.node_tree.nodes.new("ShaderNodeVertexColor")
    col.layer_name = "Col"
    mat.node_tree.links.new(col.outputs["Color"], bsdf.inputs["Base Color"])
    image = bpy.data.images.load(str(TEXTURES / "forest_micro_normal.png"), check_existing=True)
    image.colorspace_settings.name = "Non-Color"
    image.pack()
    tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = image
    normal = mat.node_tree.nodes.new("ShaderNodeNormalMap")
    normal.inputs["Strength"].default_value = .45
    mat.node_tree.links.new(tex.outputs["Color"], normal.inputs["Color"])
    mat.node_tree.links.new(normal.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def micro_texture():
    rng = np.random.default_rng(57)
    size = 512
    height = np.zeros((size, size), dtype=np.float32)
    for frequency, amplitude in ((8, .45), (24, .28), (64, .16), (160, .09), (256, .04)):
        grid = rng.random((frequency, frequency), dtype=np.float32)
        coords = np.arange(size, dtype=np.float32)*frequency/size
        i = np.floor(coords).astype(np.int32)
        f = coords-i
        f = f*f*(3-2*f)
        a = grid[i[:, None] % frequency, i[None, :] % frequency]
        c = grid[(i[:, None]+1) % frequency, i[None, :] % frequency]
        d = grid[(i[:, None]+1) % frequency, (i[None, :]+1) % frequency]
        e = grid[i[:, None] % frequency, (i[None, :]+1) % frequency]
        height += amplitude*((a*(1-f[None, :])+e*f[None, :])*(1-f[:, None])
                             +(c*(1-f[None, :])+d*f[None, :])*f[:, None])
    dx = (np.roll(height, -1, 1)-np.roll(height, 1, 1))*3
    dy = (np.roll(height, -1, 0)-np.roll(height, 1, 0))*3
    normal = np.stack((-dx, -dy, np.ones_like(dx)), axis=-1)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    rgba = np.ones((size, size, 4), dtype=np.float32)
    rgba[:, :, :3] = normal*.5+.5
    image = bpy.data.images.new("Forest micro normal", width=size, height=size, alpha=False)
    image.colorspace_settings.name = "Non-Color"
    image.pixels.foreach_set(rgba.ravel())
    image.filepath_raw = str(TEXTURES / "forest_micro_normal.png")
    image.file_format = "PNG"
    image.save()


def leaf_cluster(b, p, radius, rng, dark, light, count, droop=0, shape="oval"):
    for _ in range(count):
        a = rng.random()*TAU
        r = radius*rng.random()**.5
        off = Vector((math.cos(a)*r, math.sin(a)*r, rng.uniform(-.55, .55)*radius))
        base = Vector(p)+off*.65
        direction = unit((math.cos(a)*.7+rng.uniform(-.4, .4),
                          math.sin(a)*.7+rng.uniform(-.4, .4), rng.uniform(-.3, .7)-droop))
        c = mix(dark, light, rng.uniform(.05, .9))
        b.leaf(base, direction, rng.uniform(.19, .34), rng.uniform(.045, .085),
               tint(c, .8), c, (rng.uniform(-.5, .5), rng.uniform(-.5, .5), 1), shape)


def bark_trunk(b, path, r0, r1, dark, light, birch=False, taper=1.5):
    start = len(b.v)
    rings, sides = max(24, len(path)*4), 48
    previous = None
    for i in range(rings):
        t = i/(rings-1)
        f = t*(len(path)-1)
        k = min(int(f), len(path)-2)
        p = path[k].lerp(path[k+1], f-k)
        tangent = unit(path[k+1]-path[k])
        right = unit(tangent.cross(Vector((.17, 1, .09)))) if previous is None else unit(previous-tangent*previous.dot(tangent))
        up = unit(tangent.cross(right))
        previous = right
        radius = r1+(r0-r1)*(1-t)**taper
        for j in range(sides):
            a = TAU*j/sides
            n = noise.noise(Vector((math.cos(a)*6, math.sin(a)*6, t*2.4)))
            grain = noise.noise(Vector((math.cos(a)*19, math.sin(a)*19, t*7)))
            if birch:
                v = .83 + .15*n - .48*max(0, noise.noise(Vector((math.cos(a)*3, math.sin(a)*3, t*90))))
                relief = .018*n
            else:
                v = .44+.40*n+.22*grain
                relief = .12*n+.04*grain
            b.vertex(p+radius*(1+relief)*(right*math.cos(a)+up*math.sin(a)), mix(dark, light, v))
            if i:
                q = start+(i-1)*sides+j
                r = start+(i-1)*sides+(j+1)%sides
                b.face(q, r, r+sides, q+sides)
    b.face(*reversed(range(start, start+sides)))
    b.face(*range(start+(rings-1)*sides, start+rings*sides))


def broadleaf(kind, seed):
    rng = random.Random(seed)
    b = Builder()
    birch, willow = kind == "birch", kind == "willow"
    bark, bark_l = (BIRCH_D, BIRCH_L) if birch else (BARK, BARK_L)
    dark, light = (WILLOW_D, WILLOW_L) if willow else (OAK_D, OAK_L)
    height = 5.7 if birch else 5.1 if willow else 4.9
    lean = Vector((rng.uniform(-.45, .45), rng.uniform(-.3, .3), 0))
    trunk = bezier((0, 0, 0), (0, 0, height*.35), lean*.5+Vector((0, 0, height*.72)),
                   lean+Vector((0, 0, height)), 13)
    bark_trunk(b, trunk, .19 if birch else .36, .025, bark, bark_l, birch)
    for i in range(7):
        a = TAU*i/7 + rng.uniform(-.2, .2)
        v = Vector((math.cos(a), math.sin(a), 0))
        b.tube(bezier((0, 0, .34), v*.23+Vector((0, 0, .15)), v*.53, v*rng.uniform(.65, .9), 5),
               .12 if not birch else .07, .013, bark, bark_l, 6)
    if birch:
        # Dark horizontal lenticels sit on the pale bark.
        for _ in range(65):
            t = rng.uniform(.05, .78)
            idx = min(int(t*(len(trunk)-1)), len(trunk)-2)
            p = trunk[idx].lerp(trunk[idx+1], t*(len(trunk)-1)-idx)
            a = rng.random()*TAU
            r = (.19*(1-t)+.025*t)*1.03
            n = Vector((math.cos(a), math.sin(a), 0))
            side = Vector((-n.y, n.x, 0))*rng.uniform(.025, .075)
            p += n*r
            z = Vector((0, 0, rng.uniform(.006, .018)))
            q = [b.vertex(p-side, BIRCH_D), b.vertex(p+side, BIRCH_D),
                 b.vertex(p+side+z, BIRCH_D), b.vertex(p-side+z, BIRCH_D)]
            b.face(*q)
    branches = 12 if birch else 11
    for i in range(branches):
        t = .32 + .59*i/(branches-1)
        k = min(int(t*(len(trunk)-1)), len(trunk)-1)
        start = trunk[k]
        angle = i*2.39996 + rng.uniform(-.22, .22)
        radial = Vector((math.cos(angle), math.sin(angle), 0))
        side = Vector((-radial.y, radial.x, 0))
        reach = (1.45 if birch else 2.05) * (1 - .48*(t-.32)) * rng.uniform(.85, 1.1)
        end = start + radial*reach + Vector((0, 0, rng.uniform(.65, 1.2)))
        path = bezier(start, start+radial*.4+Vector((0, 0, .45)), end-radial*.35, end, 7)
        b.tube(path, .095*(1-t*.45), .017, bark, bark_l, 7)
        for j in range(3):
            origin = path[3+j]
            fork = end + side*(j-1)*rng.uniform(.42, .73) + radial*rng.uniform(.02, .35)
            fork.z += rng.uniform(.03, .46)
            twig = bezier(origin, origin+Vector((0, 0, .25)), fork-radial*.18, fork, 5)
            b.tube(twig, .028, .006, bark, bark_l, 5)
            if willow:
                for h in range(6):
                    top = fork+side*(h-2.5)*.13
                    bottom = top+radial*.18+Vector((0, 0, -rng.uniform(.65, 1.35)))
                    hanging = bezier(top, top+radial*.23, bottom+radial*.10+Vector((0, 0, .35)), bottom, 7)
                    b.tube(hanging, .012, .003, bark, bark_l, 4)
                    for m in range(1, 7):
                        for sign in (-1, 1):
                            b.leaf(hanging[m], side*sign+Vector((0, 0, -.9)), .33, .044,
                                   dark, mix(dark, light, rng.random()), radial)
            else:
                leaf_cluster(b, fork, .54 if birch else .72, rng, dark, light, 95 if birch else 110,
                             shape="birch" if birch else "oak")
    return b


def pine(seed):
    rng, b = random.Random(seed), Builder()
    trunk = bezier((0, 0, 0), (.04, 0, 2), (-.16, .10, 4.5), (-.12, .08, 6.3), 15)
    bark_trunk(b, trunk, .26, .016, BARK, BARK_L, False)
    for level in range(11):
        t = level/11
        z = 1.15 + 4.95*t
        reach = 1.62*(1-t)**.75
        for j in range(8):
            a = TAU*j/8 + level*1.1 + rng.uniform(-.16, .16)
            radial = Vector((math.cos(a), math.sin(a), 0))
            side = Vector((-radial.y, radial.x, 0))
            start = Vector((-.1*t, .08*t, z))
            end = start+radial*reach+Vector((0, 0, .12))
            path = bezier(start, start+radial*reach*.3-Vector((0, 0, .17)),
                          end-radial*reach*.25-Vector((0, 0, .13)), end, 6)
            b.tube(path, .055*(1-t)+.008, .006, BARK, BARK_L, 5)
            for k in range(2, 6):
                p = path[k]
                for sign in (-1, 1):
                    tip = p + side*sign*reach*.22 + radial*reach*.14+Vector((0, 0, .10))
                    b.tube([p, tip], .009, .003, BARK, BARK_L, 4)
                    for n in range(20):
                        q = p.lerp(tip, (n+1)/21)
                        direction = radial*.38+side*sign*.45+Vector((0, 0, rng.uniform(.25, .8)))
                        b.blade(q, q+unit(direction)*rng.uniform(.20, .31), .026,
                                PINE_D, mix(PINE_D, PINE_L, rng.uniform(.4, 1)))
    return b


def rock_piece(b, center, size, seed, stone=True):
    rng = random.Random(seed)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=5, radius=1)
    temp = bpy.context.object
    vertices = [v.co.copy() for v in temp.data.vertices]
    faces = [tuple(p.vertices) for p in temp.data.polygons]
    data = temp.data
    bpy.data.objects.remove(temp, do_unlink=True)
    bpy.data.meshes.remove(data)
    offset = Vector((rng.random()*20, rng.random()*20, rng.random()*20))
    dark, light, moss = colour("373933"), colour("898477"), colour("596b32")
    planes = [(unit((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-.1, .8))),
               rng.uniform(.72, .96)) for _ in range(5)]
    start = len(b.v)
    for p in vertices:
        n = noise.fractal(p*2.3+offset, 1.0, 2.0, 3)
        fine = noise.noise(p*21+offset)
        grit = noise.noise(p*58+offset*2)
        q = p*(1 + .20*n + .025*fine + .009*grit)
        for normal, distance in planes:
            excess = q.dot(normal)-distance
            if excess > 0:
                q -= normal*excess*.94
        q.z = max(-.73, q.z)
        pos = Vector(center) + Vector((q.x*size[0], q.y*size[1], (q.z+.73)*size[2]))
        strata = math.sin(p.z*37 + p.x*7 + 3*n)
        base = mix(dark, light, .42+.48*n+.48*fine+.40*grit+.18*strata)
        lichen = max(0, min(1, (noise.noise(p*6.8+offset*2)+p.z*.30-.32)*3.5))
        b.vertex(pos, mix(base, moss, lichen*.78) if stone else base)
    for f in faces:
        b.face(*(start+i for i in f))


def rocks(kind, seed):
    b = Builder()
    sizes = {"pebble": (.35, .29, .24), "field": (.85, .65, .58),
             "boulder": (1.55, 1.1, 1.03), "slab": (1.05, .72, .26)}
    if kind == "cluster":
        for i, (x, y, s) in enumerate(((-.55, -.13, .56), (.27, .15, .72), (.83, -.35, .33), (-.05, -.65, .30))):
            rock_piece(b, (x, y, 0), (s, s*.8, s*.7), seed+i)
    else:
        rock_piece(b, (0, 0, 0), sizes[kind], seed)
    return b


GREEN_D, GREEN_L = colour("36582c"), colour("839d49")
STEM = colour("587838")


def grass(seed, tall=False):
    rng, b = random.Random(seed), Builder()
    for _ in range(100 if tall else 65):
        a = rng.random()*TAU
        r = rng.random()**.5 * (.46 if tall else .36)
        base = Vector((math.cos(a)*r, math.sin(a)*r, 0))
        h = rng.uniform(.42, .95) if tall else rng.uniform(.15, .43)
        out = Vector((math.cos(a), math.sin(a), 0))*rng.uniform(.08, .32)
        b.blade(base, base+out+Vector((0, 0, h)), rng.uniform(.009, .022),
                GREEN_D, mix(GREEN_D, GREEN_L, rng.uniform(.4, 1)), out*.25)
    return b


def fern(seed):
    rng, b = random.Random(seed), Builder()
    for j in range(11):
        a = TAU*j/11 + rng.uniform(-.13, .13)
        radial = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-radial.y, radial.x, 0))
        reach = rng.uniform(.52, .85)
        path = bezier((0, 0, .02), radial*.12+Vector((0, 0, .52)),
                      radial*reach*.75+Vector((0, 0, .65)), radial*reach+Vector((0, 0, .32)), 13)
        b.tube(path, .013, .003, GREEN_D, GREEN_L, 4)
        for k in range(2, 12):
            t = k/12
            for sign in (-1, 1):
                b.leaf(path[k], side*sign+radial*.43+Vector((0, 0, .12)),
                       .22*math.sin(math.pi*t)**.7, .036*(1-t*.6), GREEN_D, GREEN_L)
    return b


def shrub(seed):
    rng, b = random.Random(seed), Builder()
    for i in range(15):
        a = i*2.3999
        radial = Vector((math.cos(a), math.sin(a), 0))
        end = radial*rng.uniform(.3, .70)+Vector((0, 0, rng.uniform(.48, .96)))
        path = bezier((0, 0, 0), (0, 0, .3), end-radial*.15, end, 5)
        b.tube(path, .035, .007, BARK, BARK_L, 5)
        leaf_cluster(b, end, .27, rng, GREEN_D, GREEN_L, 12)
    return b


def flower(kind, seed):
    rng, b = random.Random(seed), Builder()
    petal = {"daisy": (colour("e3dec5"), colour("fff8de")),
             "poppy": (colour("9e251b"), colour("ef5035")),
             "lavender": (colour("503178"), colour("a37bd4")),
             "cornflower": (colour("304c91"), colour("729ce9"))}[kind]
    for i in range(5):
        a = TAU*i/5 + rng.uniform(-.2, .2)
        radial = Vector((math.cos(a), math.sin(a), 0))
        end = radial*rng.uniform(.14, .32)+Vector((0, 0, rng.uniform(.44, .78)))
        path = bezier((0, 0, 0), (0, 0, .23), end-radial*.1, end, 6)
        b.tube(path, .012, .006, GREEN_D, STEM, 5)
        for k in (2, 3):
            b.leaf(path[k], radial*(1 if k == 2 else -1)+Vector((0, 0, .55)),
                   .17, .038, GREEN_D, GREEN_L)
        if kind == "lavender":
            for level in range(5):
                for j in range(4):
                    ang = TAU*j/4+level*.8
                    v = Vector((math.cos(ang)*.055, math.sin(ang)*.055, .038))
                    b.leaf(end+Vector((0, 0, level*.035)), v, .075, .029, *petal)
        else:
            count = 10 if kind == "daisy" else 5 if kind == "poppy" else 8
            for j in range(count):
                ang = TAU*j/count
                v = Vector((math.cos(ang), math.sin(ang), .5 if kind == "poppy" else .1))
                b.leaf(end, v, .12 if kind == "daisy" else .10, .034, *petal)
            b.tube([end, end+Vector((0, 0, .034))], .034, .025,
                   colour("8f5420"), colour("e9ad32"), 9)
    return b


WOOD, WOOD_L = colour("64422b"), colour("a4794a")
IRON, IRON_L = colour("353a36"), colour("6a6c5e")
STONE, STONE_L = colour("625e50"), colour("9a927a")


def lathe(b, center, profile, dark, light, sides=32, stripes=0):
    start = len(b.v)
    for k, (radius, z) in enumerate(profile):
        for j in range(sides):
            a = TAU*j/sides
            v = .45+.22*math.cos(a*stripes) if stripes else .5
            b.vertex(Vector(center)+Vector((radius*math.cos(a), radius*math.sin(a), z)), mix(dark, light, v))
            if k:
                p = start+(k-1)*sides+j
                q = start+(k-1)*sides+(j+1)%sides
                b.face(p, q, q+sides, p+sides)


def block(b, center, size, dark, light, rotation=None):
    # Chamfered corners and edges give worked wood and stone a readable profile.
    from mathutils import Matrix
    rotation = rotation or Matrix.Identity(3)
    x, y, z = (s*.5 for s in size)
    bevel = min(x, y, z)*.23
    start = len(b.v)
    for zz, inset in ((-z, bevel), (-z+bevel, 0), (z-bevel, 0), (z, bevel)):
        xx, yy = x-inset, y-inset
        c = min(bevel, xx*.45, yy*.45)
        ring = ((-xx+c, -yy), (xx-c, -yy), (xx, -yy+c), (xx, yy-c),
                (xx-c, yy), (-xx+c, yy), (-xx, yy-c), (-xx, -yy+c))
        for j, (px, py) in enumerate(ring):
            p = Vector(center)+rotation @ Vector((px, py, zz))
            b.vertex(p, mix(dark, light, .38+.16*math.sin(j*2.4+zz*5)))
    def grain(p):
        local = rotation.transposed() @ (Vector(p)-Vector(center))
        if dark == WOOD:
            axis = max(range(3), key=lambda i: size[i])
            q = [local[i]*(2.2 if i == axis else 34) for i in range(3)]
            n = noise.noise(Vector(q))
            fine = noise.noise(Vector(q)*2.4)
            v = .49+.30*n+.13*fine
        else:
            n = noise.noise(local*12+Vector(center)*3)
            fine = noise.noise(local*42+Vector(center)*5)
            v = .46+.27*n+.18*fine
        return mix(dark, light, v)

    for k in range(3):
        for j in range(8):
            a = start+k*8+j
            c = start+k*8+(j+1)%8
            if k != 1:
                b.flat(a, c, c+8, a+8)
                continue
            p0, p1, p2, p3 = (Vector(b.v[v]) for v in (a, c, c+8, a+8))
            grid = []
            for row in range(9):
                line = []
                for col in range(13):
                    p = p0.lerp(p1, col/12).lerp(p3.lerp(p2, col/12), row/8)
                    line.append(b.vertex(p, grain(p)))
                grid.append(line)
            for row in range(8):
                for col in range(12):
                    b.flat(grid[row][col], grid[row][col+1], grid[row+1][col+1], grid[row+1][col])
    b.flat(*reversed(range(start, start+8)))
    b.flat(*range(start+24, start+32))


def wood_end(b, center, normal, radius):
    n = unit(normal)
    right = unit(n.cross(Vector((.13, 1, .07))))
    up = unit(n.cross(right))
    start = len(b.v)
    for k in range(15):
        r = radius*max(.001, k/14)
        col = mix(WOOD, WOOD_L, .48 if k%2 else .82)
        for j in range(24):
            a = TAU*j/24
            rr = r*(1+.035*math.sin(a*3+k*.1))
            b.vertex(Vector(center)+rr*(right*math.cos(a)+up*math.sin(a)), col)
            if k:
                p = start+(k-1)*24+j
                q = start+(k-1)*24+(j+1)%24
                b.face(p, p+24, q+24, q)


def prop(kind):
    from mathutils import Matrix
    b = Builder()
    if kind == "stump":
        path = bezier((0, 0, 0), (.03, .02, .2), (-.04, .01, .65), (0, 0, .78), 9)
        bark_trunk(b, path, .53, .34, BARK, BARK_L, taper=1)
        wood_end(b, (0, 0, .785), (0, 0, 1), .335)
        for i in range(7):
            a = TAU*i/7
            v = Vector((math.cos(a), math.sin(a), 0))
            b.tube(bezier((0, 0, .28), v*.35+Vector((0, 0, .15)), v*.7, v*.95, 5),
                   .15, .015, BARK, BARK_L, 7)
    elif kind in ("fallen_log", "branch"):
        length = 3.0 if kind == "fallen_log" else 1.45
        r = .33 if kind == "fallen_log" else .11
        path = bezier((-length/2, 0, r*.85), (-length/6, .08, r),
                      (length/5, -.06, r*.95), (length/2, 0, r*.8), 13)
        bark_trunk(b, path, r, r*.78, BARK, BARK_L, taper=1)
        wood_end(b, path[0]+Vector((-.003, 0, 0)), (-1, 0, 0), r*.92)
        wood_end(b, path[-1]+Vector((.003, 0, 0)), (1, 0, 0), r*.72)
        for k in (3, 7, 10):
            end = path[k]+Vector((.20, (-1 if k%2 else 1)*.38, .42))
            b.tube(bezier(path[k], path[k]+Vector((.05, 0, .16)), end-Vector((.04, 0, .08)), end, 4),
                   r*.34, r*.08, BARK, BARK_L, 6)
    elif kind == "barrel":
        lathe(b, (0, 0, 0), [( .38+.09*math.sin(math.pi*i/8), .95*i/8) for i in range(9)], WOOD, WOOD_L, 48, 24)
        wood_end(b, (0, 0, .947), (0, 0, 1), .38)
        for z in (.13, .43, .79):
            r = .38+.09*math.sin(math.pi*z/.95)+.009
            lathe(b, (0, 0, z), [(r, 0), (r+.007, .012), (r+.007, .057), (r, .068)], IRON, IRON_L, 48)
    elif kind == "crate":
        for i in range(5):
            x = -.40+i*.20
            for y in (-.45, .45):
                block(b, (x, y, .48), (.19, .065, .92), WOOD, WOOD_L)
            block(b, (x, 0, .95), (.19, .89, .055), WOOD, WOOD_L)
        for i in range(4):
            for x in (-.45, .45):
                block(b, (x, -.33+i*.22, .48), (.065, .21, .92), WOOD, WOOD_L)
        for y in (-.49, .49):
            for z in (.10, .86):
                block(b, (0, y, z), (.98, .075, .12), WOOD, WOOD_L)
            block(b, (0, y, .48), (.11, .075, 1.03), WOOD, WOOD_L, Matrix.Rotation(.78, 3, "Y"))
    elif kind == "jug":
        clay, clay_l = colour("75452d"), colour("b77948")
        lathe(b, (0, 0, 0), [(.20, 0), (.24, .05), (.31, .22), (.32, .38), (.28, .52),
                               (.16, .64), (.13, .78), (.16, .81), (.15, .85), (.11, .85), (.11, .80)], clay, clay_l)
        b.tube(bezier((.17, 0, .71), (.52, 0, .82), (.52, 0, .29), (.29, 0, .27), 12),
               .045, .04, clay, clay_l, 8)
    elif kind == "lantern":
        lathe(b, (0, 0, 0), [(.23, 0), (.24, .06), (.16, .12), (.15, .16)], IRON, IRON_L)
        lathe(b, (0, 0, 0), [(.19, .60), (.22, .64), (.12, .72), (.055, .77)], IRON, IRON_L)
        lathe(b, (0, 0, 0), [(.07, .17), (.12, .27), (.10, .47), (.04, .59)], colour("c37825"), colour("f9cf74"), 16)
        for i in range(4):
            a = TAU*i/4+TAU/8
            x, y = .17*math.cos(a), .17*math.sin(a)
            b.tube([Vector((x, y, .12)), Vector((x*1.12, y*1.12, .39)), Vector((x, y, .64))],
                   .018, .018, IRON, IRON_L, 5)
        b.tube(bezier((-.09, 0, .73), (-.16, 0, 1.02), (.16, 0, 1.02), (.09, 0, .73), 12),
               .014, .014, IRON, IRON_L, 5)
    elif kind == "mushroom":
        for x, y, s in ((-.22, 0, .85), (.19, .15, 1), (.08, -.22, .58)):
            lathe(b, (x, y, 0), [(r*s, z*s) for r, z in ((.09, 0), (.065, .12), (.045, .30), (.08, .39))],
                  colour("ad936c"), colour("eee0b6"), 16)
            lathe(b, (x, y, 0), [(r*s, z*s) for r, z in ((.03, .36), (.19, .37), (.24, .40), (.21, .48), (.13, .55), (.005, .58))],
                  colour("8c351d"), colour("d8773b"), 24)
    elif kind == "arch":
        for x in (-.92, .92):
            for k in range(4):
                block(b, (x, 0, .24+k*.43), (.56, .67, .43), STONE, STONE_L)
        for k in range(9):
            a = math.pi*k/8
            p = (.92*math.cos(a), 0, 1.72+.92*math.sin(a))
            block(b, p, (.42, .70, .54), STONE, STONE_L, Matrix.Rotation(math.pi/2-a, 3, "Y"))
    elif kind == "column":
        block(b, (0, 0, .13), (.82, .82, .26), STONE, STONE_L)
        for i in range(5):
            block(b, (0, 0, .43+i*.35), (.51, .51, .35), STONE, STONE_L)
        block(b, (0, 0, 2.08), (.73, .73, .24), STONE, STONE_L)
    elif kind == "cart":
        for j in range(6):
            block(b, (-.5+j*.2, 0, .68), (.19, 1.65, .09), WOOD, WOOD_L)
        for x in (-.57, .57):
            for z in (.86, 1.10):
                block(b, (x, 0, z), (.07, 1.7, .18), WOOD, WOOD_L)
            for y in (-.76, .76):
                block(b, (x, y, .93), (.085, .085, .62), WOOD, WOOD_L)
        for x in (-.68, .68):
            center = Vector((x, 0, .40))
            ring = [center+Vector((0, .37*math.cos(TAU*i/32), .37*math.sin(TAU*i/32))) for i in range(33)]
            b.tube(ring, .042, .042, WOOD, WOOD_L, 6)
            for i in range(8):
                a = TAU*i/8
                b.tube([center, center+Vector((0, .35*math.cos(a), .35*math.sin(a)))], .027, .019, WOOD, WOOD_L, 5)
        for x in (-.38, .38):
            block(b, (x, -1.15, .64), (.08, 1.0, .09), WOOD, WOOD_L)
    return b


GOLD_D, GOLD_L = colour("96601c"), colour("f1bc4d")


def coin(b, center, scale=1):
    c = Vector(center)
    start = len(b.v)
    sides = 120
    profile = ((.001, -.035), (.25, -.035), (.285, -.030), (.30, -.021),
               (.30, .021), (.285, .030), (.25, .035), (.001, .035))
    for k, (r, z) in enumerate(profile):
        for j in range(sides):
            a = TAU*j/sides
            rr = r*(1 if k not in (3, 4) else .986 if j % 3 == 0 else 1)
            b.vertex(c+Vector((rr*math.cos(a), rr*math.sin(a), z))*scale,
                     mix(GOLD_D, GOLD_L, .62 if j % 3 else .42))
            if k:
                p = start+(k-1)*sides+j
                q = start+(k-1)*sides+(j+1)%sides
                b.face(p, q, q+sides, p+sides)
    for sign in (-1, 1):
        z = sign*.037
        for radius in (.254, .275):
            path = [c+Vector((radius*math.cos(TAU*i/72), radius*math.sin(TAU*i/72), z))*scale for i in range(73)]
            b.tube(path, .006*scale, .006*scale, GOLD_D, GOLD_L, 5)
        for i in range(28):
            a = TAU*i/28
            p = c+Vector((.224*math.cos(a), .224*math.sin(a), z))*scale
            b.tube([p, p+Vector((0, 0, sign*.007*scale))], .010*scale, .006*scale, GOLD_D, GOLD_L, 5)
        # An embossed winding serpent on each face.
        path = [c+Vector((-.13+.25*t, .075*math.sin(TAU*t), z+sign*.007))*scale
                for t in (i/32 for i in range(33))]
        b.tube(path, .014*scale, .009*scale, GOLD_D, GOLD_L, 7)
        b.leaf(path[-1], (1, .25, 0), .038*scale, .019*scale, GOLD_D, GOLD_L, (0, 0, sign))


def pickup(kind):
    b = Builder()
    if kind == "coin":
        coin(b, (0, 0, .04))
    elif kind == "coin_stack":
        for i in range(4):
            coin(b, (.035*math.sin(i*2), .025*math.cos(i*2), .04+i*.078))
    else:
        paper, edge = colour("9dbb83"), colour("d5d9a3")
        ink, ink_l = colour("426448"), colour("718b58")
        strap, strap_l = colour("a5763d"), colour("dbb879")
        for i in range(12):
            block(b, (.004*math.sin(i*1.7), .002*math.cos(i), .013+i*.018),
                  (.70, .44, .017), paper, edge)
        top = .223
        border = [(-.315, -.184, top), (.315, -.184, top), (.315, .184, top),
                  (-.315, .184, top), (-.315, -.184, top)]
        b.tube([Vector(p) for p in border], .006, .006, ink, ink_l, 5)
        for x in (-.19, .19):
            for r in (.065, .078):
                ring = [Vector((x+r*math.cos(TAU*i/48), r*math.sin(TAU*i/48), top)) for i in range(49)]
                b.tube(ring, .004, .004, ink, ink_l, 4)
            for j in range(7):
                y = -.045+j*.015
                b.tube([Vector((x-.035, y, top)), Vector((x+.035, y, top))], .002, .002, ink, ink_l, 4)
        block(b, (0, 0, .115), (.13, .456, .229), strap, strap_l)
    return b


def export_model(obj, path):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True,
                              export_yup=True, export_normals=True, export_vertex_color="ACTIVE")


def studio(objects, category):
    scene = bpy.context.scene
    points = [obj.matrix_world @ Vector(c) for obj in objects for c in obj.bound_box]
    low = Vector(tuple(min(p[i] for p in points) for i in range(3)))
    high = Vector(tuple(max(p[i] for p in points) for i in range(3)))
    target = (low+high)*.5
    direction = unit((0, -18, 14))
    cam_data = bpy.data.cameras.new("Preview camera")
    cam = bpy.data.objects.new("Preview camera", cam_data)
    bpy.context.collection.objects.link(cam)
    cam.rotation_euler = (-direction).to_track_quat("-Z", "Y").to_euler()
    right = cam.rotation_euler.to_matrix().col[0].copy()
    up = cam.rotation_euler.to_matrix().col[1].copy()
    xs = [(p-target).dot(right) for p in points]
    ys = [(p-target).dot(up) for p in points]
    target += right*(min(xs)+max(xs))*.5 + up*(min(ys)+max(ys))*.5
    cam.location = target+direction*45
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = max(max(xs)-min(xs), (max(ys)-min(ys))*16/9)*1.14
    scene.camera = cam
    bpy.ops.mesh.primitive_plane_add(size=150, location=(0, 0, -.045))
    floor = bpy.context.object
    floor.name = "Studio floor"
    mat = bpy.data.materials.new("Studio | muted slate")
    mat.diffuse_color = (*colour("303b3c"), 1)
    mat.use_nodes = True
    mat.node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value = mat.diffuse_color
    mat.node_tree.nodes.get("Principled BSDF").inputs["Roughness"].default_value = .9
    floor.data.materials.append(mat)
    for name, offset, power, size, rgb in (
        ("Key", (0, -9, 15), 4500, 10, (1, .85, .66)),
        ("Fill", (-9, 3, 10), 2700, 9, (.65, .80, 1)),
        ("Rim", (8, 6, 12), 3800, 8, (1, .93, .75))):
        data = bpy.data.lights.new(name, "AREA")
        data.energy, data.shape, data.size, data.color = power, "DISK", size, rgb
        obj = bpy.data.objects.new(name, data)
        bpy.context.collection.objects.link(obj)
        obj.location = target+Vector(offset)
        obj.rotation_euler = (target-obj.location).to_track_quat("-Z", "Y").to_euler()
    scene.world = bpy.data.worlds.new("Studio world")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs["Color"].default_value = (.22, .27, .32, 1)
    scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = .5
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 16
    scene.cycles.use_denoising = True
    scene.render.resolution_x, scene.render.resolution_y = 1600, 900
    scene.render.resolution_percentage = 100
    scene.view_settings.view_transform = "AgX"
    scene.render.filepath = str(PREVIEWS / (category + ".png"))


def build_category(category, source_name, entries, columns, spacing):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mat = material()
    gold = None
    if category == "Pickups":
        gold = mat.copy()
        gold.name = "Coin | warm gold"
        bsdf = gold.node_tree.nodes.get("Principled BSDF")
        bsdf.inputs["Metallic"].default_value = .76
        bsdf.inputs["Roughness"].default_value = .29
        gold.node_tree.nodes.get("Normal Map").inputs["Strength"].default_value = .08
    folder = MODELS / category
    folder.mkdir(parents=True, exist_ok=True)
    objects = []
    for name, factory in entries:
        obj = factory().object(name, mat)
        if gold and name != "banknotes_01":
            obj.data.materials[0] = gold
        export_model(obj, folder / (name + ".glb"))
        objects.append(obj)
    rows = math.ceil(len(objects)/columns)
    for i, obj in enumerate(objects):
        obj.location = ((i % columns-(columns-1)/2)*spacing[0],
                        (i // columns-(rows-1)/2)*spacing[1], 0)
    bpy.context.view_layer.update()
    studio(objects, category)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE / source_name))
    bpy.ops.render.render(write_still=True)
    print("CATEGORY_OK", category, len(objects), flush=True)


def main():
    micro_texture()
    build_category("Trees", "forest_trees.blend", [
        ("oak_01", lambda: broadleaf("oak", 41)),
        ("oak_02", lambda: broadleaf("oak", 81)),
        ("pine_01", lambda: pine(17)),
        ("birch_01", lambda: broadleaf("birch", 55)),
        ("willow_01", lambda: broadleaf("willow", 93))], 5, (5.2, 5.5))
    build_category("Rocks", "forest_rocks.blend", [
        ("pebble_01", lambda: rocks("pebble", 11)),
        ("field_rock_01", lambda: rocks("field", 22)),
        ("boulder_01", lambda: rocks("boulder", 33)),
        ("slab_01", lambda: rocks("slab", 44)),
        ("rock_cluster_01", lambda: rocks("cluster", 55))], 3, (3.8, 3.3))
    build_category("Vegetation", "forest_vegetation.blend", [
        ("grass_patch_01", lambda: grass(10)), ("tall_grass_01", lambda: grass(20, True)),
        ("fern_01", lambda: fern(30)), ("shrub_01", lambda: shrub(40)),
        ("daisy_01", lambda: flower("daisy", 50)), ("poppy_01", lambda: flower("poppy", 60)),
        ("lavender_01", lambda: flower("lavender", 70)),
        ("cornflower_01", lambda: flower("cornflower", 80))], 4, (2.2, 2.5))
    kinds = ("stump", "fallen_log", "branch", "mushroom", "arch", "column", "barrel", "crate", "jug", "lantern", "cart")
    build_category("Props", "environment_props.blend", [(k+"_01", lambda k=k: prop(k)) for k in kinds],
                   4, (3.6, 3.7))
    build_category("Pickups", "game_pickups.blend", [
        ("coin_01", lambda: pickup("coin")), ("coin_stack_01", lambda: pickup("coin_stack")),
        ("banknotes_01", lambda: pickup("banknotes"))], 3, (1.25, 1.2))


if __name__ == "__main__":
    main()
