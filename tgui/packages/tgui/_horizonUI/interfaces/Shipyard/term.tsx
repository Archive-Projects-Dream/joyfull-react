/**
 * Text-grid primitives for the shipyard terminal (ported from Voidcrew's LobbyTerminal
 * term.tsx, adapted for the Horizon spaceport console).
 *
 * Everything on the screen is placed on a cell grid: x is a whole column, y a row in quarter
 * steps. Text is one size on one grid, plus Big at 1.25x or 2.25x. Weight comes from filled
 * shapes under the text: Band, Slab, Key, Box, rules `lw` px thick.
 *
 * Layers: shapes 1, text 2, open text with onClick 5.
 *
 * Colour classes: '' (fg), 'dim', 'faint' (dead), 'wht' (names), 'acc' (magenta), 'amb',
 * 'inv' (fg fill, ink text), 'inva' (amber fill).
 *
 * Currency: one figure column (CR), where Voidcrew's parts ledger drew its four class columns.
 */
import {
  type CSSProperties,
  createContext,
  type ReactNode,
  useCallback,
  useContext,
  useEffect,
  useRef,
} from 'react';

import { type WipeKind, Wipe, Flash, usePulse } from './motion';
import { type FocusOpts, useFocusable } from './nav';

export type Grid = {
  cols: number;
  rows: number;
  /** Cell size in CSS px (cw fractional, ch whole). */
  cw: number;
  ch: number;
  /** Bezel pixel scale. */
  s: number;
  /** Line weight in px: every border and rule. */
  lw: number;
};

export const GridContext = createContext<Grid>({
  cols: 63,
  rows: 30,
  cw: 9.43,
  ch: 19,
  s: 1,
  lw: 2,
});

/** {cols, rows, cw, ch, s, lw} of the current region. */
export const useGrid = () => useContext(GridContext);

/** Main region rows (see the layout rule): the box, the body inside it. */
export const BOX_Y = 2.5;
export const BODY_Y = 3;
export const BODY_X = 1;
export const BODY_W = 61;
/** Body rows for a main region of `rows` rows. */
export const bodyRows = (rows: number) => rows - 4.25;

export type Cls =
  | ''
  | 'dim'
  | 'faint'
  | 'wht'
  | 'acc'
  | 'amb'
  | 'inv'
  | 'invx'
  | 'inva';

const cx = (cls?: string) => (cls ? cls : undefined);
const px = (v: number) => Math.round(v);

/** Keyboard focus options a clickable item can pass on (see nav.tsx). */
export type NavProps = Pick<FocusOpts, 'auto' | 'edge' | 'mouseOnly'>;

// ---------------------------------------------------------------------------
// Regions and text
// ---------------------------------------------------------------------------

/** A canvas rect that is its own grid: children see cols = w, rows = h. */
export function Region(props: {
  x: number;
  y: number;
  w: number;
  h: number;
  children?: ReactNode;
}) {
  const { x, y, w, h, children } = props;
  const grid = useGrid();
  return (
    <div
      className="lt-region"
      style={{
        left: px(x * grid.cw),
        top: px(y * grid.ch),
        width: px(w * grid.cw),
        height: px(h * grid.ch),
      }}
    >
      <GridContext.Provider value={{ ...grid, cols: w, rows: h }}>
        {children}
      </GridContext.Provider>
    </div>
  );
}

type PutProps = NavProps & {
  x: number;
  y: number;
  /** Colour class. */
  cls?: Cls | string;
  children: ReactNode;
  onClick?: () => void;
  /** Class while focused or hovered (clickable keys light up). */
  hoverCls?: Cls | string;
  /** Paint the terminal background behind the text (over frame lines). */
  bg?: boolean;
  title?: string;
  /** The text flashes white for 200 ms when this value changes (a count, a figure, a value). */
  pulse?: unknown;
};

/** Text at a cell. With onClick it is focusable: hover or the arrow keys light it. */
export function Put(props: PutProps) {
  const { x, y, cls, children, onClick, hoverCls, bg, title } = props;
  const { cw, ch } = useGrid();
  const focus = useFocusable<HTMLSpanElement>(!!onClick, {
    activate: () => onClick?.(),
    auto: props.auto,
    edge: props.edge,
    mouseOnly: props.mouseOnly,
  });
  const pulse = usePulse<HTMLSpanElement>(props.pulse);
  const setRef = useCallback((el: HTMLSpanElement | null) => {
    focus.ref.current = el;
    pulse.current = el;
  }, []);
  const style: CSSProperties = {
    left: px(x * cw),
    top: px(y * ch),
  };
  if (bg) {
    style.background = 'var(--lt-bg)';
  }
  if (onClick) {
    style.cursor = 'pointer';
    style.zIndex = 5;
  }
  const shown = focus.focused && hoverCls ? hoverCls : cls;
  return (
    <span
      ref={setRef}
      className={cx(focus.focused ? `${shown || ''} lt-foc` : shown)}
      style={style}
      title={title}
      onClick={
        onClick
          ? (e) => {
              e.stopPropagation();
              onClick();
            }
          : undefined
      }
      onMouseEnter={focus.onMouseEnter}
    >
      {children}
    </span>
  );
}

/** Text ending just before column x (right-aligned). */
export function RPut(props: PutProps & { children: string }) {
  return <Put {...props} x={props.x - props.children.length} />;
}

/**
 * Scaled text, 1.25x or 2.25x. Each character is `scale` columns wide and the line is `scale`
 * rows tall, so a Big at (x, y) covers ceil(len * scale) columns by `scale` rows. With w it is
 * aligned inside w columns.
 */
export function Big(props: {
  x: number;
  y: number;
  scale: 1.25 | 2.25;
  w?: number;
  align?: 'left' | 'center' | 'right';
  cls?: Cls | string;
  /** The text flashes white for 200 ms when it changes. */
  pulse?: unknown;
  children: string;
}) {
  const { x, y, scale, w, align = 'left', cls, children } = props;
  const { cw, ch } = useGrid();
  const pulse = usePulse<HTMLSpanElement>(props.pulse);
  const k = align === 'center' ? 0.5 : align === 'right' ? 1 : 0;
  const left = w === undefined ? x : x + (w - children.length * scale) * k;
  return (
    <span
      ref={pulse}
      className={cls ? `lt-big ${cls}` : 'lt-big'}
      style={{
        left: px(left * cw),
        top: px(y * ch),
        fontSize: `${scale}em`,
        lineHeight: `${px(scale * ch)}px`,
      }}
    >
      {children}
    </span>
  );
}

/**
 * A name in a 1.25-row band: 1.25x when it fits w columns, else normal size cut with the cut
 * mark. White with the name glow unless cls says.
 */
export function NameLine(props: {
  x: number;
  y: number;
  w: number;
  text: string;
  cls?: Cls | string;
}) {
  const { x, y, w, text, cls = 'wht' } = props;
  if (text.length * 1.25 <= w) {
    return (
      <Big x={x} y={y} scale={1.25} cls={cls}>
        {text}
      </Big>
    );
  }
  return (
    <Put x={x} y={y + 0.125} cls={cls}>
      {cut(text, w)}
    </Put>
  );
}

// ---------------------------------------------------------------------------
// Shapes
// ---------------------------------------------------------------------------

export type BandTone =
  | 'bar'
  | 'accent'
  | 'fg'
  | 'panel'
  | 'field'
  | 'warn'
  | 'bg';

/** A filled rect under text. */
export function Band(props: {
  x: number;
  y: number;
  w: number;
  h: number;
  tone: BandTone;
  dead?: boolean;
}) {
  const { x, y, w, h, tone, dead } = props;
  const { cw, ch, lw } = useGrid();
  const style: CSSProperties = {
    left: px(x * cw),
    top: px(y * ch),
    width: px((x + w) * cw) - px(x * cw),
    height: px((y + h) * ch) - px(y * ch),
  };
  if (tone === 'warn') {
    style.borderLeftWidth = 3 * lw;
  }
  return (
    <div
      className={`lt-band lt-band-${tone}${dead ? ' is-dead' : ''}`}
      style={style}
    />
  );
}

/** A rect in px snapped so neighbours meet without gaps. */
function rect(
  x: number,
  y: number,
  w: number,
  h: number,
  cw: number,
  ch: number,
) {
  const l = px(x * cw);
  const t = px(y * ch);
  return {
    left: l,
    top: t,
    width: px((x + w) * cw) - l,
    height: px((y + h) * ch) - t,
  };
}

/** The px rect of cells (x, y, w, h) in the current region. */
export function useCellRect(x: number, y: number, w: number, h: number) {
  const { cw, ch } = useGrid();
  return rect(x, y, w, h, cw, ch);
}

/**
 * A cover over cells (x, y, w, h) that plays when `k` changes: a page of a list turning
 * ('page', the default here), a screen or column opening ('screen').
 */
export function WipeAt(props: {
  x: number;
  y: number;
  w: number;
  h: number;
  k: unknown;
  kind?: WipeKind;
  dir?: 'down' | 'up';
  z?: number;
}) {
  const { x, y, w, h, kind = 'page', ...rest } = props;
  const style = useCellRect(x, y, Math.max(0, w), Math.max(0, h));
  return <Wipe {...rest} kind={kind} style={style} />;
}

/**
 * The list panel. 'block': an lw border with a 3 * lw left bar. 'row': the left bar only
 * (alt = the alternate fill). With onClick it is a focus target and draws its focused look.
 * Children use region coordinates as usual and draw over it.
 */
export function Slab(
  props: NavProps & {
    x: number;
    y: number;
    w: number;
    h: number;
    variant: 'block' | 'row';
    alt?: boolean;
    dead?: boolean;
    /** Yours or open: accent bar, first text line white (the caller draws the text). */
    on?: boolean;
    /** Dead colours, but still focusable and pressable. */
    muted?: boolean;
    onClick?: () => void;
    /** Told when the slab gains or loses the focus (mouse or keys). */
    onFocus?: (on: boolean) => void;
    children?: ReactNode;
  },
) {
  const { x, y, w, h, variant, alt, dead, on, muted, onClick, onFocus } =
    props;
  const { children } = props;
  const { cw, ch, lw } = useGrid();
  const live = !!onClick && !dead;
  const focus = useFocusable<HTMLDivElement>(live, {
    activate: () => onClick?.(),
    auto: props.auto,
    edge: props.edge,
  });
  const was = { current: false };
  useEffectOn(focus.focused, (on) => onFocus?.(on));
  const box = rect(x, y, w, h, cw, ch);
  const cls = [
    'lt-slab',
    `lt-slab-${variant}`,
    alt ? 'is-alt' : '',
    dead || muted ? 'is-dead' : '',
    on ? 'is-on' : '',
    focus.focused ? 'is-foc' : '',
  ]
    .filter(Boolean)
    .join(' ');
  const style: CSSProperties = {
    ...box,
    borderWidth: variant === 'block' || (muted && focus.focused) ? lw : 0,
    borderLeftWidth: 3 * lw,
  };
  return (
    <>
      <div className={cls} style={style} />
      {children}
      {!!live && (
        <div
          ref={focus.ref}
          className="lt-hit"
          style={box}
          onClick={(e) => {
            e.stopPropagation();
            onClick?.();
          }}
          onMouseEnter={focus.onMouseEnter}
        />
      )}
    </>
  );
}

export type KeyKind = 'box' | 'big' | 'plain' | 'cap';
export type KeyState = 'idle' | 'on' | 'dead';

/**
 * A key on the grid. 'box': bordered, label one column in. 'big': the same with a bright
 * border and white label, 2 rows. 'plain': no border, 1 row, dim label. 'cap': filled with a
 * left border, label centred (pass the brackets: '[ SIGN ON ]'). `right` is right-aligned one
 * column in.
 */
export function Key(
  props: NavProps & {
    x: number;
    y: number;
    w: number;
    h?: number;
    label: string;
    /** Colour class of the label at rest (focus and on states override it). */
    labelCls?: Cls | string;
    right?: string;
    rightCls?: Cls | string;
    kind: KeyKind;
    state?: KeyState;
    onClick: () => void;
    /** Told when the key gains or loses the focus (mouse or keys). */
    onFocus?: (on: boolean) => void;
    title?: string;
    /** The right text flashes inverse amber for 240 ms when this value changes. */
    rightPulse?: unknown;
  },
) {
  const { x, y, w, label, labelCls, right, rightCls, kind, onClick, title } =
    props;
  const state = props.state || 'idle';
  const h = props.h ?? (kind === 'big' ? 2 : kind === 'plain' ? 1 : 1.5);
  const { cw, ch, lw } = useGrid();
  const dead = state === 'dead';
  const rightRef = usePulse<HTMLSpanElement>(props.rightPulse, 'inva');
  const focus = useFocusable<HTMLDivElement>(!dead, {
    activate: onClick,
    auto: props.auto,
    edge: props.edge,
    mouseOnly: props.mouseOnly,
  });
  useEffectOn(focus.focused, (on) => props.onFocus?.(on));
  const box = rect(x, y, w, h, cw, ch);
  // Border widths, so the label sits on the grid inside the padding box.
  const bl = kind === 'plain' ? 0 : lw;
  const bt = kind === 'box' || kind === 'big' ? lw : 0;
  const ty = ((h - 1) / 2) * ch - bt;
  const lx =
    kind === 'cap'
      ? bl + Math.max(0, (w * cw - bl - label.length * cw) / 2)
      : cw;
  const cls = [
    'lt-k',
    `lt-k-${kind}`,
    `is-${state}`,
    focus.focused ? 'is-foc' : '',
  ]
    .filter(Boolean)
    .join(' ');
  return (
    <div
      ref={focus.ref}
      className={cls}
      title={title}
      style={{ ...box, borderWidth: bt, borderLeftWidth: bl }}
      onClick={
        dead
          ? undefined
          : (e) => {
              e.stopPropagation();
              onClick();
            }
      }
      onMouseEnter={focus.onMouseEnter}
    >
      <span
        className={cx(state === 'dead' ? undefined : labelCls)}
        style={{ left: px(lx - bl), top: px(ty) }}
      >
        {label}
      </span>
      {!!right && (
        <span
          ref={rightRef}
          className={cx(rightCls)}
          style={{
            left: px((w - 1 - right.length) * cw - bl),
            top: px(ty),
          }}
        >
          {right}
        </span>
      )}
    </div>
  );
}

/** A single-line border lw px on the outer edge of the cell rect, filled by tone. Caption
 * ` TEXT ` at column x + 2 on the top border. */
export function Box(props: {
  x: number;
  y: number;
  w: number;
  h: number;
  caption?: string;
  tone?: 'box' | 'bg';
  children?: ReactNode;
}) {
  const { x, y, w, h, caption, tone = 'box', children } = props;
  const { cw, ch, lw } = useGrid();
  return (
    <>
      <div
        className={`lt-boxs lt-boxs-${tone}`}
        style={{ ...rect(x, y, w, h, cw, ch), borderWidth: lw }}
      />
      {!!caption && (
        <Put x={x + 2} y={y - 0.5} cls="wht" bg>
          {` ${cut(caption, Math.max(1, w - 6))} `}
        </Put>
      )}
      {children}
    </>
  );
}

/** A line lw px thick, centred on row y, columns x to x + w - 1. */
export function HRule(props: { x: number; y: number; w: number }) {
  const { x, y, w } = props;
  const { cw, ch, lw } = useGrid();
  return (
    <div
      className="lt-rule"
      style={{
        left: px(x * cw),
        top: px(y * ch - lw / 2),
        width: px((x + w) * cw) - px(x * cw),
        height: lw,
      }}
    />
  );
}

/** A line lw px thick down the middle of column x, rows y to y + h. */
export function VRule(props: { x: number; y: number; h: number }) {
  const { x, y, h } = props;
  const { cw, ch, lw } = useGrid();
  return (
    <div
      className="lt-rule"
      style={{
        left: px((x + 0.5) * cw - lw / 2),
        top: px(y * ch),
        width: lw,
        height: px((y + h) * ch) - px(y * ch),
      }}
    />
  );
}

// ---------------------------------------------------------------------------
// The pager
// ---------------------------------------------------------------------------

export function Pager(props: {
  x: number;
  y: number;
  /** 1-based. */
  page: number;
  pages: number;
  onPage: (page: number) => void;
  right?: boolean;
}) {
  const { y, page, pages, onPage, right } = props;
  const { cw, ch } = useGrid();
  const live = pages > 1;
  const go = (to: number) => {
    if (to >= 1 && to <= pages && to !== page) {
      onPage(to);
    }
  };
  const focus = useFocusable<HTMLSpanElement>(live, {
    activate: () => onPage(page >= pages ? 1 : page + 1),
    edge: {
      left: () => {
        go(page - 1);
        return true;
      },
      right: () => {
        go(page + 1);
        return true;
      },
    },
  });
  if (!live) {
    return null;
  }
  const mid = ` ${Math.min(99, page)}/${Math.min(99, pages)} `;
  const text = `<${mid}>`;
  const x = right ? props.x - text.length : props.x;
  const ends = (on: boolean) =>
    focus.focused ? undefined : on ? '' : 'faint';
  return (
    <span
      ref={focus.ref}
      className={focus.focused ? 'inv lt-pager' : 'lt-pager'}
      style={{ left: px(x * cw), top: px(y * ch) }}
      onMouseEnter={focus.onMouseEnter}
    >
      <span
        className={cx(`lt-in ${ends(page > 1) ?? ''}`.trim())}
        onClick={(e) => {
          e.stopPropagation();
          go(page - 1);
        }}
      >
        {'<'}
      </span>
      <span className="lt-in">{mid}</span>
      <span
        className={cx(`lt-in ${ends(page < pages) ?? ''}`.trim())}
        onClick={(e) => {
          e.stopPropagation();
          go(page + 1);
        }}
      >
        {'>'}
      </span>
    </span>
  );
}

// ---------------------------------------------------------------------------
// The well
// ---------------------------------------------------------------------------

/**
 * The recessed picture screen, sized in cells with square corners. Children are drawn inside it
 * in px from its top-left corner (ShipPic). `note`: a dim line centred in an empty well.
 * Never focusable.
 */
export function Well(props: {
  x: number;
  y: number;
  w: number;
  h: number;
  note?: string;
  children?: ReactNode;
}) {
  const { x, y, w, h, note, children } = props;
  const { cw, ch } = useGrid();
  const box = rect(x, y, w, h, cw, ch);
  const text = note ? cut(note, Math.max(1, w - 2)) : '';
  return (
    <div className="lt-vscreen lt-well" style={box}>
      {children}
      {!!text && (
        <span
          className="dim"
          style={{
            left: px(Math.floor((w - text.length) / 2) * cw),
            top: px(Math.floor((h - 1) / 2) * ch),
          }}
        >
          {text}
        </span>
      )}
      <div className="lt-vscan" />
    </div>
  );
}

// ---------------------------------------------------------------------------
// Figures
// ---------------------------------------------------------------------------

/** The currency column classes (Voidcrew's parts ledger classes, collapsed to credits). */
export const PART_CLASSES = ['cr'] as const;
export type PartClass = (typeof PART_CLASSES)[number];

/** The column the class head and figure end on. */
export const CLASS_EDGES = { R: [60], F: [36] } as const;

/** A credit figure: a whole number, `9999+` above 9999, nothing for zero. */
export function fig(n: number | null | undefined): string {
  const v = Math.max(0, Math.floor(n || 0));
  if (!v) {
    return '';
  }
  return v > 9999 ? '9999+' : String(v);
}

/** The class heads, dim, right-aligned to the columns of the set. */
export function ClassHeads(props: { y: number; set: 'R' | 'F' }) {
  const { y, set } = props;
  return (
    <>
      {PART_CLASSES.map((k, i) => (
        <RPut key={k} x={CLASS_EDGES[set][i] + 1} y={y} cls="dim">
          {k.toUpperCase()}
        </RPut>
      ))}
    </>
  );
}

/**
 * The figures of a set, right-aligned under ClassHeads. Zero draws nothing (unless `zero`).
 * `cls`: a colour class. `big`: Big 1.25, one row band tall. With `pulse` a figure flashes
 * when it changes.
 */
export function ClassFigures(props: {
  y: number;
  set: 'R' | 'F';
  values: Partial<Record<PartClass, number>> | null | undefined;
  cls?: Cls | string;
  big?: boolean;
  zero?: boolean;
  pulse?: boolean;
}) {
  const { y, set, values, cls, big, zero, pulse } = props;
  return (
    <>
      {PART_CLASSES.map((k, i) => {
        const text = fig(values?.[k]) || (zero ? '0' : '');
        if (!text && !pulse) {
          return null;
        }
        const edge = CLASS_EDGES[set][i] + 1;
        if (big) {
          return (
            <Big
              key={k}
              x={edge - 8}
              w={8}
              y={y}
              scale={1.25}
              align="right"
              cls={cls}
              pulse={pulse ? text : undefined}
            >
              {text}
            </Big>
          );
        }
        return (
          <RPut key={k} x={edge} y={y} cls={cls} pulse={pulse ? text : undefined}>
            {text}
          </RPut>
        );
      })}
    </>
  );
}

// ---------------------------------------------------------------------------
// Text helpers
// ---------------------------------------------------------------------------

/** The cut mark: one cell, never mistaken for a full stop. */
export const CUT = '…';
/** The separator dot (the font has no middle dot). */
export const SEP = '•';

/** Pads or cuts to n characters; a cut ends in the cut mark. */
export function pad(str: string | number, n: number): string {
  const s = String(str);
  if (n <= 0) {
    return '';
  }
  return s.length > n
    ? `${s.slice(0, n - 1)}${CUT}`
    : s + ' '.repeat(n - s.length);
}

/** Cuts to n characters without padding; a cut ends in the cut mark. */
export function cut(str: string, n: number): string {
  if (n <= 0) {
    return '';
  }
  return str.length > n
    ? `${str.slice(0, Math.max(0, n - 1)).trimEnd()}${CUT}`
    : str;
}

/**
 * Wraps to at most n lines. When lines are dropped the last shown line always ends in the cut
 * mark (replacing its last character when the line is full).
 */
export function wrapMax(text: string, w: number, n: number): string[] {
  const lines = wrap(text, w);
  if (lines.length <= n) {
    return lines;
  }
  const out = lines.slice(0, Math.max(0, n));
  if (out.length) {
    const last = out[out.length - 1];
    out[out.length - 1] =
      last.length >= w
        ? `${last.slice(0, w - 1).trimEnd()}${CUT}`
        : `${last}${CUT}`;
  }
  return out;
}

/** Word-wraps to lines of at most w characters. */
export function wrap(text: string, w: number): string[] {
  const out: string[] = [];
  if (w <= 0) {
    return out;
  }
  let line = '';
  const words: string[] = [];
  for (const word of text.split(/\s+/)) {
    for (let i = 0; i < word.length; i += w) {
      words.push(word.slice(i, i + w));
    }
  }
  for (const word of words) {
    if (`${line} ${word}`.trim().length > w) {
      if (line.trim()) {
        out.push(line.trim());
      }
      line = word;
    } else {
      line += ` ${word}`;
    }
  }
  if (line.trim()) {
    out.push(line.trim());
  }
  return out;
}

/** Characters outside printable ASCII and Latin-1 letters that the font does have. */
const FONT_EXTRA = new Set(['…', '•', '«', '»', '►', '°', '¦', '→']);
const SWAP: Record<string, string> = {
  '—': '-',
  '–': '-',
  '‘': "'",
  '’': "'",
  '“': '"',
  '”': '"',
  '·': '•',
};

/**
 * Maps characters the terminal font lacks before drawing game or player text. A fallback
 * glyph has another width and breaks the cell.
 */
export function safe(str: string | null | undefined): string {
  if (!str) {
    return '';
  }
  let out = '';
  for (const c of str) {
    const code = c.codePointAt(0) || 0;
    if (SWAP[c]) {
      out += SWAP[c];
    } else if (code >= 0x20 && code <= 0x7e) {
      out += c;
    } else if (code >= 0xc0 && code <= 0xff && code !== 0xd7 && code !== 0xf7) {
      out += c;
    } else if (FONT_EXTRA.has(c)) {
      out += c;
    } else if (c === '\n' || c === '\t') {
      out += ' ';
    } else {
      out += '?';
    }
  }
  return out;
}

// ---------------------------------------------------------------------------
// The shell
// ---------------------------------------------------------------------------

/** Glass layers inside the screen: gradient (on .lt-crt), nebula, stars, scanlines, vignette. */
export const STAR_COUNT = 70;

/** The fixed star field: [left %, top %, opacity]. */
export const STARS: [number, number, number][] = (() => {
  let seed = 7;
  const rnd = () => {
    seed = (seed * 16807) % 2147483647;
    return seed / 2147483647;
  };
  const out: [number, number, number][] = [];
  for (let i = 0; i < STAR_COUNT; i++) {
    out.push([rnd() * 100, rnd() * 100, 0.2 + rnd() * 0.3]);
  }
  return out;
})();

/** useEffect with only the latest call of a changing value (a focus change). */
function useEffectOn<T>(value: T, fn: (v: T) => void) {
  const was = useRef<T | undefined>(undefined);
  useEffect(() => {
    if (was.current === value) {
      return;
    }
    was.current = value;
    fn(value);
  }, [value]);
}
