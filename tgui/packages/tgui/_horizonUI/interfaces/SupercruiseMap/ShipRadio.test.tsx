// [HORIZON-EDIT] orbital-telecomms
import { expect, it } from 'bun:test';
import { fireEvent, render, within } from '@testing-library/react';
import { FleetCodes } from './screens/FleetCodes';
import { SignalHardware } from './screens/SignalHardware';
import { ShipRadioStation } from '../ShipRadioStation';

const shipRadio = {
  channel: 1459, min: 1441, max: 1489, profile: 'HORIZON', range: 4500,
  bus: 'Ready', server: 'Ready', relay: 'Ready', serverId: 's', relayId: 'r',
  rx: 1, tx: 1, localReady: 1, rxReady: 1, txReady: 1,
};
const data = { signalConsole: 1, signalShipId: 'delta', canTune: 1, linkedToShuttle: true, shipRadio };
const postData = { signalShipId: 'delta', canTune: 1, linkedToShuttle: true, shipRadio };

it('publishes the port frequencies and tunes the registered fleet preset with ship command access', () => {
  const events: unknown[] = [];
  const act = (a: string, p: object) => events.push([a, p]);
  const preset = { faction: 'Nanotrasen', carrier: 1461, transponder: 1310 };
  const port = render(<FleetCodes data={{
    faction: 'Nanotrasen', version: 1, authorized: 0, ships: [], preset,
  }} act={act} />);
  expect(within(port.container).getByText('146.1 MHz')).toBeTruthy();
  expect(within(port.container).getByText('131.0 MHz')).toBeTruthy();
  port.unmount();
  const registered = { ...shipRadio, profile: preset.faction, preset };
  const view = render(<ShipRadioStation data={postData} act={act} />);
  const panel = within(view.container);
  const button = () => panel.getByRole('button', { name: 'Tune preset' }) as HTMLButtonElement;
  view.rerender(<ShipRadioStation data={{ ...postData, canTune: 0, shipRadio: registered }} act={act} />);
  expect(button().disabled).toBe(true);
  expect(panel.getByText(/146.1 MHz · Off preset/)).toBeTruthy();
  view.rerender(<ShipRadioStation data={{ ...postData, shipRadio: registered }} act={act} />);
  fireEvent.click(button());
  expect(events).toEqual([
    ['tune_ship_radio', { shipId: 'delta', id: 's', previous: 1459, channel: 1461 }],
  ]);
  view.rerender(<ShipRadioStation data={{ ...postData, shipRadio: { ...registered, channel: 1461 } }} act={act} />);
  expect(button().disabled).toBe(true);
  expect(panel.getByText(/146.1 MHz · Tuned/)).toBeTruthy();
  view.rerender(<ShipRadioStation data={{ ...postData, shipRadio: { ...registered, serverId: null } }} act={act} />);
  expect(button().disabled).toBe(true);
  view.unmount();
});

it('signals console keeps optical instruments only and hides radio tabs', () => {
  const events: unknown[] = [];
  const act = (a: string, p: object) => events.push([a, p]);
  const dish = { kind: 'tightbeam' as const, id: 'd', state: 'Ready', enabled: 1 };
  const view = render(<SignalHardware data={{ ...data, signalHardware: [dish] }} act={act} />);
  const panel = within(view.container);
  expect(panel.getByText('Optical signals')).toBeTruthy();
  expect(panel.queryByRole('button', { name: 'Radio' })).toBeNull();
  expect(panel.queryByRole('button', { name: 'Keys' })).toBeNull();
  // Optical drafts still work at the signals station.
  fireEvent.change(panel.getByLabelText('Tightbeam message'), { target: { value: 'Waiting' } });
  expect((panel.getByLabelText('Tightbeam message') as HTMLInputElement).value).toBe('Waiting');
  expect(panel.queryByRole('textbox', { name: 'Fleet frequency in MHz' })).toBeNull();
  view.unmount();
});

it('sends only validated fleet edits from the radio post', () => {
  const events: unknown[] = [];
  const act = (a: string, p: object) => events.push([a, p]);
  const view = render(<ShipRadioStation data={postData} act={act} />);
  const panel = within(view.container);
  const button = (name: string) => panel.getByRole('button', { name });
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
it('separates port credentials and confirms rotation against the displayed version', () => {
  const events: unknown[] = [];
  const act = (a: string, p: object) => events.push([a, p]);
  const port = {
    faction: 'Nanotrasen', version: 4, authorized: 0,
    ships: [
      { id: 'd', name: 'Delta', member: 0, offered: 0, revision: 0, serverId: 's' },
      { id: 'c', name: 'Captured', member: 1, offered: 0, revision: 1 },
    ],
  };
  const view = render(<FleetCodes data={port} act={act} />);
  const panel = within(view.container);
  const click = (name: string) => fireEvent.click(panel.getByRole('button', { name }));
  expect(panel.queryByRole('button')).toBeNull();
  expect(panel.queryByText(/Captured/)).toBeNull();
  const show = (version: number) => view.rerender(
    <FleetCodes data={{ ...port, authorized: 1, version }} act={act} />,
  );
  show(4);
  click('Rotate code');
  click('Cancel');
  click('Rotate code');
  show(5);
  expect(panel.queryByRole('button', { name: 'Confirm rotation' })).toBeNull();
  expect(events).toEqual([]);
  click('Offer registration');
  click('Revoke');
  click('Confirm revocation');
  click('Rotate code');
  click('Confirm rotation');
  expect(events).toEqual([
    ['enroll', { id: 'd', serverId: 's', revision: 0, version: 5 }],
    ['revoke', { id: 'c', revision: 1, version: 5, confirm: 1 }],
    ['rotate', { version: 5, confirm: 1 }],
  ]);
  view.unmount();
});

it('withdraws a standing offer instead of offering a second one', () => {
  const events: unknown[] = [];
  const act = (a: string, p: object) => events.push([a, p]);
  const port = {
    faction: 'Nanotrasen', version: 2, authorized: 1,
    ships: [
      { id: 'd', name: 'Delta', member: 0, offered: 1, revision: 3, serverId: 's' },
    ],
  };
  const view = render(<FleetCodes data={port} act={act} />);
  const panel = within(view.container);
  expect(panel.getByText('Delta · ID d · Offered')).toBeTruthy();
  fireEvent.click(panel.getByRole('button', { name: 'Withdraw offer' }));
  expect(events).toEqual([
    ['withdraw', { id: 'd', revision: 3, version: 2 }],
  ]);
  view.unmount();
});

it('binds writes to the inserted key and requires real command access even on a bypassed post', () => {
  const events: unknown[] = [];
  const act = (a: string, p: object) => events.push([a, p]);
  const keys = {
    serial: 'FK-27', label: 'Blank', faction: 'Syndicate', version: 1, revision: 1,
    authorized: 0, matches: 0, replaced: 0, outdated: 1, update: 2,
  };
  const view = render(<ShipRadioStation data={{ ...postData, tuningBypassed: 1, fleetKeys: keys }} act={act} />);
  const panel = within(view.container);
  const click = (name: string) => fireEvent.click(panel.getByRole('button', { name }));
  click('Keys');
  click('Sync v2');
  click('Program key');
  click('Erase');
  expect(events).toEqual([]);
  keys.authorized = 1;
  view.rerender(<ShipRadioStation data={{ ...postData, fleetKeys: keys }} act={act} />);
  click('Program key');
  click('Sync v2');
  view.rerender(<ShipRadioStation data={{ ...postData, fleetKeys: {
    ...keys, revision: 2, version: 2, update: null, outdated: 0,
  } }} act={act} />);
  click('Program key');
  click('Eject');
  expect(events).toEqual([
    ['sync_fleet', { shipId: 'delta', id: 's', revision: 1, version: 2 }],
    ['program_key', { shipId: 'delta', id: 's', revision: 2, serial: 'FK-27', label: 'Blank', version: 2 }],
    ['eject_key', { serial: 'FK-27' }],
  ]);
  view.unmount();
});

it('answers a pending fleet registration offer with the owner command check', () => {
  const events: unknown[] = [];
  const act = (a: string, p: object) => events.push([a, p]);
  const keys = {
    serial: null, label: null, faction: null, version: null, revision: 1,
    update: null, authorized: 0, matches: 0, replaced: 0, outdated: 0,
    offer: 'Syndicate', offerVersion: 1,
  };
  const view = render(<ShipRadioStation data={{ ...postData, fleetKeys: keys }} act={act} />);
  const panel = within(view.container);
  fireEvent.click(panel.getByRole('button', { name: 'Keys' }));
  expect(panel.getByText('Syndicate v1 · registration offered')).toBeTruthy();
  fireEvent.click(panel.getByRole('button', { name: 'Accept' }));
  fireEvent.click(panel.getByRole('button', { name: 'Decline' }));
  expect(events).toEqual([]);
  keys.authorized = 1;
  view.rerender(<ShipRadioStation data={{ ...postData, fleetKeys: keys }} act={act} />);
  fireEvent.click(panel.getByRole('button', { name: 'Accept' }));
  fireEvent.click(panel.getByRole('button', { name: 'Decline' }));
  expect(events).toEqual([
    ['accept_fleet', { shipId: 'delta', id: 's', revision: 1, faction: 'Syndicate', version: 1 }],
    ['decline_fleet', { shipId: 'delta', id: 's', revision: 1, faction: 'Syndicate', version: 1 }],
  ]);
  view.unmount();
});
// [/HORIZON-EDIT]
