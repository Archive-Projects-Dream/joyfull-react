import { afterEach, expect, it } from 'bun:test';
import { fireEvent, render, screen } from '@testing-library/react';
import { gameDataAtom, store } from '../../../events/store';
import { DockTerminal } from '../DockTerminal';
import { Shipyard } from '../Shipyard';

const originalData = store.get(gameDataAtom);
afterEach(() => {
  store.set(gameDataAtom, originalData);
});

it('offers the outpost directly and clears the role when changing ships', () => {
  const role = { name: 'Deckhand', job: 'Assistant', slots: 1 };
  store.set(gameDataAtom, {
    outpost_open: true,
    ships: [
      { id: 'a', name: 'Alpha', roles: [role] },
      { id: 'b', name: 'Beta', roles: [role] },
    ],
  });
  // [HORIZON-EDIT] spaceport-ui
  const view = render(<DockTerminal />);
  // [/HORIZON-EDIT]
  expect(screen.getByText('Join outpost').hasAttribute('disabled')).toBe(false);
  expect(screen.queryByText('Deckhand')).toBeNull();
  fireEvent.click(screen.getByText('Alpha'));
  fireEvent.click(screen.getByText('Deckhand'));
  expect(screen.getByText('Board as Deckhand')).toBeDefined();
  fireEvent.click(screen.getByText('Beta'));
  expect(screen.getByText('Board vessel').hasAttribute('disabled')).toBe(true);
  // [HORIZON-EDIT] spaceport-ui
  fireEvent.click(screen.getByRole('button', { name: /Outpost Assistant/ }));
  expect(
    screen.getByRole('button', { name: 'Join outpost' }).hasAttribute('disabled'),
  ).toBe(false);
  store.set(gameDataAtom, {
    ...store.get(gameDataAtom),
    disable_jobs_for_non_observers: 1,
  });
  view.rerender(<DockTerminal />);
  expect(
    screen.getByRole('button', { name: 'Join outpost' }).hasAttribute('disabled'),
  ).toBe(true);
  // [/HORIZON-EDIT]
});

it('uses the selected room for the deck and blocks payment if the dock fills up', () => {
  const berth = {
    id: 'large',
    name: 'Hangar 2',
    width: 40,
    height: 20,
    available: true,
  };
  const order = {
    docks: [{ ...berth, id: 'small', name: 'Hangar 1', width: 20 }, berth],
    balance: 250,
    models: [
      {
        id: 'ship_delta',
        name: 'Delta',
        width: 28,
        height: 17,
        cost: 250,
        deck: ['...'],
        preview: 'ship-preview-delta.png',
        sections: [
          {
            id: 'delta_cafe',
            name: 'Port wing',
            x: 0,
            y: 0,
            options: [
              {
                id: 'diner',
                name: 'Diner',
                jobs: [],
                deck: ['T'],
                preview: 'ship-preview-diner.png',
              },
              {
                id: 'greenhouse',
                name: 'Greenhouse',
                jobs: ['Botanist +1'],
                deck: ['G'],
                preview: 'ship-preview-greenhouse.png',
              },
            ],
          },
        ],
      },
    ],
  };
  store.set(gameDataAtom, order);
  const view = render(<Shipyard />);
  expect(
    view.container.querySelector('img[src="ship-preview-delta.png"]'),
  ).not.toBeNull();
  expect(
    screen.getByTitle('Port wing · Diner').querySelector('img')?.getAttribute('src'),
  ).toBe('ship-preview-diner.png');
  fireEvent.click(screen.getByTitle('Port wing · Diner'));
  fireEvent.click(screen.getByText('Greenhouse'));
  expect(screen.getByTitle('Port wing · Greenhouse')).toBeDefined();
  expect(
    screen.getByTitle('Port wing · Greenhouse').querySelector('img')?.getAttribute('src'),
  ).toBe('ship-preview-greenhouse.png');
  store.set(gameDataAtom, {
    ...order,
    models: [{ ...order.models[0], preview: null }],
  });
  view.rerender(<Shipyard />);
  expect(view.container.querySelector('img')).toBeNull();
  expect(screen.getByTitle('Port wing · Greenhouse').querySelector('svg')).not.toBeNull();
  store.set(gameDataAtom, order);
  view.rerender(<Shipyard />);
  // [HORIZON-EDIT] spaceport-ui
  const delivery = screen.getByRole('combobox', { name: 'Delivery hangar' });
  const purchase = screen.getByRole('button', { name: 'Purchase ship' });
  expect(
    screen.getByRole('option', { name: /Hangar 1/ }).hasAttribute('disabled'),
  ).toBe(true);
  fireEvent.change(delivery, { target: { value: 'large' } });
  expect(purchase.hasAttribute('disabled')).toBe(false);
  store.set(gameDataAtom, {
    ...order,
    docks: [{ ...berth, available: false }],
  });
  view.rerender(<Shipyard />);
  expect(screen.getByText('Select another hangar')).toBeDefined();
  expect(purchase.hasAttribute('disabled')).toBe(true);
  store.set(gameDataAtom, { ...order, docks: [] });
  view.rerender(<Shipyard />);
  expect(
    screen.getByRole('option', { name: 'Hangar unavailable' }),
  ).toBeDefined();
  expect(purchase.hasAttribute('disabled')).toBe(true);
  fireEvent.change(delivery, { target: { value: '' } });
  expect(purchase.hasAttribute('disabled')).toBe(false);
  store.set(gameDataAtom, { ...order, balance: null });
  view.rerender(<Shipyard />);
  expect(screen.getByText('Linked ID required')).toBeDefined();
  expect(purchase.hasAttribute('disabled')).toBe(true);
  store.set(gameDataAtom, { ...order, balance: 0 });
  view.rerender(<Shipyard />);
  expect(screen.getByText('Insufficient funds')).toBeDefined();
  expect(purchase.hasAttribute('disabled')).toBe(true);
  store.set(gameDataAtom, { ...order, busy: 1 });
  view.rerender(<Shipyard />);
  expect(screen.getByText('Port busy')).toBeDefined();
  expect(purchase.hasAttribute('disabled')).toBe(true);

  // [HORIZON-EDIT] spaceport-owned
  store.set(gameDataAtom, {
    ...order,
    yours: [
      { name: 'Hangar 2', ship: 'Delta-class Frigate #1', lift: '1' },
      { name: 'Hangar 3', ship: 'Box #2', lift: null },
    ],
  });
  view.rerender(<Shipyard />);
  expect(screen.getByText('Your vessels')).toBeDefined();
  expect(screen.getByText('Delta-class Frigate #1')).toBeDefined();
  expect(screen.getByText('Hangar 2 · Lift 1')).toBeDefined();
  expect(screen.getByText('Hangar 3')).toBeDefined();
  expect(screen.queryByText(/Hangar 3 · Lift/)).toBeNull();
  store.set(gameDataAtom, order);
  view.rerender(<Shipyard />);
  expect(screen.queryByText('Your vessels')).toBeNull();
  // [/HORIZON-EDIT]

  const box = {
    id: 'mining_box',
    name: 'Box',
    width: 5,
    height: 7,
    cost: 100,
    deck: ['.'],
    sections: [],
    preview: 'ship-preview-box.png',
  };
  store.set(gameDataAtom, { ...order, models: [...order.models, box] });
  view.rerender(<Shipyard />);
  fireEvent.change(delivery, { target: { value: 'large' } });
  fireEvent.click(screen.getByRole('button', { name: /Box/ }));
  expect(screen.getByText('Fixed layout')).toBeDefined();
  expect(
    (
      screen.getByRole('combobox', {
        name: 'Delivery hangar',
      }) as HTMLSelectElement
    ).value,
  ).toBe('');
  fireEvent.click(screen.getByRole('button', { name: /Delta/ }));
  expect(screen.getByTitle('Port wing · Diner')).toBeDefined();
  // [/HORIZON-EDIT]
});
