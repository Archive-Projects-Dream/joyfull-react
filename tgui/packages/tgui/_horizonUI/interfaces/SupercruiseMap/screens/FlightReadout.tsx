import { canBrake, formatOu } from '../flight';

type FlightReadoutProps = {
  brakingDistance: number;
  brakeAcceleration: number;
  primaryBodyName: string | null;
};

// Quiet telemetry line under the status chip: how far the ship needs to stop,
// how hard the engines can brake and which body owns the trajectory.
export const FlightReadout = (props: FlightReadoutProps) => {
  const { brakingDistance, brakeAcceleration, primaryBodyName } = props;
  const brakeKnown = canBrake(brakingDistance);

  return (
    <dl className="orbital-hud-readout" aria-label="Flight telemetry">
      <div title="Distance needed to stop with a full retrograde burn">
        <dt>Stop</dt>
        <dd className={brakeKnown ? undefined : 'is-red'}>
          {brakeKnown ? `${formatOu(brakingDistance)} km` : 'No thrust'}
        </dd>
      </div>
      <div title="Deceleration of the engines at full power">
        <dt>Brake</dt>
        <dd>{brakeAcceleration.toFixed(2)} km/s²</dd>
      </div>
      <div title="Body whose gravity dominates the trajectory">
        <dt>Well</dt>
        <dd>{primaryBodyName || 'Deep space'}</dd>
      </div>
    </dl>
  );
};
