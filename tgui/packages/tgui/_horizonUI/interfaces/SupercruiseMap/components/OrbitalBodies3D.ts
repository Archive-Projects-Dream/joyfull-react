import * as THREE from 'three';

// 3D bodies for the orbital scene: a boiling sun and textured planets.
// Built for cheap: ONE unit sphere geometry is shared by every body in the
// scene (never disposed with an individual object), and all textures are
// one-shot procedural canvases, so there are no downloads and no per-frame
// canvas work. The only per-frame cost is two rotation writes per body.

export type OrbitalBodyVisual = {
  group: THREE.Group;
  update: (elapsed: number) => void;
};

const sharedGeometries = new WeakSet<THREE.BufferGeometry>();
let unitSphere: THREE.SphereGeometry | null = null;

const getUnitSphereGeometry = () => {
  if (!unitSphere) {
    unitSphere = new THREE.SphereGeometry(1, 32, 24);
    sharedGeometries.add(unitSphere);
  }
  return unitSphere;
};

/// True when the geometry belongs to the shared pool and must never be
/// disposed together with an individual object.
export const isSharedGeometry = (geometry: THREE.BufferGeometry | undefined) =>
  !!geometry && sharedGeometries.has(geometry);

/// Stable 32-bit seed from an object id, so a planet always gets the same
/// face in every session.
export const seedFromString = (value: string) => {
  let hash = 2166136261;
  for (let i = 0; i < value.length; i++) {
    hash ^= value.charCodeAt(i);
    hash = Math.imul(hash, 16777619);
  }
  return hash >>> 0;
};

const makeRng = (seed: number) => {
  let state = (seed >>> 0) || 1;
  return () => {
    state = (Math.imul(state, 1664525) + 1013904223) >>> 0;
    return state / 4294967296;
  };
};

const TEXTURE_WIDTH = 512;
const TEXTURE_HEIGHT = 256;

const makeCanvas = () => {
  const canvas = document.createElement('canvas');
  canvas.width = TEXTURE_WIDTH;
  canvas.height = TEXTURE_HEIGHT;
  return canvas;
};

const canvasTexture = (canvas: HTMLCanvasElement) => {
  const texture = new THREE.CanvasTexture(canvas);
  texture.colorSpace = THREE.SRGBColorSpace;
  texture.wrapS = THREE.RepeatWrapping;
  return texture;
};

const cssA = (color: string, alpha: number) => {
  const value = new THREE.Color(color);
  return `rgba(${Math.round(value.r * 255)}, ${Math.round(value.g * 255)}, ${Math.round(value.b * 255)}, ${alpha})`;
};

// A soft elliptical blotch that also wraps around the horizontal seam, so
// the equirectangular texture has no visible edge when the sphere spins.
const drawWrappedBlotch = (
  ctx: CanvasRenderingContext2D,
  x: number,
  y: number,
  radius: number,
  radiusY: number | null,
  inner: string,
  outer: string,
) => {
  const ry = radiusY ?? radius;
  for (const offsetX of [-TEXTURE_WIDTH, 0, TEXTURE_WIDTH]) {
    const cx = x + offsetX;
    if (cx + radius < 0 || cx - radius > TEXTURE_WIDTH) continue;
    ctx.save();
    ctx.translate(cx, y);
    ctx.scale(1, ry / radius);
    const gradient = ctx.createRadialGradient(0, 0, 0, 0, 0, radius);
    gradient.addColorStop(0, inner);
    gradient.addColorStop(1, outer);
    ctx.fillStyle = gradient;
    ctx.fillRect(-radius, -radius, radius * 2, radius * 2);
    ctx.restore();
  }
};

// ---------------------------------------------------------------------------
// Sun
// ---------------------------------------------------------------------------

const makeSunSurfaceTexture = (color: THREE.Color, seed: number, overlay: boolean) => {
  const canvas = makeCanvas();
  const ctx = canvas.getContext('2d');
  const rng = makeRng(seed);
  if (ctx) {
    const base = color.clone().lerp(new THREE.Color('#ffb226'), overlay ? 0.1 : 0.55);
    const baseStyle = base.getStyle();
    if (!overlay) {
      ctx.fillStyle = baseStyle;
      ctx.fillRect(0, 0, TEXTURE_WIDTH, TEXTURE_HEIGHT);
    }
    const count = overlay ? 40 : 80;
    for (let i = 0; i < count; i++) {
      const x = rng() * TEXTURE_WIDTH;
      const y = rng() * TEXTURE_HEIGHT;
      const radius = 8 + rng() * (overlay ? 40 : 34);
      const roll = rng();
      let inner: string;
      let outer: string;
      if (overlay) {
        // The additive layer only carries bright granules.
        inner = cssA('#fffbe8', 0.55 + rng() * 0.3);
        outer = cssA('#fffbe8', 0);
      } else if (roll > 0.62) {
        inner = cssA('#fff9e0', 0.95);
        outer = cssA('#fff9e0', 0);
      } else if (roll > 0.3) {
        inner = cssA(baseStyle, 0.6);
        outer = cssA(baseStyle, 0);
      } else {
        // Sunspot-ish darker cells. High contrast survives the bloom blur.
        inner = cssA('#6e2305', 0.7);
        outer = cssA('#6e2305', 0);
      }
      drawWrappedBlotch(ctx, x, y, radius, null, inner, outer);
    }
  }
  return canvasTexture(canvas);
};

const makeCoronaSprite = (radius: number, color: THREE.Color) => {
  const size = 128;
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = size;
  const ctx = canvas.getContext('2d');
  const tint = color.clone().lerp(new THREE.Color('#ffd58a'), 0.6).getStyle();
  if (ctx) {
    const half = size / 2;
    const gradient = ctx.createRadialGradient(half, half, 0, half, half, half);
    // The sprite's inner ~15% covers the photosphere itself: keep it clear so
    // the sphere texture reads through, and let the glow hug the limb like a
    // real corona instead of veiling the disc.
    gradient.addColorStop(0, cssA(tint, 0));
    gradient.addColorStop(0.14, cssA(tint, 0));
    gradient.addColorStop(0.18, cssA('#fff6d8', 0.5));
    gradient.addColorStop(0.3, cssA(tint, 0.3));
    gradient.addColorStop(0.55, cssA(tint, 0.12));
    gradient.addColorStop(0.8, cssA(tint, 0.04));
    gradient.addColorStop(1, cssA(tint, 0));
    ctx.fillStyle = gradient;
    ctx.fillRect(0, 0, size, size);
  }
  const texture = new THREE.CanvasTexture(canvas);
  texture.colorSpace = THREE.SRGBColorSpace;
  const sprite = new THREE.Sprite(
    new THREE.SpriteMaterial({
      map: texture,
      transparent: true,
      depthWrite: false,
      toneMapped: false,
      blending: THREE.AdditiveBlending,
    }),
  );
  const glow = radius * 7;
  sprite.scale.set(glow, glow, 1);
  return sprite;
};

/// A boiling sun: two counter-rotating noise spheres plus a breathing
/// corona. toneMapped:false keeps the disk hot enough to feed the bloom pass.
export const makeSunVisual = (radius: number, color: THREE.Color): OrbitalBodyVisual => {
  const group = new THREE.Group();
  const surface = new THREE.Mesh(
    getUnitSphereGeometry(),
    new THREE.MeshBasicMaterial({
      map: makeSunSurfaceTexture(color, 0x5eed1, false),
      toneMapped: false,
    }),
  );
  surface.scale.setScalar(radius);
  const overlay = new THREE.Mesh(
    getUnitSphereGeometry(),
    new THREE.MeshBasicMaterial({
      map: makeSunSurfaceTexture(color, 0x1c3b7, true),
      transparent: true,
      opacity: 0.45,
      blending: THREE.AdditiveBlending,
      depthWrite: false,
      toneMapped: false,
    }),
  );
  overlay.scale.setScalar(radius * 1.02);
  const corona = makeCoronaSprite(radius, color);
  group.add(surface, overlay, corona);
  const baseGlow = corona.scale.x;
  return {
    group,
    update: (elapsed: number) => {
      surface.rotation.y = elapsed * 0.02;
      overlay.rotation.y = -elapsed * 0.014;
      const pulse = 1 + Math.sin(elapsed * 1.6) * 0.035;
      corona.scale.set(baseGlow * pulse, baseGlow * pulse, 1);
    },
  };
};

// ---------------------------------------------------------------------------
// Planets
// ---------------------------------------------------------------------------

const makePlanetSurfaceTexture = (color: THREE.Color, seed: number) => {
  const canvas = makeCanvas();
  const ctx = canvas.getContext('2d');
  const rng = makeRng(seed);
  if (!ctx) {
    return canvasTexture(canvas);
  }
  const lightStyle = color.clone().lerp(new THREE.Color('#ffffff'), 0.38).getStyle();
  const darkStyle = color.clone().multiplyScalar(0.42).getStyle();
  // The raw map color is too dark as a base fill once it goes through the
  // sRGB decode; lift it so a planet reads at a glance against the void.
  ctx.fillStyle = color.clone().lerp(new THREE.Color('#ffffff'), 0.22).getStyle();
  ctx.fillRect(0, 0, TEXTURE_WIDTH, TEXTURE_HEIGHT);
  // Half the planets get gas-giant banding, the rest stay blotchy.
  if (rng() > 0.45) {
    const bands = 5 + Math.floor(rng() * 7);
    for (let i = 0; i <= bands; i++) {
      const y = (i / bands) * TEXTURE_HEIGHT + (rng() - 0.5) * 6;
      const thickness = (TEXTURE_HEIGHT / bands) * (0.4 + rng() * 0.8);
      ctx.globalAlpha = 0.1 + rng() * 0.16;
      ctx.fillStyle = rng() > 0.5 ? lightStyle : darkStyle;
      ctx.fillRect(0, y - thickness / 2, TEXTURE_WIDTH, thickness);
    }
    ctx.globalAlpha = 1;
  }
  const blotches = 18 + Math.floor(rng() * 18);
  for (let i = 0; i < blotches; i++) {
    const x = rng() * TEXTURE_WIDTH;
    const y = TEXTURE_HEIGHT * (0.14 + rng() * 0.72);
    const radius = 8 + rng() * 36;
    const shade = rng() > 0.5 ? lightStyle : darkStyle;
    drawWrappedBlotch(
      ctx,
      x,
      y,
      radius,
      radius * (0.45 + rng() * 0.5),
      cssA(shade, 0.5),
      cssA(shade, 0),
    );
  }
  // Polar caps.
  const capColor = color.clone().lerp(new THREE.Color('#f4faff'), 0.9).getStyle();
  const capHeight = TEXTURE_HEIGHT * (0.12 + rng() * 0.1);
  for (const top of [true, false]) {
    const gradient = ctx.createLinearGradient(
      0,
      top ? 0 : TEXTURE_HEIGHT,
      0,
      top ? capHeight : TEXTURE_HEIGHT - capHeight,
    );
    gradient.addColorStop(0, cssA(capColor, 0.95));
    gradient.addColorStop(1, cssA(capColor, 0));
    ctx.fillStyle = gradient;
    ctx.fillRect(
      0,
      top ? 0 : TEXTURE_HEIGHT - capHeight,
      TEXTURE_WIDTH,
      capHeight,
    );
  }
  return canvasTexture(canvas);
};

const makeCloudTexture = (seed: number) => {
  const canvas = makeCanvas();
  const ctx = canvas.getContext('2d');
  const rng = makeRng(seed);
  if (ctx) {
    const streaks = 26 + Math.floor(rng() * 22);
    for (let i = 0; i < streaks; i++) {
      const x = rng() * TEXTURE_WIDTH;
      const y = TEXTURE_HEIGHT * (0.18 + rng() * 0.64);
      const radius = 14 + rng() * 46;
      const alpha = 0.16 + rng() * 0.24;
      // Stretched sideways for a zonal-winds look.
      drawWrappedBlotch(
        ctx,
        x,
        y,
        radius,
        radius * (0.28 + rng() * 0.22),
        cssA('#ffffff', alpha),
        cssA('#ffffff', 0),
      );
    }
  }
  return canvasTexture(canvas);
};

/// One shared sphere, a different procedural face per planet: surface
/// texture, a slowly drifting cloud shell and a thin additive atmosphere
/// rim. The star's point light does the day/night terminator for free.
export const makePlanetVisual = (
  radius: number,
  color: THREE.Color,
  seed: number,
): OrbitalBodyVisual => {
  const group = new THREE.Group();
  const rng = makeRng(seed);
  const surface = new THREE.Mesh(
    getUnitSphereGeometry(),
    new THREE.MeshStandardMaterial({
      map: makePlanetSurfaceTexture(color, seed),
      roughness: 0.9,
      metalness: 0.05,
    }),
  );
  surface.scale.setScalar(radius);
  const clouds = new THREE.Mesh(
    getUnitSphereGeometry(),
    new THREE.MeshLambertMaterial({
      map: makeCloudTexture(seed ^ 0x9e3779b9),
      transparent: true,
      depthWrite: false,
    }),
  );
  clouds.scale.setScalar(radius * 1.02);
  const atmosphere = new THREE.Mesh(
    getUnitSphereGeometry(),
    new THREE.MeshBasicMaterial({
      color: color.clone().lerp(new THREE.Color('#9fd8ff'), 0.45),
      transparent: true,
      opacity: 0.26,
      side: THREE.BackSide,
      blending: THREE.AdditiveBlending,
      depthWrite: false,
      toneMapped: false,
    }),
  );
  atmosphere.scale.setScalar(radius * 1.09);
  group.add(surface, clouds, atmosphere);
  // Axial tilt, so a system does not read as a lineup of billiard balls.
  group.rotation.z = (rng() - 0.5) * 0.5;
  const cloudDrift = 0.006 + rng() * 0.012;
  return {
    group,
    update: (elapsed: number) => {
      surface.rotation.y = elapsed * 0.012;
      clouds.rotation.y = elapsed * (0.012 + cloudDrift);
    },
  };
};
