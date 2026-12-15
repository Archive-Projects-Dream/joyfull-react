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

// One vertex program shared by the photosphere and the corona shell:
// object-space position for a stable noise domain, view-space normal and
// position for the limb math.
const SUN_VERTEX = /* glsl */ `
varying vec3 vObjPos;
varying vec3 vNormalView;
varying vec3 vViewPos;

void main() {
  vObjPos = normalize(position);
  vNormalView = normalize(normalMatrix * normal);
  vec4 mvPosition = modelViewMatrix * vec4(position, 1.0);
  vViewPos = mvPosition.xyz;
  gl_Position = projectionMatrix * mvPosition;
}
`;

// Photosphere: animated fBm value noise (two coupled layers plus a slow
// per-octave domain swirl, in the spirit of the well-known shader suns),
// sunspots from the deep tail of the cell field, and limb darkening. The
// output is authored to sit under the bloom threshold almost everywhere,
// so the star reads correctly with the bloom pass disabled: the glow is
// carried by the corona shell and the halo sprite, not by post-processing.
const SUN_SURFACE_FRAGMENT = /* glsl */ `
uniform float uTime;
uniform int uOctaves;
uniform vec3 uBase;
uniform vec3 uEmber;
uniform vec3 uHighlight;

varying vec3 vObjPos;
varying vec3 vNormalView;
varying vec3 vViewPos;

float hash3(vec3 p) {
  return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453123);
}

float vnoise(vec3 p) {
  vec3 i = floor(p);
  vec3 f = fract(p);
  vec3 u = f * f * (3.0 - 2.0 * f);
  return mix(
    mix(
      mix(hash3(i), hash3(i + vec3(1.0, 0.0, 0.0)), u.x),
      mix(hash3(i + vec3(0.0, 1.0, 0.0)), hash3(i + vec3(1.0, 1.0, 0.0)), u.x),
      u.y),
    mix(
      mix(hash3(i + vec3(0.0, 0.0, 1.0)), hash3(i + vec3(1.0, 0.0, 1.0)), u.x),
      mix(hash3(i + vec3(0.0, 1.0, 1.0)), hash3(i + vec3(1.0, 1.0, 1.0)), u.x),
      u.y),
    u.z);
}

float fbm(vec3 p) {
  float value = 0.0;
  float amplitude = 0.52;
  // Per-octave swirl: the domain slowly rotates, so the pattern boils
  // instead of sliding in a straight line.
  float ax = uTime * 0.0045;
  float ay = uTime * 0.0012;
  float az = uTime * 0.0026;
  mat3 twist = mat3(
    1.0, 0.0, 0.0,
    0.0, cos(ax), -sin(ax),
    0.0, sin(ax), cos(ax)
  ) * mat3(
    cos(ay), 0.0, sin(ay),
    0.0, 1.0, 0.0,
    -sin(ay), 0.0, cos(ay)
  ) * mat3(
    cos(az), -sin(az), 0.0,
    sin(az), cos(az), 0.0,
    0.0, 0.0, 1.0
  );
  for (int i = 0; i < 4; ++i) {
    if (i >= uOctaves) break;
    value += amplitude * vnoise(p);
    p = twist * p * 2.03;
    amplitude *= 0.55;
  }
  return value;
}

void main() {
  // Large convection cells: the slow layer that also decides the sunspots.
  float cells = fbm(vObjPos * 2.2 + vec3(0.0, uTime * 0.016, 0.0));
  // Granulation warped by the cells: the layer that reads as the boiling
  // surface.
  float grain = fbm(vObjPos * 5.6 + cells * 1.9 + vec3(uTime * 0.021, 0.0, -uTime * 0.013));

  float heat = smoothstep(0.16, 0.74, grain);
  vec3 color = mix(uEmber, uBase, heat);
  float flare = smoothstep(0.60, 0.90, grain);
  color = mix(color, uHighlight, flare * 0.85);

  // Sunspots: the rare deep valleys of the cell field; dark regions that
  // evolve over tens of seconds instead of popping.
  float spot = 1.0 - smoothstep(0.16, 0.30, cells);
  color = mix(color, uEmber * 0.5, spot * 0.8);

  // Limb darkening: dimmer and redder towards the edge, like a real
  // photosphere, and never a flat white disc.
  float facing = clamp(dot(normalize(vNormalView), normalize(-vViewPos)), 0.0, 1.0);
  float rim = 1.0 - facing;
  color *= 1.0 - 0.40 * rim * rim;
  color = mix(color, color * vec3(1.07, 0.63, 0.42), rim * 0.5);

  gl_FragColor = vec4(color, 1.0);
}
`;

// Corona: a thin BackSide shell hugging the limb, additive so it reads as
// light. It only shades the few pixels of the annulus outside the
// photosphere silhouette, so it stays cheap at any zoom level.
const SUN_CORONA_FRAGMENT = /* glsl */ `
uniform float uTime;
uniform vec3 uColor;

varying vec3 vNormalView;
varying vec3 vViewPos;

void main() {
  // BackSide draws the far hemisphere: its outward normals point away from
  // the camera, so -dot(...) is 0 at the outer silhouette and about 0.5
  // where the ring meets the photosphere edge. Brightest at the limb,
  // fading outward.
  float facing = clamp(-dot(normalize(vNormalView), normalize(-vViewPos)), 0.0, 1.0);
  float ring = pow(facing, 1.45);
  // A slow shimmer travelling around the edge instead of a uniform pulse.
  ring *= 0.82 + 0.18 * sin(uTime * 0.55 + facing * 14.0);
  gl_FragColor = vec4(uColor * ring * 0.62, 1.0);
}
`;

// The soft halo: one additive sprite, bounded at about 3.6 photosphere
// radii, so the star still reads as a glowing point at system scale
// without veiling half the map. The core stays clear for the shell ring
// and the disc itself.
const makeSunHaloSprite = (radius: number, tint: THREE.Color) => {
  const size = 128;
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = size;
  const ctx = canvas.getContext('2d');
  const style = tint.getStyle();
  if (ctx) {
    const half = size / 2;
    const gradient = ctx.createRadialGradient(half, half, 0, half, half, half);
    gradient.addColorStop(0, cssA(style, 0));
    gradient.addColorStop(0.24, cssA(style, 0));
    gradient.addColorStop(0.32, cssA(style, 0.34));
    gradient.addColorStop(0.5, cssA(style, 0.18));
    gradient.addColorStop(0.75, cssA(style, 0.07));
    gradient.addColorStop(1, cssA(style, 0));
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
  const halo = radius * 3.6;
  sprite.scale.set(halo, halo, 1);
  return sprite;
};

/// A living sun: an animated fBm shader photosphere with sunspots and limb
/// darkening, a thin corona shell at the limb and a bounded soft halo. The
/// look is self-contained: it does not lean on the bloom pass, and all
/// three parts ride the existing renderer and scene graph. update() doubles
/// as a small performance governor: sustained slow frames step the noise
/// octave budget down (4 -> 3 -> 2) and drop the corona shell at the bottom
/// tier, so the star degrades gracefully on weak GPUs instead of stuttering.
export const makeSunVisual = (radius: number, color: THREE.Color): OrbitalBodyVisual => {
  const group = new THREE.Group();
  const base = color.clone();
  const ember = base.clone().lerp(new THREE.Color('#401002'), 0.78);
  const highlight = base.clone().lerp(new THREE.Color('#ffeec6'), 0.7);
  const haloTint = base.clone().lerp(new THREE.Color('#ffe3ad'), 0.55);

  // Shared uniform objects: one write per frame updates every program.
  const uTime = { value: 0 };
  const uOctaves = { value: 4 };

  const surface = new THREE.Mesh(
    getUnitSphereGeometry(),
    new THREE.ShaderMaterial({
      uniforms: {
        uTime,
        uOctaves,
        uBase: { value: base },
        uEmber: { value: ember },
        uHighlight: { value: highlight },
      },
      vertexShader: SUN_VERTEX,
      fragmentShader: SUN_SURFACE_FRAGMENT,
    }),
  );
  surface.scale.setScalar(radius);

  const shell = new THREE.Mesh(
    getUnitSphereGeometry(),
    new THREE.ShaderMaterial({
      uniforms: { uTime, uColor: { value: haloTint } },
      vertexShader: SUN_VERTEX,
      fragmentShader: SUN_CORONA_FRAGMENT,
      transparent: true,
      depthWrite: false,
      blending: THREE.AdditiveBlending,
      side: THREE.BackSide,
    }),
  );
  shell.scale.setScalar(radius * 1.16);

  const halo = makeSunHaloSprite(radius, haloTint);
  group.add(surface, shell, halo);
  const baseHalo = halo.scale.x;

  // --- performance governor state ---
  let lastClock: number | undefined;
  let frameAvg = 16.7;
  let slowFrames = 0;
  let holdUntil = 0;
  let octaves = 4;

  return {
    group,
    update: (clock: number) => {
      uTime.value = clock;
      // Gentle breathing, slower and calmer than the old flutter.
      const breathe = 1 + Math.sin(clock * 0.35) * 0.02;
      halo.scale.set(baseHalo * breathe, baseHalo * breathe, 1);

      if (lastClock === undefined) {
        lastClock = clock;
        return;
      }
      // The scene clock is clamped at 50 ms per frame on the outside; cap
      // harder here so a single stall cannot skew the average.
      const frameMs = Math.min(Math.max(clock - lastClock, 0) * 1000, 66);
      lastClock = clock;
      if (frameMs <= 2) return;
      frameAvg += (frameMs - frameAvg) * 0.08;
      if (clock < holdUntil) return;
      if (frameAvg > 28) {
        slowFrames++;
        if (slowFrames > 120) {
          slowFrames = 0;
          octaves = Math.max(2, octaves - 1);
          uOctaves.value = octaves;
          shell.visible = octaves > 2;
          holdUntil = clock + 3;
        }
      } else if (frameAvg < 22) {
        slowFrames = 0;
      }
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
