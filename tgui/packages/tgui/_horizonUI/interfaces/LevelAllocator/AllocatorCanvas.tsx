import { useEffect, useRef, useState } from 'react';
import { Button } from 'tgui-core/components';
import { drawScene } from './drawing';
import type { Claim, Root, Size, View } from './types';
import { claimAt, fitView, tileAt, zoomAt } from './utils';

/** How far the pointer has to travel before a press counts as a drag and not as a click. */
const DRAG_THRESHOLD = 4;

type Props = {
  root: Root;
  worldWidth: number;
  worldHeight: number;
  selectedKey: string | null;
  onSelect: (claim: Claim | null) => void;
};

type Drag = {
  startX: number;
  startY: number;
  origin: View;
  moved: boolean;
};

/** The footprint of one root, drawn on a canvas that can be panned and zoomed. */
export const AllocatorCanvas = (props: Props) => {
  const { root, worldWidth, worldHeight, selectedKey, onSelect } = props;
  const containerRef = useRef<HTMLDivElement>(null);
  const canvasRef = useRef<HTMLCanvasElement>(null);
  const dragRef = useRef<Drag | null>(null);
  const [size, setSize] = useState<Size>({ width: 0, height: 0 });
  // Empty until someone pans or zooms, which keeps the footprint fitted to the window.
  const [view, setView] = useState<View | null>(null);
  const [hover, setHover] = useState<{ x: number; y: number } | null>(null);
  const [dragging, setDragging] = useState(false);

  const activeView = view ?? fitView(size, worldWidth, worldHeight);
  // The wheel listener lives outside of React and has to read the latest values.
  const viewRef = useRef(activeView);
  viewRef.current = activeView;

  useEffect(() => {
    const container = containerRef.current;
    if (!container) {
      return;
    }
    const observer = new ResizeObserver(() => {
      const rect = container.getBoundingClientRect();
      setSize({
        width: Math.round(rect.width),
        height: Math.round(rect.height),
      });
    });
    observer.observe(container);
    return () => observer.disconnect();
  }, []);

  // React attaches wheel listeners as passive, and zooming has to stop the page from scrolling.
  useEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas) {
      return;
    }
    const onWheel = (event: WheelEvent) => {
      event.preventDefault();
      const rect = canvas.getBoundingClientRect();
      setView(
        zoomAt(
          viewRef.current,
          event.deltaY > 0 ? 0.9 : 1.1,
          event.clientX - rect.left,
          event.clientY - rect.top,
        ),
      );
    };
    canvas.addEventListener('wheel', onWheel, { passive: false });
    return () => canvas.removeEventListener('wheel', onWheel);
  }, []);

  useEffect(() => {
    const canvas = canvasRef.current;
    const ctx = canvas?.getContext('2d');
    if (!canvas || !ctx || size.width === 0 || size.height === 0) {
      return;
    }
    const ratio = window.devicePixelRatio || 1;
    canvas.width = size.width * ratio;
    canvas.height = size.height * ratio;
    ctx.setTransform(ratio, 0, 0, ratio, 0, 0);
    drawScene(ctx, {
      root,
      view: activeView,
      size,
      worldWidth,
      worldHeight,
      selectedKey,
      hover,
    });
  }, [
    root,
    size,
    activeView.scale,
    activeView.offsetX,
    activeView.offsetY,
    worldWidth,
    worldHeight,
    selectedKey,
    hover,
  ]);

  const pointOf = (event: React.PointerEvent<HTMLCanvasElement>) => {
    const rect = event.currentTarget.getBoundingClientRect();
    return { x: event.clientX - rect.left, y: event.clientY - rect.top };
  };

  const handlePointerDown = (event: React.PointerEvent<HTMLCanvasElement>) => {
    if (event.button !== 0) {
      return;
    }
    event.currentTarget.setPointerCapture(event.pointerId);
    const point = pointOf(event);
    dragRef.current = {
      startX: point.x,
      startY: point.y,
      origin: viewRef.current,
      moved: false,
    };
    setDragging(true);
  };

  const handlePointerMove = (event: React.PointerEvent<HTMLCanvasElement>) => {
    const point = pointOf(event);
    const drag = dragRef.current;
    if (drag) {
      const shiftX = point.x - drag.startX;
      const shiftY = point.y - drag.startY;
      if (!drag.moved && Math.hypot(shiftX, shiftY) < DRAG_THRESHOLD) {
        return;
      }
      drag.moved = true;
      setView({
        ...drag.origin,
        offsetX: drag.origin.offsetX + shiftX,
        offsetY: drag.origin.offsetY + shiftY,
      });
      return;
    }
    const tile = tileAt(point.x, point.y, viewRef.current, worldHeight);
    const inside =
      tile.x >= 1 &&
      tile.x <= worldWidth &&
      tile.y >= 1 &&
      tile.y <= worldHeight;
    if (!inside) {
      setHover(null);
    } else if (!hover || hover.x !== tile.x || hover.y !== tile.y) {
      setHover(tile);
    }
  };

  const handlePointerUp = (event: React.PointerEvent<HTMLCanvasElement>) => {
    const drag = dragRef.current;
    dragRef.current = null;
    setDragging(false);
    if (!drag || drag.moved) {
      return;
    }
    const point = pointOf(event);
    const tile = tileAt(point.x, point.y, viewRef.current, worldHeight);
    onSelect(claimAt(root, tile.x, tile.y) ?? null);
  };

  const zoomFromCenter = (factor: number) =>
    setView(zoomAt(viewRef.current, factor, size.width / 2, size.height / 2));

  const hovered = hover ? claimAt(root, hover.x, hover.y) : undefined;

  return (
    <div
      ref={containerRef}
      style={{
        width: '100%',
        height: '100%',
        position: 'relative',
        overflow: 'hidden',
        background: 'linear-gradient(160deg, #121620 0%, #0a0c10 100%)',
        borderRadius: '6px',
        border: '1px solid rgba(255, 255, 255, 0.1)',
      }}
    >
      <canvas
        ref={canvasRef}
        style={{
          position: 'absolute',
          inset: 0,
          width: '100%',
          height: '100%',
          cursor: dragging ? 'grabbing' : 'grab',
          touchAction: 'none',
        }}
        onPointerDown={handlePointerDown}
        onPointerMove={handlePointerMove}
        onPointerUp={handlePointerUp}
        onPointerLeave={() => setHover(null)}
      />
      <div
        style={{
          position: 'absolute',
          left: '8px',
          bottom: '6px',
          pointerEvents: 'none',
          fontSize: '12px',
          color: 'rgba(255, 255, 255, 0.75)',
          textShadow: '0 0 4px #000',
        }}
      >
        {hover ? `x ${hover.x}, y ${hover.y}` : 'Drag to pan, scroll to zoom'}
        {hovered ? ` - ${hovered.name}` : ''}
      </div>
      <div
        style={{
          position: 'absolute',
          right: '8px',
          top: '8px',
          display: 'flex',
          gap: '4px',
        }}
      >
        <Button
          icon="magnifying-glass-minus"
          tooltip="Zoom out"
          onClick={() => zoomFromCenter(0.8)}
        />
        <Button
          icon="expand"
          tooltip="Fit the whole footprint"
          onClick={() => setView(null)}
        />
        <Button
          icon="magnifying-glass-plus"
          tooltip="Zoom in"
          onClick={() => zoomFromCenter(1.25)}
        />
      </div>
    </div>
  );
};
