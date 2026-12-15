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
  render(<DockTerminal />);
  expect(screen.getByText('Join outpost').hasAttribute('disabled')).toBe(false);
  expect(screen.queryByText('Deckhand')).toBeNull();
  fireEvent.click(screen.getByText('Alpha'));
  fireEvent.click(screen.getByText('Deckhand'));
  expect(screen.getByText('Board as Deckhand')).toBeDefined();
  fireEvent.click(screen.getByText('Beta'));
  expect(screen.getByText('Board vessel').hasAttribute('disabled')).toBe(true);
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
        sections: [
          {
            id: 'delta_cafe',
            name: 'Port wing',
            x: 0,
            y: 0,
            options: [
              { id: 'diner', name: 'Diner', jobs: [], deck: ['T'] },
              {
                id: 'greenhouse',
                name: 'Greenhouse',
                jobs: ['Botanist +1'],
                deck: ['G'],
              },
            ],
          },
        ],
      },
    ],
  };
  store.set(gameDataAtom, order);
  const view = render(<Shipyard />);
  fireEvent.click(screen.getByTitle('Port wing · Diner'));
  fireEvent.click(screen.getByText('Greenhouse'));
  expect(screen.getByTitle('Port wing · Greenhouse')).toBeDefined();
  fireEvent.click(screen.getByText('Select dock'));
  expect(screen.getByText('Hangar 1').closest('button')?.disabled).toBe(true);
  fireEvent.click(screen.getByText('Hangar 2'));
  fireEvent.click(screen.getByText('Review bill'));
  expect(screen.getByText('Purchase · 250 cr').hasAttribute('disabled')).toBe(
    false,
  );
  store.set(gameDataAtom, {
    ...order,
    docks: [{ ...berth, available: false }],
  });
  view.rerender(<Shipyard />);
  expect(
    screen.getByText('Select another hangar').hasAttribute('disabled'),
  ).toBe(true);
});
