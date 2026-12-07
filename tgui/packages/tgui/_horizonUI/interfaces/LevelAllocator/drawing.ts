import type { Claim, Rect, Root, Size, View } from './types';
import { claimAt, claimKey, KIND_STYLES } from './utils';

/** Distance between the grid lines, in tiles. */
const GRID_STEP = 32;

export type Scene = {
  root: Root;
  view: View;
  size: Size;
  worldWidth: number;
  worldHeight: number;
  selectedKey: string | null;
  hover: { x: number; y: number } | null;
};

type Box = {
  left: number;
  top: number;
  width: number;
  height: number;
};

/** A rectangle of tiles as a box of the canvas, which has y growing downwards. */
const boxOf = (rect: Rect, worldHeight: number): Box => ({
  left: rect.x - 1,
  top: worldHeight - (rect.y + rect.height - 1),
  width: rect.width,
  height: rect.height,
});

/** Diagonal lines inside a box, to mark space that is taken but not used. */
const hatch = (
  ctx: CanvasRenderingContext2D,
  box: Box,
  color: string,
  pixel: number,
) => {
  const step = 8 * pixel;
  ctx.save();
  ctx.beginPath();
  ctx.rect(box.left, box.top, box.width, box.height);
  ctx.clip();
  ctx.strokeStyle = color;
  ctx.lineWidth = pixel;
  ctx.beginPath();
  for (let shift = -box.height; shift < box.width; shift += step) {
    ctx.moveTo(box.left + shift, box.top + box.height);
    ctx.lineTo(box.left + shift + box.height, box.top);
  }
  ctx.stroke();
  ctx.restore();
};

/** Lines of text in the top left corner of a box, cut off at its edge. */
const writeLines = (
  ctx: CanvasRenderingContext2D,
  box: Box,
  lines: string[],
  color: string,
  pixel: number,
) => {
  ctx.save();
  ctx.beginPath();
  ctx.rect(box.left, box.top, box.width, box.height);
  ctx.clip();
  ctx.fillStyle = color;
  ctx.font = `${12 * pixel}px sans-serif`;
  ctx.textBaseline = 'top';
  lines.forEach((line, index) => {
    ctx.fillText(
      line,
      box.left + 4 * pixel,
      box.top + (4 + index * 15) * pixel,
    );
  });
  ctx.restore();
};

const drawClaim = (
  ctx: CanvasRenderingContext2D,
  claim: Claim,
  worldHeight: number,
  scale: number,
  pixel: number,
  emphasis: 'none' | 'hover' | 'selected',
) => {
  const style = KIND_STYLES[claim.kind];
  const box = boxOf(claim, worldHeight);
  ctx.fillStyle = style.fill;
  ctx.fillRect(box.left, box.top, box.width, box.height);
  ctx.strokeStyle = emphasis === 'selected' ? '#ffffff' : style.stroke;
  ctx.lineWidth = (emphasis === 'selected' ? 3 : 1.5) * pixel;
  ctx.strokeRect(box.left, box.top, box.width, box.height);
  if (emphasis === 'hover') {
    ctx.strokeStyle = 'rgba(255, 255, 255, 0.6)';
    ctx.lineWidth = pixel;
    ctx.strokeRect(box.left, box.top, box.width, box.height);
  }
  if (box.width * scale < 56 || box.height * scale < 20) {
    return;
  }
  const lines = [claim.name];
  if (box.height * scale >= 36) {
    lines.push(`${claim.width} x ${claim.height}`);
  }
  writeLines(ctx, box, lines, '#ffffff', pixel);
};

export const drawScene = (ctx: CanvasRenderingContext2D, scene: Scene) => {
  const { root, view, size, worldWidth, worldHeight, selectedKey, hover } =
    scene;
  const { scale } = view;
  // One screen pixel in the units the scene is drawn in, so lines keep their width while zooming.
  const pixel = 1 / scale;

  ctx.clearRect(0, 0, size.width, size.height);
  ctx.save();
  ctx.translate(view.offsetX, view.offsetY);
  ctx.scale(scale, scale);

  ctx.fillStyle = '#0b0e14';
  ctx.fillRect(0, 0, worldWidth, worldHeight);

  ctx.strokeStyle = 'rgba(255, 255, 255, 0.05)';
  ctx.lineWidth = pixel;
  ctx.beginPath();
  for (let x = GRID_STEP; x < worldWidth; x += GRID_STEP) {
    ctx.moveTo(x, 0);
    ctx.lineTo(x, worldHeight);
  }
  for (let y = GRID_STEP; y < worldHeight; y += GRID_STEP) {
    ctx.moveTo(0, y);
    ctx.lineTo(worldWidth, y);
  }
  ctx.stroke();

  // An exclusive claim holds the whole footprint, including what it does not use.
  if (root.claims.some((claim) => !!claim.exclusive)) {
    hatch(
      ctx,
      { left: 0, top: 0, width: worldWidth, height: worldHeight },
      'rgba(160, 165, 175, 0.18)',
      pixel,
    );
  }

  ctx.setLineDash([4 * pixel, 3 * pixel]);
  ctx.strokeStyle = 'rgba(255, 255, 255, 0.22)';
  ctx.lineWidth = pixel;
  for (const rect of root.free) {
    const box = boxOf(rect, worldHeight);
    ctx.fillStyle = 'rgba(255, 255, 255, 0.035)';
    ctx.fillRect(box.left, box.top, box.width, box.height);
    ctx.strokeRect(box.left, box.top, box.width, box.height);
    if (box.width * scale >= 56 && box.height * scale >= 20) {
      writeLines(
        ctx,
        box,
        [`free ${rect.width} x ${rect.height}`],
        'rgba(255, 255, 255, 0.4)',
        pixel,
      );
    }
  }
  ctx.setLineDash([]);

  const hovered = hover ? claimAt(root, hover.x, hover.y) : undefined;
  let selected: Claim | undefined;
  for (const claim of root.claims) {
    if (claimKey(root.id, claim) === selectedKey) {
      selected = claim;
      continue;
    }
    drawClaim(
      ctx,
      claim,
      worldHeight,
      scale,
      pixel,
      claim === hovered ? 'hover' : 'none',
    );
  }
  // The selected claim goes last, so no neighbour covers its outline.
  if (selected) {
    drawClaim(ctx, selected, worldHeight, scale, pixel, 'selected');
  }

  ctx.strokeStyle = 'rgba(100, 150, 255, 0.4)';
  ctx.lineWidth = 2 * pixel;
  ctx.strokeRect(0, 0, worldWidth, worldHeight);
  ctx.restore();
};
