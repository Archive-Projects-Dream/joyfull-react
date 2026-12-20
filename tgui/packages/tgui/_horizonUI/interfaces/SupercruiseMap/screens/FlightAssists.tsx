import type { AssistOption } from '../flight';
// [HORIZON-EDIT] orbital-flight-6dof
import { PILOT_OPTIONS, RCS_OPTIONS, SAS_OPTIONS } from '../flight';
// [/HORIZON-EDIT]

type Act = (action: string, payload?: object) => void;

type AssistGroupProps = {
  label: string;
  title: string;
  options: AssistOption[];
  active?: number;
  // [HORIZON-EDIT] orbital-flight-6dof
  disabled?: boolean;
  // [/HORIZON-EDIT]
  onSelect: (mode: number) => void;
};

const AssistGroup = (props: AssistGroupProps) => {
  const { label, title, options, active, onSelect } = props;
  return (
    // [HORIZON-EDIT] orbital-flight-6dof
    <div className="orbital-assist-group" role="group" aria-label={label}>
      {/* [/HORIZON-EDIT] */}
      <span className="orbital-assist-label" title={title}>
        {label}
      </span>
      <div className="orbital-assist-options">
        {options.map((option) => (
          <button
            key={option.mode}
            type="button"
            title={option.title}
            aria-pressed={active === option.mode}
            // [HORIZON-EDIT] orbital-flight-6dof
            disabled={props.disabled}
            // [/HORIZON-EDIT]
            onClick={() => onSelect(option.mode)}
          >
            {option.label}
          </button>
        ))}
      </div>
    </div>
  );
};

type FlightAssistsProps = {
  act: Act;
  // [HORIZON-EDIT] orbital-flight-6dof
  disabled?: boolean;
  // [/HORIZON-EDIT]
  // Undefined until the console reports the modes, so nothing is highlighted.
  sasMode?: number;
  rcsMode?: number;
};

// Attitude (SAS) and translation (RCS) assist modes of the flight computer.
export const FlightAssists = (props: FlightAssistsProps) => {
  const { act, sasMode, rcsMode } = props;
  return (
    <div className="orbital-assists">
      {/* [HORIZON-EDIT] orbital-flight-6dof */}
      <AssistGroup
        label="Pilot"
        title="Hand steering. Select either mode to release an attitude lock."
        options={PILOT_OPTIONS}
        active={sasMode}
        disabled={props.disabled}
        onSelect={(mode) => act('set_sas_mode', { mode })}
      />
      <AssistGroup
        label="SAS"
        title="Lock orientation. Select Manual or Assisted to steer again."
        disabled={props.disabled}
        options={SAS_OPTIONS}
        active={sasMode}
        onSelect={(mode) => act('set_sas_mode', { mode })}
      />
      <AssistGroup
        label="RCS"
        title="Translation only. Steering uses the same jets in every mode."
        disabled={props.disabled}
        options={RCS_OPTIONS}
        active={rcsMode}
        onSelect={(mode) => act('set_rcs_mode', { mode })}
      />
      {/* [/HORIZON-EDIT] */}
    </div>
  );
};
