import { type RefObject, useEffect, useRef } from 'react';
import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { EffectComposer } from 'three/addons/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/addons/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/addons/postprocessing/UnrealBloomPass.js';
import corvetteModelUrl from '../../../../../../../_horizon/assets/orbital/horizon_corvette.glb';
import { drawSphereCompass } from './CanvasHUD';
import {
  isSharedGeometry,
  makePlanetVisual,
  makeSunVisual,
  type OrbitalBodyVisual,
  seedFromString,
} from './OrbitalBodies3D';
import { loadStationTemplate, makeStationFallback } from './OrbitalStation';
import type { MapObject } from '../types';

type WorldPoint = { x: number; y: number; z: number };

const MAX_PAN_OFFSET = 120;
const SHIP_DISPLAY_LENGTH = 30;
const MARKER_SHOW_BELOW = 18;
const MARKER_HIDE_ABOVE = 24;
const MARKER_SIZE = 18;
const SPACE_COLOR = 0x0a0a1a;
const LABEL_HEIGHT = 13;

// Panels and the canvas share the same origin inside the orbital layout.
function panelBounds(panel?: HTMLElement | null) {
  if (!panel) return null;
  const { offsetLeft, offsetTop, offsetWidth, offsetHeight } = panel;
  return {
    left: offsetLeft - 4,
    right: offsetLeft + offsetWidth + 4,
    top: offsetTop - LABEL_HEIGHT,
    bottom: offsetTop + offsetHeight,
  };
}

export interface ThreeOrbitalSceneProps {
  leftPanelRef?: RefObject<HTMLElement | null>;
  rightPanelRef?: RefObject<HTMLElement | null>;
  map_objects: MapObject[];
  update_index: number;
  selectedObjectId?: string | null;
  hoveredObjectId?: string | null;
  ourObject: MapObject | null;
  zoomScale: number;
  cameraYaw: number;
  cameraPitch: number;
  focusX: number;
  focusY: number;
  focusZ: number;
  shuttleAngle: number;
  shuttlePitch: number;
  shuttleThrust: number;
  shuttleHeading: number;
  shuttleHeadingPitch: number;
  shuttleMaxSpeed: number;
  shuttleVelX: number;
  shuttleVelY: number;
  shuttleVelZ: number;
  targetX: number | null;
  targetY: number | null;
  targetZ: number | null;
  pendingTargetX: number | null;
  pendingTargetY: number | null;
  pendingTargetZ: number | null;
  hasPendingTarget: boolean;
  autopilotEnabled: boolean;
  // Distance to a full stop in ou; INFINITY (1e31) when the engines cannot brake.
  brakingDistance?: number;
  onRotate: (yaw: number, pitch: number) => void;
  onZoom: (factor: number) => void;
  onMapClick: (
    worldX: number,
    worldY: number,
    clickType: 'cancel' | 'right' | 'double',
    altKey: boolean,
    objectId?: string | null,
    clickZ?: number,
  ) => void;
  onObjectSelect: (objectId: string | null) => void;
  onHoverObject: (objectId: string | null) => void;
  onUnavailable: () => void;
}

type OrbitalEntry = {
  id: string;
  type: string;
  group: THREE.Group;
  targetPosition: THREE.Vector3;
  selectedRing: THREE.Mesh;
  label: THREE.Sprite;
  labelRadius: number;
  body?: OrbitalBodyVisual;
  orbitCenterId?: string;
  contactMarker?: THREE.Sprite;
  flame?: THREE.Mesh;
  modelRoot?: THREE.Group;
  modelLoaded?: boolean;
  orbit?: THREE.Line;
  trail?: THREE.Line;
  trailBuffer?: Float32Array;
  lastTrailIndex?: number;
  labelText?: string;
};

const byondToThree = (x: number, y: number, z: number) =>
  new THREE.Vector3(x, z, -y);

const threeToByond = (point: THREE.Vector3): WorldPoint => ({
  x: point.x,
  y: -point.z,
  z: point.y,
});

const fallbackColor = (mode: string) => {
  switch (mode) {
    case 'star':
    case 'sun':
      return '#ffd58a';
    case 'planet':
      return '#9b9ba8';
    case 'station':
      return '#78b9e8';
    case 'shuttle':
      return '#9dd7cf';
    default:
      return '#a9b7c8';
  }
};

const LABEL_FONT = '22px Rajdhani, "Segoe UI", Arial, sans-serif';
// letterSpacing exists on modern Chromium canvases; the cast keeps older
// TypeScript lib.dom definitions happy.
const setCanvasTracking = (context: CanvasRenderingContext2D, tracking: string) => {
  (context as unknown as { letterSpacing: string }).letterSpacing = tracking;
};

const makeLabelTexture = (label: string, tint: string) => {
  const canvas = document.createElement('canvas');
  canvas.height = 28;
  const text = label.length > 34 ? label.slice(0, 33) + '…' : label;
  const context = canvas.getContext('2d');
  if (context) {
    context.font = LABEL_FONT;
    // Wide tracking reads as "technical readout".
    setCanvasTracking(context, '1.5px');
    canvas.width = Math.ceil(context.measureText(text).width) + 4;
    context.font = LABEL_FONT;
    setCanvasTracking(context, '1.5px');
    context.textBaseline = 'middle';
    context.fillStyle = tint;
    context.fillText(text, 2, canvas.height / 2);
  }
  const texture = new THREE.CanvasTexture(canvas);
  texture.colorSpace = THREE.SRGBColorSpace;
  return texture;
};

const makeLabel = (label: string, tint: string) => {
  const texture = makeLabelTexture(label, tint);
  const material = new THREE.SpriteMaterial({
    map: texture,
    transparent: true,
    depthWrite: false,
    toneMapped: false,
  });
  const sprite = new THREE.Sprite(material);
  sprite.renderOrder = 20;
  return sprite;
};

// Re-uses the sprite but swaps the texture, so renamed objects get a fresh
// readout without rebuilding the label mesh.
const refreshLabelTexture = (sprite: THREE.Sprite, label: string, tint: string) => {
  const material = sprite.material as THREE.SpriteMaterial;
  const next = makeLabelTexture(label, tint);
  material.map?.dispose();
  material.map = next;
  material.needsUpdate = true;
};

const makeContactMarker = () => {
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = 64;
  const context = canvas.getContext('2d');
  if (context) {
    context.beginPath();
    context.moveTo(32, 5);
    context.lineTo(59, 32);
    context.lineTo(32, 59);
    context.lineTo(5, 32);
    context.closePath();
    context.fillStyle = '#0b2335';
    context.fill();
    context.strokeStyle = '#e0f5ff';
    context.lineWidth = 5;
    context.stroke();
  }
  const texture = new THREE.CanvasTexture(canvas);
  texture.colorSpace = THREE.SRGBColorSpace;
  const marker = new THREE.Sprite(new THREE.SpriteMaterial({
    map: texture,
    transparent: true,
    depthWrite: false,
    toneMapped: false,
  }));
  marker.visible = false;
  return marker;
};

const makeShipModel = (color: THREE.Color) => {
  const group = new THREE.Group();
  const hullMaterial = new THREE.MeshStandardMaterial({
    color,
    metalness: 0.78,
    roughness: 0.32,
    emissive: color,
    emissiveIntensity: 0.055,
  });
  const darkMaterial = new THREE.MeshStandardMaterial({
    color: 0x172b3b,
    metalness: 0.78,
    roughness: 0.42,
  });
  const accentMaterial = new THREE.MeshStandardMaterial({
    color: 0x80d8ea,
    emissive: 0x1d8da9,
    emissiveIntensity: 0.55,
    metalness: 0.4,
    roughness: 0.28,
  });
  const hull = new THREE.Mesh(new THREE.BoxGeometry(15, 3.2, 5), hullMaterial);
  group.add(hull);
  const nose = new THREE.Mesh(new THREE.ConeGeometry(2.5, 8, 5), hullMaterial);
  nose.rotation.z = -Math.PI / 2;
  nose.position.x = 11;
  group.add(nose);
  const spine = new THREE.Mesh(new THREE.BoxGeometry(10, 1.2, 1.3), accentMaterial);
  spine.position.set(-1, 2, 0);
  group.add(spine);
  const wings = new THREE.Mesh(new THREE.BoxGeometry(5.5, 0.65, 16), darkMaterial);
  wings.position.set(-2.2, -0.5, 0);
  group.add(wings);
  for (const side of [-1, 1]) {
    const nacelle = new THREE.Mesh(
      new THREE.CylinderGeometry(1.15, 1.45, 6, 10),
      darkMaterial,
    );
    nacelle.rotation.z = Math.PI / 2;
    nacelle.position.set(-9.5, -0.1, side * 2.4);
    group.add(nacelle);
    const nozzle = new THREE.Mesh(
      new THREE.CylinderGeometry(0.82, 0.95, 0.5, 12),
      accentMaterial,
    );
    nozzle.rotation.z = Math.PI / 2;
    nozzle.position.set(-12.7, -0.1, side * 2.4);
    group.add(nozzle);
  }
  const flameMaterial = new THREE.MeshBasicMaterial({
    color: 0x59dfff,
    transparent: true,
    opacity: 0.35,
    blending: THREE.AdditiveBlending,
    depthWrite: false,
  });
  const flame = new THREE.Mesh(new THREE.ConeGeometry(1.05, 7, 10), flameMaterial);
  flame.rotation.z = Math.PI / 2;
  flame.position.x = -17;
  group.add(flame);
  return { group, flame };
};

let shuttleTemplatePromise: Promise<THREE.Group> | null = null;

const loadShuttleTemplate = () => {
  if (!shuttleTemplatePromise) {
    const loader = new GLTFLoader();
    shuttleTemplatePromise = loader.loadAsync(corvetteModelUrl).then((gltf) => gltf.scene).catch((error) => {
      shuttleTemplatePromise = null;
      throw error;
    });
  }
  return shuttleTemplatePromise;
};

const labelTintFor = (object: MapObject) =>
  new THREE.Color(object.supercruise_color || fallbackColor(object.render_mode))
    .lerp(new THREE.Color('#d1cde0'), 0.28)
    .getStyle();

const makeObjectModel = (object: MapObject) => {
  const color = new THREE.Color(object.supercruise_color || fallbackColor(object.render_mode));
  const group = new THREE.Group();
  let flame: THREE.Mesh | undefined;
  let modelRoot: THREE.Group | undefined;
  let stationRoot: THREE.Group | undefined;
  let body: OrbitalBodyVisual | undefined;
  let radius = Math.max(object.radius || 5, 2);

  const isStar = object.render_mode === 'star' || object.render_mode === 'sun';
  if (isStar) {
    radius = Math.max(radius, 12);
    body = makeSunVisual(radius, color);
    group.add(body.group);
    // Physical light units (three r155+): a point light at ~1000 units needs
    // an intensity on the order of distance squared to read at all, so the
    // star carries candela-scale intensity and no cutoff. This makes it the
    // dominant key light and gives every planet a real day/night terminator.
    const light = new THREE.PointLight(color, 3.0e6, 0, 2);
    light.position.set(0, 0, 0);
    group.add(light);
  } else if (object.render_mode === 'planet') {
    body = makePlanetVisual(radius, color, seedFromString(object.id));
    group.add(body.group);
  } else if (object.render_mode === 'station') {
    radius = Math.max(radius, object.station_visual_radius || 12);
    stationRoot = new THREE.Group();
    stationRoot.scale.setScalar(radius);
    stationRoot.add(makeStationFallback(color));
    group.add(stationRoot);
  } else if (object.render_mode === 'shuttle') {
    const ship = makeShipModel(color);
    modelRoot = ship.group;
    group.add(modelRoot);
    flame = ship.flame;
    const scale = Math.max(radius / 5, 0.55);
    group.scale.setScalar(scale);
    radius = 8 * scale;
  } else {
    const marker = new THREE.Mesh(
      new THREE.OctahedronGeometry(radius, 1),
      new THREE.MeshStandardMaterial({
        color,
        metalness: 0.55,
        roughness: 0.38,
        emissive: color,
        emissiveIntensity: 0.09,
      }),
    );
    group.add(marker);
  }

  const isStation = object.render_mode === 'station';
  const ringRadius = radius * (isStation || isStar || body ? 1.14 : 1.55);
  const ringWidth = isStation ? 0.55 : THREE.MathUtils.clamp(radius * 0.035, 0.35, 0.95);
  const selectedRing = new THREE.Mesh(
    new THREE.TorusGeometry(ringRadius, ringWidth, 8, 64),
    new THREE.MeshBasicMaterial({
      color: 0x71e5ff,
      transparent: true,
      opacity: 0.9,
      depthWrite: false,
    }),
  );
  selectedRing.rotation.x = Math.PI / 2;
  selectedRing.visible = false;
  group.add(selectedRing);

  const labelTint = labelTintFor(object);
  const label = makeLabel(object.name || 'Unknown contact', labelTint);
  group.add(label);
  const contactMarker = object.render_mode === 'shuttle' ? makeContactMarker() : undefined;
  if (contactMarker) {
    contactMarker.userData.orbitalId = object.id;
    group.add(contactMarker);
  }
  group.traverse((child) => {
    if (child !== selectedRing && child instanceof THREE.Mesh) {
      child.userData.orbitalId = object.id;
    }
  });

  const labelRadius = modelRoot ? SHIP_DISPLAY_LENGTH * group.scale.x / 2 : radius;
  return { group, selectedRing, label, labelRadius, body, contactMarker, flame, modelRoot, stationRoot };
};

const makeOrbit = (object: MapObject) => {
  if (!object.orbit_radius) {
    return undefined;
  }
  const points: THREE.Vector3[] = [];
  const inclination = THREE.MathUtils.degToRad(object.orbit_inclination || 0);
  const ascension = THREE.MathUtils.degToRad(object.orbit_ascension || 0);
  const rotation = new THREE.Euler(inclination, ascension, 0, 'YXZ');
  for (let i = 0; i <= 192; i++) {
    const angle = (i / 192) * Math.PI * 2;
    points.push(
      new THREE.Vector3(
        Math.cos(angle) * object.orbit_radius,
        0,
        Math.sin(angle) * object.orbit_radius,
      ).applyEuler(rotation),
    );
  }
  const geometry = new THREE.BufferGeometry().setFromPoints(points);
  const material = new THREE.LineBasicMaterial({
    color: 0x96b4ff,
    transparent: true,
    opacity: 0.07,
    depthWrite: false,
  });
  return new THREE.Line(geometry, material);
};

const disposeObject = (object: THREE.Object3D) => {
  object.traverse((child) => {
    const mesh = child as THREE.Mesh;
    if (mesh.geometry && !isSharedGeometry(mesh.geometry)) {
      mesh.geometry.dispose();
    }
    const material = mesh.material;
    const materials = Array.isArray(material)
      ? material
      : material
        ? [material]
        : [];
    for (const entry of materials) {
      const texturedMaterial = entry as THREE.Material & { map?: THREE.Texture };
      texturedMaterial.map?.dispose();
      entry.dispose();
    }
  });
};

function cloneOrbitalModel(template: THREE.Group, id: string) {
  const model = template.clone(true);
  model.traverse((child) => {
    if (!(child instanceof THREE.Mesh)) return;
    child.geometry = child.geometry.clone();
    child.material = Array.isArray(child.material)
      ? child.material.map((material) => material.clone())
      : child.material.clone();
    // material.clone() shares texture references with the template.
    // Clone them too, or disposing a window would kill the shared
    // texture and the next mount would render a black model.
    for (const material of Array.isArray(child.material)
      ? child.material
      : [child.material]) {
      for (const key of Object.keys(material)) {
        const value = (material as unknown as Record<string, unknown>)[key];
        if (value instanceof THREE.Texture) {
          const texture = value.clone();
          texture.needsUpdate = true;
          (material as unknown as Record<string, unknown>)[key] = texture;
        }
      }
    }
    child.userData.orbitalId = id;
  });
  return model;
}

export const ThreeOrbitalScene = (props: ThreeOrbitalSceneProps) => {
  const hostRef = useRef<HTMLDivElement>(null);
  const compassRef = useRef<HTMLCanvasElement>(null);
  const propsRef = useRef(props);
  propsRef.current = props;

  const {
    cameraYaw, cameraPitch, shuttleHeading, shuttleHeadingPitch, shuttleThrust,
    shuttleAngle, shuttleVelX, shuttleVelY, shuttleVelZ, shuttleMaxSpeed,
  } = props;

  useEffect(() => {
    const canvas = compassRef.current;
    const context = canvas?.getContext('2d');
    if (!canvas || !context) return;
    const dpr = window.devicePixelRatio || 1;
    canvas.width = 280 * dpr;
    canvas.height = 150 * dpr;
    context.scale(dpr, dpr);
    drawSphereCompass(
      context, 140, 75, 60, cameraYaw, cameraPitch, shuttleHeading,
      shuttleHeadingPitch, shuttleThrust, shuttleAngle,
      Math.hypot(shuttleVelX, shuttleVelY, shuttleVelZ),
      shuttleVelX, shuttleVelY, shuttleVelZ, shuttleMaxSpeed,
    );
  }, [
    cameraYaw, cameraPitch, shuttleHeading, shuttleHeadingPitch, shuttleThrust,
    shuttleAngle, shuttleVelX, shuttleVelY, shuttleVelZ, shuttleMaxSpeed,
  ]);

  useEffect(() => {
    const host = hostRef.current;
    if (!host) return undefined;

    let renderer: THREE.WebGLRenderer;
    try {
      renderer = new THREE.WebGLRenderer({
        antialias: true,
        alpha: false,
        powerPreference: 'high-performance',
      });
    } catch (error) {
      console.warn('Supercruise WebGL is unavailable; using Canvas fallback.', error);
      propsRef.current.onUnavailable();
      return undefined;
    }

    renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 1.5));
    renderer.setSize(host.clientWidth || 1, host.clientHeight || 1);
    renderer.outputColorSpace = THREE.SRGBColorSpace;
    renderer.toneMapping = THREE.ACESFilmicToneMapping;
    renderer.toneMappingExposure = 1.15;
    renderer.setClearColor(SPACE_COLOR, 1);
    renderer.domElement.className = 'orbital-three-canvas';
    renderer.domElement.setAttribute('aria-label', 'Three dimensional orbital navigation view');
    host.appendChild(renderer.domElement);

    const scene = new THREE.Scene();
    scene.background = new THREE.Color(SPACE_COLOR);
    scene.fog = new THREE.FogExp2(SPACE_COLOR, 0.00013);

    const camera = new THREE.PerspectiveCamera(
      48,
      Math.max(host.clientWidth, 1) / Math.max(host.clientHeight, 1),
      2,
      50000,
    );
    camera.up.set(0, 1, 0);

    // Bloom is what sells the look: engines, stars and markers bleed light
    // into the frame. Modest strength keeps the HUD readable.
    const composer = new EffectComposer(renderer);
    composer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 1.5));
    composer.addPass(new RenderPass(scene, camera));
    const bloomPass = new UnrealBloomPass(
      new THREE.Vector2(Math.max(host.clientWidth, 1), Math.max(host.clientHeight, 1)),
      0.4,
      0.5,
      0.78,
    );
    composer.addPass(bloomPass);

    // Low ambient: the star's own point light must dominate the planets'
    // day side or the terminator washes out and every world reads flat. The
    // fill directionals are kept dim so they do not relight the night side.
    scene.add(new THREE.HemisphereLight(0xdceeff, 0x6e879e, 0.3));
    const keyLight = new THREE.DirectionalLight(0xe1efff, 0.35);
    keyLight.position.set(-220, 320, 180);
    scene.add(keyLight);
    const rimLight = new THREE.DirectionalLight(0x236b91, 0.3);
    rimLight.position.set(180, 90, -260);
    scene.add(rimLight);

    // Homeworld-style reference: thin range rings with radial spokes, not a
    // square grid. Rebuilt around the camera focus when a target is active.
    const grid = new THREE.Group();
    {
      const ringMaterial = new THREE.LineBasicMaterial({
        color: 0x46627d,
        transparent: true,
        opacity: 0.16,
        depthWrite: false,
      });
      const spokeMaterial = new THREE.LineBasicMaterial({
        color: 0x3b526a,
        transparent: true,
        opacity: 0.1,
        depthWrite: false,
      });
      for (const ringRadius of [400, 800, 1200, 1600]) {
        const ringPoints: THREE.Vector3[] = [];
        for (let i = 0; i <= 96; i++) {
          const angle = (i / 96) * Math.PI * 2;
          ringPoints.push(
            new THREE.Vector3(Math.cos(angle) * ringRadius, 0, Math.sin(angle) * ringRadius),
          );
        }
        grid.add(new THREE.Line(
          new THREE.BufferGeometry().setFromPoints(ringPoints),
          ringMaterial,
        ));
      }
      for (let i = 0; i < 8; i++) {
        const angle = (i / 8) * Math.PI * 2;
        grid.add(new THREE.Line(
          new THREE.BufferGeometry().setFromPoints([
            new THREE.Vector3(0, 0, 0),
            new THREE.Vector3(Math.cos(angle) * 1600, 0, Math.sin(angle) * 1600),
          ]),
          spokeMaterial,
        ));
      }
    }
    grid.visible = false;
    scene.add(grid);

    const backgroundStarCount = 500;
    const starPositions = new Float32Array(backgroundStarCount * 3);
    const starColors = new Float32Array(backgroundStarCount * 3);
    const starPalette = ['#ffffff', '#c8dcff', '#ffe6c8'].map((color) => new THREE.Color(color));
    for (let i = 0; i < backgroundStarCount; i++) {
      const radius = 9000;
      const theta = Math.random() * Math.PI * 2;
      const phi = Math.acos(2 * Math.random() - 1);
      starPositions[i * 3] = radius * Math.sin(phi) * Math.cos(theta);
      starPositions[i * 3 + 1] = radius * Math.cos(phi);
      starPositions[i * 3 + 2] = radius * Math.sin(phi) * Math.sin(theta);
      const color = starPalette[i % starPalette.length];
      const brightness = 0.20 + Math.random() * 0.65;
      starColors[i * 3] = color.r * brightness;
      starColors[i * 3 + 1] = color.g * brightness;
      starColors[i * 3 + 2] = color.b * brightness;
    }
    const starsGeometry = new THREE.BufferGeometry();
    starsGeometry.setAttribute('position', new THREE.BufferAttribute(starPositions, 3));
    starsGeometry.setAttribute('color', new THREE.BufferAttribute(starColors, 3));
    const stars = new THREE.Points(
      starsGeometry,
      new THREE.PointsMaterial({
        size: 1.25,
        sizeAttenuation: false,
        vertexColors: true,
        transparent: true,
        opacity: 0.62,
        depthWrite: false,
        fog: false,
        toneMapped: false,
      }),
    );
    stars.renderOrder = -1;
    scene.add(stars);

    // A sparse layer of bright stars gives the skybox depth; the dense layer
    // above stays dim on purpose.
    const brightStarCount = 24;
    const brightStarPositions = new Float32Array(brightStarCount * 3);
    const brightStarColors = new Float32Array(brightStarCount * 3);
    for (let i = 0; i < brightStarCount; i++) {
      const radius = 9000;
      const theta = Math.random() * Math.PI * 2;
      const phi = Math.acos(2 * Math.random() - 1);
      brightStarPositions[i * 3] = radius * Math.sin(phi) * Math.cos(theta);
      brightStarPositions[i * 3 + 1] = radius * Math.cos(phi);
      brightStarPositions[i * 3 + 2] = radius * Math.sin(phi) * Math.sin(theta);
      const tint = new THREE.Color(i % 5 === 0 ? '#ffe6c8' : '#ffffff');
      brightStarColors[i * 3] = tint.r;
      brightStarColors[i * 3 + 1] = tint.g;
      brightStarColors[i * 3 + 2] = tint.b;
    }
    const brightStarsGeometry = new THREE.BufferGeometry();
    brightStarsGeometry.setAttribute(
      'position',
      new THREE.BufferAttribute(brightStarPositions, 3),
    );
    brightStarsGeometry.setAttribute(
      'color',
      new THREE.BufferAttribute(brightStarColors, 3),
    );
    const brightStars = new THREE.Points(
      brightStarsGeometry,
      new THREE.PointsMaterial({
        size: 2.8,
        sizeAttenuation: false,
        vertexColors: true,
        transparent: true,
        opacity: 0.95,
        depthWrite: false,
        fog: false,
        toneMapped: false,
        blending: THREE.AdditiveBlending,
      }),
    );
    brightStars.renderOrder = -1;
    scene.add(brightStars);

    const entries = new Map<string, OrbitalEntry>();
    // Rebuilt when the contact set changes, so pointer picking does not
    // allocate a fresh array on every mouse move.
    let pickTargets: THREE.Object3D[] = [];
    let loadedShuttleTemplate: THREE.Group | null = null;
    let sceneDisposed = false;

    const installShuttleModel = (entry: OrbitalEntry) => {
      if (
        !loadedShuttleTemplate ||
        entry.type !== 'shuttle' ||
        entry.modelLoaded
      ) {
        return;
      }

      const oldRoot = entry.modelRoot;
      const modelRoot = new THREE.Group();
      const model = cloneOrbitalModel(loadedShuttleTemplate, entry.id);

      const bounds = new THREE.Box3().setFromObject(model);
      const size = bounds.getSize(new THREE.Vector3());
      const center = bounds.getCenter(new THREE.Vector3());
      const longestAxis = Math.max(size.x, size.y, size.z, 1);
      const fitScale = SHIP_DISPLAY_LENGTH / longestAxis;
      model.position.copy(center).multiplyScalar(-fitScale);
      model.scale.setScalar(fitScale);
      modelRoot.add(model);

      if (oldRoot && entry.flame) {
        oldRoot.remove(entry.flame);
        modelRoot.add(entry.flame);
      }
      if (oldRoot) {
        entry.group.remove(oldRoot);
        disposeObject(oldRoot);
      }
      entry.group.add(modelRoot);
      entry.modelRoot = modelRoot;
      entry.modelLoaded = true;
    };

    loadShuttleTemplate()
      .then((template) => {
        if (sceneDisposed) {
          return;
        }
        loadedShuttleTemplate = template;
        for (const entry of entries.values()) {
          installShuttleModel(entry);
        }
      })
      .catch((error) => {
        console.warn(
          'Unable to load the Horizon Corvette GLB. Keeping procedural ship meshes.',
          error,
        );
      });

    const raycaster = new THREE.Raycaster();
    raycaster.params.Points = { threshold: 8 };
    const pointer = new THREE.Vector2();
    const panOffset = new THREE.Vector3();
    const currentFocus = new THREE.Vector3();
    const targetFocus = new THREE.Vector3();
    const cameraSpace = new THREE.Vector3();
    const screenPosition = new THREE.Vector3();
    const yawAxis = new THREE.Vector3(0, 1, 0);
    const pitchAxis = new THREE.Vector3(0, 0, 1);
    const pitchRotation = new THREE.Quaternion();
    let focusInitialized = false;
    let hoveredId: string | null = null;
    const targetMarker = new THREE.Group();
    const targetRing = new THREE.Mesh(
      new THREE.TorusGeometry(8, 0.55, 8, 64),
      new THREE.MeshBasicMaterial({
        color: 0xffc66d,
        transparent: true,
        opacity: 0.85,
        depthWrite: false,
      }),
    );
    targetRing.rotation.x = Math.PI / 2;
    targetMarker.add(targetRing);
    const targetCore = new THREE.Mesh(
      new THREE.SphereGeometry(1.35, 16, 12),
      new THREE.MeshBasicMaterial({ color: 0xffe2a8 }),
    );
    targetMarker.add(targetCore);
    targetMarker.visible = false;
    scene.add(targetMarker);

    const predictedLine = new THREE.Line(
      new THREE.BufferGeometry(),
      new THREE.LineBasicMaterial({
        color: 0x7ce5ff,
        transparent: true,
        opacity: 0.58,
      }),
    );
    scene.add(predictedLine);

    // Braking marker: where the ship would come to rest if it started a full
    // burn against its velocity right now.
    const brakeMarker = new THREE.Group();
    const brakeRing = new THREE.Mesh(
      new THREE.TorusGeometry(5, 0.4, 8, 48),
      new THREE.MeshBasicMaterial({
        color: 0xf0c47e,
        transparent: true,
        opacity: 0.85,
        depthWrite: false,
      }),
    );
    brakeMarker.add(brakeRing);
    const brakeLinePositions = new Float32Array(6);
    const brakeLineGeometry = new THREE.BufferGeometry();
    brakeLineGeometry.setAttribute(
      'position',
      new THREE.BufferAttribute(brakeLinePositions, 3),
    );
    const brakeLine = new THREE.Line(
      brakeLineGeometry,
      new THREE.LineDashedMaterial({
        color: 0xf0c47e,
        transparent: true,
        opacity: 0.5,
        dashSize: 4,
        gapSize: 4,
        depthWrite: false,
      }),
    );
    // The line is rewritten every frame, so the bounding sphere from the first
    // (empty) frame would cull it.
    brakeLine.frustumCulled = false;
    brakeMarker.add(brakeLine);
    brakeMarker.visible = false;
    scene.add(brakeMarker);
    const brakeDirection = new THREE.Vector3();
    const zAxis = new THREE.Vector3(0, 0, 1);

    let animationFrame = 0;
    let lastFrameTime = performance.now();
    let lastUpdateIndex = -1;
    // Wall clock for body animation (sun boil, planet spin). Absolute, so the
    // rotation survives delta clamping on laggy frames.
    let bodyClock = 0;
    let lastSceneData: ThreeOrbitalSceneProps | undefined;
    let panelBoundsCache: {
      left: ReturnType<typeof panelBounds>;
      right: ReturnType<typeof panelBounds>;
    } | null = null;
    let panelBoundsTime = 0;
    let previousPointer: {
      button: number;
      x: number;
      y: number;
      lastX: number;
      lastY: number;
      moved: boolean;
      ctrlKey: boolean;
      shiftKey: boolean;
    } | null = null;
    let resizeObserver: ResizeObserver | null = null;

    const getPointerNdc = (event: PointerEvent | MouseEvent) => {
      const rect = renderer.domElement.getBoundingClientRect();
      pointer.x = ((event.clientX - rect.left) / rect.width) * 2 - 1;
      pointer.y = -((event.clientY - rect.top) / rect.height) * 2 + 1;
      return pointer;
    };

    const pickObject = (event: PointerEvent | MouseEvent) => {
      getPointerNdc(event);
      raycaster.setFromCamera(pointer, camera);
      const intersections = raycaster.intersectObjects(pickTargets, true);
      for (const hit of intersections) {
        const id = hit.object.userData.orbitalId;
        if (!id) continue;
        const pickRadius = hit.object.userData.pickRadius;
        if (pickRadius && hit.uv && Math.hypot(hit.uv.x - 0.5, hit.uv.y - 0.5) > pickRadius) continue;
        let node: THREE.Object3D | null = hit.object;
        while (node?.visible) node = node.parent;
        if (!node) return String(id);
      }
      return null;
    };

    const pointOnPlaneAt = (clientX: number, clientY: number, byondZ: number) => {
      const rect = renderer.domElement.getBoundingClientRect();
      pointer.x = ((clientX - rect.left) / rect.width) * 2 - 1;
      pointer.y = -((clientY - rect.top) / rect.height) * 2 + 1;
      raycaster.setFromCamera(pointer, camera);
      const plane = new THREE.Plane(new THREE.Vector3(0, 1, 0), -byondZ);
      const result = new THREE.Vector3();
      if (!raycaster.ray.intersectPlane(plane, result)) return null;
      return threeToByond(result);
    };

    const pointOnPlane = (event: PointerEvent | MouseEvent, byondZ: number) =>
      pointOnPlaneAt(event.clientX, event.clientY, byondZ);

    // The DM caps position_history at 150 flat entries (50 points); the
    // buffer is sized once and refilled in place, because the old
    // dispose-and-recreate-per-tick path churned geometry 5x a second.
    const MAX_TRAIL_POINTS = 64;

    const updateTrail = (entry: OrbitalEntry, positions?: number[]) => {
      const pointCount = positions ? Math.floor(positions.length / 3) : 0;
      if (pointCount < 2) {
        if (entry.trail) {
          entry.trail.visible = false;
        }
        return;
      }
      if (!entry.trail) {
        const buffer = new Float32Array(MAX_TRAIL_POINTS * 3);
        const geometry = new THREE.BufferGeometry();
        const attribute = new THREE.BufferAttribute(buffer, 3);
        attribute.setUsage(THREE.DynamicDrawUsage);
        geometry.setAttribute('position', attribute);
        geometry.setDrawRange(0, 0);
        const line = new THREE.Line(
          geometry,
          new THREE.LineBasicMaterial({
            color: 0x9be8d7,
            transparent: true,
            opacity: 0.48,
            depthWrite: false,
          }),
        );
        // The line is rewritten every frame; a stale bounding sphere would
        // cull it.
        line.frustumCulled = false;
        entry.trail = line;
        entry.trailBuffer = buffer;
        scene.add(line);
      }
      const buffer = entry.trailBuffer as Float32Array;
      const count = Math.min(pointCount, MAX_TRAIL_POINTS);
      // Keep the newest points when the server sends more than we can draw.
      const firstIndex = pointCount - count;
      for (let i = 0; i < count; i++) {
        const source = (firstIndex + i) * 3;
        const point = byondToThree(positions![source], positions![source + 1], positions![source + 2]);
        buffer[i * 3] = point.x;
        buffer[i * 3 + 1] = point.y;
        buffer[i * 3 + 2] = point.z;
      }
      const geometry = entry.trail.geometry;
      (geometry.getAttribute('position') as THREE.BufferAttribute).needsUpdate = true;
      geometry.setDrawRange(0, count);
      entry.trail.visible = true;
    };

    const reconcileObjects = (data: ThreeOrbitalSceneProps) => {
      const liveIds = new Set<string>();
      const objectById = new Map<string, MapObject>(
        data.map_objects.map((object): [string, MapObject] => [object.id, object]),
      );

      for (const object of data.map_objects) {
        liveIds.add(object.id);
        let entry = entries.get(object.id);
        if (!entry || entry.type !== object.render_mode) {
          if (entry) {
            scene.remove(entry.group);
            if (entry.orbit) scene.remove(entry.orbit);
            if (entry.trail) scene.remove(entry.trail);
            disposeObject(entry.group);
            if (entry.orbit) disposeObject(entry.orbit);
            if (entry.trail) disposeObject(entry.trail);
          }
          const model = makeObjectModel(object);
          entry = {
            id: object.id,
            type: object.render_mode,
            group: model.group,
            targetPosition: byondToThree(object.position_x, object.position_y, object.position_z),
            selectedRing: model.selectedRing,
            label: model.label,
            labelRadius: model.labelRadius,
            body: model.body,
            contactMarker: model.contactMarker,
            flame: model.flame,
            modelRoot: model.modelRoot,
            modelLoaded: false,
            labelText: object.name || 'Unknown contact',
          };
          entry.group.position.copy(entry.targetPosition);
          const orbit = makeOrbit(object);
          if (orbit) {
            entry.orbit = orbit;
            scene.add(orbit);
          }
          scene.add(entry.group);
          entries.set(object.id, entry);
          const stationRoot = model.stationRoot;
          if (stationRoot) {
            const stationEntry = entry;
            loadStationTemplate(object.station_model)
              .then((template) => {
                if (sceneDisposed || entries.get(object.id) !== stationEntry) return;
                disposeObject(stationRoot);
                stationRoot.clear();
                stationRoot.add(cloneOrbitalModel(template, object.id));
              })
              .catch((error) => {
                if (sceneDisposed || entries.get(object.id) !== stationEntry) return;
                console.warn(`Unable to load station model for ${object.name}.`, error);
              });
          }
        }
        entry.orbitCenterId = object.orbit_center_id;
        installShuttleModel(entry);
        entry.targetPosition.copy(
          byondToThree(object.position_x, object.position_y, object.position_z),
        );
        const labelText = object.name || 'Unknown contact';
        if (entry.labelText !== labelText) {
          refreshLabelTexture(entry.label, labelText, labelTintFor(object));
          entry.labelText = labelText;
        }
        if (entry.type === 'shuttle') {
          entry.group.quaternion
            .setFromAxisAngle(yawAxis, THREE.MathUtils.degToRad(object.heading || 0))
            .multiply(pitchRotation.setFromAxisAngle(
              pitchAxis,
              THREE.MathUtils.degToRad(object.heading_pitch || 0),
            ));
        }
        if (entry.flame) {
          const material = entry.flame.material as THREE.MeshBasicMaterial;
          const thrust = Math.max(0, Math.min(100, object.thrust_power || 0));
          material.opacity = thrust > 0 ? 0.15 + (thrust / 100) * 0.7 : 0;
          entry.flame.visible = thrust > 0.5;
          entry.flame.scale.set(0.75 + thrust / 180, 0.75 + thrust / 180, 0.75 + thrust / 180);
        }
        if (entry.orbit && object.orbit_center_id) {
          const center = objectById.get(object.orbit_center_id);
          if (center) {
            entry.orbit.position.copy(
              byondToThree(center.position_x, center.position_y, center.position_z),
            );
          }
        }
        if (entry.lastTrailIndex !== data.update_index && object.render_mode === 'shuttle') {
          updateTrail(entry, object.position_history);
          entry.lastTrailIndex = data.update_index;
        }
      }

      for (const [id, entry] of entries) {
        if (liveIds.has(id)) continue;
        scene.remove(entry.group);
        if (entry.orbit) scene.remove(entry.orbit);
        if (entry.trail) scene.remove(entry.trail);
        disposeObject(entry.group);
        if (entry.orbit) disposeObject(entry.orbit);
        if (entry.trail) disposeObject(entry.trail);
        entries.delete(id);
      }
      pickTargets = Array.from(entries.values()).map((entry) => entry.group);

      const path = data.ourObject?.predicted_path;
      if (data.update_index !== lastUpdateIndex) {
        lastUpdateIndex = data.update_index;
        if (path && path.length >= 6) {
          const points: THREE.Vector3[] = [];
          for (let i = 0; i + 2 < path.length; i += 3) {
            points.push(byondToThree(path[i], path[i + 1], path[i + 2]));
          }
          const oldGeometry = predictedLine.geometry;
          predictedLine.geometry = new THREE.BufferGeometry().setFromPoints(points);
          oldGeometry.dispose();
          predictedLine.visible = true;
        } else {
          predictedLine.visible = false;
        }
      }

      const hasTarget =
        (data.hasPendingTarget &&
          data.pendingTargetX != null &&
          data.pendingTargetY != null) ||
        (data.autopilotEnabled && data.targetX != null && data.targetY != null);
      if (hasTarget) {
        const isPending = data.hasPendingTarget;
        const x = isPending ? data.pendingTargetX! : data.targetX!;
        const y = isPending ? data.pendingTargetY! : data.targetY!;
        const z = isPending
          ? data.pendingTargetZ || 0
          : data.targetZ || 0;
        targetMarker.position.copy(byondToThree(x, y, z));
        (targetRing.material as THREE.MeshBasicMaterial).color.set(
          isPending ? '#ffc66d' : '#7be6ff',
        );
        targetMarker.visible = true;
      } else {
        targetMarker.visible = false;
      }
      grid.visible = targetMarker.visible;
      if (grid.visible) {
        grid.position.copy(targetMarker.position);
      }
    };

    const animate = (now: number) => {
      const data = propsRef.current;
      const elapsed = Math.min((now - lastFrameTime) / 1000, 0.05);
      lastFrameTime = now;

      if (data !== lastSceneData) {
        reconcileObjects(data);
        lastSceneData = data;
      }

      targetFocus.set(data.focusX, data.focusZ, -data.focusY).add(panOffset);
      if (!focusInitialized) {
        currentFocus.copy(targetFocus);
        focusInitialized = true;
      }
      const movementBlend = 1 - Math.exp(-elapsed * 8);
      currentFocus.lerp(targetFocus, movementBlend);
      bodyClock += elapsed;

      for (const entry of entries.values()) {
        entry.group.position.lerp(entry.targetPosition, movementBlend);
        entry.body?.update(bodyClock);
      }

      const shipEntry = data.ourObject ? entries.get(data.ourObject.id) : undefined;
      const shipSpeed = Math.hypot(data.shuttleVelX, data.shuttleVelY, data.shuttleVelZ);
      const brakeDistance = data.brakingDistance;
      // No marker while docked, at rest or when the engines cannot brake (the
      // DM reports INFINITY, 1e31, as the braking distance then).
      if (
        shipEntry &&
        shipSpeed > 0.5 &&
        typeof brakeDistance === 'number' &&
        brakeDistance > 1 &&
        brakeDistance < 1e9
      ) {
        brakeDirection
          .copy(byondToThree(data.shuttleVelX, data.shuttleVelY, data.shuttleVelZ))
          .normalize();
        brakeMarker.position
          .copy(shipEntry.group.position)
          .addScaledVector(brakeDirection, brakeDistance);
        brakeRing.quaternion.setFromUnitVectors(zAxis, brakeDirection);
        // The line runs from the marker back to the ship, in marker space.
        brakeLinePositions[3] = -brakeDirection.x * brakeDistance;
        brakeLinePositions[4] = -brakeDirection.y * brakeDistance;
        brakeLinePositions[5] = -brakeDirection.z * brakeDistance;
        brakeLineGeometry.attributes.position.needsUpdate = true;
        brakeLine.computeLineDistances();
        brakeMarker.visible = true;
      } else {
        brakeMarker.visible = false;
      }

      const cameraYaw = THREE.MathUtils.degToRad(data.cameraYaw);
      const cameraPitch = THREE.MathUtils.degToRad(data.cameraPitch);
      const distance = THREE.MathUtils.clamp(720 / Math.max(data.zoomScale, 0.12), 80, 6500);
      const horizontal = Math.cos(cameraPitch) * distance;
      camera.position.set(
        currentFocus.x + horizontal * Math.cos(cameraYaw),
        currentFocus.y + Math.sin(cameraPitch) * distance,
        currentFocus.z + horizontal * Math.sin(cameraYaw),
      );
      camera.lookAt(currentFocus);
      camera.updateMatrixWorld();
      stars.position.copy(camera.position);
      brightStars.position.copy(camera.position);

      const width = host.clientWidth;
      const height = host.clientHeight;
      // Reading offsetLeft/offsetTop forces a synchronous layout; doing it
      // every frame for both HUD panels caused layout thrashing, so the
      // bounds are refreshed at 4 Hz instead.
      if (!panelBoundsCache || now - panelBoundsTime > 250) {
        panelBoundsTime = now;
        panelBoundsCache = {
          left: panelBounds(data.leftPanelRef?.current),
          right: panelBounds(data.rightPanelRef?.current),
        };
      }
      const { left: leftPanel, right: rightPanel } = panelBoundsCache;
      const projectionScale = Math.max(height * camera.projectionMatrix.elements[5] / 2, 1);
      const labels: {
        sprite: THREE.Sprite;
        x: number;
        y: number;
        width: number;
        priority: number;
      }[] = [];
      for (const entry of entries.values()) {
        const selected = data.selectedObjectId === entry.id;
        const highlighted = selected || data.hoveredObjectId === entry.id;
        const { contactMarker, modelRoot } = entry;
        cameraSpace.copy(entry.group.position).applyMatrix4(camera.matrixWorldInverse);
        const depth = -cameraSpace.z;
        const visibleDepth = depth > camera.near && depth < camera.far;
        const unitsPerPixel = depth / projectionScale;
        if (contactMarker && modelRoot) {
          const modelPixels = SHIP_DISPLAY_LENGTH * entry.group.scale.x / unitsPerPixel;
          const threshold = contactMarker.visible ? MARKER_HIDE_ABOVE : MARKER_SHOW_BELOW;
          const showMarker = visibleDepth && modelPixels < threshold;
          modelRoot.visible = visibleDepth && !showMarker;
          contactMarker.visible = showMarker;
          if (showMarker) {
            contactMarker.scale.setScalar(MARKER_SIZE * unitsPerPixel / entry.group.scale.x);
            contactMarker.material.color.set(selected ? '#ffc66d' : highlighted ? '#91f5ff' : '#ffffff');
          }
        }
        entry.selectedRing.visible = highlighted && visibleDepth && !contactMarker?.visible;
        (entry.selectedRing.material as THREE.MeshBasicMaterial).color.set(selected ? '#ffc66d' : '#71e5ff');

        const { label } = entry;
        label.visible = false;
        if (!visibleDepth || (contactMarker?.visible && !highlighted)) continue;

        screenPosition.copy(cameraSpace).applyMatrix4(camera.projectionMatrix);
        const texture = label.material.map?.image as HTMLCanvasElement;
        const labelWidth = LABEL_HEIGHT * texture.width / texture.height;
        const radius = contactMarker?.visible ? MARKER_SIZE / 2 : entry.labelRadius / unitsPerPixel;
        const centerX = (screenPosition.x + 1) * width / 2;
        const y = (1 - screenPosition.y) * height / 2 - LABEL_HEIGHT / 2;
        const minX = leftPanel && y > leftPanel.top && y < leftPanel.bottom ? leftPanel.right : 0;
        const maxX = rightPanel && y > rightPanel.top && y < rightPanel.bottom ? rightPanel.left : width;
        if (centerX < minX || centerX > maxX || y < 0 || y + LABEL_HEIGHT > height) continue;

        // Keep the selected name next to its model at the right edge.
        let offset = radius + 5;
        if (centerX + offset + labelWidth > maxX) {
          if (!highlighted || centerX - offset - labelWidth < minX) continue;
          offset = -offset - labelWidth;
        }
        const x = centerX + offset;

        const localUnitsPerPixel = unitsPerPixel / entry.group.scale.x;
        label.scale.set(labelWidth * localUnitsPerPixel, LABEL_HEIGHT * localUnitsPerPixel, 1);
        label.center.set(-offset / labelWidth, 0.5);
        labels.push({ sprite: label, x, y, width: labelWidth, priority: selected ? 2 : highlighted ? 1 : 0 });
      }
      labels.sort((left, right) => right.priority - left.priority);
      const visibleLabels: typeof labels = [];
      for (const label of labels) {
        const overlaps = visibleLabels.some((other) =>
          Math.abs(label.y - other.y) < LABEL_HEIGHT &&
          label.x < other.x + other.width &&
          other.x < label.x + label.width,
        );
        if (!overlaps) {
          label.sprite.visible = true;
          visibleLabels.push(label);
        }
      }

      if (targetMarker.visible) {
        const pulse = 1 + Math.sin(now / 260) * 0.08;
        targetMarker.scale.setScalar(pulse);
      }

      composer.render();
      animationFrame = window.requestAnimationFrame(animate);
    };

    const handleContextLost = (event: Event) => {
      event.preventDefault();
      propsRef.current.onUnavailable();
    };
    renderer.domElement.addEventListener('webglcontextlost', handleContextLost, false);

    const handleResize = () => {
      if (!host.clientWidth || !host.clientHeight) return;
      camera.aspect = host.clientWidth / host.clientHeight;
      camera.updateProjectionMatrix();
      renderer.setSize(host.clientWidth, host.clientHeight);
      composer.setSize(host.clientWidth, host.clientHeight);
      // Panel layout may shift with the window; drop the cached bounds.
      panelBoundsCache = null;
    };
    resizeObserver = new ResizeObserver(handleResize);
    resizeObserver.observe(host);
    handleResize();

    const handlePointerDown = (event: PointerEvent) => {
      event.preventDefault();
      renderer.domElement.setPointerCapture(event.pointerId);
      previousPointer = {
        button: event.button,
        x: event.clientX,
        y: event.clientY,
        lastX: event.clientX,
        lastY: event.clientY,
        moved: false,
        ctrlKey: event.ctrlKey,
        shiftKey: event.shiftKey,
      };
    };

    const handlePointerMove = (event: PointerEvent) => {
      if (!previousPointer) {
        const hit = pickObject(event);
        if (hit !== hoveredId) {
          hoveredId = hit;
          propsRef.current.onHoverObject(hit);
        }
        renderer.domElement.style.cursor = hit ? 'pointer' : 'grab';
        return;
      }
      const dx = event.clientX - previousPointer.lastX;
      const dy = event.clientY - previousPointer.lastY;
      if (Math.hypot(event.clientX - previousPointer.x, event.clientY - previousPointer.y) > 4) {
        previousPointer.moved = true;
      }
      if (previousPointer.button === 0 && previousPointer.moved) {
        propsRef.current.onRotate(dx * 0.32, dy * 0.27);
      } else if (previousPointer.button === 1 && previousPointer.moved) {
        const rect = renderer.domElement.getBoundingClientRect();
        const distance = camera.position.distanceTo(currentFocus);
        const unitsPerPixel = (distance * 0.8) / Math.max(rect.height, 1);
        const yaw = THREE.MathUtils.degToRad(propsRef.current.cameraYaw);
        panOffset.x += (dx * Math.sin(yaw) - dy * Math.cos(yaw)) * unitsPerPixel;
        panOffset.z -= (dx * Math.cos(yaw) + dy * Math.sin(yaw)) * unitsPerPixel;
        panOffset.clampLength(0, MAX_PAN_OFFSET);
      } else if (previousPointer.button === 2 && previousPointer.ctrlKey && previousPointer.moved) {
        // Ctrl + right-drag is reserved for vertical target placement.
      }
      previousPointer.lastX = event.clientX;
      previousPointer.lastY = event.clientY;
    };

    const handlePointerLeave = () => {
      if (previousPointer || hoveredId === null) {
        return;
      }
      hoveredId = null;
      propsRef.current.onHoverObject(null);
    };

    const handlePointerUp = (event: PointerEvent) => {
      if (!previousPointer) return;
      const state = previousPointer;
      previousPointer = null;
      if (state.button === 0 && !state.moved) {
        const hit = pickObject(event);
        propsRef.current.onObjectSelect(hit);
        hoveredId = hit;
        propsRef.current.onHoverObject(hit);
      } else if (state.button === 2 && state.shiftKey) {
        propsRef.current.onMapClick(0, 0, 'cancel', true, null, 0);
      } else if (state.button === 2) {
        const shipZ = propsRef.current.ourObject?.position_z || 0;
        const isAltitudeDrag = state.ctrlKey && state.moved;
        const point = isAltitudeDrag
          ? pointOnPlaneAt(state.x, state.y, shipZ)
          : pointOnPlane(event, shipZ);
        if (point) {
          const hit = isAltitudeDrag ? null : pickObject(event);
          const rect = renderer.domElement.getBoundingClientRect();
          const altitudeScale =
            (camera.position.distanceTo(currentFocus) * 1.4) / Math.max(rect.height, 1);
          const targetZ = isAltitudeDrag
            ? shipZ - (event.clientY - state.y) * altitudeScale
            : shipZ;
          propsRef.current.onMapClick(
            point.x,
            point.y,
            'right',
            event.altKey,
            hit,
            targetZ,
          );
        }
      }
      renderer.domElement.style.cursor = 'grab';
    };

    const handleDoubleClick = (event: MouseEvent) => {
      const hit = pickObject(event);
      if (!hit) return;
      const shipZ = propsRef.current.ourObject?.position_z || 0;
      const point = pointOnPlane(event, shipZ);
      if (point) {
        propsRef.current.onMapClick(point.x, point.y, 'double', event.altKey, hit, shipZ);
      }
    };

    const handleWheel = (event: WheelEvent) => {
      event.preventDefault();
      propsRef.current.onZoom(event.deltaY > 0 ? 0.88 : 1.14);
    };

    const handleContextMenu = (event: MouseEvent) => event.preventDefault();
    const handlePointerCancel = () => {
      previousPointer = null;
      handlePointerLeave();
    };

    renderer.domElement.addEventListener('pointerdown', handlePointerDown);
    renderer.domElement.addEventListener('pointermove', handlePointerMove);
    renderer.domElement.addEventListener('pointerleave', handlePointerLeave);
    renderer.domElement.addEventListener('pointerup', handlePointerUp);
    renderer.domElement.addEventListener('pointercancel', handlePointerCancel);
    renderer.domElement.addEventListener('dblclick', handleDoubleClick);
    renderer.domElement.addEventListener('wheel', handleWheel, { passive: false });
    renderer.domElement.addEventListener('contextmenu', handleContextMenu);

    animationFrame = window.requestAnimationFrame(animate);

    return () => {
      sceneDisposed = true;
      window.cancelAnimationFrame(animationFrame);
      resizeObserver?.disconnect();
      renderer.domElement.removeEventListener('webglcontextlost', handleContextLost);
      renderer.domElement.removeEventListener('pointerdown', handlePointerDown);
      renderer.domElement.removeEventListener('pointermove', handlePointerMove);
      renderer.domElement.removeEventListener('pointerleave', handlePointerLeave);
      renderer.domElement.removeEventListener('pointerup', handlePointerUp);
      renderer.domElement.removeEventListener('pointercancel', handlePointerCancel);
      renderer.domElement.removeEventListener('dblclick', handleDoubleClick);
      renderer.domElement.removeEventListener('wheel', handleWheel);
      renderer.domElement.removeEventListener('contextmenu', handleContextMenu);
      disposeObject(scene);
      // Release the GL context too: dispose() alone leaves it to the GC, and
      // reopening the console repeatedly can exhaust the browser's context
      // limit (~16), killing WebGL for the whole client.
      composer.dispose();
      renderer.dispose();
      renderer.forceContextLoss();
      renderer.domElement.remove();
    };
  }, []);

  return (
    <div ref={hostRef} className="orbital-three-host">
      <canvas ref={compassRef} className="orbital-three-compass" aria-label="Flight compass" />
    </div>
  );
};
