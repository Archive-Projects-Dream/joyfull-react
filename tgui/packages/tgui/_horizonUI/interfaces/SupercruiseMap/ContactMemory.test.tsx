// [HORIZON-ADD] orbital-signals
import { expect, it } from 'bun:test';
import { fireEvent, render, renderHook, within } from '@testing-library/react';
import { Vector3 } from 'three';
import { dragSight } from './components/ContactOverlay';
import { aimAxis } from './components/OrbitalSignalLayers';
import { ContactMemory, forecastContact, useContactMemory } from './screens/ContactMemory';
import { SignalHardware } from './screens/SignalHardware';
import type { LostContact, MapObject, SupercruiseMapData } from './types';

const ship = { id: 'observer', system_id: 'a' } as MapObject;
const last: LostContact = {
  id: 'target', name: 'Wayfarer', seen: 100, source: 'Radar',
  point: [-560, 950, 130], motion: [65, -2, 3],
};

it('predicts one inertial position and fades continuously from 20 to 30 seconds', () => {
  const view = forecastContact(last, 116)!;
  expect(view.predicted).toEqual([480, 918, 178]);
  expect(view.radius).toBeCloseTo(338.4);
  expect(forecastContact(last, 120)?.fade).toBe(1);
  expect(forecastContact(last, 125)?.fade).toBe(0.5);
  expect(forecastContact(last, 129.9)?.fade).toBeCloseTo(0.01);
  expect(forecastContact(last, 130)).toBeUndefined();
  expect(forecastContact(last, 99)).toBeUndefined();
});

it('keeps only the selected loss after ten seconds and clears it on reacquisition or observer change', () => {
  const crowd = Array.from({ length: 100 }, (_, i) => ({ ...last, id: String(i) }));
  const first = { ourObject: ship, sensorTime: 109.9, lostContacts: [...crowd, last] };
  const live = { ...ship, id: last.id, render_mode: 'shuttle',
    position_x: 90, position_y: 930, position_z: 190 };
  const view = renderHook(({ data, visible }: { data: Partial<SupercruiseMapData>; visible?: MapObject }) =>
    useContactMemory(data, last.id, visible), { initialProps: { data: first } });
  expect(view.result.current.marks.length).toBe(101);
  const later = { ourObject: ship, sensorTime: 110, lostContacts: [] };
  view.rerender({ data: later });
  expect(view.result.current.marks).toEqual([]);
  expect(view.result.current.forecast?.last.id).toBe(last.id);
  view.rerender({ data: later, visible: live });
  expect(view.result.current.forecast).toBeUndefined();
  expect(view.result.current.recovery?.error).toBe(30);
  view.rerender({ data: { ...later, sensorTime: 113 }, visible: live });
  expect(view.result.current.recovery).toBeUndefined();
  view.rerender({ data: later });
  expect(view.result.current.forecast).toBeUndefined();
  view.rerender({ data: first });
  view.rerender({ data: { ...later, ourObject: { ...ship, system_id: 'other' } } });
  expect(view.result.current.forecast).toBeUndefined();
});

it('retains only the last ten seconds of measured history on the selected ship', () => {
  const visible = { ...ship, id: last.id, render_mode: 'shuttle' };
  const view = renderHook((now: number) =>
    useContactMemory({ ourObject: ship, sensorTime: now }, last.id,
      { ...visible, position_x: now, position_y: 0, position_z: 0 }), { initialProps: 0 });
  for (let t = 1; t <= 18; t++) view.rerender(t);
  view.rerender(18);
  expect(view.result.current.path.map((s) => s.at)).toEqual([8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18]);
});

it('never pins a journal entry, even when it still has coordinates', () => {
  const view = render(<ContactMemory data={{
    sensorJournal: [[last.name, last.source, last.seen, last.point]], sensorTime: 130,
  }} track={{ marks: [], prediction: true, zone: true, path: [] }}
    select={() => { throw new Error('journal cannot select'); }} toggle={() => {}} />);
  const panel = within(view.container);
  fireEvent.click(panel.getByRole('button', { name: /Loss log/ }));
  expect(panel.getByText(/Wayfarer/).textContent).toContain('30 s ago');
  expect(panel.getAllByRole('button')).toHaveLength(1);
});

it('sights from the hull along the same axes as DM, including the poles', () => {
  const v = new Vector3();
  expect(aimAxis(v, [0, 0]).x).toBeCloseTo(1);
  expect(aimAxis(v, [90, 0]).z).toBeCloseTo(-1);
  expect(aimAxis(v, [270, 0]).z).toBeCloseTo(1);
  expect(aimAxis(v, [15, -90]).y).toBeCloseTo(-1);
  expect(dragSight([1, 85], 3, -15)).toEqual([358, 90]);
  expect(dragSight([358, -85], -5, 15)).toEqual([3, -90]);
});

it('preserves a tracked draft on loss and requires consent to switch to manual transmission', () => {
  const dish = { kind: 'tightbeam' as const, state: 'Ready', id: 'dish',
    enabled: 1, azimuth: 0, elevation: 0, revision: 7 };
  const actions: unknown[] = [];
  const common = { data: { signalConsole: 1, signalHardware: [dish], tightbeamRange: 6000 },
    focused: dish, onFocus: () => {}, act: (a: string, p: object) => actions.push([a, p]) };
  const view = render(<SignalHardware {...common} contactAim={[5, 15]} following={last} />);
  const panel = within(view.container);
  const input = panel.getByLabelText('Tightbeam message') as HTMLInputElement;
  const send = () => fireEvent.keyDown(input, { key: 'Enter' });
  fireEvent.change(input, { target: { value: 'Delta' } });
  view.rerender(<SignalHardware {...common} lost />);
  send();
  expect(input.value).toBe('Delta');
  view.rerender(<SignalHardware {...common} />);
  send();
  expect(actions).toEqual([]);
  view.rerender(<SignalHardware {...common} contactAim={[270, 17]} following={last} />);
  send();
  expect(actions).toEqual([['send_tightbeam', { id: 'dish', revision: 7,
    message: 'Delta', trackId: last.id }]]);
  view.rerender(<SignalHardware {...common} />);
  fireEvent.click(panel.getByText('Use manual aim'));
  send();
  expect(actions[1]).toEqual(['send_tightbeam', { id: 'dish', revision: 7, message: 'Delta' }]);
});
// [/HORIZON-ADD]
