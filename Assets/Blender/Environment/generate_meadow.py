"""Create restrained, seamless meadow maps for the terrain shader."""
from pathlib import Path
import struct
import zlib
import numpy as np

OUT = Path(__file__).resolve().parents[3] / "Assets/Textures/Environment"
N = 512
rng = np.random.default_rng(1926)


def field(frequency):
    grid = rng.random((frequency, frequency), dtype=np.float32)
    x = np.arange(N, dtype=np.float32) * frequency / N
    i = x.astype(np.int32)
    f = x - i
    f = f * f * (3 - 2 * f)
    a = grid[i[:, None] % frequency, i[None, :] % frequency]
    b = grid[i[:, None] % frequency, (i[None, :] + 1) % frequency]
    c = grid[(i[:, None] + 1) % frequency, i[None, :] % frequency]
    d = grid[(i[:, None] + 1) % frequency, (i[None, :] + 1) % frequency]
    return (a * (1-f[None, :]) + b * f[None, :]) * (1-f[:, None]) + (c * (1-f[None, :]) + d * f[None, :]) * f[:, None]


def png(path, rgb):
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xffffffff)
    raw = b"".join(b"\0" + row.tobytes() for row in np.clip(rgb, 0, 255).astype(np.uint8))
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", N, N, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 7)) + chunk(b"IEND", b""))


patch = 0.6 * field(7) + 0.4 * field(19)
detail = 0.6 * field(75) + 0.4 * field(145)
color = np.array([91, 116, 61], dtype=np.float32) + (patch[:, :, None] - 0.5) * np.array([15, 17, 9]) + (detail[:, :, None] - 0.5) * 6
height = 0.25 * field(48) + 0.12 * detail
count = 12000
x = rng.integers(0, N, count)
y = rng.integers(0, N, count)
angle = rng.uniform(0, np.pi * 2, count)
length = rng.uniform(2, 6, count)
shade = rng.uniform(-6, 7, count)
for t in np.linspace(0, 1, 6):
    xx = (x + np.cos(angle) * length * t).astype(np.int32) % N
    yy = (y + np.sin(angle) * length * t).astype(np.int32) % N
    color[yy, xx] += shade[:, None] * (0.5 + 0.5 * t)
    height[yy, xx] += 0.008
dx = np.roll(height, -1, 1) - np.roll(height, 1, 1)
dy = np.roll(height, -1, 0) - np.roll(height, 1, 0)
normal = np.stack((-dx, dy, np.ones_like(dx)), axis=-1)
normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
png(OUT / "meadow_color.png", color)
png(OUT / "meadow_normal.png", (normal * 0.5 + 0.5) * 255)
