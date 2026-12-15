/**
 * BILL (ported from Voidcrew's LobbyTerminal Bill.tsx, credits for parts): a ledger. The crew,
 * then one slab row an item (the hull, each compartment's option) with the credit column, then
 * TOTAL, ON ACCOUNT and SHORT under the same column, then CHANGE FIT and COMMISSION. No
 * free-form price text, so nothing can run into a neighbour.
 *
 * The page sends the configuration and the total it showed; the server works the bill out
 * again, charges only its own figure and refuses one higher than the page showed.
 *
 * A tall pane puts the fitted ship's picture on top.
 */
import { type ReactNode, useState } from 'react';
import { useBackend } from 'tgui/backend';

import { ShipPic } from './ShipPic';
import {
  Band,
  BODY_Y,
  Box,
  BOX_Y,
  bodyRows,
  ClassFigures,
  ClassHeads,
  cut,
  fig,
  HRule,
  Key,
  Pager,
  Put,
  RPut,
  Slab,
  safe,
  useGrid,
  WipeAt,
  wrap,
  wrapMax,
} from './term';
import type { Bill, Hull, YardData } from './types';

/** Rounds down to a quarter row. */
const f4 = (v: number) => Math.floor(v * 4) / 4;
const clamp = (v: number, lo: number, hi: number) =>
  Math.max(lo, Math.min(hi, v));

/** Body columns 1 to 61. */
const W = 61;
/** A line's name: columns 3 to 28. */
const NAME_W = 26;
/** The right end of words in a slab (`STOCK`, `NOTHING DUE`): column 61. */
const WORD_END = 61;

/** `<n> BERTHS` in white, two spaces, the jobs dim, wrapped to at most `max` lines of 61. */
function crewLines(count: number, jobs: string, max: number) {
  const head = `${count} BERTHS`;
  // A stand-in word as wide as the head plus one, so the first line keeps two spaces after it.
  const lead = 'x'.repeat(head.length + 1);
  const all = wrap(jobs ? `${lead} ${jobs}` : lead, W);
  const lines = wrapMax(jobs ? `${lead} ${jobs}` : lead, W, max);
  return { head, need: all.length, lines };
}

export function BillView(props: {
  hull: Hull;
  bill: Bill;
  onFitOut: () => void;
  onCommission: (total: number) => void;
}) {
  const { hull, bill, onFitOut, onCommission } = props;
  const { data } = useBackend<YardData>();
  const { rows } = useGrid();
  const [page, setPage] = useState(1);
  const M = rows;
  const B = bodyRows(M);
  const tight = B < 18;
  const n = bill.lines.length;
  const due = bill.total > 0;
  const ledgerOk = data.ledger === 'ok';
  const short = ledgerOk && due && (data.balance ?? 0) < bill.total;
  const canChange = hull.sections.length > 0;

  const jobs = hull.jobs
    .map(([title, slots]) => `${slots}x ${title}`)
    .join(', ');
  const crew = crewLines(hull.berths, safe(jobs), 2);
  const crewL = tight ? 0 : Math.min(2, crew.need);
  const tableRows = tight
    ? 1 + (due ? 1 : 0) + (short ? 1 : 0)
    : 1.5 + (due ? 1 : 0) + (short ? 1.5 : 0);
  const fixed = tight
    ? 1 + 0.5 + tableRows + 0.25 + 1.5
    : crewL + 0.25 + 1 + 0.25 + 0.75 + tableRows + 0.5 + 2;
  const avail = B - fixed;
  // Lines that don't fit page; nothing is ever hidden behind "+N MORE".
  const per = Math.max(1, Math.min(n, Math.floor(avail)));
  const pages = Math.max(1, Math.ceil(n / per));
  const pg = clamp(page, 1, pages);
  const shown = bill.lines.slice((pg - 1) * per, pg * per);
  const turn =
    pages > 1 ? (step: number) => setPage(clamp(pg + step, 1, pages)) : null;

  // Tight form: pitch 1, stretched to 1.5 when rows are spare so none sit empty.
  const pitch = pages > 1 ? 1 : clamp(f4(avail / n), 1, tight ? 1.5 : 2.25);
  const spare = avail - per * pitch;
  const pic = !tight && spare >= 6 ? f4(spare - 0.5) : 0;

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
  );
  let y = BODY_Y;

  if (pic > 0) {
    out.push(<ShipPic key="pic" x={1} y={y} w={W} h={pic} hull={hull.id} />);
    y += pic + 0.5;
  }

  if (crewL > 0) {
    crew.lines.forEach((line, i) => {
      if (i === 0) {
        out.push(
          <Put key="ch" x={1} y={y} cls="wht">
            {crew.head}
          </Put>,
          <Put key="c0" x={1 + crew.head.length + 2} y={y} cls="dim">
            {line.slice(crew.head.length + 2)}
          </Put>,
        );
      } else {
        out.push(
          <Put key={`c${i}`} x={1} y={y + i} cls="dim">
            {line}
          </Put>,
        );
      }
    });
    y += crewL + 0.25;
  }

  // Heads, and the pager when the lines page.
  if (due) {
    out.push(<ClassHeads key="heads" y={y} set="R" />);
  }
  out.push(
    <Pager
      key="pager"
      x={3}
      y={y}
      page={pg}
      pages={pages}
      onPage={setPage}
    />,
  );
  y += tight ? 1 : 1.25;

  // One slab row a line.
  shown.forEach((line, j) => {
    const ly = y + j * pitch;
    const h = pitch >= 1.25 ? pitch - 0.25 : 1;
    const ty = ly + (h - 1) / 2;
    const odd = ((pg - 1) * per + j) % 2 === 1;
    // The name takes the row's free width: up to two cells before its figure or word.
    let start = WORD_END - (line.cost ? 0 : (line.word || '').length);
    if (line.cost) {
      const s = fig(line.cost);
      if (s) {
        start = WORD_END - s.length;
      }
    }
    const nameW = Math.max(NAME_W, start - 5);
    out.push(
      <Slab
        key={`l${j}${line.kind}${line.id}`}
        x={1}
        y={ly}
        w={W}
        h={h}
        variant="row"
        alt={h < 1.25 && odd}
      >
        <Put x={3} y={ty}>
          {cut(safe(line.name).toUpperCase(), nameW)}
        </Put>
        {line.cost ? (
          <RPut x={WORD_END} y={ty} cls="amb">
            {fig(line.cost)}
          </RPut>
        ) : (
          <RPut x={WORD_END} y={ty} cls="dim">
            {line.word || ''}
          </RPut>
        )}
      </Slab>,
    );
  });
  // A page of lines turning wipes the lines only.
  out.push(
    <WipeAt key="turn" x={1} y={y} w={W} h={per * pitch} k={pg} />,
  );
  y += per * pitch;

  // The rule, then TOTAL, ON ACCOUNT and SHORT under the same column.
  const ruleH = tight ? 0.5 : 0.75;
  out.push(<HRule key="rule" x={1} y={y + ruleH / 2} w={W} />);
  y += ruleH;

  const rowH = tight ? 1 : 1.5;
  const labelY = tight ? y : y + 0.25;
  const figY = tight ? y : y + 0.125;
  if (due) {
    out.push(
      <Put key="tl" x={3} y={labelY} cls="wht">
        TOTAL
      </Put>,
      <ClassFigures
        key="tf"
        y={figY}
        set="R"
        values={{ cr: bill.total }}
        cls="amb"
        big={!tight}
        pulse
      />,
    );
  } else {
    out.push(
      <Put key="tl" x={3} y={labelY} cls="dim">
        TOTAL
      </Put>,
      <RPut key="nd" x={WORD_END} y={labelY} cls="dim">
        NOTHING DUE
      </RPut>,
    );
  }
  y += rowH;

  if (due) {
    out.push(
      <Put key="al" x={3} y={y} cls="dim">
        ON ACCOUNT
      </Put>,
    );
    if (data.ledger === 'off') {
      out.push(
        <RPut key="ao" x={WORD_END} y={y} cls="dim">
          LEDGER OFFLINE
        </RPut>,
      );
    } else if (ledgerOk) {
      out.push(
        // A balance: an empty class reads 0, as on the shipyard home.
        <ClassFigures
          key="af"
          y={y}
          set="R"
          values={{ cr: data.balance ?? 0 }}
          zero
          pulse
        />,
      );
    }
    y += 1;
  }

  if (short) {
    const sh = tight ? 1 : 1.5;
    out.push(
      <Band key="sb" x={1} y={y} w={W} h={sh} tone="warn" />,
      <Put key="sl" x={3} y={tight ? y : y + 0.25} cls="amb">
        SHORT
      </Put>,
      <ClassFigures
        key="sf"
        y={tight ? y : y + 0.125}
        set="R"
        values={{ cr: Math.max(0, bill.total - (data.balance ?? 0)) }}
        cls="inva"
        big={!tight}
        pulse
      />,
    );
    y += sh;
  }

  // The keys.
  const yK = tight ? M - 2.75 : M - 3.25;
  const sideY = tight ? yK : yK + 0.5;
  if (canChange) {
    out.push(
      <Key
        key="chg"
        x={34}
        y={sideY}
        w={12}
        h={1.5}
        kind="box"
        label="CHANGE FIT"
        auto={2}
        onClick={onFitOut}
      />,
    );
  }
  out.push(
    <Key
      key="com"
      x={47}
      y={yK}
      w={15}
      h={tight ? 1.5 : 2}
      kind="big"
      label="COMMISSION"
      state={ledgerOk && !short ? 'idle' : 'dead'}
      // Paying credits always takes a deliberate move to the key: it only starts focused when
      // nothing is due.
      auto={ledgerOk && !short && !due ? 3 : undefined}
      onClick={() => onCommission(bill.total)}
    />,
  );

  return (
    <div onWheel={(e) => turn && e.deltaY && turn(e.deltaY > 0 ? 1 : -1)}>
      {out}
    </div>
  );
}
