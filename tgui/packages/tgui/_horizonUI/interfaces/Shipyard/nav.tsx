/**
 * Keyboard and mouse focus for the shipyard terminal (ported from Voidcrew's
 * LobbyTerminal nav.tsx, trimmed to a single scope).
 *
 * Everything clickable registers here. One item is focused at a time and draws lit. The mouse
 * and the keyboard share it: hovering an item focuses it, the arrow keys move it to the
 * nearest item in that direction, Enter or Space presses it, Escape goes back.
 */
import {
  createContext,
  type ReactNode,
  type RefObject,
  useContext,
  useEffect,
  useId,
  useLayoutEffect,
  useRef,
  useState,
} from 'react';

export type Dir = 'up' | 'down' | 'left' | 'right';

export type FocusOpts = {
  /** What Enter, Space or a click does. */
  activate: () => void;
  /** Take the focus when this mounts; higher wins, ties go to the first. */
  auto?: number;
  /** Arrow keys that leave this item some other way, e.g. paging a list. TRUE = handled. */
  edge?: Partial<Record<Dir, () => boolean>>;
  /** Lit by the mouse only; the arrow keys pass it by. */
  mouseOnly?: boolean;
};

type Item = {
  el: () => HTMLElement | null;
  opts: RefObject<FocusOpts>;
};

type BackEntry = [string, RefObject<(() => void) | null>];
type PagerEntry = [string, RefObject<((step: number) => void) | null>];

type How = 'key' | 'mouse' | 'auto';

type Nav = {
  focused: string | null;
  focus: (id: string, how: How) => void;
  register: (id: string, item: Item) => void;
  unregister: (id: string) => void;
  pushBack: (id: string, fn: RefObject<(() => void) | null>) => void;
  popBack: (id: string) => void;
  pushPager: (
    id: string,
    fn: RefObject<((step: number) => void) | null>,
  ) => void;
  popPager: (id: string) => void;
};

const NavContext = createContext<Nav | null>(null);

/** The one focus scope (the whole console). */
export function FocusScope(props: { children: ReactNode }) {
  return <>{props.children}</>;
}

// ---------------------------------------------------------------------------
// Geometry
// ---------------------------------------------------------------------------

type Box = { l: number; t: number; r: number; b: number };

function boxOf(item: Item | undefined): Box | null {
  const el = item?.el();
  if (!el) {
    return null;
  }
  const rect = el.getBoundingClientRect();
  if (rect.width <= 0 || rect.height <= 0) {
    return null;
  }
  return { l: rect.left, t: rect.top, r: rect.right, b: rect.bottom };
}

/** Gap between two ranges, 0 when they overlap. */
const gap = (a0: number, a1: number, b0: number, b1: number) =>
  Math.max(0, b0 - a1, a0 - b1);

/** How far `to` is from `from` going `dir`; null when it isn't that way. */
function score(from: Box, to: Box, dir: Dir): number | null {
  const slack = 2;
  const fcx = (from.l + from.r) / 2;
  const fcy = (from.t + from.b) / 2;
  const tcx = (to.l + to.r) / 2;
  const tcy = (to.t + to.b) / 2;
  let main: number;
  let side: number;
  switch (dir) {
    case 'down':
      if (to.t < from.b - slack || tcy <= fcy) {
        return null;
      }
      main = Math.max(0, to.t - from.b);
      side = gap(from.l, from.r, to.l, to.r);
      return main + side * 2 + Math.abs(tcx - fcx) * 0.02;
    case 'up':
      if (to.b > from.t + slack || tcy >= fcy) {
        return null;
      }
      main = Math.max(0, from.t - to.b);
      side = gap(from.l, from.r, to.l, to.r);
      return main + side * 2 + Math.abs(tcx - fcx) * 0.02;
    case 'right':
      if (to.l < from.r - slack || tcx <= fcx) {
        return null;
      }
      main = Math.max(0, to.l - from.r);
      side = gap(from.t, from.b, to.t, to.b);
      return main + side * 6 + Math.abs(tcy - fcy) * 0.02;
    case 'left':
      if (to.r > from.l + slack || tcx >= fcx) {
        return null;
      }
      main = Math.max(0, from.l - to.r);
      side = gap(from.t, from.b, to.t, to.b);
      return main + side * 6 + Math.abs(tcy - fcy) * 0.02;
  }
}

const KEY_DIRS: Record<string, Dir> = {
  ArrowUp: 'up',
  ArrowDown: 'down',
  ArrowLeft: 'left',
  ArrowRight: 'right',
};

// ---------------------------------------------------------------------------
// Provider
// ---------------------------------------------------------------------------

export function NavProvider(props: { children: ReactNode }) {
  const { children } = props;
  const items = useRef(new Map<string, Item>()).current;
  const order = useRef<string[]>([]).current;
  const backs = useRef<BackEntry[]>([]).current;
  const pagers = useRef<PagerEntry[]>([]).current;
  const focusRef = useRef<string | null>(null);
  const lastBox = useRef<Box | null>(null);
  const [focused, setFocused] = useState<string | null>(null);

  const logic = useRef<{
    focus: (id: string | null, how: How) => void;
    move: (dir: Dir) => void;
    press: () => void;
    settle: () => void;
    back: () => void;
    page: (step: number) => void;
  }>(null!);

  logic.current = {
    focus(id: string | null, how: How) {
      if (id === focusRef.current) {
        return;
      }
      focusRef.current = id;
      setFocused(id);
      const item = id ? items.get(id) : undefined;
      lastBox.current = boxOf(item) || lastBox.current;
    },
    move(dir) {
      const currentId = focusRef.current;
      const currentItem = currentId ? items.get(currentId) : undefined;
      if (currentItem) {
        const edge = currentItem.opts.current.edge?.[dir];
        if (edge && edge()) {
          return;
        }
      }
      const from = boxOf(currentItem) || lastBox.current;
      if (!from) {
        return;
      }
      let best: string | null = null;
      let bestScore = Infinity;
      for (const id of order) {
        if (id === currentId) {
          continue;
        }
        const item = items.get(id);
        if (item?.opts.current.mouseOnly) {
          continue;
        }
        const to = boxOf(item);
        if (!to) {
          continue;
        }
        const s = score(from, to, dir);
        if (s !== null && s < bestScore) {
          bestScore = s;
          best = id;
        }
      }
      if (best) {
        logic.current.focus(best, 'key');
      }
    },
    press() {
      const id = focusRef.current;
      const item = id ? items.get(id) : undefined;
      item?.opts.current.activate();
    },
    settle() {
      const current = focusRef.current;
      if (current && items.get(current)) {
        return;
      }
      const from = lastBox.current;
      let best: string | null = null;
      let bestScore = Infinity;
      for (const id of order) {
        const item = items.get(id);
        if (item?.opts.current.mouseOnly) {
          continue;
        }
        const box = boxOf(item);
        if (!box) {
          continue;
        }
        const s = from
          ? Math.hypot(
              (box.l + box.r - from.l - from.r) / 2,
              (box.t + box.b - from.t - from.b) / 2,
            )
          : Infinity;
        if (s < bestScore) {
          bestScore = s;
          best = id;
        }
      }
      logic.current.focus(
        best || order.find((id) => !items.get(id)?.opts.current.mouseOnly) ||
          null,
        'auto',
      );
    },
    back() {
      const back = backs[backs.length - 1];
      back?.[1].current?.();
    },
    page(step) {
      const pager = pagers[pagers.length - 1];
      pager?.[1].current?.(step);
    },
  };

  // The public nav lives in a ref so the hooks below always act on the latest logic.
  const navRef = useRef<Nav>(null!);
  if (!navRef.current) {
    navRef.current = {
      get focused() {
        return focusRef.current;
      },
      focus: (id, how) => logic.current.focus(id, how),
      register: (id, item) => {
        items.set(id, item);
        if (!order.includes(id)) {
          order.push(id);
        }
      },
      unregister: (id) => {
        items.delete(id);
        const at = order.indexOf(id);
        if (at >= 0) {
          order.splice(at, 1);
        }
        if (focusRef.current === id) {
          requestAnimationFrame(() => logic.current.settle());
        }
      },
      pushBack: (id, fn) => {
        backs.push([id, fn]);
      },
      popBack: (id) => {
        const at = backs.findIndex(([b]) => b === id);
        if (at >= 0) {
          backs.splice(at, 1);
        }
      },
      pushPager: (id, fn) => {
        pagers.push([id, fn]);
      },
      popPager: (id) => {
        const at = pagers.findIndex(([p]) => p === id);
        if (at >= 0) {
          pagers.splice(at, 1);
        }
      },
    };
  }

  useEffect(() => {
    const handler = (event: KeyboardEvent) => {
      const dir = KEY_DIRS[event.key];
      const handled =
        !!dir ||
        event.key === 'Enter' ||
        event.key === ' ' ||
        event.key === 'Escape' ||
        event.key === 'Backspace' ||
        event.key === 'PageDown' ||
        event.key === 'PageUp';
      if (!handled) {
        return;
      }
      event.preventDefault();
      const L = logic.current;
      if (dir) {
        L.move(dir);
      } else if (event.key === 'Enter' || event.key === ' ') {
        L.press();
      } else if (event.key === 'Escape' || event.key === 'Backspace') {
        L.back();
      } else if (event.key === 'PageDown' || event.key === 'PageUp') {
        L.page(event.key === 'PageDown' ? 1 : -1);
      }
    };
    window.addEventListener('keydown', handler, { capture: true });
    return () =>
      window.removeEventListener('keydown', handler, { capture: true });
  }, []);

  // The context value is rebuilt each render so a focus change re-renders the consumers.
  const value: Nav = { ...navRef.current, focused };

  return (
    <NavContext.Provider value={value}>{children}</NavContext.Provider>
  );
}

// ---------------------------------------------------------------------------
// Hooks
// ---------------------------------------------------------------------------

/** Register an activatable item. Returns the focus state and the shared handlers. */
export function useFocusable<T extends HTMLElement>(
  live: boolean,
  opts: FocusOpts,
) {
  const ref = useRef<T | null>(null);
  const optsRef = useRef(opts);
  optsRef.current = opts;
  const id = useId();
  const nav = useContext(NavContext);
  const [focused, setFocused] = useState(false);
  const focusedId = nav?.focused;
  useLayoutEffect(() => {
    if (!nav || !live) {
      return;
    }
    nav.register(id, { el: () => ref.current, opts: optsRef });
    return () => nav.unregister(id);
  }, [nav, live]);
  useEffect(() => {
    setFocused(focusedId === id);
  }, [focusedId, id]);
  return {
    ref,
    focused,
    onMouseEnter: live ? () => nav?.focus(id, 'mouse') : undefined,
  };
}

/** Escape / Backspace runs fn while this is mounted (the newest one wins). Null: never. */
export function useBack(fn: (() => void) | null) {
  const nav = useContext(NavContext);
  const ref = useRef(fn);
  ref.current = fn;
  const id = useId();
  useLayoutEffect(() => {
    if (!nav || !ref.current) {
      return;
    }
    nav.pushBack(id, ref);
    return () => nav.popBack(id);
  }, [nav]);
}

/** PageUp / PageDown turn the pager by a page while this is mounted. */
export function usePager(turn: ((step: number) => void) | null) {
  const nav = useContext(NavContext);
  const ref = useRef(turn);
  ref.current = turn;
  const id = useId();
  useLayoutEffect(() => {
    if (!nav) {
      return;
    }
    if (ref.current) {
      nav.pushPager(id, ref);
      return () => nav.popPager(id);
    }
  }, [nav]);
}
