/**
 * HULL RECORD (ported from Voidcrew's LobbyTerminal HullRecord.tsx). It replaces the list in
 * the same box, captioned with the hull's full name. Left: the hull's picture over its
 * description. Right, past a rule: the berths as the big figure, the rooms (compartments) and
 * crew (job slots), the price in credits, and the big FIT OUT key (BILL for a hull with
 * nothing to fit).
 *
 * PageUp and PageDown step through the catalog in list order here.
 */
import type { ReactNode } from 'react';

import { usePager } from './nav';
import { ShipPic } from './ShipPic';
import {
  Big,
  bodyRows,
  BODY_Y,
  Box,
  BOX_Y,
  cut,
  Key,
  Put,
  RPut,
  safe,
  useGrid,
  VRule,
  wrap,
  wrapMax,
} from './term';
import type { Hull } from './types';

/** Left column: columns 1 to 39. */
const LW = 39;
/** Right column: columns 43 to 61. */
const RX = 43;
const RW = 19;
/** Right-aligned figures end on column 61. */
const R_END = 62;

/** PageUp / PageDown step through the catalog while the record is open. */
function useHullKeys(catalog: Hull[], hull: Hull, onOpen: (hull: Hull) => void) {
  usePager((d) => {
    const at = catalog.findIndex((h) => h.id === hull.id);
    const to = at + d;
    if (at >= 0 && to >= 0 && to < catalog.length) {
      onOpen(catalog[to]);
    }
  });
}

/** The record always takes the whole main box. */
export function HullRecord(props: {
  catalog: Hull[];
  hull: Hull;
  onFitOut: () => void;
  onOpen: (hull: Hull) => void;
}) {
  const { hull, onFitOut, onOpen, catalog } = props;
  const { rows } = useGrid();
  useHullKeys(catalog, hull, onOpen);
  const M = rows;
  const B = bodyRows(M);
  const out: ReactNode[] = [];

  out.push(
    <Box
      key="box"
      x={0}
      y={BOX_Y}
      w={63}
      h={M - 3.5}
      caption={safe(hull.name).toUpperCase()}
    />,
    <VRule key="vr" x={41} y={BOX_Y} h={M - 3.5} />,
  );

  // Left: the picture takes every row the description leaves, never under 7.
  const desc = safe(hull.desc);
  const lines = desc ? wrap(desc, LW).length : 0;
  const L = Math.min(lines, Math.max(0, Math.floor(B - 0.5 - 7)));
  const P = L > 0 ? B - L - 0.5 : B;
  out.push(<ShipPic key="pic" x={1} y={BODY_Y} w={LW} h={P} hull={hull.id} />);
  if (L > 0) {
    wrapMax(desc, LW, L).forEach((line, i) => {
      out.push(
        <Put key={`d${i}`} x={1} y={BODY_Y + 0.5 + P + i}>
          {line}
        </Put>,
      );
    });
  }

  // Right: names when the column has the rows, else counts.
  const rooms = hull.sections.map((sl) => safe(sl.name).toUpperCase());
  const jobs = hull.jobs;
  const priced = hull.cost > 0;
  const priceRows = Math.max(1, priced ? 1 : 0);
  const need =
    3.75 +
    (rooms.length ? rooms.length + 1.5 : 0) +
    (jobs.length ? jobs.length + 1.5 : 0) +
    1 +
    priceRows +
    2.5;
  const names = need <= B;
  const listed = rooms.length + jobs.length + priceRows;
  const lp = names
    ? Math.min(1.5, 1 + Math.floor(((B - need) / Math.max(1, listed)) * 4) / 4)
    : 1;

  let y = BODY_Y;
  out.push(
    <Big
      key="bn"
      x={RX}
      w={RW}
      y={y}
      scale={2.25}
      align="center"
      cls="acc"
    >
      {String(hull.berths)}
    </Big>,
    <Put key="bw" x={RX + Math.floor((RW - 6) / 2)} y={y + 2.25}>
      BERTHS
    </Put>,
  );
  y += 3.25 + (names ? 0.5 : 0.25);

  if (names) {
    if (rooms.length) {
      out.push(
        <Put key="rh" x={RX} y={y} cls="dim">
          ROOMS
        </Put>,
      );
      y += 1;
      rooms.forEach((label, i) => {
        out.push(
          <Put key={`r${i}`} x={RX} y={y}>
            {cut(label, RW)}
          </Put>,
        );
        y += lp;
      });
      y += 0.5;
    }
    if (jobs.length) {
      out.push(
        <Put key="jh" x={RX} y={y} cls="dim">
          CREW
        </Put>,
      );
      y += 1;
      jobs.forEach(([title, slots], i) => {
        out.push(
          <Put key={`j${i}`} x={RX} y={y}>
            {cut(`${slots}x ${safe(title)}`, RW)}
          </Put>,
        );
        y += lp;
      });
      y += 0.5;
    }
  } else {
    const counts: [string, number][] = [];
    if (rooms.length) {
      counts.push(['ROOMS', rooms.length]);
    }
    if (jobs.length) {
      counts.push(['CREW', jobs.length]);
    }
    counts.forEach(([word, n], i) => {
      out.push(
        <Put key={`ch${i}`} x={RX} y={y} cls="dim">
          {word}
        </Put>,
        <RPut key={`cv${i}`} x={R_END} y={y}>
          {String(Math.min(99, n))}
        </RPut>,
      );
      y += 1;
    });
    if (counts.length) {
      y += 0.25;
    }
  }

  out.push(
    <Put key="ph" x={RX} y={y} cls="dim">
      PRICE
    </Put>,
  );
  y += 1;
  if (!priced) {
    out.push(
      <Put key="pw" x={RX} y={y} cls="dim">
        FREE
      </Put>,
    );
  } else {
    out.push(
      <Put key="pl" x={RX} y={y} cls="dim">
        CREDITS
      </Put>,
      <RPut key="pv" x={R_END} y={y} cls="amb">
        {String(hull.cost)}
      </RPut>,
    );
    y += lp;
  }

  const canFit = hull.sections.length > 0;
  out.push(
    <Key
      key={`fit-${hull.id}`}
      kind="big"
      x={RX}
      y={M - 3.25}
      w={RW}
      h={2}
      label={canFit ? 'FIT OUT' : 'BILL'}
      auto={1}
      onClick={onFitOut}
    />,
  );

  return <>{out}</>;
}
