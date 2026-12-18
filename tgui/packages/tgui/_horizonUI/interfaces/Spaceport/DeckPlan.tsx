import { useEffect, useState } from 'react';
import { resolveAsset } from '../../../assets';

type Module = {
  id: string;
  name: string;
  description: string;
  jobs: string[];
  deck: string[];
  preview?: string | null;
};

export type Slot = {
  id: string;
  name: string;
  x: number;
  y: number;
  options: Module[];
};

export type Hull = {
  id: string;
  name: string;
  width: number;
  height: number;
  cost: number;
  deck: string[];
  preview?: string | null;
  sections: Slot[];
};

export type Fittings = Record<string, string>;

export function selectedRoom(slot: Slot, fittings: Fittings) {
  return (
    slot.options.find((item) => item.id === fittings[slot.id]) ||
    slot.options[0]
  );
}

// TGUI asset mappings may arrive after the initial UI data. Give them time to load.
function PreviewImage(props: { name: string; onUnavailable: () => void }) {
  const { name, onUnavailable } = props;
  const [attempt, setAttempt] = useState(0);
  const [waiting, setWaiting] = useState(false);

  useEffect(() => {
    if (!waiting) {
      return;
    }
    const timer = setTimeout(() => {
      setAttempt((previous) => previous + 1);
      setWaiting(false);
    }, 250);
    return () => clearTimeout(timer);
  }, [waiting]);

  return (
    <img
      key={attempt}
      src={resolveAsset(name)}
      alt=""
      aria-hidden="true"
      onLoad={() => setWaiting(false)}
      onError={() => {
        if (attempt < 20) {
          setWaiting(true);
        } else {
          onUnavailable();
        }
      }}
    />
  );
}

// One grid unit equals a turf. Room overlays use the same top-left origin as the deck.
function DeckTiles(props: { rows: string[] }) {
  const { rows } = props;
  return (
    <svg
      viewBox={`0 0 ${rows[0].length * 10} ${rows.length * 10}`}
      aria-hidden="true"
    >
      {rows.map((row, y) =>
        Array.from(row, (symbol, x) => {
          if (symbol === ' ') {
            return null;
          }
          return (
            <g key={x} transform={`translate(${x * 10},${y * 10})`}>
              <rect
                width="9.6"
                height="9.6"
                fill={symbol === '#' ? '#76929f' : '#263e50'}
              />
              {symbol === '#' && <path d="M1 8H9" stroke="#506779" />}
              {symbol === '+' && (
                <path d="M0 5H10" stroke="#efbf63" strokeWidth="2" />
              )}
              {symbol === 'T' && (
                <rect x="1" y="2" width="8" height="6" fill="#aac4ce" />
              )}
              {symbol === 'o' && <circle cx="5" cy="5" r="2" fill="#aec9d9" />}
              {symbol === 'S' && (
                <path
                  d="M2 2H8V8H2ZM2 2L8 8M2 8L8 2"
                  stroke="#d7a866"
                  fill="none"
                />
              )}
              {symbol === 'G' && (
                <path
                  d="M2 2H8V8H2ZM2 5H8M5 2V8"
                  stroke="#97e2ac"
                  fill="#356448"
                />
              )}
              {symbol === 'M' && (
                <path d="M1 2H9V7H1ZM3 9H7" stroke="#61d6d1" fill="#0c202a" />
              )}
              {symbol === 'B' && (
                <path d="M2 1H8V3H2ZM2 4H8V9H2Z" fill="#98bfea" />
              )}
              {symbol === 'C' && (
                <path d="M1 5H9M5 1V9" stroke="#57ffdd" strokeWidth="2" />
              )}
            </g>
          );
        }),
      )}
    </svg>
  );
}

export function DeckPlan(props: {
  hull: Hull;
  fittings: Fittings;
  active?: string;
  onPick: (id: string) => void;
}) {
  const { hull, fittings, active, onPick } = props;
  const rooms = hull.sections.map((slot) => ({
    slot,
    room: selectedRoom(slot, fittings),
  }));
  const previewKey = JSON.stringify([
    hull.preview,
    ...rooms.map(({ room }) => room.preview),
  ]);
  const [failedPreview, setFailedPreview] = useState<string>();
  const rendered =
    !!hull.preview &&
    rooms.every(({ room }) => !!room.preview) &&
    failedPreview !== previewKey;
  const onUnavailable = () => setFailedPreview(previewKey);
  // [HORIZON-EDIT] spaceport-ui
  const aspect = hull.width / hull.height;
  // [/HORIZON-EDIT]
  return (
    <div className="Spaceport__blueprint">
      <div
        style={{
          position: 'relative',
          // [HORIZON-EDIT] spaceport-ui
          width: `min(calc(100cqw - 16px), calc((100cqh - 12px) * ${aspect}), ${hull.width * 32}px)`,
          maxWidth: '100%',
          aspectRatio: aspect,
          // [/HORIZON-EDIT]
        }}
      >
        {rendered && hull.preview ? (
          <PreviewImage
            key={hull.preview}
            name={hull.preview}
            onUnavailable={onUnavailable}
          />
        ) : (
          <DeckTiles rows={hull.deck} />
        )}
        {rooms.map(({ slot, room }) => {
          return (
            <button
              key={slot.id}
              className="Spaceport__room"
              title={`${slot.name} · ${room.name}`}
              aria-label={`${slot.name} · ${room.name}`}
              aria-pressed={slot.id === active}
              onClick={() => onPick(slot.id)}
              style={{
                left: `${(slot.x / hull.width) * 100}%`,
                top: `${(slot.y / hull.height) * 100}%`,
                width: `${(room.deck[0].length / hull.width) * 100}%`,
                height: `${(room.deck.length / hull.height) * 100}%`,
              }}
            >
              {rendered && room.preview ? (
                <PreviewImage
                  key={room.preview}
                  name={room.preview}
                  onUnavailable={onUnavailable}
                />
              ) : (
                <DeckTiles rows={room.deck} />
              )}
              {/* [HORIZON-EDIT] spaceport-ui */}
              {slot.id === active && (
                <span className="Spaceport__room-label" aria-hidden="true">
                  {slot.name}
                </span>
              )}
              {/* [/HORIZON-EDIT] */}
            </button>
          );
        })}
      </div>
    </div>
  );
}
