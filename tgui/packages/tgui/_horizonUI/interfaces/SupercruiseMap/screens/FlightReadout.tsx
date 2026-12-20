import { canBrake, formatOu } from '../flight';

type FlightReadoutProps = {
  brakingDistance: number;
  // [HORIZON-EDIT] orbital-flight-6dof
  turnSeconds?: number | null;
  // [/HORIZON-EDIT]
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
      {/* [HORIZON-EDIT] orbital-flight-6dof */}
      {props.turnSeconds != null && (
        <div title="Estimated time for the braking turn with available RCS">
          <dt>Flip</dt>
          <dd>{props.turnSeconds.toFixed(1)} s</dd>
        </div>
      )}
      <div title={props.turnSeconds != null
        ? 'Closing distance needed for the turn and braking relative to the target'
        : 'Distance needed to stop with a full retrograde burn'}>
        <dt>{props.turnSeconds != null ? 'Flip + stop' : 'Stop'}</dt>
        <dd className={brakeKnown ? undefined : 'is-red'}>
          {brakeKnown ? `${formatOu(brakingDistance)} km` : 'Unavailable'}
        </dd>
      </div>
      {/* [/HORIZON-EDIT] */}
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
