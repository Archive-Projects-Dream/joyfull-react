import {
  type PointerEvent,
  useEffect,
  useMemo,
  useRef,
  useState,
  type WheelEvent,
} from 'react';

import { levelPixels, templatesOn } from './render';
import { OBJECT_KINDS, type Preview } from './types';

const MAX_ZOOM = 32;
const PADDING = 8;

export type Overlays = {
  docks: boolean;
  templates: boolean;
  /** Object kinds (1-based) that are drawn. */
  objects: Set<number>;
};

type Props = {
  preview: Preview;
  /** Decoded turf indices of every level. */
  levels: Uint16Array[];
  level: number;
  overlays: Overlays;
  onHover: (text: string) => void;
};

/** zoom 1 fits the map; x and y are the pan in screen pixels. */
type Camera = { zoom: number; x: number; y: number };

const HOME: Camera = { zoom: 1, x: 0, y: 0 };

/** The map of one level. Wheel zooms around the cursor, drag pans. */
export function MapView(props: Props) {
  const { preview, levels, level, overlays, onHover } = props;
  const { size } = preview;
  const hostRef = useRef<HTMLDivElement>(null);
  const canvasRef = useRef<HTMLCanvasElement>(null);
  const dragRef = useRef<[number, number] | null>(null);
  const [box, setBox] = useState({ width: 0, height: 0 });
  const [camera, setCamera] = useState(HOME);

  useEffect(() => {
    const host = hostRef.current;
    if (!host) {
      return;
    }
    const observer = new ResizeObserver(([entry]) => {
      const { width, height } = entry.contentRect;
      setBox({ width: Math.floor(width), height: Math.floor(height) });
    });
    observer.observe(host);
    return () => observer.disconnect();
  }, []);

  useEffect(() => setCamera(HOME), [size]);

  const image = useMemo(() => {
    const canvas = document.createElement('canvas');
    canvas.width = size;
    canvas.height = size;
    const data = new ImageData(levelPixels(preview, levels, level), size, size);
    canvas.getContext('2d')?.putImageData(data, 0, 0);
    return canvas;
  }, [preview, levels, level, size]);

  const scale =
    (Math.max(1, Math.min(box.width, box.height) - PADDING * 2) / size) *
    camera.zoom;
  const left = (box.width - size * scale) / 2 + camera.x;
  const top = (box.height - size * scale) / 2 + camera.y;

  useEffect(() => {
    const ctx = canvasRef.current?.getContext('2d');
    if (!ctx) {
      return;
    }
    ctx.clearRect(0, 0, box.width, box.height);
    ctx.imageSmoothingEnabled = false;
    ctx.drawImage(image, left, top, size * scale, size * scale);

    /** Outline of the inclusive tile rectangle with a label. */
    function outline(
      x1: number,
      y1: number,
      x2: number,
      y2: number,
      color: string,
      label: string,
    ) {
      if (!ctx) {
        return;
      }
      const x = left + (x1 - 1) * scale;
      const y = top + (size - y2) * scale;
      ctx.strokeStyle = color;
      ctx.lineWidth = 2;
      ctx.strokeRect(x, y, (x2 - x1 + 1) * scale, (y2 - y1 + 1) * scale);
      ctx.fillStyle = color;
      ctx.fillText(label, x + 3, y + 12);
    }

    ctx.font = '11px sans-serif';
    if (overlays.templates) {
      for (const t of templatesOn(preview, level + 1)) {
        outline(t.x1, t.y1, t.x2, t.y2, '#ffe14d', t.name);
      }
    }
    if (overlays.docks) {
      for (const d of preview.docks) {
        if (d.z === level + 1) {
          const x2 = d.x + d.width - 1;
          const y2 = d.y + d.height - 1;
          outline(d.x, d.y, x2, y2, '#4dd2ff', d.id);
        }
      }
    }
    const mark = Math.max(3, scale);
    for (const [x, y, kind] of preview.levels[level].objects) {
      if (!overlays.objects.has(kind)) {
        continue;
      }
      ctx.fillStyle = OBJECT_KINDS[kind - 1].color;
      ctx.fillRect(
        left + (x - 0.5) * scale - mark / 2,
        top + (size - y + 0.5) * scale - mark / 2,
        mark,
        mark,
      );
    }
  }, [image, preview, level, overlays, box, left, top, scale, size]);

  /** Cursor position relative to the canvas. */
  function cursor(event: PointerEvent | WheelEvent): [number, number] {
    const rect = canvasRef.current?.getBoundingClientRect();
    return rect
      ? [event.clientX - rect.left, event.clientY - rect.top]
      : [0, 0];
  }

  function handleWheel(event: WheelEvent) {
    const [cx, cy] = cursor(event);
    const step = event.deltaY < 0 ? 1.25 : 0.8;
    setCamera((old) => {
      const zoom = Math.min(MAX_ZOOM, Math.max(1, old.zoom * step));
      if (zoom === 1) {
        return HOME;
      }
      const ratio = zoom / old.zoom;
      // Keep the tile under the cursor where it is.
      const dx = cx - box.width / 2;
      const dy = cy - box.height / 2;
      return {
        zoom,
        x: dx - (dx - old.x) * ratio,
        y: dy - (dy - old.y) * ratio,
      };
    });
  }

  function handleMove(event: PointerEvent) {
    const [cx, cy] = cursor(event);
    const drag = dragRef.current;
    if (drag) {
      dragRef.current = [cx, cy];
      setCamera((old) => ({
        zoom: old.zoom,
        x: old.x + cx - drag[0],
        y: old.y + cy - drag[1],
      }));
      return;
    }
    const column = Math.floor((cx - left) / scale);
    const row = Math.floor((cy - top) / scale);
    if (column < 0 || column >= size || row < 0 || row >= size) {
      onHover('');
      return;
    }
    const x = column + 1;
    const y = size - row;
    const parts = [`(${x}, ${y})`];
    const turf = preview.turfs[levels[level][row * size + column]];
    parts.push(turf.path);
    for (const [ox, oy, kind] of preview.levels[level].objects) {
      if (ox === x && oy === y) {
        parts.push(OBJECT_KINDS[kind - 1].name);
      }
    }
    for (const t of templatesOn(preview, level + 1)) {
      if (x >= t.x1 && x <= t.x2 && y >= t.y1 && y <= t.y2) {
        parts.push(t.name);
      }
    }
    onHover(parts.join(' · '));
  }

  return (
    <div
      ref={hostRef}
      style={{ position: 'absolute', inset: 0, overflow: 'hidden' }}
    >
      <canvas
        ref={canvasRef}
        width={box.width}
        height={box.height}
        style={{ display: 'block', cursor: 'crosshair', touchAction: 'none' }}
        onWheel={handleWheel}
        onPointerDown={(event) => {
          event.currentTarget.setPointerCapture(event.pointerId);
          dragRef.current = cursor(event);
        }}
        onPointerUp={() => {
          dragRef.current = null;
        }}
        onPointerCancel={() => {
          dragRef.current = null;
        }}
        onPointerMove={handleMove}
        onPointerLeave={() => onHover('')}
        onDoubleClick={() => setCamera(HOME)}
      />
    </div>
  );
}
