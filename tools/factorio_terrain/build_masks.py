"""Generate receiver alpha masks. Optional hand-drawn 32px masks override a shape."""
import math

from build_textures import DEST, HERE, TILE, Dmi, Image

# Width at the tile boundary, feather radius, displacement, grain.
PROFILES = {
    "mask": None,  # Preserve the original shared shapes.
    "sand": (10, 4.5, 2.0, 1.8),
    "snow": (8, 1.0, 1.5, 1.0),
    "snow_sand": (7, 1.3, 2.0, 3.2),
}


def canonical(mask):
    for side, corners in ((1, 16 | 128), (2, 32 | 64), (4, 16 | 32), (8, 64 | 128)):
        if mask & side:
            mask &= ~corners
    return mask


def alpha(mask, x, y, profile=None):
    if profile:
        radius, feather, amplitude, grain = profile

        def width(t):
            return radius + amplitude * math.sin(math.pi * t / 31) * (1 + 0.6 * math.sin(0.5 * t))
    else:
        radius, feather = 8, 1

        def width(t):
            return 8 + min(t, 31 - t) // 4

    distances = [-100]
    for bit, distance in (
        (1, width(x) - y),
        (2, width(x) - (31 - y)),
        (4, width(y) - (31 - x)),
        (8, width(y) - x),
    ):
        if mask & bit:
            distances.append(distance)
    for bit, cx, cy in ((16, 31, 0), (32, 31, 31), (64, 0, 31), (128, 0, 0)):
        if mask & bit:
            distances.append(radius - math.hypot(x - cx, y - cy))
    distance = max(distances)
    if profile:
        # Keep identical endpoints where a side continues as a diagonal on the next tile.
        fade = min(1.0, min(x, y, 31 - x, 31 - y) / 3)
        noise = ((x * 379 + y * 541 + x * y * 131) % 257) / 128 - 1
        distance += fade * grain * (noise + 0.38 * math.sin(x * 0.6 + y * 0.5))
    return max(0, min(255, math.floor((1 + distance / feather) * 127.5 + 0.5)))


def build_mask(name, shape, profile):
    custom = HERE / "masks" / name / f"{shape}.png"
    if custom.is_file():
        with Image.open(custom) as raw:
            if raw.size != (TILE, TILE) or raw.mode not in ("L", "RGBA", "LA"):
                raise ValueError(f"{custom}: expected a 32x32 grayscale or alpha image")
            channel = raw.copy() if raw.mode == "L" else raw.getchannel("A")
    else:
        channel = Image.new("L", (TILE, TILE))
        channel.putdata([alpha(shape, x, y, profile) for y in range(TILE) for x in range(TILE)])
    if bool(channel.getbbox()) != bool(shape):
        raise ValueError(f"{name}/{shape}: only shape 0 should be empty")
    image = Image.new("RGBA", (TILE, TILE), "white")
    image.putalpha(channel)
    return image


def main():
    shapes = sorted({canonical(mask) for mask in range(256)})
    assert len(shapes) == 47
    atlas = Dmi(TILE, TILE)
    for name, profile in PROFILES.items():
        for shape in shapes:
            atlas.state(f"{name}_{shape}").frame(build_mask(name, shape, profile))
    atlas.to_file(DEST / "terrain_transition_masks.dmi")
    print(f"Packed {len(atlas.states)} masks across {len(PROFILES)} profiles")


if __name__ == "__main__":
    main()
