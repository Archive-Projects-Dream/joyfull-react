import { afterEach, expect, it } from 'bun:test';
import { act, cleanup, fireEvent, render, screen } from '@testing-library/react';
import { gameDataAtom, sharedAtom, store } from '../../events/store';
import { CivCargoHoldTerminal } from '../../interfaces/CivCargoHoldTerminal';
import { OutpostTrade } from './OutpostTrade';

const originalData = store.get(gameDataAtom);
const originalShared = store.get(sharedAtom);
const originalFetch = globalThis.fetch;
// The test preload installs the BYOND mock on globalThis.
const byond = (
  globalThis as unknown as {
    Byond: { sendMessage: (message?: unknown) => void };
  }
).Byond;
const originalSendMessage = byond.sendMessage;
let version = 0;

afterEach(() => {
  cleanup();
  store.set(gameDataAtom, originalData);
  store.set(sharedAtom, originalShared);
  globalThis.fetch = originalFetch;
  byond.sendMessage = originalSendMessage;
});

async function shop() {
  const packs = [
    { id: 'toolbox', name: 'Toolbox', desc: 'Tools', subcategory: '' },
    { id: 'cell', name: 'Power cell', desc: 'Battery', subcategory: 'Power' },
    { id: 'kit', name: 'First aid kit', desc: 'Medicine', subcategory: 'Power' },
  ].map((pack) => ({
    ...pack,
    access: 0,
    goody: 0,
    small_item: 0,
    contains: [],
    first_item_icon: null,
    first_item_icon_state: null,
  }));
  const build = ++version;
  globalThis.fetch = (async () =>
    new Response(JSON.stringify({ version: build, packs }))) as unknown as typeof fetch;
  // Shared tab state goes through BYOND messages; apply it to the store as the server would.
  byond.sendMessage = (message) => {
    const { type, key, value } = (message ?? {}) as {
      type?: string;
      key?: string;
      value?: string;
    };
    if (type === 'setSharedState' && key) {
      store.set(sharedAtom, (previous) => ({
        ...previous,
        [key]: JSON.parse(value || '""'),
      }));
    }
  };
  const data = {
    account: 'Prospector',
    account_id: 1,
    balance: 500,
    catalogue: {
      url: '/catalogue.json',
      version: build,
      show_contraband: 0,
      groups: { Engineering: [0, 100, 1, 150], Medical: [2, 80] },
    },
    offers: {
      toolbox: { price: 100, stock: 5 },
      cell: { price: 150, stock: 5 },
      kit: { price: 80, stock: 5 },
    },
    packaging_fee: 40,
    can_order: 1,
    version: 1,
    max_packs: 10,
    max_order: 10,
    self_paid: 1,
    displayed_currency_name: ' cr',
    goody_order_cost_modifier: 1,
    private_order_cost_modifier: 1,
  };
  store.set(sharedAtom, {});
  store.set(gameDataAtom, data);
  let view!: ReturnType<typeof render>;
  await act(async () => {
    view = render(<OutpostTrade />);
  });
  return { data, view };
}

async function openGroup(view: ReturnType<typeof render>, name: string) {
  fireEvent.click(screen.getByText(name));
  // Shared state is read from the store on render, so redraw as a TGUI update would.
  await act(async () => {
    view.rerender(<OutpostTrade />);
  });
}

it('uses cargo groups and optional subdivisions without a General section', async () => {
  const { view } = await shop();
  expect(await screen.findByText('Toolbox')).toBeDefined();
  expect(screen.getByText('Power cell')).toBeDefined();
  expect(screen.getAllByText('Power')).toHaveLength(3);
  expect(screen.queryByText('General')).toBeNull();
  expect(screen.queryByText('First aid kit')).toBeNull();
  await openGroup(view, 'Medical');
  expect(screen.getByText('First aid kit')).toBeDefined();
  expect(screen.queryByText('Power cell')).toBeNull();
});

it('narrows a group to its subcategory and back', async () => {
  const { view } = await shop();
  fireEvent.click(screen.getAllByText('Power')[0]);
  await act(async () => {
    view.rerender(<OutpostTrade />);
  });
  expect(screen.getByText('Power cell')).toBeDefined();
  expect(screen.queryByText('Toolbox')).toBeNull();
  expect(screen.queryByText('First aid kit')).toBeNull();
  await openGroup(view, 'Engineering');
  expect(screen.getByText('Toolbox')).toBeDefined();
  expect(screen.getByText('Power cell')).toBeDefined();
});

it('keeps checkout validation when using shared cargo cards', async () => {
  const { data, view } = await shop();
  fireEvent.click((await screen.findAllByText('Toolbox'))[0]);
  fireEvent.click(screen.getAllByText('Toolbox')[0]);
  fireEvent.click(screen.getByText('Review purchase'));
  expect(screen.getByText('Confirm 240 cr')).toBeDefined();
  store.set(gameDataAtom, {
    ...data,
    offers: { ...data.offers, toolbox: { price: 100, stock: 1 } },
  });
  await act(async () => {
    view.rerender(<OutpostTrade />);
  });
  expect(
    screen
      .getByText('Confirm 240 cr')
      .closest('.Button')
      ?.classList.contains('Button--disabled'),
  ).toBe(true);
});

it('uses civilian cargo controls for sales without exposing bounty actions', () => {
  store.set(gameDataAtom, {
    resource_sales: 1,
    pad: 1,
    id_inserted: 1,
    account: 'Prospector',
    account_id: 1,
    balance: 500,
    version: 4,
    has_quote: 1,
    rows: [{ name: 'iron sheet', quantity: 75, price: 400 }],
    total: 400,
    rejected: 2,
    last_sale: 60,
  });
  render(<CivCargoHoldTerminal />);
  expect(screen.getByText(/iron sheet ×75/)).toBeDefined();
  expect(screen.queryByText('Eject ID')).toBeNull();
  expect(screen.getByText(/2 unsupported or locked/)).toBeDefined();
  expect(screen.getByText(/Last sale: \+60 cr/)).toBeDefined();
  expect(screen.queryByText('Personal Bounties')).toBeNull();
});
