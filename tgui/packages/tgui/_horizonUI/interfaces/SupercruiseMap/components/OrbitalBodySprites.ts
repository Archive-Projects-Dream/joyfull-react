import * as THREE from 'three';
import type { StarClass } from '../types';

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

export function makeStarSprites(radius: number, starClass: StarClass = 'yellow_dwarf') {
  const coreSize = 2.16;
  const glow = bodySprite(radius * 4.4, true);
  const core = bodySprite(radius * coreSize);
  core.sprite.userData.pickRadius = 1 / coreSize;
  const orange = starClass === 'orange_dwarf';

  if (core.context) {
    const gradient = core.context.createRadialGradient(CENTER, CENTER, 0, CENTER, CENTER, CENTER);
    gradient.addColorStop(0, orange ? '#ffe4be' : '#fffef3');
    gradient.addColorStop(0.58, orange ? '#ffb269' : '#fff0b0');
    gradient.addColorStop(0.86, orange ? '#ed7740' : '#ffc850');
    gradient.addColorStop(0.92, orange ? 'rgba(239, 106, 52, 0.88)' : 'rgba(255, 173, 45, 0.86)');
    gradient.addColorStop(1, 'transparent');
    core.context.fillStyle = gradient;
    core.context.fillRect(0, 0, TEXTURE_SIZE, TEXTURE_SIZE);
  }
  if (glow.context) {
    const gradient = glow.context.createRadialGradient(CENTER, CENTER, 0, CENTER, CENTER, CENTER);
    gradient.addColorStop(0, orange ? 'rgba(255, 117, 56, 0.36)' : 'rgba(255, 198, 83, 0.36)');
    gradient.addColorStop(0.46, orange ? 'rgba(226, 86, 38, 0.18)' : 'rgba(255, 150, 47, 0.18)');
    gradient.addColorStop(0.73, orange ? 'rgba(226, 86, 38, 0.035)' : 'rgba(255, 150, 47, 0.035)');
    gradient.addColorStop(1, 'transparent');
    glow.context.fillStyle = gradient;
    glow.context.fillRect(0, 0, TEXTURE_SIZE, TEXTURE_SIZE);
  }
  return { core: core.sprite, glow: glow.sprite };
}
