import { expect, it } from 'bun:test';
import { fireEvent, render, within } from '@testing-library/react';
import { ArchivePanel, type ArchiveData } from '../ShipArchive';

const locked = {
  sequence: 12, kind: 'fleet' as const, direction: 'RX', frequency: 1461,
  version: 1, locked: 1, time: '2026-12-21 15:50:00',
};
const mock: ArchiveData = {
  authorized: 1, hasRecorder: 1, recording: 1, localMedia: 'BB-1234',
  recoveredMedia: 'BB-5678', recovered: 0, filter: 'all', source: 'BB-1234',
  fault: 0, capacity: 4096, used: 41, keyLabel: 'Nanotrasen v1', keySerial: 'FK-27',
  history: { rows: [locked], page: 0, pageSize: 40, total: 41 },
};

it('shows only server-approved records and sends bounded archive controls', () => {
  const actions: unknown[] = [];
  const act = (a: string, p: object) => actions.push([a, p]);
  const view = render(<ArchivePanel data={mock} act={act} />);
  const panel = within(view.container);
  expect(panel.getByText('Encrypted packet · sender unknown')).toBeTruthy();
  fireEvent.click(panel.getByRole('button', { name: 'Recovered' }));
  fireEvent.change(panel.getByLabelText('Archive record type'), { target: { value: 'fleet' } });
  fireEvent.click(panel.getByRole('button', { name: 'Older' }));
  fireEvent.click(panel.getByRole('button', { name: 'Eject key' }));
  fireEvent.click(panel.getByRole('button', { name: 'Eject cartridge' }));
  expect(actions).toEqual([
    ['archive_source', { recovered: 1 }], ['archive_filter', { filter: 'fleet' }],
    ['archive_page', { page: 1 }], ['archive_eject_key', { serial: 'FK-27' }],
    ['archive_eject_media', { serial: 'BB-5678' }],
  ]);
  view.rerender(<ArchivePanel data={{ ...mock, history: {
    ...mock.history!, rows: [{ ...locked, locked: 0, text: 'Convoy at dock', source: 'Pilot' }],
  } }} act={act} />);
  expect(panel.getByText(/Convoy at dock/)).toBeTruthy();
  view.rerender(<ArchivePanel data={{ ...mock, authorized: 0 }} act={act} />);
  expect(panel.getByText('Command ID required')).toBeTruthy();
  expect(panel.queryByText('Encrypted packet · sender unknown')).toBeNull();
  expect((panel.getByRole('button', { name: 'Eject key' }) as HTMLButtonElement).disabled).toBe(true);
  view.unmount();
});

it('shows unavailable recording separately from a recovered cartridge', () => {
  const view = render(<ArchivePanel data={{ ...mock, recording: 0, localMedia: null,
    recovered: 1, source: 'BB-5678' }} act={() => {}} />);
  const panel = within(view.container);
  expect(panel.getByText('External transmission blocked')).toBeTruthy();
  expect(panel.getByText('Encrypted packet · sender unknown')).toBeTruthy();
  expect((panel.getByRole('button', { name: 'Recovered' }) as HTMLButtonElement).getAttribute('aria-pressed')).toBe('true');
  view.unmount();
});
