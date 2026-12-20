// [HORIZON-EDIT] orbital-flight-6dof
import { expect, it } from 'bun:test';
import { fireEvent, render, renderHook } from '@testing-library/react';
import { MathUtils, PerspectiveCamera, Vector3 } from 'three';
import { drawSphereCompass } from './components/CanvasHUD';
import { EnginePanel } from './screens/EnginePanel';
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
// [/HORIZON-EDIT]
