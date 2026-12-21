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
// [HORIZON-EDIT] orbital-signals
import { aimAngles, canAimTightbeam, makeOrbitalSignalLayers } from './components/OrbitalSignalLayers';
import { OrbitalSignalControls } from './screens/OrbitalSignalControls';
import { SignalHardware } from './screens/SignalHardware';
// [/HORIZON-EDIT]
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

// [HORIZON-EDIT] orbital-signals
it('keeps a draft across updates and tunes only with current credentials', () => {
  const actions: unknown[] = [];
  const act = (action: string, payload: object) => actions.push([action, payload]);
  const beacon = { kind: 'transponder' as const, state: 'Ready', id: 'b', enabled: 0, channel: 1300 };
  const data = { linkedToShuttle: true, isDocked: false, signalHardware: [beacon], minChannel: 1200, maxChannel: 1400, canTune: 1 };
  const view = render(<SignalHardware data={data} act={act} />);
  const panel = within(view.container);
  const input = () => panel.getByRole('textbox') as HTMLInputElement;
  const tune = () => fireEvent.click(panel.getByText('Tune'));
  for (const value of ['130.0', '119.9', '140.1', '125.33', '13e1', '']) {
    fireEvent.change(input(), { target: { value } });
    tune();
  }
  expect(actions).toEqual([]);
  fireEvent.change(input(), { target: { value: '132,4' } });
  view.rerender(<SignalHardware data={{ ...data }} act={act} />);
  expect(input().value).toBe('132,4');
  tune();
  expect(actions).toEqual([['tune_transponder', { id: 'b', previous: 1300, channel: 1324 }]]);
  view.rerender(<SignalHardware data={{ ...data, canTune: 0 }} act={act} />);
  expect(input().disabled).toBe(true);
  expect(input().value).toBe('130.0');
  tune();
  expect(actions.length).toBe(1);
  view.rerender(<SignalHardware data={{ ...data, tuningBypassed: 1,
    signalHardware: [{ ...beacon, channel: 1324 }] }} act={act} />);
  expect(input().value).toBe('132.4');
  expect(panel.getByText('Frequency lock bypassed')).toBeTruthy();
  view.unmount();
});

it('addresses individual hardware and disables unpowered devices', () => {
  const actions: unknown[] = [];
  const view = render(<SignalHardware data={{ linkedToShuttle: true, isDocked: false, sensorRange: 750,
    signalHardware: [
      { kind: 'radar', id: 'r0', state: 'No power', enabled: 1 },
      { kind: 'radar', id: 'r1', state: 'Ready', enabled: 0 },
      { kind: 'tightbeam', id: 'dish', state: 'Ready', enabled: 1 },
    ] }} act={(action, payload) => actions.push([action, payload])} />);
  const panel = within(view.container);
  fireEvent.click(panel.getByRole('button', { name: 'Radar' }));
  fireEvent.click(panel.getByRole('button', { name: 'Radar 2' }));
  fireEvent.click(panel.getByRole('button', { name: 'Tightbeam' }));
  expect(actions).toEqual([
    ['set_signal_device', { id: 'r1', enabled: 1 }],
    ['set_signal_device', { id: 'dish', enabled: 0 }],
  ]);
  view.unmount();
});

it('sets a physical sector without a target and keeps polar angles valid', () => {
  const actions: unknown[] = [];
  const radar = { kind: 'radar' as const, id: 'r', enabled: 1, sector: 0,
    state: 'Ready', azimuth: 0, elevation: 0, revision: 1 };
  const view = render(<SignalHardware data={{ linkedToShuttle: true, isDocked: false,
    signalHardware: [radar], sensorRange: 1500 }} act={(a, p) => actions.push([a, p])} />);
  const panel = within(view.container);
  fireEvent.change(panel.getByLabelText('Azimuth'), { target: { value: '273,5' } });
  fireEvent.change(panel.getByLabelText('Elevation'), { target: { value: '91' } });
  fireEvent.click(panel.getByText('Sector'));
  expect(actions).toEqual([]);
  fireEvent.change(panel.getByLabelText('Elevation'), { target: { value: '-90' } });
  fireEvent.click(panel.getByText('Sector'));
  expect(actions).toEqual([['point_instrument',
    { id: 'r', sector: 1, azimuth: 273.5, elevation: -90, revision: 1 }]]);
  expect(panel.queryByText('Go silent')).toBeNull();
  expect(panel.queryByText('Send')).toBeNull();
  view.unmount();
});

it('sends only the confirmed bearing and text and keeps listening in silence', () => {
  const actions: unknown[] = [];
  const dish = { kind: 'tightbeam' as const, id: 'd', state: 'Ready', enabled: 1,
    azimuth: 80, elevation: 4, revision: 3 };
  const data = { linkedToShuttle: true, signalConsole: 1, isDocked: false, signalShipId: 's',
    signalHardware: [dish], beamTextLimit: 160, tightbeamRange: 6000,
    beamLog: [{ outgoing: 0, text: '<b>hello</b>', azimuth: 17, elevation: -10 }] };
  const act = (a: string, p: object) => actions.push([a, p]);
  const view = render(<SignalHardware data={data} act={act} />);
  const panel = within(view.container);
  const input = panel.getByLabelText('Tightbeam message');
  fireEvent.change(input, { target: { value: '  Принято  ' } });
  fireEvent.click(panel.getByText('Send'));
  fireEvent.click(panel.getByText('Go silent'));
  view.rerender(<SignalHardware data={{ ...data, signalSilence: 1 }} act={act} />);
  fireEvent.keyDown(input, { key: 'Enter' });
  expect(panel.getByText('<b>hello</b>')).toBeDefined();
  fireEvent.click(panel.getByText('Aim back'));
  expect(actions).toEqual([
    ['send_tightbeam', { id: 'd', revision: 3, message: 'Принято' }],
    ['set_signal_silence', { enabled: 1, shipId: 's' }],
    ['point_instrument', { id: 'd', azimuth: 17, elevation: -10, revision: 3, sector: 1 }],
  ]);
  view.unmount();
});

it('renders beacon contacts without radar motion and supports layer controls', () => {
  const own = { id: 'self', position_x: 0, position_y: 0, position_z: 0 } as MapObject;
  const beacon = { id: 'beacon', name: 'Wayfarer', render_mode: 'transponder',
    position_x: 0, position_y: 0, position_z: 2000, velocity_x: 1, velocity_y: 0, velocity_z: 0,
    beacon_frequency: 130 } as MapObject;
  const toggles: string[] = [];
  const view = render(<>
    <NearbyContacts sensorsOnly ourObject={own} map_objects={[beacon]} sensorRange={1500}
      radarOnline onContactSelect={() => {}} onContactHover={() => {}} />
    <OrbitalSignalControls layers={{ radar: true, beacon: true, transponders: true, bearings: true, tightbeam: false }}
      onChange={(layer) => toggles.push(layer)} sensorRange={1500} beaconRange={4500}
      bearingCount={1} receiverOnline beaconOnline frequency={130} tightbeamOnline
      aimStatus="Preview ready" onFit={() => {}} />
    <OrbitalObjectDetails object={beacon} range={2000} />
  </>);
  try {
    const hud = within(view.container);
    expect(hud.getByRole('button', { name: 'Wayfarer' }).getAttribute('data-contact-type')).toBe('transponder');
    expect(hud.getByText('Reported')).toBeDefined();
    expect(hud.getByText('130 MHz')).toBeDefined();
    expect(hud.queryByText('Relative')).toBeNull();
    expect(hud.getByText('1 unknown bearing')).toBeDefined();
    fireEvent.click(hud.getByRole('checkbox', { name: /Tightbeam aim/ }));
    expect(toggles).toEqual(['tightbeam']);
    expect(canAimTightbeam(own, beacon, 2000)).toBe(true);
    expect(canAimTightbeam(own, beacon, 1999)).toBe(false);
    expect(canAimTightbeam(own, own, 6000)).toBe(false);
  } finally {
    view.unmount();
  }
});

it('places signal volumes in orbital units and points cones in the correct 3D direction', () => {
  const signals = makeOrbitalSignalLayers();
  const origin = new Vector3(10, 20, 30);
  const data = { radarRange: 1500, beaconRange: 4500, bearingRange: 3000,
    bearings: [[0, 0, 1]] as [number, number, number][], tightbeamRange: 6000 };
  signals.update({ ...data, manualAim: [90, 0] }, origin);
  const [radar, beacon, beam, bearing] = signals.group.children;
  expect(signals.group.position.equals(origin)).toBe(true);
  expect(radar.scale.x).toBe(1500);
  expect(beacon.scale.x).toBe(4500);
  expect(beam.scale.x).toBe(6000);
  expect(new Vector3(0, 1, 0).applyQuaternion(beam.quaternion).distanceTo(new Vector3(0, 0, -1))).toBeLessThan(0.00001);
  expect(new Vector3(0, 1, 0).applyQuaternion(bearing.quaternion).distanceTo(new Vector3(0, 1, 0))).toBeLessThan(0.00001);
  expect(bearing.scale.x).toBe(3000);
  const radarOutline = radar.children[1];
  const beaconOutline = beacon.children[1];
  signals.updateCamera(origin.clone().add(new Vector3(1800, 2400, 0)));
  expect(radarOutline.visible).toBe(true);
  expect(beaconOutline.visible).toBe(false);
  // A panned perspective view still has a silhouette on the unit sphere.
  expect(radarOutline.position.distanceTo(new Vector3(0.3, 0.4, 0))).toBeLessThan(0.00001);
  expect(radarOutline.position.lengthSq() + radarOutline.scale.x ** 2).toBeCloseTo(1);
  expect(new Vector3(0, 0, 1).applyQuaternion(radarOutline.quaternion)
    .distanceTo(new Vector3(0.6, 0.8, 0))).toBeLessThan(0.00001);
  signals.updateCamera(origin);
  expect(radarOutline.visible).toBe(false);
  const equator = radar.children[2];
  expect(equator.visible).toBe(true);
  expect(Math.abs(new Vector3(0, 0, 1).applyQuaternion(equator.quaternion).y)).toBeCloseTo(1);
  signals.update({ ...data, beaconRange: 0, bearings: [], tightbeamRange: 0 }, origin);
  expect(beacon.visible).toBe(false);
  expect(beam.visible).toBe(false);
  expect(bearing.visible).toBe(false);
});

it('maps manual angles to each mount independently of camera and contact selection', () => {
  expect(aimAngles(0, 0, 0)).toBeUndefined();
  expect(aimAngles(1, -1, 0)).toEqual([315, 0]);
  expect(aimAngles(0, 1, 1)).toEqual([90, 45]);
  expect(aimAngles(0, 0, -5)).toEqual([0, -90]);
  const signals = makeOrbitalSignalLayers();
  const origin = new Vector3(30, 20, 10);
  const view = { radarRange: 750, beaconRange: 0, bearingRange: 3000, bearings: [],
    tightbeamRange: 6000, sectorRange: 1500 };
  signals.update({ ...view, manualAim: [0, 90], sectors: [[90, 0]] }, origin);
  const [radar, , beam, sector] = signals.group.children;
  expect(radar.scale.x).toBe(750);
  expect(beam.scale.x).toBe(6000);
  expect(sector.scale.x).toBe(1500);
  expect(new Vector3(0, 1, 0).applyQuaternion(beam.quaternion).y).toBeCloseTo(1);
  expect(new Vector3(0, 1, 0).applyQuaternion(sector.quaternion).z).toBeCloseTo(-1);
  signals.update(view, origin);
  expect(sector.visible).toBe(false);
  expect(beam.visible).toBe(false);
});
// [/HORIZON-EDIT]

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
