// [HORIZON-EDIT] orbital-telecomms
import { expect, it } from 'bun:test';
import { fireEvent, render, within } from '@testing-library/react';
import { SignalHardware } from './screens/SignalHardware';

const shipRadio = {
  channel: 1459, min: 1441, max: 1489, profile: 'HORIZON', range: 4500,
  bus: 'Ready', server: 'Ready', relay: 'Ready', serverId: 's', relayId: 'r',
  rx: 1, tx: 1, localReady: 1, rxReady: 1, txReady: 1,
};
const data = { signalConsole: 1, signalShipId: 'delta', canTune: 1, linkedToShuttle: true, shipRadio };

it('keeps an optical draft and sends only validated fleet edits to the current server', () => {
  const events: unknown[] = [];
  const act = (a: string, p: object) => events.push([a, p]);
  const dish = { kind: 'tightbeam' as const, id: 'd', state: 'Ready', enabled: 1 };
  const view = render(<SignalHardware data={{ ...data, signalHardware: [dish] }} act={act} />);
  const panel = within(view.container);
  const button = (name: string) => panel.getByRole('button', { name });
  fireEvent.change(panel.getByLabelText('Tightbeam message'), { target: { value: 'Waiting' } });
  fireEvent.click(button('Radio'));
  const input = panel.getByRole('textbox', { name: 'Fleet frequency in MHz' });
  for (const value of ['145.9', '144.0', '149.1', '145.2', '1e2', '145.11']) {
    fireEvent.change(input, { target: { value } });
    fireEvent.click(button('Tune'));
  }
  expect(events).toEqual([]);
  fireEvent.change(input, { target: { value: '146,1' } });
  fireEvent.click(button('Tune'));
  fireEvent.click(button('Receive'));
  expect(events).toEqual([
    ['tune_ship_radio', { shipId: 'delta', id: 's', previous: 1459, channel: 1461 }],
    ['set_ship_relay', { shipId: 'delta', id: 'r', path: 'rx', enabled: 0 }],
  ]);
  fireEvent.click(button('Hardware'));
  expect((panel.getByLabelText('Tightbeam message') as HTMLInputElement).value).toBe('Waiting');
  view.unmount();
});

it('keeps receive controls in silence, hides missing frequencies and respects local access', () => {
  const view = render(<SignalHardware data={{ ...data, signalConsole: 0, signalSilence: 1,
    canTune: 0, shipRadio: { ...shipRadio, serverId: null, txReady: 0 } }} act={() => {}} />);
  const panel = within(view.container);
  const disabled = (name: string) => (panel.getByRole('button', { name }) as HTMLButtonElement).disabled;
  expect(disabled('Transmit')).toBe(true);
  expect(disabled('Receive')).toBe(false);
  expect(disabled('Tune')).toBe(true);
  expect(panel.getByText('Crew online')).toBeTruthy();
  view.rerender(<SignalHardware data={{ ...data, signalConsole: 0,
    shipRadio: { ...shipRadio, channel: null, profile: null, serverId: null, relayId: null,
      server: 'Missing', localReady: 0, rxReady: 0, txReady: 0 } }} act={() => {}} />);
  expect(panel.getByText('Crew offline')).toBeTruthy();
  expect(panel.getByText('Missing')).toBeTruthy();
  expect(panel.queryByRole('textbox')).toBeNull();
  expect(disabled('Receive')).toBe(true);
  expect(disabled('Transmit')).toBe(true);
  view.unmount();
});
// [/HORIZON-EDIT]
