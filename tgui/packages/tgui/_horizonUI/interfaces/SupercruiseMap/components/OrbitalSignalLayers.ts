// [HORIZON-EDIT] orbital-signals
import * as THREE from 'three';
import type { AimAngles, MapObject } from '../types';

export interface SignalLayers {
  radar: boolean;
  beacon: boolean;
  transponders: boolean;
  bearings: boolean;
  tightbeam: boolean;
}

export interface SignalView {
  radarRange: number;
  sectorRange?: number;
  sectors?: AimAngles[];
  beaconRange: number;
  bearingRange: number;
  bearings: [number, number, number][];
  tightbeamRange: number;
  manualAim?: AimAngles;
}

// Match the perspective camera's 720-unit distance at 1x.
export function coverageZoom(radius: number) {
  return radius > 0 ? Math.max(0.045, 720 / (radius * 2.85)) : 1;
}

export function canAimTightbeam(origin: MapObject, target: MapObject, range: number) {
  if (origin.id === target.id) return false;
  const distance = Math.hypot(target.position_x - origin.position_x,
    target.position_y - origin.position_y, target.position_z - origin.position_z);
  return distance > 0 && distance <= range;
}

// Orbital angles use +X as zero and +Z as the vertical. Use the same
// conversion for a clicked map point, a selected contact and a local mount.
export function aimAngles(x: number, y: number, z: number): AimAngles | undefined {
  if (!Math.hypot(x, y, z)) return;
  const az = Math.round(THREE.MathUtils.radToDeg(Math.atan2(y, x)) * 10);
  const el = Math.round(THREE.MathUtils.radToDeg(Math.atan2(z, Math.hypot(x, y))) * 10);
  return [((az + 3600) % 3600) / 10, el / 10];
}

export function aimAxis(out: THREE.Vector3, [azimuth, elevation]: AimAngles) {
  const az = THREE.MathUtils.degToRad(azimuth);
  const el = THREE.MathUtils.degToRad(elevation);
  return out.set(Math.cos(az) * Math.cos(el), Math.sin(el), -Math.sin(az) * Math.cos(el));
}

export function makeOrbitalGrid() {
  const grid = new THREE.GridHelper(1600, 32, 0x626282, 0x535370);
  grid.material.dispose();
  // Compute the fade per fragment. GridHelper only has two vertices per
  // line, so a vertex alpha would also erase the centre of each line.
  return new THREE.LineSegments(grid.geometry, new THREE.ShaderMaterial({
    transparent: true, depthWrite: false, vertexColors: true, toneMapped: false,
    vertexShader: `
      varying vec2 gridPoint;
      varying vec3 gridColor;
      void main() {
        gridPoint = position.xz / 800.0;
        gridColor = color;
        gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
      }
    `,
    fragmentShader: `
      varying vec2 gridPoint;
      varying vec3 gridColor;
      void main() {
        float fade = 1.0 - smoothstep(0.48, 1.0, length(gridPoint));
        gl_FragColor = vec4(gridColor, 0.15 * fade);
        #include <colorspace_fragment>
      }
    `,
  }));
}

// Actual orbital units, independent of the magnified ship model.
function coverageSphere(color: number, dashed: boolean) {
  const group = new THREE.Group();
  // A translucent sensor skin with a single visible hemisphere. Drawing the
  // grid on its surface avoids overlapping front and rear wireframe lines.
  const material = new THREE.ShaderMaterial({
    uniforms: {
      // Keep both nested volumes below the contrast of the compass grid.
      fillColor: { value: new THREE.Color(dashed ? 0x201934 : 0x102750) },
      edgeColor: { value: new THREE.Color(color) },
      fillOpacity: { value: dashed ? 0.035 : 0.075 },
      rimOpacity: { value: dashed ? 0.035 : 0.055 },
      gridOpacity: { value: dashed ? 0.025 : 0.04 },
      gridBands: { value: new THREE.Vector2(dashed ? 8 : 12, dashed ? 4 : 6) },
      dashedGrid: { value: dashed ? 1 : 0 },
      cameraRatio: { value: 2 },
    },
    vertexShader: `
      varying vec3 spherePoint;
      varying vec3 viewNormal;
      varying vec3 viewPosition;

      void main() {
        spherePoint = position;
        viewNormal = normalMatrix * normal;
        vec4 point = modelViewMatrix * vec4(position, 1.0);
        viewPosition = point.xyz;
        gl_Position = projectionMatrix * point;
      }
    `,
    fragmentShader: `
      uniform vec3 fillColor;
      uniform vec3 edgeColor;
      uniform vec2 gridBands;
      uniform float fillOpacity;
      uniform float rimOpacity;
      uniform float gridOpacity;
      uniform float dashedGrid;
      uniform float cameraRatio;
      varying vec3 spherePoint;
      varying vec3 viewNormal;
      varying vec3 viewPosition;

      // Keep the grid antialiased and fade out subpixel bands at a distance.
      float gridLine(float coordinate) {
        float width = max(fwidth(coordinate), 0.0001);
        float distanceToLine = abs(fract(coordinate + 0.5) - 0.5);
        float line = 1.0 - smoothstep(width * 0.16, width * 0.85, distanceToLine);
        return line * (1.0 - smoothstep(0.12, 0.35, width));
      }

      float dash(float coordinate) {
        return 1.0 - smoothstep(0.58, 0.75, fract(coordinate * 5.0));
      }

      void main() {
        if (!gl_FrontFacing && cameraRatio > 1.0) discard;

        vec3 point = normalize(spherePoint);
        float longitude = atan(point.z, point.x) / 6.2831853 * gridBands.x;
        float latitude = asin(clamp(point.y, -1.0, 1.0)) / 3.1415927 * gridBands.y;
        float poleFade = 1.0 - smoothstep(0.85, 0.995, abs(point.y));
        float meridian = gridLine(longitude) * poleFade * mix(1.0, dash(latitude), dashedGrid);
        float parallel = gridLine(latitude) * mix(1.0, dash(longitude), dashedGrid);
        float grid = max(meridian, parallel);

        float facing = abs(dot(normalize(viewNormal), normalize(-viewPosition)));
        float rim = pow(1.0 - facing, 3.0);
        float exterior = smoothstep(1.04, 1.65, cameraRatio);
        vec3 tint = mix(fillColor, edgeColor, max(grid * 0.32, rim * 0.4 * exterior));
        float opacity = (fillOpacity + gridOpacity * grid + rimOpacity * rim * exterior)
          * mix(0.08, 1.0, exterior);
        gl_FragColor = vec4(tint, opacity);
        #include <colorspace_fragment>
      }
    `,
    transparent: true,
    depthWrite: false,
    side: THREE.DoubleSide,
    forceSinglePass: true,
    toneMapped: false,
    fog: false,
  });
  const surface = new THREE.Mesh(new THREE.SphereGeometry(1, 96, 64), material);
  surface.renderOrder = dashed ? -0.8 : -0.7;
  group.add(surface);

  // The silhouette is the tangent circle from the eye to the sphere. Unlike
  // a meridian or a screen-space icon, it stays on the coverage boundary in
  // perspective even when the camera is panned away from the ship.
  const outlinePoints = Array.from({ length: 193 }, (_, i) => {
    const angle = i / 192 * Math.PI * 2;
    return new THREE.Vector3(Math.cos(angle), Math.sin(angle), 0);
  });
  const edgeOpacity = dashed ? 0.2 : 0.28;
  const outlineMaterial = dashed
    ? new THREE.LineDashedMaterial({ color, dashSize: 0.038, gapSize: 0.024,
      transparent: true, opacity: edgeOpacity, depthWrite: false, fog: false, toneMapped: false })
    : new THREE.LineBasicMaterial({ color, transparent: true, opacity: edgeOpacity,
      depthWrite: false, fog: false, toneMapped: false });
  const outline = new THREE.Line(new THREE.BufferGeometry().setFromPoints(outlinePoints), outlineMaterial);
  outline.computeLineDistances();
  outline.renderOrder = dashed ? -0.6 : -0.5;
  outline.visible = false;
  group.add(outline);
  // The equator stays in the ship's XY plane even inside the volume.
  // Its material is independent of the camera-facing silhouette.
  const equator = new THREE.Line(outline.geometry, outlineMaterial.clone());
  equator.rotation.x = Math.PI / 2;
  equator.material.opacity = dashed ? 0.38 : 0.54;
  equator.renderOrder = -0.4;
  group.add(equator);
  const normal = new THREE.Vector3(0, 0, 1);

  return {
    group,
    updateCamera(direction: THREE.Vector3, distance: number) {
      if (!group.visible) return;
      const ratio = distance / group.scale.x;
      material.uniforms.cameraRatio.value = ratio;
      outlineMaterial.opacity = edgeOpacity * THREE.MathUtils.smoothstep(ratio, 1.01, 1.45);
      outline.visible = ratio > 1.001;
      if (!outline.visible) return;
      const offset = 1 / ratio;
      outline.position.copy(direction).multiplyScalar(offset);
      outline.quaternion.setFromUnitVectors(normal, direction);
      outline.scale.setScalar(Math.sqrt(1 - offset * offset));
    },
  };
}

function signalCone(color: number, angle: number, opacity: number) {
  // Unit length, apex at the origin, pointing along local +Y.
  const geometry = new THREE.ConeGeometry(Math.tan(angle), 1, 24, 1, true);
  geometry.rotateX(Math.PI);
  geometry.translate(0, 0.5, 0);
  const cone = new THREE.Group();
  cone.add(new THREE.Mesh(geometry, new THREE.MeshBasicMaterial({ color, transparent: true,
    opacity, side: THREE.DoubleSide, depthWrite: false, fog: false, toneMapped: false })));
  cone.add(new THREE.LineSegments(new THREE.EdgesGeometry(geometry, 18), new THREE.LineBasicMaterial({
    color, transparent: true, opacity: opacity * 2.5, depthWrite: false, fog: false, toneMapped: false,
  })));
  return cone;
}

function radarSector() {
  const angle = Math.PI / 6;
  const group = new THREE.Group();
  const side = signalCone(0x559eff, angle, 0.045);
  side.scale.setScalar(Math.cos(angle));
  group.add(side);
  // A spherical cap keeps even the cone's edges at the panel's real range.
  group.add(new THREE.Mesh(new THREE.SphereGeometry(1, 48, 12, 0, Math.PI * 2, 0, angle),
    new THREE.MeshBasicMaterial({ color: 0x559eff, transparent: true, opacity: 0.085,
      depthWrite: false, side: THREE.DoubleSide, toneMapped: false })));
  const points = Array.from({ length: 97 }, (_, i) => {
    const t = (i / 96) * Math.PI * 2;
    return new THREE.Vector3(Math.sin(angle) * Math.cos(t), Math.cos(angle), Math.sin(angle) * Math.sin(t));
  });
  group.add(new THREE.Line(new THREE.BufferGeometry().setFromPoints(points),
    new THREE.LineBasicMaterial({ color: 0x72b5ff, transparent: true, opacity: 0.58, depthWrite: false })));
  return group;
}

export function makeOrbitalSignalLayers() {
  const group = new THREE.Group();
  const radar = coverageSphere(0x49a7ff, false);
  const beacon = coverageSphere(0xb499ff, true);
  const beam = signalCone(0xf6c733, THREE.MathUtils.degToRad(2), 0.09);
  const bearingCones: THREE.Group[] = [];
  const sectorCones: THREE.Group[] = [];
  const up = new THREE.Vector3(0, 1, 0);
  const direction = new THREE.Vector3();
  const cameraDirection = new THREE.Vector3();
  group.add(radar.group, beacon.group, beam);
  group.visible = false;

  const orient = (cone: THREE.Group, vector: THREE.Vector3, length: number) => {
    cone.visible = length > 0 && vector.lengthSq() > 0;
    if (!cone.visible) return;
    cone.quaternion.setFromUnitVectors(up, vector.normalize());
    cone.scale.setScalar(length);
  };

  return {
    group,
    update(view: SignalView | undefined, origin: THREE.Vector3) {
      group.visible = !!view;
      if (!view) return;
      group.position.copy(origin);
      radar.group.visible = view.radarRange > 0;
      radar.group.scale.setScalar(view.radarRange);
      beacon.group.visible = view.beaconRange > 0;
      beacon.group.scale.setScalar(view.beaconRange);
      for (let i = 0; i < view.bearings.length; i++) {
        if (!bearingCones[i]) {
          bearingCones[i] = signalCone(0xffa24a, THREE.MathUtils.degToRad(8), 0.04);
          group.add(bearingCones[i]);
        }
        const [x, y, z] = view.bearings[i];
        // BYOND (x, y, z) -> Three (x, z, -y), same as the scene.
        orient(bearingCones[i], direction.set(x, z, -y), view.bearingRange);
      }
      for (let i = view.bearings.length; i < bearingCones.length; i++) bearingCones[i].visible = false;
      const sectors = view.sectors ?? [];
      for (let i = 0; i < sectors.length; i++) {
        if (!sectorCones[i]) {
          sectorCones[i] = radarSector();
          group.add(sectorCones[i]);
        }
        orient(sectorCones[i], aimAxis(direction, sectors[i]), view.sectorRange ?? 0);
      }
      for (let i = sectors.length; i < sectorCones.length; i++) sectorCones[i].visible = false;
      if (view.manualAim && view.tightbeamRange > 0) {
        orient(beam, aimAxis(direction, view.manualAim), view.tightbeamRange);
      } else {
        beam.visible = false;
      }
    },
    updateCamera(position: THREE.Vector3) {
      if (!group.visible) return;
      const distance = cameraDirection.subVectors(position, group.position).length();
      cameraDirection.normalize();
      radar.updateCamera(cameraDirection, distance);
      beacon.updateCamera(cameraDirection, distance);
    },
  };
}
// [/HORIZON-EDIT]
