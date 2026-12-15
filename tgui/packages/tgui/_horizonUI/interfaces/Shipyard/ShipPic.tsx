/**
 * The colour ship picture (ported from Voidcrew's LobbyTerminal ShipPic.tsx): the hull's
 * pre-rendered preview inside a Well.
 *
 * Scale: whole screen pixels per tile, the largest that fits inside a padding of 4 * lw. 16 px
 * tiles or more snap down to a multiple of 16 and draw pixelated; anything smaller is a smooth
 * downscale at a whole number of px per tile, so tiles never land between pixels.
 *
 * A hull with no preview shows `NO PICTURE ON FILE`.
 */
import { type CSSProperties } from 'react';

import { getPreview } from './previews';
import { useGrid, Well } from './term';

export const NO_PICTURE = 'NO PICTURE ON FILE';

export function ShipPic(props: {
  /** Cells; y and h may be quarter rows. */
  x: number;
  y: number;
  w: number;
  h: number;
  hull: string;
}) {
  const { x, y, w, h, hull } = props;
  const { cw, ch, lw } = useGrid();
  const preview = getPreview(hull);

  // The well's inside: its rect less the 1 px screen border on each side.
  const sw = Math.round((x + w) * cw) - Math.round(x * cw) - 2;
  const sh = Math.round((y + h) * ch) - Math.round(y * ch) - 2;
  const pad = 4 * lw;
  const small = sw < 8 * lw + 8 || sh < 8 * lw + 8;
  if (!preview || small) {
    return <Well x={x} y={y} w={w} h={h} note={NO_PICTURE} />;
  }

  const tile = 16;
  const aw = sw - pad * 2;
  const ah = sh - pad * 2;
  let d = Math.floor(Math.min(aw / preview.width, ah / preview.height));
  const crisp = d >= tile;
  if (crisp) {
    d = Math.floor(d / tile) * tile;
  }
  d = Math.max(1, d);
  const iw = preview.width * d;
  const ih = preview.height * d;
  const rendering = crisp ? 'pixelated' : 'auto';

  const left = Math.round((sw - iw) / 2);
  const top = Math.round((sh - ih) / 2);
  const style: CSSProperties = {
    position: 'absolute',
    width: iw,
    height: ih,
    left,
    top,
  };
  return (
    <Well x={x} y={y} w={w} h={h}>
      <div style={style}>
        <img
          src={preview.png}
          style={{
            position: 'absolute',
            left: 0,
            top: 0,
            width: iw,
            height: ih,
            imageRendering: rendering,
          }}
        />
      </div>
    </Well>
  );
}
