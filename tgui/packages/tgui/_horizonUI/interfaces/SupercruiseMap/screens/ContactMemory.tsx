// [HORIZON-ADD] orbital-signals
import { useEffect, useRef, useState } from 'react';
import type { LostContact, MapObject, SensorPoint, SupercruiseMapData } from '../types';

type Sample = { at: number; point: SensorPoint };
type Recovery = { id: string; at: number; error: number };
type History = { key: string; path: Sample[]; lost?: LostContact; recovery?: Recovery };

// Only the current selection has a flight estimate. Never merge this with
// map_objects, which backs every live navigation and hardware command.
export function forecastContact(last: LostContact, now: number) {
  const age = Math.round((now - last.seen) * 10) / 10;
  if (age < 0 || age >= 30) return;
  const predicted = last.point.map((x, i) => x + age * last.motion[i]) as SensorPoint;
  return {
    last, age, predicted,
    fade: Math.min(1, (30 - age) / 10),
    // Illustrative search envelope from the preview, independent of secret thrust.
    radius: 20 + 1.5 * age + 1.15 * age * age,
  };
}

export type TrackView = {
  marks: LostContact[];
  path: Sample[];
  forecast?: ReturnType<typeof forecastContact>;
  recovery?: Recovery;
  zone: boolean;
  prediction: boolean;
};

export function useContactMemory(
  data: Partial<SupercruiseMapData>, selectedId: string | null, selected?: MapObject,
) {
  const memory = useRef<History>({ key: '', path: [] });
  const now = data.sensorTime ?? 0;
  const own = data.ourObject;
  const key = own && selectedId ? JSON.stringify([own.id, own.system_id, selectedId]) : '';
  const previous = memory.current;
  const same = !!key && previous.key === key;
  const marks = data.lostContacts ?? [];
  const visible = selected && selected.id !== own?.id &&
    (selected.render_mode === 'shuttle' || selected.render_mode === 'transponder');
  const current = marks.find((item) => item.id === selectedId);
  // Hiding the beacon layer must not revive a stale projection.
  const missing = key && !selected && !data.map_objects?.some((item) => item.id === selectedId);
  const last = missing ? current ?? (same ? previous.lost : undefined) : undefined;
  const forecast = last && forecastContact(last, now);
  const path = same && (forecast || (visible && !previous.lost)) ? previous.path : [];
  // Compare only with the first new measurement. Never extend the hidden
  // segment by interpolating to the recovered ship.
  let recovery: Recovery | undefined;
  if (same && visible && selected) {
    const estimate = previous.lost && forecastContact(previous.lost, now);
    if (estimate) {
      const [x, y, z] = estimate.predicted;
      const error = Math.hypot(selected.position_x - x, selected.position_y - y, selected.position_z - z);
      recovery = { id: selected.id, at: now, error: Math.round(error) };
    } else if (previous.recovery && now - previous.recovery.at < 3) {
      recovery = previous.recovery;
    }
  }

  useEffect(() => {
    let samples = path;
    if (visible && selected) {
      const prev = path[path.length - 1];
      if (!prev || now - prev.at >= 0.5) {
        samples = path.filter((sample) => sample.at >= now - 10 && sample.at < now);
        samples.push({ at: now, point: [selected.position_x, selected.position_y, selected.position_z] });
      }
    }
    memory.current = { key, path: samples, lost: forecast?.last, recovery };
  });
  return { marks, forecast, path, recovery };
}

const xyz = (p: SensorPoint) => p.map(Math.round).join(' / ');

export function LostDetails({ track, onClear }: { track: TrackView; onClear: () => void }) {
  const estimate = track.forecast;
  if (track.recovery) {
    return <div className="orbital-recovered">Reacquired · Error {track.recovery.error} km</div>;
  }
  if (!estimate) return null;
  const { last, age, predicted, radius } = estimate;
  return (
    <section className="orbital-lost-detail" aria-label="Last observation">
      <header><strong>{last.name}</strong>
        <button type="button" onClick={onClear}>Release</button>
      </header>
      <b>{age >= 20 ? 'STALE' : 'LOST'} · {Math.floor(age)} s</b> · {last.source}
      <div>Last XYZ · km <span>{xyz(last.point)}</span></div>
      <div>Velocity · km/s <span>{xyz(last.motion)}</span></div>
      {track.prediction && <div>Estimate · km <span>{xyz(predicted)}</span></div>}
      {track.prediction && track.zone && <div>Search radius · ~{Math.round(radius)} km</div>}
    </section>
  );
}

export function ContactMemory({ data, track, select, toggle }: {
  data: Partial<SupercruiseMapData>;
  track: TrackView;
  select: (id: string | null) => void;
  toggle: (layer: 'zone' | 'prediction') => void;
}) {
  const [open, setOpen] = useState(false);
  const journal = data.sensorJournal ?? [];
  const now = data.sensorTime ?? 0;
  return (
    <section className="orbital-memory" aria-label="Contact memory">
      {!!track.marks.length && (
        <div className="orbital-loss-list">
          {track.marks.map((m) => (
            <button type="button" key={m.id} aria-pressed={m.id === track.forecast?.last.id}
              onClick={() => select(m.id)}>
              <span>◇ {m.name}</span>Lost {Math.floor(now - m.seen)} s
            </button>
          ))}
        </div>
      )}
      <div className="orbital-memory-layers">
        <label><input type="checkbox" checked={track.prediction}
          onChange={() => toggle('prediction')} />Forecast</label>
        <label><input type="checkbox" checked={track.zone} disabled={!track.prediction}
          onChange={() => toggle('zone')} />Search zone</label>
      </div>
      <button type="button" aria-expanded={open} onClick={() => setOpen(!open)}>
        <span>{open ? '▾' : '▸'} Loss log</span>{journal.length}
      </button>
      {open && <div className="orbital-loss-list">
        {!journal.length && <small>No losses recorded</small>}
        {journal.slice().reverse().map(([name, source, seen, point], index) => (
          <div key={index}>{name} · {source} · {Math.floor(now - seen)} s ago
            <small>{xyz(point)} km</small>
          </div>
        ))}
      </div>}
    </section>
  );
}
// [/HORIZON-ADD]
