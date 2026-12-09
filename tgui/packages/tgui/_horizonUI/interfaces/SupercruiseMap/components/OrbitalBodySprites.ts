import * as THREE from 'three';

const TEXTURE_SIZE = 128;
const CENTER = TEXTURE_SIZE / 2;

function bodySprite(diameter: number, additive = false) {
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = TEXTURE_SIZE;
  const texture = new THREE.CanvasTexture(canvas);
  texture.colorSpace = THREE.SRGBColorSpace;
  const sprite = new THREE.Sprite(new THREE.SpriteMaterial({
    map: texture,
    transparent: true,
    depthWrite: false,
    toneMapped: false,
    blending: additive ? THREE.AdditiveBlending : THREE.NormalBlending,
  }));
  sprite.scale.set(diameter, diameter, 1);
  return { sprite, texture, context: canvas.getContext('2d') };
}

export function makeStarSprites(radius: number) {
  const core = bodySprite(radius * 2.4, true);
  const glow = bodySprite(radius * 9, true);

  if (core.context) {
    const gradient = core.context.createRadialGradient(CENTER, CENTER, 0, CENTER, CENTER, CENTER);
    gradient.addColorStop(0, '#fff');
    gradient.addColorStop(0.42, '#ffffe8');
    gradient.addColorStop(0.72, '#ffcf17');
    gradient.addColorStop(1, 'rgba(255, 174, 20, 0)');
    core.context.fillStyle = gradient;
    core.context.fillRect(0, 0, TEXTURE_SIZE, TEXTURE_SIZE);
  }
  if (glow.context) {
    const gradient = glow.context.createRadialGradient(CENTER, CENTER, 0, CENTER, CENTER, CENTER);
    gradient.addColorStop(0, 'rgba(255, 217, 55, 0.8)');
    gradient.addColorStop(0.24, 'rgba(255, 183, 33, 0.45)');
    gradient.addColorStop(0.55, 'rgba(242, 117, 19, 0.10)');
    gradient.addColorStop(1, 'rgba(242, 117, 19, 0)');
    glow.context.fillStyle = gradient;
    glow.context.fillRect(0, 0, TEXTURE_SIZE, TEXTURE_SIZE);
  }
  return { core: core.sprite, glow: glow.sprite };
}

export function makePlanetSprite(radius: number, color: THREE.Color) {
  const { sprite, texture, context } = bodySprite(radius * 2.7);
  const diskRadius = CENTER / 1.35;
  const day = color.clone().lerp(new THREE.Color('#fff1df'), 0.32).getStyle();
  const base = color.getStyle();
  const night = color.clone().lerp(new THREE.Color('#100c1c'), 0.77).getStyle();
  const sheen = color.clone().lerp(new THREE.Color('#c8deef'), 0.34).getStyle();
  let lastX: number | undefined;
  let lastY: number | undefined;
  let lastZ: number | undefined;

  // Keep the texture cached until the light direction changes enough to show.
  const setLight = (direction: THREE.Vector3) => {
    const x = Math.round(direction.x * 12) / 12;
    const y = Math.round(direction.y * 12) / 12;
    const z = Math.round(direction.z * 12) / 12;
    if (!context || (x === lastX && y === lastY && z === lastZ)) return;
    lastX = x;
    lastY = y;
    lastZ = z;

    context.clearRect(0, 0, TEXTURE_SIZE, TEXTURE_SIZE);
    const halo = context.createRadialGradient(CENTER, CENTER, diskRadius * 0.92, CENTER, CENTER, CENTER);
    halo.addColorStop(0, sheen);
    halo.addColorStop(1, 'transparent');
    context.globalAlpha = 0.24;
    context.fillStyle = halo;
    context.fillRect(0, 0, TEXTURE_SIZE, TEXTURE_SIZE);
    context.globalAlpha = 1;

    const lightX = CENTER + x * diskRadius * 0.84;
    const lightY = CENTER - y * diskRadius * 0.84;
    const shade = context.createRadialGradient(lightX, lightY, 0, lightX, lightY, diskRadius * (1.2 + z * 0.42));
    shade.addColorStop(0, z < -0.75 ? base : day);
    shade.addColorStop(0.52, base);
    shade.addColorStop(1, night);
    context.beginPath();
    context.arc(CENTER, CENTER, diskRadius, 0, Math.PI * 2);
    context.fillStyle = shade;
    context.fill();

    const limb = context.createRadialGradient(CENTER, CENTER, diskRadius * 0.57, CENTER, CENTER, diskRadius);
    limb.addColorStop(0, 'rgba(8, 6, 18, 0)');
    limb.addColorStop(1, 'rgba(8, 6, 18, 0.42)');
    context.fillStyle = limb;
    context.fill();
    texture.needsUpdate = true;
  };
  return { sprite, setLight };
}
