"""Generate seamless forest-floor colour and normal maps for the test world."""
from pathlib import Path
import struct
import zlib
import numpy as np

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "Assets/Textures/Environment"
OUT.mkdir(parents=True, exist_ok=True)
N = 1024
rng = np.random.default_rng(2718)


def field(freq):
    grid = rng.random((freq, freq), dtype=np.float32)
    x = np.arange(N, dtype=np.float32)*freq/N
    i = np.floor(x).astype(np.int32)
    f = x-i
    f = f*f*(3-2*f)
    a = grid[i[:, None] % freq, i[None, :] % freq]
    b = grid[i[:, None] % freq, (i[None, :]+1) % freq]
    c = grid[(i[:, None]+1) % freq, i[None, :] % freq]
    d = grid[(i[:, None]+1) % freq, (i[None, :]+1) % freq]
    return (a*(1-f[None, :])+b*f[None, :])*(1-f[:, None]) + (c*(1-f[None, :])+d*f[None, :])*f[:, None]


def png(path, rgb):
    h, w, _ = rgb.shape
    def chunk(kind, data):
        return struct.pack(">I", len(data))+kind+data+struct.pack(">I", zlib.crc32(kind+data) & 0xffffffff)
    raw = b"".join(b"\0"+row.tobytes() for row in rgb.astype(np.uint8))
    path.write_bytes(b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
                     +chunk(b"IDAT", zlib.compress(raw, 7))+chunk(b"IEND", b""))


patch = .50*field(5)+.28*field(13)+.15*field(37)+.07*field(96)
grain = .55*field(130)+.45*rng.random((N, N), dtype=np.float32)
soil = np.clip((patch-.56)*5, 0, 1)
green = np.array([89, 112, 56], dtype=np.float32) + (grain[:, :, None]-.5)*32
green += (patch[:, :, None]-.5)*np.array([28, 33, 15], dtype=np.float32)
dirt = np.array([108, 88, 60], dtype=np.float32)+(grain[:, :, None]-.5)*38
rgb = green*(1-soil[:, :, None])+dirt*soil[:, :, None]
height = .45*grain + .3*field(65) + .25*patch

# Fine grass strokes and fallen fibres, wrapped across tile boundaries.
count = 90000
x = rng.integers(0, N, count)
y = rng.integers(0, N, count)
angle = rng.uniform(0, np.pi*2, count)
length = rng.uniform(3, 15, count)
curve = rng.uniform(-2, 2, count)
shade = rng.uniform(-22, 25, count)
for t in np.linspace(0, 1, 13):
    xx = (x+np.cos(angle)*length*t-np.sin(angle)*curve*t*t).astype(np.int32) % N
    yy = (y+np.sin(angle)*length*t+np.cos(angle)*curve*t*t).astype(np.int32) % N
    rgb[yy, xx] += shade[:, None]*(.45+.55*t)
    height[yy, xx] += .09

dx = (np.roll(height, -1, 1)-np.roll(height, 1, 1))*1.8
dy = (np.roll(height, -1, 0)-np.roll(height, 1, 0))*1.8
normal = np.stack((-dx, dy, np.ones_like(dx)), axis=-1)
normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
png(OUT / "forest_floor_basecolor.png", np.clip(rgb, 0, 255))
png(OUT / "forest_floor_normal.png", np.clip((normal*.5+.5)*255, 0, 255))
print("FOREST_FLOOR_OK")
