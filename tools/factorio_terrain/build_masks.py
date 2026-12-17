"""Generate the shared 32x32 receiver alpha masks (no external dependencies)."""
import math
import struct
import zlib
from pathlib import Path


def canonical(mask):
    for side, corners in ((1, 16 | 128), (2, 32 | 64), (4, 16 | 32), (8, 64 | 128)):
        if mask & side:
            mask &= ~corners
    return mask


def width(t):
    return 8 + min(t, 31 - t) // 4


def alpha(mask, x, y):
    values = [-100]
    for bit, distance in (
        (1, width(x) - y),
        (2, width(x) - (31 - y)),
        (4, width(y) - (31 - x)),
        (8, width(y) - x),
    ):
        if mask & bit:
            values.append(distance)
    for bit, cx, cy in ((16, 31, 0), (32, 31, 31), (64, 0, 31), (128, 0, 0)):
        if mask & bit:
            values.append(8 - math.hypot(x - cx, y - cy))
    return max(0, min(255, math.floor((max(values) + 1) * 127.5 + 0.5)))


def chunk(name, data):
    return struct.pack(">I", len(data)) + name + data + struct.pack(">I", zlib.crc32(name + data))


def main():
    shapes = sorted({canonical(mask) for mask in range(256)})
    assert len(shapes) == 47
    cols = 8
    w, h = cols * 32, ((len(shapes) + cols - 1) // cols) * 32
    stride = w * 4 + 1
    raw = bytearray(h * stride)
    for i, mask in enumerate(shapes):
        for y in range(32):
            for x in range(32):
                start = (i // cols * 32 + y) * stride + 1 + (i % cols * 32 + x) * 4
                raw[start:start + 4] = bytes((255, 255, 255, alpha(mask, x, y)))
    desc = "# BEGIN DMI\nversion = 4.0\n\twidth = 32\n\theight = 32\n"
    desc += "".join(f'state = "mask_{m}"\n\tdirs = 1\n\tframes = 1\n' for m in shapes)
    desc += "# END DMI\n"
    data = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
    data += chunk(b"zTXt", b"Description\x00\x00" + zlib.compress(desc.encode(), 0))
    data += chunk(b"IDAT", zlib.compress(raw, 0)) + chunk(b"IEND", b"")
    dest = Path(__file__).resolve().parents[2] / "_horizon/icons/turf/open/terrain_transition_masks.dmi"
    dest.write_bytes(data)
    print(f"{len(shapes)} states, {w}x{h}: {dest}")


if __name__ == "__main__":
    main()
