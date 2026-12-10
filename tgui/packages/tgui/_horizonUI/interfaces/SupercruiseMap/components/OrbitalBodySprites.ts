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
  const glow = bodySprite(radius * 6.5, true);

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
    gradient.addColorStop(0, 'rgba(255, 217, 55, 0.55)');
    gradient.addColorStop(0.24, 'rgba(255, 187, 72, 0.32)');
    gradient.addColorStop(0.55, 'rgba(242, 135, 57, 0.055)');
    gradient.addColorStop(1, 'rgba(242, 135, 57, 0)');
    glow.context.fillStyle = gradient;
    glow.context.fillRect(0, 0, TEXTURE_SIZE, TEXTURE_SIZE);
  }
  return { core: core.sprite, glow: glow.sprite };
}
