/**
 * Spaceport shipyard console (Voidcrew's LobbyTerminal shipyard look, on our sales.dm).
 *
 * The screen is the character-grid terminal: HULLS, the hull's record, and the bill, with the
 * ledger (the ID's bank account) in the header. Everything the page sends is reworked by the
 * server on commission: the price comes back from the shelf, never from the client.
 */
import { useEffect, useRef, useState } from 'react';
import type { CSSProperties } from 'react';
import { useBackend } from 'tgui/backend';

import type { BillLine } from './types';

import { Window } from 'tgui/layouts';
import { BillView } from './Bill';
import { HullRecord } from './HullRecord';
import { Hulls } from './Hulls';
import { NavProvider, useBack } from './nav';
import {
  Big,
  Box,
  BOX_Y,
  ClassFigures,
  Key,
  Put,
  RPut,
  safe,
  STARS,
  useGrid,
  WipeAt,
  GridContext,
  type Grid,
} from './term';
import type { Bill, Hull, YardData } from './types';

import '../../styles/Shipyard.scss';

// The whole screen is 63 columns wide, rows in quarter steps of one row.
const COLS = 63;
const CH_RATIO = 2.0146;

type View =
  | { at: 'hulls' }
  | { at: 'record'; hull: Hull }
  | { at: 'bill'; hull: Hull; fittings: Record<string, string> };

/** The bill the page builds from the shelf. */
function buildBill(hull: Hull, fittings: Record<string, string>): Bill {
  const lines: BillLine[] = [
    {
      id: 'hull',
      kind: 'hull',
      name: hull.name,
      cost: hull.cost,
    },
  ];
  for (const section of hull.sections) {
    const pick =
      section.options.find((o) => o.id === fittings[section.id]) ||
      section.options[0];
    lines.push({
      id: `${section.id}:${pick?.id || 'stock'}`,
      kind: 'fit',
      name: `${section.name} ${pick?.name || ''}`.trim(),
      word: 'STOCK',
    });
  }
  return { lines, total: hull.cost };
}

export function Shipyard(props) {
  const { act, data } = useBackend<YardData>();
  const boxRef = useRef<HTMLDivElement>(null);
  const [grid, setGrid] = useState<Grid | null>(null);

  const measure = useRef<(el: HTMLDivElement | null) => void>(() => {});
  measure.current = (el) => {
    if (!el) {
      return;
    }
    const cw = el.clientWidth / COLS;
    const ch = Math.max(8, Math.round(cw * CH_RATIO));
    const rows = Math.max(10, Math.floor(el.clientHeight / ch));
    const next: Grid = { cols: COLS, rows, cw, ch, s: 1, lw: 2 };
    setGrid((was) =>
      was && was.rows === rows && was.cw === cw && was.ch === ch ? was : next,
    );
  };

  const [view, setView] = useState<View>({ at: 'hulls' });
  const [result, setResult] = useState<string | null>(null);
  const [sent, setSent] = useState(false);

  // Server results come back with the next data update.
  useEffect(() => {
    if (typeof data.result === 'string') {
      setResult(data.result);
      setSent(false);
    }
  }, [data.result]);

  const back = () => {
    setView((was) =>
      was.at === 'bill'
        ? { at: 'record', hull: was.hull }
        : was.at === 'record'
          ? { at: 'hulls' }
          : was,
    );
  };

  const hull = view.at === 'hulls' ? null : view.hull;
  const bill =
    view.at === 'bill'
      ? buildBill(view.hull, view.fittings)
      : null;

  const commission = (total: number) => {
    if (view.at !== 'bill') {
      return;
    }
    setSent(true);
    act('commission', {
      model: view.hull.id,
      fittings: view.fittings,
      total,
    });
    setView({ at: 'hulls' });
  };

  return (
    <Window width={640} height={620} title="Spaceport shipyard" theme="syndicate">
      <Window.Content>
        <div
          className="shipyard-root"
          ref={(el) => {
            boxRef.current = el;
            measure.current(el);
          }}
        >
          <ResizeWatch onChange={(el) => measure.current(el)} />
          <div className="lt-crt">
            <div className="lt-nebula" />
            <div className="lt-stars">
              {STARS.map(([l, t, o], i) => (
                <i key={i} style={{ left: `${l}%`, top: `${t}%`, opacity: o }} />
              ))}
            </div>
          </div>
          {!!grid && (
            <GridContext.Provider value={grid}>
              <div
                className="lt-tui"
                style={{ '--s': grid.s, '--lw': grid.lw } as CSSProperties}
              >
                <NavProvider>
                  <ShipyardScreen
                    data={data}
                    grid={grid}
                    view={view}
                    result={result}
                    sent={sent}
                    onOpen={(hull) => {
                      setResult(null);
                      setView({ at: 'record', hull });
                    }}
                    onFitOut={(hull) =>
                      setView({ at: 'bill', hull, fittings: {} })
                    }
                    onBack={back}
                    onCommission={commission}
                    setView={setView}
                  />
                </NavProvider>
              </div>
            </GridContext.Provider>
          )}
          <div className="lt-scan" />
          <div className="lt-vign" />
        </div>
      </Window.Content>
    </Window>
  );
}

/** A ResizeObserver that reports the element on every size change. */
function ResizeWatch(props: { onChange: (el: HTMLDivElement) => void }) {
  const ref = useRef<HTMLDivElement>(null);
  const onChange = useRef(props.onChange);
  onChange.current = props.onChange;
  useEffect(() => {
    const el = ref.current;
    if (!el) {
      return;
    }
    const report = () => onChange.current(el.parentElement as HTMLDivElement);
    report();
    const ro = new ResizeObserver(report);
    ro.observe(el);
    return () => ro.disconnect();
  }, []);
  return <div ref={ref} style={{ position: 'absolute', inset: 0 }} />;
}

function ShipyardScreen(props: {
  data: YardData;
  grid: Grid;
  view: View;
  result: string | null;
  sent: boolean;
  onOpen: (hull: Hull) => void;
  onFitOut: (hull: Hull) => void;
  onBack: () => void;
  onCommission: (total: number) => void;
  setView: (view: View) => void;
}) {
  const { data, view, result, sent } = props;
  const { rows } = useGrid();
  const catalog = data.catalog || [];
  const inList = view.at === 'hulls';
  useBack(inList ? null : props.onBack);

  const bill =
    view.at === 'bill' ? buildBill(view.hull, view.fittings) : null;

  const busy = !!data.busy;

  return (
    <>
      {/* The header: the terminal's name, the ledger, the result line. */}
      <Big x={1} y={0.25} scale={1.25} cls="wht">
        SPACEPORT SHIPYARD
      </Big>
      {data.ledger === 'ok' ? (
        <>
          <RPut x={62} y={0.375} cls="dim">
            ON ACCOUNT
          </RPut>
          <ClassFigures
            y={1.375}
            set="R"
            values={{ cr: data.balance ?? 0 }}
            zero
            pulse
          />
        </>
      ) : (
        <RPut x={62} y={0.375} cls="dim">
          NO ACCOUNT
        </RPut>
      )}
      {/* The result line, under the main box as Voidcrew draws its notice row. */}
      {(!!result || sent || busy) && (
        <Put x={1} y={rows - 1} cls="amb">
          {result
            ? safe(result).slice(0, 61)
            : busy
              ? 'HANGAR BEING PREPARED'
              : 'STAND BY'}
        </Put>
      )}
      {!result && !sent && !busy && (
        <Put x={1} y={rows - 1} cls="dim">
          {inList
            ? 'SELECT A HULL FROM THE SHELF'
            : view.at === 'record'
              ? 'PAGE UP / PAGE DOWN TURNS THE SHELF'
              : 'THE SERVER WORKS THE BILL OUT AGAIN ON COMMISSION'}
        </Put>
      )}
      {!inList && (
        <Key
          x={49}
          y={2.125}
          w={13}
          h={1.5}
          kind="cap"
          label="[ BACK ]"
          onClick={props.onBack}
        />
      )}

      {inList && (
        <Hulls
          catalog={catalog}
          onOpen={props.onOpen}
          lastHull={null}
        />
      )}
      {view.at === 'record' && (
        <HullRecord
          catalog={catalog}
          hull={view.hull}
          onFitOut={() => props.onFitOut(view.hull)}
          onOpen={props.onOpen}
        />
      )}
      {view.at === 'bill' && bill && (
        <BillView
          hull={view.hull}
          bill={bill}
          onFitOut={() =>
            props.setView({ at: 'record', hull: view.hull })
          }
          onCommission={props.onCommission}
        />
      )}

      {/* A screen change wipes the main box only. */}
      <WipeAt
        x={0}
        y={BOX_Y}
        w={63}
        h={rows - 3.5}
        k={view.at === 'bill' ? 'bill' : view.at === 'record' ? view.hull.id : 'hulls'}
        kind="screen"
      />
    </>
  );
}
