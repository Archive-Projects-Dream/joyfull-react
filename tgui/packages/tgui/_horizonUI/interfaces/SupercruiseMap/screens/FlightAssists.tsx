import type { AssistOption } from '../flight';
import { RCS_OPTIONS, SAS_OPTIONS } from '../flight';

type Act = (action: string, payload?: object) => void;

type AssistGroupProps = {
  label: string;
  title: string;
  options: AssistOption[];
  active?: number;
  onSelect: (mode: number) => void;
};

const AssistGroup = (props: AssistGroupProps) => {
  const { label, title, options, active, onSelect } = props;
  return (
    <div className="orbital-assist-group">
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
  // Undefined until the console reports the modes, so nothing is highlighted.
  sasMode?: number;
  rcsMode?: number;
};

// Attitude (SAS) and translation (RCS) assist modes of the flight computer.
export const FlightAssists = (props: FlightAssistsProps) => {
  const { act, sasMode, rcsMode } = props;
  return (
    <div className="orbital-assists">
      <AssistGroup
        label="SAS"
        title="Attitude assist: what the nose is kept pointed at"
        options={SAS_OPTIONS}
        active={sasMode}
        onSelect={(mode) => act('set_sas_mode', { mode })}
      />
      <AssistGroup
        label="RCS"
        title="Translation thrusters"
        options={RCS_OPTIONS}
        active={rcsMode}
        onSelect={(mode) => act('set_rcs_mode', { mode })}
      />
    </div>
  );
};
