import type { BooleanLike } from 'tgui-core/react';

/**
 * What a claimed rectangle is:
 * - flat: a virtual level that shares its root with others
 * - stack: a planet that owns a whole root of stacked levels
 * - releasing: space that was given back and is still being scrubbed
 * - orphan: a claim nobody owns, which is a leak
 */
export type ClaimKind = 'flat' | 'stack' | 'releasing' | 'orphan';

export type Rect = {
  x: number;
  y: number;
  width: number;
  height: number;
};

export type Claim = Rect & {
  kind: ClaimKind;
  /** Id of the virtual level (flat) or of the map zone (stack), 0 when nobody owns the claim. */
  id: number;
  name: string;
  /** Name of the map zone a flat claim sits in. */
  owner: string;
  /** The claim holds its whole root, so nothing else can share the footprint. */
  exclusive: BooleanLike;
  players: number;
};

export type RootLevel = {
  index: number;
  z: number;
  name: string;
};

export type Root = {
  id: number;
  depth: number;
  levels: RootLevel[];
  claims: Claim[];
  free: Rect[];
  area: number;
  free_area: number;
  largest_free: {
    width: number;
    height: number;
  };
};

export type LevelAllocatorData = {
  world_width: number;
  world_height: number;
  min_size: number;
  roots: Root[];
  scrubbing: number;
};

export type View = {
  scale: number;
  offsetX: number;
  offsetY: number;
};

export type Size = {
  width: number;
  height: number;
};
