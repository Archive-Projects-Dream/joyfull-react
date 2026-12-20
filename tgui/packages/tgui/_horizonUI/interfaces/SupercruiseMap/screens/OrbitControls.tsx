// [HORIZON-EDIT] orbital-flight-6dof
import { useState } from 'react';
import type { MapObject, OrbitPlan, OrbitSettings } from '../types';

type OrbitProps = {
  planet: MapObject;
  plan?: OrbitPlan;
  onOrbit: (settings: OrbitSettings) => void;
  onLeave?: () => void;
};

export const OrbitStatus = ({ plan, onLeave }: {
  plan: OrbitPlan;
  onLeave?: () => void;
}) => (
  <section className="orbital-landing-sites orbital-orbit" aria-label="Orbit status">
    <h3>{plan.locked ? 'In orbit' : 'Entering orbit'} · {plan.name}</h3>
    <span>{plan.radius} km · {plan.inclination}° · {plan.direction === 1 ? 'CCW' : 'CW'}</span>
    <small>{plan.speed.toFixed(2)} km/s relative to body</small>
    <button type="button" onClick={onLeave} disabled={!onLeave}>
      {plan.locked ? 'Leave orbit' : 'Cancel approach'}
    </button>
  </section>
);

export const OrbitControls = ({ planet, plan, onOrbit, onLeave }: OrbitProps) => {
  const low = planet.low_orbit_radius;
  const high = planet.max_orbit_radius;
  const [radius, setRadius] = useState(String(plan?.radius ?? low));
  const [tilt, setTilt] = useState(String(plan?.inclination ?? 0));
  const [direction, setDirection] = useState<1 | -1>(plan?.direction ?? -1);
  if (low == null || high == null) return null;
  const orbitRadius = Number(radius);
  const inclination = Number(tilt);
  const valid = !!radius && !!tilt && Number.isInteger(orbitRadius)
    && Number.isInteger(inclination) && orbitRadius >= low && orbitRadius <= high
    && Math.abs(inclination) <= 90;
  const unchanged = plan && plan.radius === orbitRadius
    && plan.inclination === inclination && plan.direction === direction;

  return (
    <>
      {plan && <OrbitStatus plan={plan} onLeave={onLeave} />}
      <section className="orbital-landing-sites orbital-orbit" aria-label="Orbit settings">
        <h3>{plan ? 'Change orbit' : 'Ship orbit'}</h3>
        <label>
          Radius (km)
          <input type="number" min={low} max={high} value={radius}
            onChange={(event) => setRadius(event.currentTarget.value)} />
        </label>
        <small>{low}–{high} km from center</small>
        <label>
          Tilt (°)
          <input type="number" min={-90} max={90} value={tilt}
            onChange={(event) => setTilt(event.currentTarget.value)} />
        </label>
        <div className="orbital-orbit-direction">
          <button type="button" title="Clockwise" aria-pressed={direction === -1}
            onClick={() => setDirection(-1)}>↻ CW</button>
          <button type="button" title="Counterclockwise" aria-pressed={direction === 1}
            onClick={() => setDirection(1)}>↺ CCW</button>
        </div>
        <button type="button" disabled={!valid || !!unchanged}
          onClick={() => onOrbit({ orbitRadius, inclination, direction })}>
          {plan ? 'Apply orbit' : orbitRadius === low ? 'Enter low orbit' : 'Enter orbit'}
        </button>
      </section>
    </>
  );
};
// [/HORIZON-EDIT]
