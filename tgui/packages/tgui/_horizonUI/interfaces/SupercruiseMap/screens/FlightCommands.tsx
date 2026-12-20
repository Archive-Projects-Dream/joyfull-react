import { useRef } from 'react';
import { KeyListener } from 'tgui-core/components';

const commands = {
  course: {
    // [HORIZON-EDIT] orbital-flight-6dof
    // C is the roll key. The document hotkey listener fires before the helm.
    label: 'Course', key: 'P', hint: 'Plot a course in Navigation',
    // [/HORIZON-EDIT]
    icon: (
      <>
        <circle cx="16" cy="16" r="7" />
        <path d="M16 3v8m0 10v8M3 16h8m10 0h8" />
        <circle cx="16" cy="16" r="1.5" fill="currentColor" stroke="none" />
      </>
    ),
  },
  stop: {
    // X is reserved for cutting thrust, which leaves the ship coasting.
    label: 'Stop', key: 'B', hint: 'Brake to a full stop',
    icon: (
      <>
        <circle cx="16" cy="16" r="13" />
        <path d="M10.5 22.5 21.5 9.5" />
      </>
    ),
  },
  match: {
    label: 'Match', key: 'M', hint: 'Match velocity with the selected object',
    icon: <path d="M4 11h23l-6-6M4 21h23l-6 6M4 16h16" />,
  },
  dock: {
    label: 'Dock', key: 'V', hint: 'Dock with the selected station',
    icon: <path d="M13 4h6v12h6l-9 9-9-9h6ZM5 24v4h22v-4" />,
  },
  undock: {
    label: 'Undock', key: 'V', hint: 'Leave the current station',
    icon: <path d="M13 23h6V12h6l-9-9-9 9h6ZM5 24v4h22v-4" />,
  },
};

type FlightCommandsProps = {
  onCourse?: () => void;
  onStop?: () => void;
  onMatch?: () => void;
  onDock?: () => void;
  docked: boolean;
};

export function FlightCommands(props: FlightCommandsProps) {
  const group = useRef<HTMLDivElement>(null);
  const actions = [
    ['course', props.onCourse],
    ['stop', props.onStop],
    ['match', props.onMatch],
    [props.docked ? 'undock' : 'dock', props.onDock],
  ] as const;

  return (
    <div ref={group} className="orbital-hud-toolbar orbital-hud-actions" role="group" aria-label="Flight commands">
      <KeyListener
        onKey={(key) => {
          const event = key.event;
          const target = event.target;
          if (key.hasModifierKeys() || event.metaKey || event.isComposing || event.defaultPrevented) return;
          if (target instanceof HTMLElement && (target.isContentEditable || target.matches('input, textarea, select'))) return;
          if (key.code < 65 || key.code > 90) return;

          // Resolve the live button so clicks and keys use the same target and disabled state.
          const button = group.current?.querySelector<HTMLButtonElement>(
            `button[aria-keyshortcuts="${String.fromCharCode(key.code)}"]`,
          );
          if (!button) return;
          event.preventDefault();
          if (key.isDown() && !key.repeat && !event.repeat) button.click();
        }}
      />
      {actions.map(([id, action]) => {
        const { label, key, hint, icon } = commands[id];
        return (
          <button
            key={id}
            type="button"
            className={id === 'stop' ? 'is-danger' : undefined}
            aria-label={label}
            aria-keyshortcuts={key}
            disabled={!action}
            onClick={action}
          >
            <span className="orbital-command-face">
              <svg aria-hidden="true" viewBox="0 0 32 32" fill="none" stroke="currentColor" strokeWidth="2.2">
                {icon}
              </svg>
              <kbd aria-hidden="true">{key}</kbd>
            </span>
            <span className="orbital-command-hint" aria-hidden="true">
              <strong>{label}</strong>
              {hint}
            </span>
          </button>
        );
      })}
    </div>
  );
}
