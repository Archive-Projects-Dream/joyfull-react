// Run from the repository with: node _horizon/assets/orbital/stations/generate.mjs
import { writeFile } from 'node:fs/promises';
import { createRequire } from 'node:module';
import { pathToFileURL } from 'node:url';

const require = createRequire(new URL('../../../../tgui/package.json', import.meta.url));
const THREE = await import(new URL('./three.module.js', pathToFileURL(require.resolve('three'))));
const { GLTFExporter } = await import(pathToFileURL(require.resolve('three/addons/exporters/GLTFExporter.js')));
const { mergeGeometries, mergeVertices } = await import(pathToFileURL(require.resolve('three/addons/utils/BufferGeometryUtils.js')));

globalThis.FileReader ??= class FileReader {
  readAsArrayBuffer(blob) {
    blob.arrayBuffer().then((result) => {
      this.result = result;
      this.onloadend?.();
    });
  }
};

function finish(name, color, metalness = 0.18, emissive = '#000000') {
  return new THREE.MeshStandardMaterial({
    name, color, metalness, roughness: 0.76, emissive,
  });
}

const hull = finish('Warm ceramic cladding', '#a6a59d');
const deck = finish('Blue-gray armor', '#64788a');
const frame = finish('Structural steel', '#354355', 0.28);
const shadow = finish('Dock interiors', '#182130');
const rust = finish('Oxide-painted panels', '#a95332');
const safety = finish('Hazard markings', '#d2a84d');
const glass = finish('Observation glazing', '#244657', 0.22, '#143849');
const blue = finish('Cold work lights', '#95d8e6', 0, '#4f9ba9');
const amber = finish('Amber beacons', '#f4ad5b', 0, '#bc6023');
const cargo = finish('Freight modules', '#477e7c');
const rock = finish('Asteroid regolith', '#665950', 0);

function add(parent, geometry, material, x, y, z) {
  const mesh = new THREE.Mesh(geometry, material);
  mesh.position.set(x, y, z);
  parent.add(mesh);
  return mesh;
}

function block(parent, w, h, d, x, y, z, material) {
  return add(parent, new THREE.BoxGeometry(w, h, d), material, x, y, z);
}

function drum(parent, top, base, height, x, y, z, material, sides = 10) {
  return add(parent, new THREE.CylinderGeometry(top, base, height, sides), material, x, y, z);
}

function plate(parent, w, h, d, x, y, z, material, bevel = 1) {
  const c = Math.min(bevel, w * 0.19, d * 0.19);
  const edge = Math.min(c * 0.55, h * 0.23);
  const rim = (inset, y) => {
    const a = w / 2 - inset;
    const b = d / 2 - inset;
    const cut = Math.max(c - inset * 0.6, c * 0.5);
    return [
      [-a + cut, -b], [a - cut, -b], [a, -b + cut], [a, b - cut],
      [a - cut, b], [-a + cut, b], [-a, b - cut], [-a, -b + cut],
    ].map(([x, z]) => [x, y, z]);
  };
  const rings = [rim(edge, -h / 2), rim(0, -h / 2 + edge), rim(0, h / 2 - edge), rim(edge, h / 2)];
  const vertices = [];
  for (let level = 0; level < 3; level++) {
    for (let i = 0; i < 8; i++) {
      const j = (i + 1) % 8;
      const low = rings[level];
      const high = rings[level + 1];
      vertices.push(...low[i], ...high[j], ...low[j], ...low[i], ...high[i], ...high[j]);
    }
  }
  for (let i = 1; i < 7; i++) {
    vertices.push(...rings[0][0], ...rings[0][i], ...rings[0][i + 1]);
    vertices.push(...rings[3][0], ...rings[3][i + 1], ...rings[3][i]);
  }
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(vertices, 3));
  geometry.computeVertexNormals();
  return add(parent, geometry, material, x, y, z);
}

const up = new THREE.Vector3(0, 1, 0);

function beam(parent, start, end, width, material = frame) {
  const first = new THREE.Vector3(...start);
  const delta = new THREE.Vector3(...end).sub(first);
  const centre = first.addScaledVector(delta, 0.5);
  const part = block(parent, width, delta.length(), width, ...centre.toArray(), material);
  part.quaternion.setFromUnitVectors(up, delta.normalize());
}

function dockFrame(parent, width, height, depth, x, y, z) {
  const wall = 1.15;
  for (const sign of [-1, 1]) {
    block(parent, wall, height, depth, x + sign * (width - wall) / 2, y, z, frame);
    block(parent, width, wall, depth, x, y + sign * (height - wall) / 2, z, deck);
    block(parent, 0.35, height * 0.55, 0.3, x + sign * (width - wall * 3) / 2, y, z + depth / 2, amber);
  }
  block(parent, width * 0.58, 0.36, 0.35, x, y + height / 2 - 0.2, z + depth / 2, safety);
}

function mainStation(parent) {
  // An offset command tower, a dense service district and a detached utility block.
  plate(parent, 46, 8, 24, 11, -1, 0, frame, 4);
  plate(parent, 34, 7, 25, 16, 5, 0, hull, 3);
  plate(parent, 23, 5, 16, 14, 10, -5, deck, 2.5);
  plate(parent, 14, 8, 14, 23, -6.5, 4, deck, 2);
  plate(parent, 12, 12, 10, 25, 14, -5, frame, 2);
  plate(parent, 9, 8, 8, 27, 21, -6, hull, 1.6);
  plate(parent, 7, 2.5, 10, 27, 25.8, -5.3, glass, 1);
  beam(parent, [25, 25.5, -6], [25, 31, -8], 0.54, hull);
  block(parent, 1.1, 1.1, 1.1, 25, 31, -8, amber);
  block(parent, 2.6, 8.7, 0.36, 28.5, 15, 0.03, rust);

  plate(parent, 19, 13, 19, -31, -0.5, -1, deck, 3);
  plate(parent, 15, 3, 17, -31, 7, -1, hull, 2);
  plate(parent, 10, 2.7, 8, -34, 9, -4, frame, 1);
  plate(parent, 12, 4, 12, -32, -8.5, 1, shadow, 2);
  drum(parent, 5, 5.3, 3.2, -31, -1.6, 9.7, frame, 12).rotation.x = Math.PI / 2;
  drum(parent, 3.1, 3.1, 0.55, -31, -1.6, 11.5, rust, 12).rotation.x = Math.PI / 2;
  drum(parent, 1.8, 2.3, 0.8, -31, -1.6, 11.9, shadow, 10).rotation.x = Math.PI / 2;
  block(parent, 6, 0.4, 7, -28, 8.53, 1, deck);
  block(parent, 2.7, 0.38, 6, -33, 8.53, 1.2, rust);
  for (const z of [-5, 5]) {
    beam(parent, [-24, -2, z], [-9, -2, z], 2.3);
    beam(parent, [-22, 3, z], [-7, 3, z], 1.0, hull);
    for (const x of [-21, -16, -11]) {
      beam(parent, [x, -2, z], [x + 4, 3, z], 0.7);
    }
  }
  for (const x of [-3, 7, 17, 27]) {
    dockFrame(parent, 7, 4.8, 5.2, x, 0.6, 12);
    block(parent, 6, 0.52, 4, x, -1.7, 16, frame);
    block(parent, 0.36, 0.12, 3.5, x + 1.8, -1.39, 16, blue);
    block(parent, 5.5, 0.72, 0.44, x, 5.8, 12.62, rust);
    block(parent, 5.4, 0.32, 3.6, x, 8.57, 8.8, x === -3 ? frame : deck);
    block(parent, 4.2, 0.36, 0.62, x, 8.66, 10.1, x === 17 ? amber : rust);
  }
  for (const x of [3, 13, 21]) {
    block(parent, 5, 0.4, 3.3, x, 12.46, -3.1, shadow);
    for (let vane = 0; vane < 3; vane++) {
      block(parent, 0.42, 0.52, 3.1, x - 1.7 + vane * 1.7, 12.51, -3.1, frame);
    }
  }
  for (const z of [-8, 0, 8]) {
    block(parent, 0.3, 1.25, 3.6, 34.15, 5, z, glass);
    block(parent, 3.8, 0.27, 0.55, -34, 6, z + 1, safety);
  }
  for (const x of [3, 12, 21, 30]) {
    beam(parent, [x, -4.4, 9], [x, -2.2, 12.2], 0.64, deck);
    block(parent, 2.4, 0.27, 0.53, x, 8.58, -10.6, safety);
  }
}

function shipyard(parent) {
  // Low workshops and gantries frame a gap wide enough to read as a dry dock.
  plate(parent, 15, 9, 29, -26, 0, 0, deck, 3);
  plate(parent, 11, 6, 13, -27, 6, -8, hull, 2.5);
  plate(parent, 10, 4.7, 12, -26, 5, 9, frame, 2);
  plate(parent, 9, 3, 15, -33, -2, 6, shadow, 1.6);
  for (const z of [-11.5, 11.5]) {
    beam(parent, [-20, -3, z], [26, -3, z], 1.8, deck);
    beam(parent, [-20, 6, z], [26, 6, z], 1.3, frame);
    beam(parent, [-19, -3, z + Math.sign(z) * 2.5], [26, -3, z], 0.75, hull);
    for (const x of [-19, -10, -1, 8, 17, 26]) {
      beam(parent, [x, -3, z], [x, 6, z], 0.85);
      if (x < 26) beam(parent, [x, -3, z], [x + 9, 6, z], 0.58, deck);
      block(parent, 3.6, 1.25, 2.8, x, 6, z, safety);
      block(parent, 1.5, 0.8, 0.45, x, -1.7, z - Math.sign(z) * 0.68, amber);
    }
    plate(parent, 12, 5, 5, -12, -1.4, z + Math.sign(z) * 3, frame, 1);
    plate(parent, 7, 3.7, 5, 16, -1.9, z + Math.sign(z) * 2, deck, 0.9);
  }
  for (const x of [-12, 8]) {
    beam(parent, [x, 8.8, -11.5], [x, 8.8, 11.5], 1.6, safety);
    for (const z of [-11.5, 11.5]) beam(parent, [x, 5.8, z], [x, 8.8, z], 1.25);
    block(parent, 2.1, 2.2, 3.7, x, 7.6, x > 0 ? 3 : -3, frame);
  }
  block(parent, 8, 0.9, 0.5, -26, 7.5, 15.1, blue);
}

function fuelDepot(parent) {
  // Four upright vessels around an exposed service manifold.
  plate(parent, 16, 5.5, 15, 0, -0.5, 0, deck, 3);
  drum(parent, 3.7, 5.4, 8, 0, 4, 0, frame, 8);
  drum(parent, 3.1, 3.8, 2, 0, 8, 0, hull, 8);
  for (const x of [-8, 8]) {
    for (const z of [-7, 7]) {
      const y = z < 0 ? 0.8 : -0.2;
      const size = z < 0 ? 3.8 : 3.2;
      drum(parent, size * 0.82, size, 1.7, x, y + 5.1, z, rust);
      drum(parent, size, size, 9, x, y, z, hull);
      drum(parent, size, size * 0.72, 1.7, x, y - 5.1, z, deck);
      for (const bandY of [-3.6, 3.6]) {
        drum(parent, size + 0.14, size + 0.14, 0.79, x, y + bandY, z, safety);
      }
      beam(parent, [x, y - 5.8, z], [0, -5.8, 0], 0.81, frame);
      beam(parent, [x, y + 4.3, z * 0.55], [x * 0.45, 4.3, z * 0.24], 0.74, rust);
    }
  }
  plate(parent, 6.8, 2.4, 9, 0, 0.2, 10, frame, 1);
  dockFrame(parent, 6.5, 4.2, 2.4, 0, 0.6, 15.2);
  beam(parent, [0, 8.8, 0], [0, 11.2, 0], 0.62, deck);
  block(parent, 1, 0.6, 1, 0, 11.2, 0, amber);
}

function miningOutpost(parent) {
  const geometry = new THREE.IcosahedronGeometry(17, 1);
  const positions = geometry.attributes.position;
  for (let i = 0; i < positions.count; i++) {
    const x = positions.getX(i);
    const y = positions.getY(i);
    const z = positions.getZ(i);
    const warp = 1 + 0.14 * Math.sin(x * 0.57 + z * 0.31) * Math.cos(y * 0.49 - z * 0.2);
    positions.setXYZ(i, x * warp * 1.22, y * warp * 0.76, z * warp * 0.84);
  }
  geometry.computeVertexNormals();
  add(parent, geometry, rock, -7, -3, -1).rotation.y = 0.38;
  plate(parent, 13, 4.5, 10.5, 1, 5.1, 8.5, deck, 2);
  plate(parent, 8, 5.6, 7, -1, 8.5, 7, hull, 1.5);
  plate(parent, 5.3, 4.2, 5, 5.4, 7.5, 5, rust, 0.8);
  for (const z of [6, 12]) {
    beam(parent, [4.5, 4, z], [18, 4, z], 1.25);
    beam(parent, [6, 0.5, z], [15, 4, z], 0.64, deck);
  }
  plate(parent, 8, 1.3, 10, 17, 4, 9, frame, 1.2);
  dockFrame(parent, 6.4, 3.25, 2.5, 17, 6.15, 11);
  for (const x of [-4, 1, 7]) block(parent, 2.5, 0.5, 0.5, x, 6.25, 13.95, amber);
}

function rimSegment(parent, inner, outer, depth, start, end, steps, material) {
  const data = [];
  const quad = (a, b, c, d) => data.push(...a, ...b, ...c, ...a, ...c, ...d);
  const corners = (angle) => [[outer, -1], [outer, 1], [inner, 1], [inner, -1]]
    .map(([r, side]) => [r * Math.cos(angle), r * Math.sin(angle), depth * side / 2]);
  let low = corners(start);
  const first = low;
  for (let i = 1; i <= steps; i++) {
    const high = corners(start + (end - start) * i / steps);
    for (let edge = 0; edge < 4; edge++) {
      const next = (edge + 1) % 4;
      quad(low[edge], high[edge], high[next], low[next]);
    }
    low = high;
  }
  if (end - start < Math.PI * 2 - 0.001) {
    quad(first[0], first[1], first[2], first[3]);
    quad(low[3], low[2], low[1], low[0]);
  }
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(data, 3));
  geometry.computeVertexNormals();
  return add(parent, geometry, material, 0, 0, 0);
}

function radarOutpost(parent) {
  const array = new THREE.Group();
  array.rotation.set(-0.19, 0.28, 0.21);
  parent.add(array);
  rimSegment(array, 13.2, 15, 3.1, 0, Math.PI * 2, 32, frame);
  rimSegment(array, 12.9, 13.4, 1, 0, Math.PI * 2, 24, safety).position.z = 1.16;
  for (let i = 0; i < 5; i++) {
    const angle = i * Math.PI * 2 / 5;
    const x = Math.cos(angle);
    const y = Math.sin(angle);
    beam(array, [x * 3.1, y * 3.1, 0], [x * 13.4, y * 13.4, 0], 0.9, deck);
    rimSegment(array, 13.6, 15.5, 3.45, angle - 0.2, angle + 0.22, 3, hull);
    block(array, 0.7, 0.7, 0.45, x * 14.3, y * 14.3, 1.8, blue);
  }
  drum(array, 3.9, 4.5, 4.7, 0, 0, 0, deck).rotation.x = Math.PI / 2;
  drum(array, 1.7, 2.7, 5.8, 0, 0, 3.8, frame, 8).rotation.x = Math.PI / 2;
  beam(array, [0, 0, 3], [0, 0, 10.7], 0.8, hull);
  block(array, 0.9, 0.9, 0.9, 0, 0, 10.7, blue);
  plate(array, 7, 4, 5.5, -9.5, -10.5, -2.3, frame, 1.2);
}

function tradeOutpost(parent) {
  // A low three-arm cargo hub with one wide public berth.
  drum(parent, 6.2, 7.1, 5.7, 0, 0, 0, cargo, 6);
  drum(parent, 4.7, 5.4, 1.6, 0, 3.5, 0, hull, 6);
  drum(parent, 7.15, 6.9, 0.58, 0, 0.5, 0, blue, 6);
  for (let i = 0; i < 3; i++) {
    const arm = new THREE.Group();
    arm.rotation.y = Math.PI * 2 * i / 3 + 0.34;
    parent.add(arm);
    const length = i === 1 ? 17 : 13;
    plate(arm, 8, 1.8, length, 0, -0.9, 6 + length / 2, frame, 1.4);
    plate(arm, 3.7, 3.15, 7.5, -1.7, 1.2, 10.9, i === 1 ? hull : cargo, 0.75);
    for (const z of [8.2, 11, 13.6]) {
      block(arm, 0.25, 2.6, 0.43, -3.56, 1.1, z, deck);
    }
    for (const x of [-2.7, 2.7]) {
      block(arm, 0.39, 0.23, 4.6, x, 0.14, length + 3, x > 0 ? safety : blue);
    }
    if (i === 1) plate(arm, 9.5, 1.7, 5, 0, -0.7, length + 4.8, deck, 1.2);
  }
}

const models = {
  horizon: mainStation,
  shipyard,
  fuel: fuelDepot,
  mining: miningOutpost,
  radar: radarOutpost,
  trade: tradeOutpost,
};

const exporter = new GLTFExporter();
for (const [name, build] of Object.entries(models)) {
  const source = new THREE.Group();
  build(source);
  source.updateMatrixWorld(true);
  const center = new THREE.Box3().setFromObject(source).getCenter(new THREE.Vector3());
  const partsByMaterial = new Map();
  let radius = 0;
  const vertex = new THREE.Vector3();
  source.traverse((part) => {
    if (!part.isMesh) return;
    const geometry = part.geometry.index ? part.geometry.toNonIndexed() : part.geometry.clone();
    geometry.deleteAttribute('uv');
    geometry.applyMatrix4(part.matrixWorld).translate(-center.x, -center.y, -center.z);
    for (let i = 0; i < geometry.attributes.position.count; i++) {
      radius = Math.max(radius, vertex.fromBufferAttribute(geometry.attributes.position, i).length());
    }
    if (!partsByMaterial.has(part.material)) partsByMaterial.set(part.material, []);
    partsByMaterial.get(part.material).push(geometry);
  });
  const scene = new THREE.Scene();
  scene.name = `Horizon-Dream orbital station — ${name}`;
  let triangles = 0;
  for (const [material, parts] of partsByMaterial) {
    const geometry = mergeVertices(mergeGeometries(parts));
    geometry.scale(1 / radius, 1 / radius, 1 / radius);
    triangles += geometry.index.count / 3;
    scene.add(new THREE.Mesh(geometry, material));
  }
  const buffer = Buffer.from(await exporter.parseAsync(scene, { binary: true }));
  await writeFile(new URL(`${name}.glb`, import.meta.url), buffer);
  console.log(`${name}.glb: ${triangles} triangles, ${buffer.length} bytes`);
}
