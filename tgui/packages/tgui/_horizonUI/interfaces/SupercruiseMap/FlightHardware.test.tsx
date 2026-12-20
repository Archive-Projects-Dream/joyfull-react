// [HORIZON-EDIT] orbital-flight-6dof
import { expect, it } from 'bun:test';
import { fireEvent, render, renderHook, within } from '@testing-library/react';
import { MathUtils, PerspectiveCamera, Vector3 } from 'three';
import { drawSphereCompass } from './components/CanvasHUD';
import { EnginePanel } from './screens/EnginePanel';
import { FlightAssists } from './screens/FlightAssists';
import { FlightCommands } from './screens/FlightCommands';
import { FlightReadout } from './screens/FlightReadout';
import { NearbyContacts } from './screens/NearbyContacts';
import { OrbitalObjectDetails } from './screens/OrbitalObjectDetails';
import { OrbitControls } from './screens/OrbitControls';
import { describeFlightState } from './flight';
import { useShuttleControls } from './ShuttleControls';
import type { MapObject } from './types';

it('projects nose, velocity and actual thrust onto the Three camera axes', () => {
  // Pitch 90 degrees with a deliberately stale Euler heading. Velocity
  // points along +Y and the main engine resultant along +X.
  const ship = {
    attitude: [Math.SQRT1_2, 0, -Math.SQRT1_2, 0],
    thrust_x: 1, thrust_y: 0, thrust_z: 0,
  } as MapObject;
  for (const yaw of [0, 90, 180, 270, 35]) {
    for (const pitch of [-45, 0, 30, 85]) {
      const a = MathUtils.degToRad(yaw);
      const b = MathUtils.degToRad(pitch);
      const camera = new PerspectiveCamera();
      camera.position.set(Math.cos(a) * Math.cos(b), Math.sin(b), Math.sin(a) * Math.cos(b));
      camera.lookAt(0, 0, 0);
      const endpoints = new Map<string, number[]>();
      const ctx = {
        strokeStyle: '',
        fillStyle: '',
        dashed: false,
        beginPath() {}, arc() {}, fill() {}, closePath() {}, stroke() {},
        fillText() {}, save() {}, restore() {},
        setLineDash(pattern: number[]) { this.dashed = pattern.length > 0; },
        moveTo(x: number, y: number) {
          // Each pyramid face begins at the tip.
          if (this.fillStyle === '#00ffff' && !endpoints.has('velocity')) {
            endpoints.set('velocity', [x, y]);
          }
        },
        lineTo(x: number, y: number) {
          if (this.dashed) endpoints.set(this.strokeStyle, [x, y]);
        },
      };
      drawSphereCompass(ctx, 0, 0, 100, yaw, pitch, 130, 0, 50, 130, 1, 0, 1, 0, 150, ship);
      for (const [name, direction, scale] of [
        ['#00ff80', new Vector3(0, 1, 0), 85],
        ['#ffff00', new Vector3(1, 0, 0), 85],
        ['velocity', new Vector3(0, 0, -1), 85 * 1.34],
      ] as const) {
        const projected = direction.applyQuaternion(camera.quaternion.clone().invert());
        expect(endpoints.get(name)?.[0]).toBeCloseTo(projected.x * scale, 4);
        expect(endpoints.get(name)?.[1]).toBeCloseTo(-projected.y * scale, 4);
      }
    }
  }
});

it('reports a shared tank once and still shows RCS without main engines', () => {
  const view = render(<EnginePanel compact rcsInfo={{
    ready: 1, water: 30, capacity: 400,
    lines: [{ water: 30, capacity: 400 }],
    pods: [
      { face: 'Port', status: 'Ready', line: 1, arm: 3 },
      { face: 'Starboard', status: 'Blocked', line: 1, arm: 3 },
    ],
  }} />);
  expect(view.getByText('1 / 2 ready')).toBeDefined();
  expect(view.getByText('30 / 400 u')).toBeDefined();
  expect(view.getAllByRole('meter').length).toBe(1);
  expect(view.getByText('Blocked')).toBeDefined();
  view.unmount();
});

it('reports an offset and a blocked mount without enabling a fixed engine', () => {
  const view = render(<EnginePanel
    compact
    thrustOffset={-1.5}
    engineInfo={[{ name: 'Drive', ref: '1', fixed: true, mount: 'Blocked', face: 'Aft' }]}
  />);
  expect(view.getByText('1.5 stbd')).toBeDefined();
  expect(view.getByText('Blocked')).toBeDefined();
  expect(view.queryByRole('button')).toBeNull();
  view.unmount();
});
it('releases held steering when Shift switches to strafe or the window loses focus', () => {
  const commands: [string, unknown][] = [];
  const send = (action: string, data?: unknown) => commands.push([action, data]);
  const view = renderHook(() => useShuttleControls(send, true, false, 0, 0, 0, true));
  try {
    fireEvent.keyDown(window, { key: 'a' });
    fireEvent.keyDown(window, { key: 'Shift' });
    expect(commands).toEqual([
      ['toggle_rotate_left', { enable: true }],
      ['toggle_rotate_left', { enable: false }],
      ['set_rcs', { sx: -1, sy: 0, sz: 0, power: 10 }],
    ]);
    fireEvent.keyUp(window, { key: 'a' });
    expect(commands.at(-1)).toEqual(['set_rcs', { sx: 0, sy: 0, sz: 0, power: 0 }]);
    fireEvent.keyDown(window, { key: 'ц' });
    fireEvent.keyUp(window, { key: 'Shift' });
    expect(commands.at(-1)).toEqual(['toggle_rotate_pitch_up', { enable: true }]);
    fireEvent.blur(window);
    expect(commands.at(-1)).toEqual(['toggle_rotate_pitch_up', { enable: false }]);
  } finally {
    view.unmount();
  }
});

it('keeps pilot modes, direction locks and translation in sync with the helm', () => {
  const sent: unknown[] = [];
  const act = (action: string, args?: object) => sent.push([action, args]);
  const controls = (sasMode: number, disabled = false) => (
    <FlightAssists act={act} sasMode={sasMode} rcsMode={1} disabled={disabled} />
  );
  const view = render(controls(0));
  try {
    const button = (name: string) => view.getByRole('button', { name });
    const pressed = (name: string) => button(name).getAttribute('aria-pressed');
    expect(pressed('Manual')).toBe('true');
    fireEvent.click(button('Assisted'));
    expect(sent).toEqual([['set_sas_mode', { mode: 5 }]]);
    expect(pressed('Assisted')).toBe('false');
    view.rerender(controls(5));
    expect(pressed('Assisted')).toBe('true');
    expect(pressed('Manual')).toBe('false');
    expect(pressed('TRN')).toBe('true');
    const hold = (name: string) => within(view.getByRole('group', { name }))
      .getByRole('button', { name: 'HLD' });
    fireEvent.click(hold('SAS'));
    expect(sent.at(-1)).toEqual(['set_sas_mode', { mode: 4 }]);
    view.rerender(controls(4));
    expect(pressed('Assisted')).toBe('false');
    expect(hold('SAS').getAttribute('aria-pressed')).toBe('true');
    expect(hold('RCS').getAttribute('aria-pressed')).toBe('false');
    fireEvent.click(button('Manual'));
    expect(sent.at(-1)).toEqual(['set_sas_mode', { mode: 0 }]);
    view.rerender(controls(0, true));
    fireEvent.click(button('Assisted'));
    expect(sent.length).toBe(3);
  } finally {
    view.unmount();
  }
});

it('reports total angular speed and missing jets without hiding navigation', () => {
  const flight = {
    isDocked: false, hasPendingTarget: false, autopilotEnabled: false, thrust: 0,
    sasMode: 5, rcsModules: 2, angularVelocity: [0, -3, 4] as [number, number, number],
  };
  expect(describeFlightState(flight).label).toBe('ASSISTED · 5.0°/s');
  expect(describeFlightState({ ...flight, rcsModules: 0 }).label).toContain('NO RCS');
  expect(describeFlightState({ ...flight, sasMode: 0 }).label).toBe('MANUAL · 5.0°/s');
  expect(describeFlightState({ ...flight, sasMode: 4 }).label).toContain('SAS HLD');
  expect(describeFlightState({ ...flight, autopilotEnabled: true }).label).toBe('AUTONAV ACTIVE');
  expect(describeFlightState({ ...flight, isDocked: true }).label).toBe('DOCKED');
});

it('shows a turn budget only for a live travel plan and distinguishes equipment loss', () => {
  const flight = { isDocked: false, hasPendingTarget: false, autopilotEnabled: true, thrust: 0 };
  for (const [phase, label] of [
    ['align', 'ALIGNING'], ['accelerate', 'ACCELERATING'], ['cruise', 'CRUISE'],
    ['turn', 'TURNING'], ['brake', 'BRAKING'], ['approach', 'APPROACH'], ['hold', 'HOLDING'],
  ]) {
    expect(describeFlightState({ ...flight, phase }).label).toBe(`AUTONAV · ${label}`);
  }
  expect(describeFlightState({ ...flight, phase: 'no_rcs' }).label).toContain('PAUSED · NO RCS');
  expect(describeFlightState({ ...flight, phase: 'no_thrust' }).tone).toBe('is-red');
  const readings = { brakingDistance: 405, brakeAcceleration: 12, primaryBodyName: null };
  const view = render(<FlightReadout {...readings} turnSeconds={4.2} />);
  try {
    expect(view.getByText('4.2 s')).toBeDefined();
    expect(view.getByText('Flip + stop')).toBeDefined();
    view.rerender(<FlightReadout {...readings} turnSeconds={0} />);
    expect(view.getByText('0.0 s')).toBeDefined();
    view.rerender(<FlightReadout {...readings} />);
    expect(view.queryByText('Flip')).toBeNull();
    expect(view.getByText('Stop')).toBeDefined();
  } finally {
    view.unmount();
  }
});

it('keeps both roll keys free of course commands and releases them on blur', () => {
  const sent: unknown[] = [];
  const send = (action: string, data?: unknown) => sent.push([action, data]);
  const view = render(<FlightCommands docked={false} onCourse={() => send('course')} />);
  const controls = renderHook(() => useShuttleControls(send, true, false, 0, 0, 0, true));
  try {
    expect(view.getByRole('button', { name: 'Course' }).getAttribute('aria-keyshortcuts')).toBe('P');
    fireEvent.keyDown(document.body, { code: 'KeyC', key: 'c', keyCode: 67 });
    fireEvent.keyUp(document.body, { code: 'KeyC', key: 'c', keyCode: 67 });
    fireEvent.keyDown(document.body, { code: 'KeyZ', key: 'z', keyCode: 90 });
    fireEvent.blur(window);
    expect(sent).toEqual([
      ['toggle_rotate_roll_right', { enable: true }],
      ['toggle_rotate_roll_right', { enable: false }],
      ['toggle_rotate_roll_left', { enable: true }],
      ['toggle_rotate_roll_left', { enable: false }],
    ]);
  } finally {
    controls.unmount();
    view.unmount();
  }
});
it('submits orbital radius, plane and direction only on confirmation', () => {
  const planet = { id: 'rock', low_orbit_radius: 78, max_orbit_radius: 330 } as MapObject;
  const orders: unknown[] = [];
  const view = render(<OrbitControls planet={planet} onOrbit={(order) => orders.push(order)} />);
  try {
    const controls = within(view.container);
    fireEvent.click(controls.getByText('Enter low orbit'));
    expect(orders).toEqual([{ orbitRadius: 78, inclination: 0, direction: -1 }]);
    const radius = controls.getByLabelText('Radius (km)');
    const tilt = controls.getByLabelText('Tilt (°)');
    for (const value of ['77', '331', '']) {
      fireEvent.change(radius, { target: { value } });
      expect(controls.getByText('Enter orbit').hasAttribute('disabled')).toBe(true);
    }
    fireEvent.change(radius, { target: { value: '150' } });
    fireEvent.change(tilt, { target: { value: '91' } });
    expect(controls.getByText('Enter orbit').hasAttribute('disabled')).toBe(true);
    fireEvent.change(tilt, { target: { value: '-35' } });
    fireEvent.click(controls.getByTitle('Counterclockwise'));
    expect(orders.length).toBe(1);
    fireEvent.click(controls.getByText('Enter orbit'));
    expect(orders[1]).toEqual({ orbitRadius: 150, inclination: -35, direction: 1 });
  } finally {
    view.unmount();
  }
});

it('distinguishes injection and passive orbit and allows release without a burn', () => {
  const planet = { low_orbit_radius: 78, max_orbit_radius: 330 } as MapObject;
  const plan = { id: 'rock', name: 'Rock', radius: 95, speed: 6.49, inclination: 45, direction: -1 as const };
  const flight = { isDocked: false, hasPendingTarget: false, autopilotEnabled: true, thrust: 0 };
  expect(describeFlightState({ ...flight, phase: 'insert' }).phase).toBe('INSERTION');
  expect(describeFlightState({ ...flight, phase: 'orbit' }).label).toBe('STABLE ORBIT');
  let exits = 0;
  const controls = (locked: number) => (
    <OrbitControls planet={planet} plan={{ ...plan, locked }}
      onOrbit={() => { throw Error('Unexpected burn'); }} onLeave={() => exits++} />
  );
  const view = render(controls(0));
  try {
    const hud = within(view.container);
    expect(hud.getByText('Cancel approach')).toBeDefined();
    expect(hud.getByText('Apply orbit').hasAttribute('disabled')).toBe(true);
    view.rerender(controls(1));
    expect(hud.getByText('In orbit · Rock')).toBeDefined();
    fireEvent.click(hud.getByText('Leave orbit'));
    expect(exits).toBe(1);
  } finally {
    view.unmount();
  }
});

it('lists detected ships by 3D range and relative speed and drops lost contacts', () => {
  const own = { id: 'self', render_mode: 'shuttle', name: 'Own' };
  const near = { id: 'one', name: 'Lynx', render_mode: 'shuttle', contact_range: 80, relative_speed: 13, closing_speed: 5 };
  const far = { id: 'two', name: 'Ore', render_mode: 'shuttle', contact_range: 1490, relative_speed: 0, closing_speed: 0 };
  const selected: string[] = [];
  const list = (ships: unknown[], online: boolean) => (
    <NearbyContacts sensorsOnly ourObject={own}
      map_objects={[own, ...ships, { id: 'rock', name: 'Planet', render_mode: 'planet' }]}
      radarOnline={online} sensorRange={online ? 1500 : 750}
      onContactSelect={(id: string) => selected.push(id)} onContactHover={() => {}} />
  );
  const view = render(list([far, near], true));
  const hud = within(view.container);
  try {
    expect(hud.getByText('Radar panel')).toBeDefined();
    expect(hud.getByText('1500 km')).toBeDefined();
    expect(hud.queryByText('Planet')).toBeNull();
    expect(hud.queryByText('Own')).toBeNull();
    const contacts = () => Array.from(view.container.querySelectorAll('.orbital-contact-select'));
    expect(contacts()[0].getAttribute('aria-label')).toBe('Lynx');
    expect(hud.getByText('REL 13.0 km/s')).toBeDefined();
    expect(hud.getByText('REL 0.0 km/s')).toBeDefined();
    fireEvent.click(hud.getByTitle('Sort by relative speed'));
    expect(contacts()[0].getAttribute('aria-label')).toBe('Ore');
    fireEvent.click(contacts()[0]);
    expect(selected).toEqual(['two']);
    view.rerender(list([near], false));
    expect(hud.getByText('Built-in')).toBeDefined();
    expect(hud.getByText('750 km')).toBeDefined();
    expect(hud.queryByText('Ore')).toBeNull();
    view.rerender(list([], false));
    expect(hud.getByText('No ships in range.')).toBeDefined();
  } finally {
    view.unmount();
  }
});

it('distinguishes closing, transverse, opening and coincident motion', () => {
  const detail = (closing?: number) => (
    <OrbitalObjectDetails object={{
      id: 'ship', name: 'Lynx', render_mode: 'shuttle', velocity_x: 3, velocity_y: 4, velocity_z: 0,
      position_x: 10, position_y: 0, position_z: 0, relative_speed: 13, closing_speed: closing,
    } as MapObject} range={closing == null ? 0 : 10} />
  );
  const view = render(detail(12));
  const hud = within(view.container);
  try {
    expect(hud.getByText('13.0 km/s')).toBeDefined();
    expect(hud.getByText('5.0 km/s')).toBeDefined();
    expect(hud.getByText('Closing')).toBeDefined();
    view.rerender(detail(-12));
    expect(hud.getByText('Opening')).toBeDefined();
    expect(hud.getByText('12.0 km/s')).toBeDefined();
    view.rerender(detail(0));
    expect(hud.getByText('Steady')).toBeDefined();
    view.rerender(detail());
    expect(hud.getByText('Co-located')).toBeDefined();
    expect(hud.getByText('—')).toBeDefined();
  } finally {
    view.unmount();
  }
});
// [/HORIZON-EDIT]
