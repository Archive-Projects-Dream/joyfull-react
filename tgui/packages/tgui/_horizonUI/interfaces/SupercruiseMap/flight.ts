// Shared constants and formatters for the supercruise flight panels.
// Enum values mirror SAS_*, RCS_* and ORBITAL_PHASE_* in the orbital DM module.

export type FlightTone = 'is-cyan' | 'is-green' | 'is-amber' | 'is-red';

export type AssistOption = {
  mode: number;
  label: string;
  title: string;
};

// [HORIZON-EDIT] orbital-flight-6dof
// Both rows select a single server-side SAS mode. Manual is SAS_OFF.
export const PILOT_OPTIONS: AssistOption[] = [
  { mode: 0, label: 'Manual', title: 'Coast on release. Use opposite input to stop rotating.' },
  { mode: 5, label: 'Assisted', title: 'RCS brake released axes using water. The ship keeps drifting.' },
];

export const SAS_OPTIONS: AssistOption[] = [
  // [/HORIZON-EDIT]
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
  // [HORIZON-EDIT] orbital-flight-6dof
  { mode: 4, label: 'HLD', title: 'Capture this orientation and return to it, including roll' },
  // [/HORIZON-EDIT]
];

export const RCS_OPTIONS: AssistOption[] = [
  // [HORIZON-EDIT] orbital-flight-6dof
  { mode: 0, label: 'OFF', title: 'Translation off. Steering still uses RCS.' },
  // [/HORIZON-EDIT]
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
  // [HORIZON-EDIT] orbital-flight-6dof
  align: 'ALIGNING',
  accelerate: 'ACCELERATING',
  turn: 'TURNING',
  insert: 'INSERTION',
  orbit: 'IN ORBIT',
  no_rcs: 'NO RCS',
  // [/HORIZON-EDIT]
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

// [HORIZON-EDIT] orbital-flight-6dof
// Use the same precision as the range-rate display to avoid flickering signs.
export const rangeTrend = (closing?: number) => {
  if (closing == null) return 'Co-located';
  if (Math.abs(closing) < 0.05) return 'Steady';
  return closing > 0 ? 'Closing' : 'Opening';
};
// [/HORIZON-EDIT]

export type FlightState = {
  // Text for the status chip; empty during plain manual flight.
  label: string;
  // Short autopilot state for the telemetry readout.
  phase: string;
  tone: FlightTone;
};

type FlightStateInput = {
  // [HORIZON-EDIT] orbital-flight-6dof
  sasMode?: number;
  rcsModules?: number;
  angularVelocity?: [number, number, number];
  // [/HORIZON-EDIT]
  isDocked: boolean;
  autopilotEnabled: boolean;
  hasPendingTarget: boolean;
  phase?: string | null;
  thrust: number;
};

// The DM does not clear autopilot_phase on every path (docking leaves it
// behind), so the phase is only trusted while the autopilot is engaged or
// while the engines are actually burning a full stop.
export const describeFlightState = (input: FlightStateInput): FlightState => {
  const { isDocked, autopilotEnabled, hasPendingTarget, phase, thrust } = input;
  if (isDocked) {
    return { label: 'DOCKED', phase: 'DOCKED', tone: 'is-red' };
  }
  if (autopilotEnabled) {
    // [HORIZON-EDIT] orbital-flight-6dof
    if (phase === 'orbit') {
      return { label: 'STABLE ORBIT', phase: phaseLabel(phase), tone: 'is-green' };
    }
    if (phase === 'no_thrust' || phase === 'no_rcs') {
      return { label: `AUTONAV PAUSED · ${phaseLabel(phase)}`, phase: phaseLabel(phase), tone: 'is-red' };
    }
    // [/HORIZON-EDIT]
    if (phase && phase !== 'idle') {
      return {
        label: `AUTONAV · ${phaseLabel(phase)}`,
        phase: phaseLabel(phase),
        tone: 'is-green',
      };
    }
    return { label: 'AUTONAV ACTIVE', phase: 'ENGAGED', tone: 'is-green' };
  }
  if (phase === 'brake' && thrust > 0) {
    return { label: 'BRAKING', phase: 'BRAKING', tone: 'is-amber' };
  }
  // [HORIZON-EDIT] orbital-flight-6dof
  const pilot = PILOT_OPTIONS.find((option) => option.mode === input.sasMode);
  const lock = SAS_OPTIONS.find((option) => option.mode === input.sasMode);
  const mode = pilot?.label.toUpperCase() || (lock && `SAS ${lock.label}`);
  if (hasPendingTarget) {
    return { label: 'COURSE PENDING', phase: mode || 'MANUAL', tone: 'is-amber' };
  }
  if (mode) {
    const noRcs = input.rcsModules === 0;
    const rate = input.angularVelocity && Math.hypot(...input.angularVelocity);
    const label = [mode, noRcs && 'NO RCS', rate !== undefined && `${rate.toFixed(1)}°/s`]
      .filter(Boolean).join(' · ');
    return { label, phase: mode, tone: noRcs ? 'is-amber' : 'is-cyan' };
  }
  // [/HORIZON-EDIT]
  return { label: '', phase: 'MANUAL', tone: 'is-cyan' };
};
