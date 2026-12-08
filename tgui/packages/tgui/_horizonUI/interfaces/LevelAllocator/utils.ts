import type { Claim, ClaimKind, Rect, Root, Size, View } from './types';

export const MIN_SCALE = 0.5;
export const MAX_SCALE = 16;
/** Space kept around the footprint when the view is fitted, in screen pixels. */
const FIT_PADDING = 12;

type KindStyle = {
  label: string;
  /** Canvas colors of the claim. */
  fill: string;
  stroke: string;
  /** Name of the tgui color used for text and buttons. */
  color: string;
};

export const KIND_STYLES: Record<ClaimKind, KindStyle> = {
  flat: {
    label: 'Level',
    fill: 'rgba(52, 152, 219, 0.28)',
    stroke: '#3498db',
    color: 'blue',
  },
  stack: {
    label: 'Stack',
    fill: 'rgba(230, 160, 40, 0.28)',
    stroke: '#e6a028',
    color: 'orange',
  },
  releasing: {
    label: 'Scrubbing',
    fill: 'rgba(160, 165, 175, 0.25)',
    stroke: '#a0a5af',
    color: 'grey',
  },
  orphan: {
    label: 'Leaked',
    fill: 'rgba(231, 76, 60, 0.3)',
    stroke: '#e74c3c',
    color: 'red',
  },
};

export const clamp = (value: number, low: number, high: number): number =>
  Math.max(low, Math.min(high, value));

export const percent = (part: number, whole: number): number =>
  whole > 0 ? Math.round((100 * part) / whole) : 0;

/** A root that holds one shared level is a pool, a root of several levels is a stack. */
export const rootLabel = (root: Root): string =>
  root.depth === 1 ? `Pool ${root.id}` : `Stack ${root.id}`;

export const zRange = (root: Root): string => {
  const first = root.levels[0]?.z;
  const last = root.levels[root.levels.length - 1]?.z;
  return first === last ? `z${first}` : `z${first} to z${last}`;
};

/** A claim is told apart by its root and its corner, which no other claim of the root can share. */
export const claimKey = (rootId: number, claim: Rect): string =>
  `${rootId}:${claim.x}:${claim.y}`;

export const contains = (rect: Rect, x: number, y: number): boolean =>
  x >= rect.x &&
  x < rect.x + rect.width &&
  y >= rect.y &&
  y < rect.y + rect.height;

export const claimAt = (root: Root, x: number, y: number): Claim | undefined =>
  root.claims.find((claim) => contains(claim, x, y));

/** The middle tile of a claim, which is where a jump lands. */
export const centerOf = (rect: Rect): { x: number; y: number } => ({
  x: rect.x + Math.floor((rect.width - 1) / 2),
  y: rect.y + Math.floor((rect.height - 1) / 2),
});

/** A view that shows the whole footprint in the given viewport. */
export const fitView = (
  viewport: Size,
  worldWidth: number,
  worldHeight: number,
): View => {
  const scale = clamp(
    Math.min(
      (viewport.width - 2 * FIT_PADDING) / worldWidth,
      (viewport.height - 2 * FIT_PADDING) / worldHeight,
    ),
    MIN_SCALE,
    MAX_SCALE,
  );
  return {
    scale,
    offsetX: (viewport.width - worldWidth * scale) / 2,
    offsetY: (viewport.height - worldHeight * scale) / 2,
  };
};

/** Zooms around a point of the viewport, so the tile under that point stays where it is. */
export const zoomAt = (
  view: View,
  factor: number,
  pointX: number,
  pointY: number,
): View => {
  const scale = clamp(view.scale * factor, MIN_SCALE, MAX_SCALE);
  return {
    scale,
    offsetX: pointX - ((pointX - view.offsetX) / view.scale) * scale,
    offsetY: pointY - ((pointY - view.offsetY) / view.scale) * scale,
  };
};

/** The tile under a point of the viewport. Tiles count from 1 and y grows upwards, like in the game. */
export const tileAt = (
  pointX: number,
  pointY: number,
  view: View,
  worldHeight: number,
): { x: number; y: number } => ({
  x: Math.floor((pointX - view.offsetX) / view.scale) + 1,
  y: worldHeight - Math.floor((pointY - view.offsetY) / view.scale),
});
