import * as THREE from 'three';
import type { MapObject, PlanetSurface } from '../types';

const TEXTURE_WIDTH = 192;
const TEXTURE_HEIGHT = 96;

export function makePlanetGeometry() {
  return new THREE.SphereGeometry(1, 24, 16);
}

function hashSurfaceKey(key: string) {
  let hash = 2166136261;
  for (let i = 0; i < key.length; i++) {
    hash = Math.imul(hash ^ key.charCodeAt(i), 16777619);
  }
  return hash;
}

function sampleLattice(x: number, y: number, z: number, seed: number) {
  const hash = Math.imul(x, 374761393) ^ Math.imul(y, 668265263) ^ Math.imul(z, 1274126177) ^ seed;
  const mixed = Math.imul(hash ^ (hash >>> 13), 1274126177);
  return ((mixed ^ (mixed >>> 16)) >>> 0) / 4294967295;
}

function surfaceNoise(x: number, y: number, z: number, seed: number) {
  const ix = Math.floor(x);
  const iy = Math.floor(y);
  const iz = Math.floor(z);
  const smooth = (fraction: number) => fraction * fraction * (3 - 2 * fraction);
  const sx = smooth(x - ix);
  const sy = smooth(y - iy);
  const sz = smooth(z - iz);
  const sample = (dy: number, dz: number) => THREE.MathUtils.lerp(
    sampleLattice(ix, iy + dy, iz + dz, seed),
    sampleLattice(ix + 1, iy + dy, iz + dz, seed),
    sx,
  );
  return THREE.MathUtils.lerp(
    THREE.MathUtils.lerp(sample(0, 0), sample(1, 0), sy),
    THREE.MathUtils.lerp(sample(0, 1), sample(1, 1), sy),
    sz,
  );
}

function makeSurfaceTexture(seed: number, color: THREE.Color, surface: PlanetSurface) {
  const pixels = new Uint8Array(TEXTURE_WIDTH * TEXTURE_HEIGHT * 4);
  const deep = color.clone().multiplyScalar(0.35);
  const pale = color.clone().lerp(new THREE.Color('#eee1ce'), 0.42);
  const sea = new THREE.Color('#16335e').lerp(color, 0.17);
  const shallows = new THREE.Color('#5a9ba8');
  const land = new THREE.Color('#5f7947').lerp(color, 0.21);
  const highlands = new THREE.Color('#a59665');
  const ice = new THREE.Color('#d9e7ec');
  const landTint = new THREE.Color();
  const tint = new THREE.Color();
  const rgb = { r: 0, g: 0, b: 0 };

  // Sample a continuous field on a sphere so the texture wraps at the meridian.
  for (let row = 0; row < TEXTURE_HEIGHT; row++) {
    const latitude = Math.PI * ((row + 0.5) / TEXTURE_HEIGHT - 0.5);
    const horizontal = Math.cos(latitude);
    const y = Math.sin(latitude);
    for (let column = 0; column < TEXTURE_WIDTH; column++) {
      const longitude = 2 * Math.PI * (column + 0.5) / TEXTURE_WIDTH;
      const x = horizontal * Math.cos(longitude);
      const z = horizontal * Math.sin(longitude);
      const broad = surfaceNoise(x * 3.2, y * 3.2, z * 3.2, seed);
      const local = surfaceNoise(x * 8, y * 8, z * 8, seed ^ 1013);
      const grain = surfaceNoise(x * 24, y * 24, z * 24, seed ^ 2719);
      if (surface === 'gas_giant') {
        const flow = latitude * 18 + broad * 1.75 + local * 0.52;
        const belts = 0.5 + Math.sin(flow) * 0.33 + Math.sin(flow * 2.35) * 0.12;
        tint.copy(deep).lerp(pale, belts).lerp(color, grain * 0.22);
      } else if (surface === 'oceanic') {
        const elevation = broad * 0.77 + local * 0.18 + grain * 0.05;
        const coast = THREE.MathUtils.smoothstep(elevation, 0.5, 0.56);
        const polar = THREE.MathUtils.smoothstep(Math.abs(y) + local * 0.09, 0.87, 0.99);
        landTint.copy(land).lerp(highlands, THREE.MathUtils.smoothstep(elevation, 0.57, 0.79));
        tint.copy(sea).lerp(shallows, coast).lerp(
          landTint,
          THREE.MathUtils.smoothstep(elevation, 0.54, 0.575),
        ).lerp(ice, polar);
      } else {
        const relief = (0.72 * broad + 0.21 * local + 0.07 * grain - 0.5) * 2.1 + 0.5;
        const strength = THREE.MathUtils.clamp(relief, 0, 1);
        if (strength < 0.5) {
          tint.copy(deep).lerp(color, strength * 2);
        } else {
          tint.copy(color).lerp(pale, (strength - 0.5) * 2);
        }
      }
      tint.getRGB(rgb, THREE.SRGBColorSpace);
      const offset = (row * TEXTURE_WIDTH + column) * 4;
      pixels[offset] = Math.round(rgb.r * 255);
      pixels[offset + 1] = Math.round(rgb.g * 255);
      pixels[offset + 2] = Math.round(rgb.b * 255);
      pixels[offset + 3] = 255;
    }
  }

  const texture = new THREE.DataTexture(pixels, TEXTURE_WIDTH, TEXTURE_HEIGHT);
  texture.colorSpace = THREE.SRGBColorSpace;
  texture.wrapS = THREE.RepeatWrapping;
  texture.magFilter = THREE.LinearFilter;
  texture.minFilter = THREE.LinearMipmapLinearFilter;
  texture.generateMipmaps = true;
  texture.needsUpdate = true;
  return texture;
}

function makeAtmosphere(
  geometry: THREE.SphereGeometry,
  radius: number,
  atmosphereRadius: number,
  seed: number,
  color: THREE.Color,
  lightDirection: THREE.Vector3,
) {
  const scale = atmosphereRadius / radius;
  const { h } = color.getHSL({ h: 0, s: 0, l: 0 }, THREE.SRGBColorSpace);
  const hue = h + (sampleLattice(0, 1, 0, seed) - 0.5) * 0.12;
  const tint = new THREE.Color().setHSL(hue, 0.8, 0.69, THREE.SRGBColorSpace);

  const material = new THREE.ShaderMaterial({
    // The exit face is visible from either side of the boundary. Opaque ships
    // and the faceted surface already occupy the depth buffer in front of it.
    side: THREE.BackSide,
    transparent: true,
    depthWrite: false,
    toneMapped: false,
    uniforms: {
      planetRadius: { value: radius },
      thickness: { value: scale - 1 },
      tint: { value: tint },
      planetLight: { value: lightDirection },
    },
    vertexShader: /* glsl */ `
      uniform float planetRadius;
      varying vec3 viewPosition;
      varying vec3 centre;

      void main() {
        vec4 vertex = modelViewMatrix * vec4(position, 1.0);
        viewPosition = vertex.xyz / planetRadius;
        centre = modelViewMatrix[3].xyz / planetRadius;
        gl_Position = projectionMatrix * vertex;
      }
    `,
    fragmentShader: /* glsl */ `
      uniform float thickness;
      uniform vec3 tint;
      uniform vec3 planetLight;
      varying vec3 viewPosition;
      varying vec3 centre;

      void main() {
        // Closest point on the forward ray, clamped to the eye when looking out.
        vec3 ray = normalize(viewPosition);
        vec3 radial = ray * max(dot(centre, ray), 0.0) - centre;
        float altitude = (length(radial) - 1.0) / thickness;
        float haze = 1.0 - smoothstep(0.0, 1.0, altitude);
        float rim = 1.0 - smoothstep(0.0, 0.22, altitude);
        float day = smoothstep(-0.8, 0.8, dot(radial, planetLight));
        float alpha = (0.21 * haze + 0.16 * rim) * mix(0.55, 1.0, day);
        alpha *= smoothstep(0.0, 0.6, length(viewPosition));
        gl_FragColor = vec4(tint, alpha);
        #include <colorspace_fragment>
      }
    `,
  });
  const shell = new THREE.Mesh(geometry, material);
  shell.scale.setScalar(scale);
  shell.raycast = () => undefined;
  return shell;
}

export function makeOrbitalPlanet(
  object: MapObject,
  radius: number,
  color: THREE.Color,
  geometry: THREE.SphereGeometry,
) {
  const seed = object.planet_surface_seed ??
    hashSurfaceKey(`${object.system_id ?? ''}/${object.name || object.id}`);
  const map = makeSurfaceTexture(seed, color, object.planet_surface ?? 'rocky');
  const lightDirection = new THREE.Vector3(-0.5, 0.8, 0.5).normalize();
  const material = new THREE.MeshBasicMaterial({ map, toneMapped: false });

  // Light the facets from the planet's orbit centre without changing the scene lights.
  material.onBeforeCompile = (shader) => {
    shader.uniforms.planetLight = { value: lightDirection };
    shader.vertexShader = 'varying vec3 planetViewPosition;\n' + shader.vertexShader.replace(
      '#include <project_vertex>',
      '#include <project_vertex>\nplanetViewPosition = mvPosition.xyz;',
    );
    shader.fragmentShader = (
      'uniform vec3 planetLight;\nvarying vec3 planetViewPosition;\n' + shader.fragmentShader
    ).replace('#include <map_fragment>', /* glsl */ `
      #include <map_fragment>
      vec3 facetNormal = normalize(cross(dFdx(planetViewPosition), dFdy(planetViewPosition)));
      float day = smoothstep(-0.14, 0.9, dot(facetNormal, planetLight));
      diffuseColor.rgb *= mix(vec3(0.19, 0.22, 0.31), vec3(1.05, 0.99, 0.92), day);
    `);
  };

  const mesh = new THREE.Mesh(geometry, material);
  mesh.scale.setScalar(radius);
  const atmosphereRadius = object.atmosphere_radius;
  if (atmosphereRadius != null && atmosphereRadius > radius) {
    mesh.add(makeAtmosphere(geometry, radius, atmosphereRadius, seed, color, lightDirection));
  }
  return { mesh, lightDirection };
}
