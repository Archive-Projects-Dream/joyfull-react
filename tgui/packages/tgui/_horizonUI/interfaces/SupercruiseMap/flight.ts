// Shared constants and formatters for the supercruise flight panels.
// Enum values mirror SAS_*, RCS_*, AUTOPILOT_* and ORBITAL_PHASE_* in the orbital DM module.

// AUTOPILOT_STOP: the full stop and match velocity burn, which switches itself off.
export const AUTOPILOT_STOP = 4;

export type FlightTone = 'is-cyan' | 'is-green' | 'is-amber' | 'is-red';

export type AssistOption = {
  mode: number;
  label: string;
  title: string;
};

export const SAS_OPTIONS: AssistOption[] = [
  { mode: 0, label: 'OFF', title: 'No attitude assist: turn the hull by hand' },
  {
    mode: 1,
    label: 'PRO',
    title: 'Keep the nose along the velocity vector (prograde)',
  },
  {
    mode: 2,
    label: 'RET',
    title: 'Keep the nose against the velocity vector (retrograde)',
  },
  {
    mode: 3,
    label: 'TGT',
    title: 'Keep the nose pointed at the current target',
  },
  { mode: 4, label: 'HLD', title: 'Hold the current attitude' },
];

export const RCS_OPTIONS: AssistOption[] = [
  { mode: 0, label: 'OFF', title: 'RCS disabled' },
  {
    mode: 1,
    label: 'TRN',
    title: 'Manual translation: Shift + W A S D, Space and Ctrl',
  },
  {
    mode: 2,
    label: 'HLD',
    title: 'Hold position relative to the locked target',
  },
];

const PHASE_LABELS: Record<string, string> = {
  idle: 'IDLE',
  cruise: 'CRUISE',
  brake: 'BRAKING',
  match: 'MATCHING',
  approach: 'APPROACH',
  hold: 'HOLDING',
  no_thrust: 'NO THRUST',
};

export const phaseLabel = (phase?: string | null) =>
  PHASE_LABELS[phase || 'idle'] || String(phase).toUpperCase();

// The DM reports INFINITY (1e31) as the braking distance when the engines
// cannot produce any thrust. Anything this large means "cannot brake".
const NO_BRAKING_DISTANCE = 1e9;

export const canBrake = (distance?: number | null) =>
  typeof distance === 'number' &&
  Number.isFinite(distance) &&
  distance < NO_BRAKING_DISTANCE;

export const formatOu = (value: number, digits = 1) =>
  value >= 10000 ? `${(value / 1000).toFixed(1)}k` : value.toFixed(digits);

export type FlightState = {
  // Text for the status chip; empty during plain manual flight.
  label: string;
  // Short autopilot state for the telemetry readout.
  phase: string;
  tone: FlightTone;
};

type FlightStateInput = {
  isDocked: boolean;
  autopilotEnabled: boolean;
  autopilotMode?: number;
  hasPendingTarget: boolean;
  phase?: string | null;
};

// The phase is only trusted while the autopilot is engaged.
export const describeFlightState = (input: FlightStateInput): FlightState => {
  const { isDocked, autopilotEnabled, autopilotMode, hasPendingTarget, phase } = input;
  if (isDocked) {
    return { label: 'DOCKED', phase: 'DOCKED', tone: 'is-red' };
  }
  if (autopilotEnabled) {
    if (phase === 'no_thrust') {
      return { label: 'NO THRUST', phase: 'NO THRUST', tone: 'is-red' };
    }
    if (autopilotMode === AUTOPILOT_STOP) {
      return { label: 'BRAKING', phase: 'BRAKING', tone: 'is-amber' };
    }
    if (phase && phase !== 'idle') {
      return {
        label: `AUTONAV · ${phaseLabel(phase)}`,
        phase: phaseLabel(phase),
        tone: 'is-green',
      };
    }
    return { label: 'AUTONAV ACTIVE', phase: 'ENGAGED', tone: 'is-green' };
  }
  if (hasPendingTarget) {
    return { label: 'COURSE PENDING', phase: 'MANUAL', tone: 'is-amber' };
  }
  return { label: '', phase: 'MANUAL', tone: 'is-cyan' };
};
