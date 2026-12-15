/**
 * Motion for the shipyard terminal (ported from Voidcrew's LobbyTerminal motion.ts).
 *
 * Kept: the wipe cover (a rect that retracts in steps with a bright leading edge), the white
 * flash bar and the value pulse. Dropped: the sound pipeline (the console plays no audio), the
 * screen stack and the visibility pause.
 */
import {
  createElement,
  type CSSProperties,
  useEffect,
  useLayoutEffect,
  useRef,
  useState,
} from 'react';

// ---------------------------------------------------------------------------
// Runs
// ---------------------------------------------------------------------------

type Run = { serial: number; back: boolean };
type Px = { left: number; top: number; width: number; height: number };

function useRun(
  k: unknown,
  ms: number,
  first: boolean | undefined,
): Run | null {
  const [run, setRun] = useState<Run | null>(null);
  const prev = useRef<unknown>(null);
  const serial = useRef(0);
  const timer = useRef<ReturnType<typeof setTimeout> | null>(null);
  useLayoutEffect(() => {
    const was = prev.current;
    prev.current = k;
    if (was === undefined ? !first : Object.is(was, k)) {
      return;
    }
    const back =
      typeof k === 'number' && typeof was === 'number' && k < was;
    serial.current += 1;
    setRun({ serial: serial.current, back });
    if (timer.current) {
      clearTimeout(timer.current);
    }
    timer.current = setTimeout(() => {
      timer.current = null;
      setRun(null);
    }, ms + 50);
  }, [k]);
  useEffect(
    () => () => {
      if (timer.current) {
        clearTimeout(timer.current);
      }
    },
    [],
  );
  return run;
}

// ---------------------------------------------------------------------------
// The wipe
// ---------------------------------------------------------------------------

export type WipeKind = 'screen' | 'page' | 'draw';

const WIPE_MS: Record<WipeKind, number> = {
  screen: 160,
  page: 100,
  draw: 120,
};

/**
 * A cover over a px rect of the positioned parent, played when `k` changes: it starts whole
 * and retracts in steps with a bright line on its leading edge, showing what is under it.
 *   screen  160 ms, 8 steps; forward it retracts top to bottom, back bottom to top
 *   page    100 ms, 5 steps, always top to bottom
 *   draw    120 ms, 6 steps, left to right
 */
export function Wipe(props: {
  k: unknown;
  kind?: WipeKind;
  dir?: 'down' | 'up';
  first?: boolean;
  z?: number;
  style: Px;
}) {
  const { k, kind = 'screen', dir, first, z } = props;
  const run = useRun(k, WIPE_MS[kind], first);
  if (!run) {
    return null;
  }
  const up = dir ? dir === 'up' : run.back && kind === 'screen';
  const clip: CSSProperties = { ...props.style };
  if (z !== undefined) {
    clip.zIndex = z;
  }
  return createElement(
    'div',
    { className: 'lt-wipe', style: clip },
    createElement('div', {
      key: run.serial,
      className: `lt-wipe-c is-${kind} is-${up ? 'up' : 'down'}`,
    }),
  );
}

/** A white bar over a px rect for 200 ms when `k` changes: the row that changed. */
export function Flash(props: {
  k: unknown;
  first?: boolean;
  z?: number;
  style: Px;
}) {
  const run = useRun(props.k, 200, props.first);
  if (!run) {
    return null;
  }
  const style: CSSProperties = { ...props.style };
  if (props.z !== undefined) {
    style.zIndex = props.z;
  }
  return createElement('div', {
    key: run.serial,
    className: 'lt-flashbar',
    style,
  });
}

// ---------------------------------------------------------------------------
// The value pulse
// ---------------------------------------------------------------------------

export type PulseKind = 'w' | 'inva';

const PULSE_MS: Record<PulseKind, number> = {
  w: 200,
  inva: 240,
};

/** The element flashes white (or inverse amber) for a moment when the value changes. */
export function usePulse<T extends HTMLElement>(
  value: unknown,
  kind: PulseKind = 'w',
) {
  const ref = useRef<T | null>(null);
  const prev = useRef(value);
  useEffect(() => {
    const was = prev.current;
    prev.current = value;
    if (Object.is(was, value) || was === undefined || was === null) {
      return;
    }
    const el = ref.current;
    if (!el) {
      return;
    }
    el.removeAttribute('data-pulse');
    void el.offsetWidth;
    el.setAttribute('data-pulse', kind);
    const id = setTimeout(
      () => el.removeAttribute('data-pulse'),
      PULSE_MS[kind] + 40,
    );
    return () => clearTimeout(id);
  }, [value]);
  return ref;
}
