// [HORIZON-EDIT] outpost-trade
import { afterEach, expect, it } from 'bun:test';
import { cleanup, fireEvent, render, screen } from '@testing-library/react';
import { gameDataAtom, store } from '../../events/store';
import { OutpostTrade } from './OutpostTrade';

const originalData = store.get(gameDataAtom);

afterEach(() => {
  cleanup();
  store.set(gameDataAtom, originalData);
});

it('reviews the basket and blocks checkout when availability changes', () => {
  const data = {
    mode: 'buy',
    account: 'Prospector',
    account_id: 1,
    balance: 500,
    catalogue: [
      {
        id: 'toolbox',
        name: 'Toolbox',
        group: 'Tools',
        description: 'Mechanical tools.',
      },
    ],
    offers: { toolbox: { price: 100, stock: 5 } },
    packaging_fee: 40,
    can_order: 1,
    version: 1,
    max_packs: 10,
  };
  store.set(gameDataAtom, data);
  const view = render(<OutpostTrade />);
  const review = screen.getByText('Review purchase');
  expect(
    review.closest('.Button')?.classList.contains('Button--disabled'),
  ).toBe(true);
  fireEvent.click(screen.getByText('Add'));
  fireEvent.click(screen.getByText('Add'));
  expect(
    review.closest('.Button')?.classList.contains('Button--disabled'),
  ).toBe(false);
  fireEvent.click(review);
  const confirmation = screen.getByText('Confirm 240 cr');
  expect(
    confirmation.closest('.Button')?.classList.contains('Button--disabled'),
  ).toBe(false);
  store.set(gameDataAtom, {
    ...data,
    offers: { toolbox: { price: 100, stock: 1 } },
  });
  view.rerender(<OutpostTrade />);
  expect(
    screen
      .getByText('Confirm 240 cr')
      .closest('.Button')
      ?.classList.contains('Button--disabled'),
  ).toBe(true);
});

it('displays the bulk cargo appraisal and disables unappraised sales', () => {
  const data = {
    mode: 'sell',
    account: 'Prospector',
    account_id: 1,
    balance: 500,
    pad_ready: 1,
    version: 4,
  };
  store.set(gameDataAtom, data);
  const view = render(<OutpostTrade />);
  expect(
    screen
      .getByText('Confirm sale')
      .closest('.Button')
      ?.classList.contains('Button--disabled'),
  ).toBe(true);
  store.set(gameDataAtom, {
    ...data,
    has_quote: 1,
    rows: [{ name: 'iron sheet', quantity: 75, price: 400 }],
    total: 400,
    rejected: 2,
  });
  view.rerender(<OutpostTrade />);
  expect(screen.getByText('iron sheet')).toBeDefined();
  expect(screen.getByText('75')).toBeDefined();
  expect(screen.getByText(/2 unsupported or locked/)).toBeDefined();
  expect(
    screen
      .getByText('Confirm sale')
      .closest('.Button')
      ?.classList.contains('Button--disabled'),
  ).toBe(false);
});
// [/HORIZON-EDIT]
