/**
 * What a claimed rectangle is:
 * - flat: a virtual level in a root of one level, which it shares with others
 * - stack: a planet, whose levels sit in a root of stacked levels that other planets share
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
  players: number;
  /** The levels as the owner names them, for a planet. Anything else shows the levels of its root. */
  levels?: RootLevel[];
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
