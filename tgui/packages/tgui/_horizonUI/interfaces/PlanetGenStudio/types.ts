export type Turf = {
  path: string;
  color: string;
  /** Openspace: the level below shows through. */
  see_through: boolean | number;
};

export type PreviewLevel = {
  /** Top row first, each a flat run-length list: count, turf, count, turf... */
  rows: number[][];
  /** [x, y, kind], map coordinates: 1-based, y grows north. */
  objects: [number, number, number][];
};

export type Dock = {
  id: string;
  x: number;
  y: number;
  z: number;
  width: number;
  height: number;
};

export type Template = {
  name: string;
  x1: number;
  y1: number;
  x2: number;
  y2: number;
  z1: number;
  z2: number;
};

/** The planetstudio_preview JSON asset. Levels go bottom first, z is 1-based. */
export type Preview = {
  type: string;
  size: number;
  seed: number;
  ms: number;
  terrain_levels: number;
  turfs: Turf[];
  levels: PreviewLevel[];
  docks: Dock[];
  templates: Template[];
};

export type StudioData = {
  planet_type: string;
  size: number;
  seed: number;
  status_phase: 'idle' | 'busy' | 'ok' | 'error';
  status_text: string;
  loaded: boolean | number;
  preview_asset: string | null;
  types: string[];
  min_size: number;
  max_size: number;
  max_seed: number;
};

/** In the order of the PLANET_STUDIO_* object kinds in DM, starting at 1. */
export const OBJECT_KINDS = [
  { name: 'Лестницы', color: '#ffffff' },
  { name: 'Босс-жилы', color: '#ff4d4d' },
  { name: 'Жилы руды', color: '#ffb347' },
  { name: 'Гейзеры', color: '#7ee8c8' },
  { name: 'Мобы', color: '#ff5ce1' },
  { name: 'Флора', color: '#8ee05a' },
];
