import type { Preview, Template } from './types';

/** Brightness kept by each level of depth seen through openspace. */
const DEPTH_SHADE = 0.55;

/** Run-length rows to a size*size array of turf indices, top row first. */
export function decodeLevel(rows: number[][], size: number): Uint16Array {
  const tiles = new Uint16Array(size * size);
  let offset = 0;
  for (const runs of rows) {
    for (let i = 0; i < runs.length; i += 2) {
      tiles.fill(runs[i + 1], offset, offset + runs[i]);
      offset += runs[i];
    }
  }
  return tiles;
}

function hexToRgb(hex: string): [number, number, number] {
  const value = Number.parseInt(hex.slice(1, 7), 16);
  return [(value >> 16) & 255, (value >> 8) & 255, value & 255];
}

/**
 * RGBA pixels of one level, one pixel per tile. Openspace shows the first
 * solid turf below it, darker the deeper it is.
 */
export function levelPixels(
  preview: Preview,
  levels: Uint16Array[],
  level: number,
): Uint8ClampedArray<ArrayBuffer> {
  const colors = preview.turfs.map((turf) => hexToRgb(turf.color));
  const pixels = new Uint8ClampedArray(preview.size * preview.size * 4);
  for (let i = 0; i < preview.size * preview.size; i++) {
    let below = level;
    while (below >= 0 && preview.turfs[levels[below][i]].see_through) {
      below--;
    }
    const shade = DEPTH_SHADE ** (level - below);
    const color = below >= 0 ? colors[levels[below][i]] : [0, 0, 0];
    pixels[i * 4] = color[0] * shade;
    pixels[i * 4 + 1] = color[1] * shade;
    pixels[i * 4 + 2] = color[2] * shade;
    pixels[i * 4 + 3] = 255;
  }
  return pixels;
}

/** Templates occupying the z (1-based). */
export function templatesOn(preview: Preview, z: number): Template[] {
  return preview.templates.filter((t) => t.z1 <= z && z <= t.z2);
}

export function levelName(preview: Preview, level: number): string {
  const terrain = ['Dungeon', 'Deep Caves', 'Caves', 'Surface'];
  return terrain[level] ?? `Sky ${level - preview.terrain_levels + 1}`;
}
