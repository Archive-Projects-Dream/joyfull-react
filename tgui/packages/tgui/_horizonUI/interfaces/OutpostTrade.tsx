import { Suspense, useEffect, useState } from 'react';
import { Box, Button, LabeledList, Section, Stack } from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';
import { useBackend } from '../../backend';
import { CheckoutItems } from '../../interfaces/Cargo/CargoCart';
import { CargoCatalogView } from '../../interfaces/Cargo/CargoCatalog';
import { useCatalogue, useShownCatalogue } from '../../interfaces/Cargo/helpers';
import type { Catalogue, Supply, SupplyCategory } from '../../interfaces/Cargo/types';
import { LoadingScreen } from '../../interfaces/common/LoadingScreen';
import { Window } from '../../layouts';

type Data = {
  account: string | null;
  account_id: number | null;
  balance: number | null;
  version: number;
  catalogue: Catalogue;
  materials?: { id: string; name: string; description: string; group: string; subcategory?: string }[];
  offers: Record<string, { price: number; stock: number }>;
  packaging_fee: number;
  max_packs: number;
  pad?: BooleanLike;
  cycling?: BooleanLike;
  raised?: BooleanLike;
  status_report?: string;
  has_quote?: BooleanLike;
  rows?: { name: string; quantity: number; price: number }[];
  sale_total?: number;
  rejected?: number;
  last_order?: number | null;
  last_sale?: number | null;
};
const credits = (value: number) => `${value.toLocaleString('en-US')} cr`;

export function OutpostTrade() {
  const { data } = useBackend<Data>();
  return (
    <Window width={1000} height={600} title="Outpost Trade">
      <Window.Content>
        <Stack fill vertical>
          <Stack.Item>
            <Section title={data.account ?? 'Present an ID with a linked bank account.'}>
              {data.balance != null && credits(data.balance)}
            </Section>
          </Stack.Item>
          <Stack.Item grow>
            {data.catalogue ? <LoadedShop /> : <LoadingScreen />}
          </Stack.Item>
        </Stack>
      </Window.Content>
    </Window>
  );
}

function LoadedShop() {
  const { data } = useBackend<Data>();
  const catalogue = useShownCatalogue(data.catalogue);
  return <Suspense fallback={<LoadingScreen />}><Shop catalogue={catalogue} /></Suspense>;
}

function Shop({ catalogue }: { catalogue: Catalogue }) {
  const { act, data } = useBackend<Data>();
  const groups = useCatalogue(catalogue);
  const { offers = {}, account_id, balance, version, last_order, last_sale, max_packs = 10 } = data;
  const [cart, setCart] = useState<Record<string, number>>({});
  const [confirm, setConfirm] = useState(false);
  useEffect(() => { setCart({}); setConfirm(false); }, [account_id, last_order, last_sale]);
  const supplies: SupplyCategory[] = groups.map((group) => ({
    ...group,
    packs: group.packs.map((pack) => ({ ...pack, cost: offers[pack.id]?.price ?? pack.cost })),
  }));
  // Market stacks retain their live stock/price contract, but use the same cargo cards.
  for (const material of data.materials ?? []) {
    let group = supplies.find((entry) => entry.name === material.group);
    if (!group) { group = { name: material.group, packs: [] }; supplies.push(group); }
    group.packs.push({
      id: material.id, name: material.name, desc: material.description,
      subcategory: material.subcategory, cost: offers[material.id]?.price ?? 0,
      access: false, goody: false, small_item: false,
      first_item_icon: null, first_item_icon_state: null, contains: [],
    });
  }
  const products = supplies.flatMap((group) => group.packs);
  const selected = products.filter((pack) => cart[pack.id]);
  const count = Object.values(cart).reduce((sum, quantity) => sum + quantity, 0);
  const total = selected.reduce((sum, pack) => sum + (offers[pack.id]?.price ?? 0) * cart[pack.id], count ? data.packaging_fee : 0);
  const unavailable = Object.entries(cart).some(([id, quantity]) => !products.some((pack) => pack.id === id) || (offers[id]?.stock ?? 0) < quantity);
  // A docked platform takes the accepted batch down first; the ordered crate always comes up.
  const checkout =
    !!data.pad && !data.cycling && !unavailable &&
    (count > 0 || !!data.has_quote) &&
    (count === 0 || (balance != null && balance >= total));
  const changeQuantity = (id: string, delta: number) => {
    setConfirm(false);
    setCart((previous) => {
      const next = { ...previous };
      const quantity = (next[id] ?? 0) + delta;
      if (delta > 0 && (Object.values(previous).reduce((sum, value) => sum + value, 0) + delta > max_packs || quantity > (offers[id]?.stock ?? 0))) return previous;
      if (quantity > 0) next[id] = quantity;
      else delete next[id];
      return next;
    });
  };
  return (
    <Stack fill>
      <Stack.Item grow basis={0}>
        <CargoCatalogView
          supplies={supplies}
          hidePrivate
          pricesFinal
          cart={selected.map((pack) => ({ object: pack.name, amount: cart[pack.id] }))}
          onAdd={(pack: Supply) => changeQuantity(pack.id, 1)}
        />
      </Stack.Item>
      <Stack.Item basis="480px">
        <Stack fill vertical>
          <Stack.Item grow>
            <Section fill scrollable title={`Cart (${count}/${max_packs})`}>
              <CheckoutItems
                maxOrder={max_packs}
                cart={selected.map((pack, index) => ({ id: String(index + 1), orderer: data.account ?? '', object: pack.name, amount: cart[pack.id], cost: (offers[pack.id]?.price ?? 0) * cart[pack.id], cost_type: 'cr', paid: true, dep_order: false, can_be_cancelled: true }))}
                onChange={(name, amount) => {
                  const pack = selected.find((entry) => entry.name === name);
                  if (pack && Number.isInteger(amount) && amount >= 0 && amount <= max_packs) changeQuantity(pack.id, amount - cart[pack.id]);
                }}
              />
            </Section>
          </Stack.Item>
          <Stack.Item>
            <Section
              title="Cargo sales"
              buttons={
                <>
                  <Button
                    icon={data.raised ? 'arrow-down' : 'arrow-up'}
                    disabled={!data.pad || !!data.cycling}
                    onClick={() => { setConfirm(false); act('platform'); }}
                  >
                    {data.raised ? 'Lower platform' : 'Raise platform'}
                  </Button>
                  <Button
                    icon="scan"
                    disabled={!data.pad || !!data.cycling || !data.raised}
                    onClick={() => { setConfirm(false); act('recalc', { account_id: data.account_id }); }}
                  >
                    Scan pad
                  </Button>
                </>
              }
            >
              {!data.has_quote && (
                <Box>
                  {data.raised
                    ? 'Stack cargo on the platform, then scan to appraise the batch.'
                    : 'Raise the platform to load cargo for sale.'}
                </Box>
              )}
              {!!data.cycling && <Box color="average">The freight elevator is in transit.</Box>}
              {!!data.rows?.length && (
                <LabeledList>
                  {data.rows.map((row, index) => (
                    <LabeledList.Item key={index} label={`${row.name} ×${row.quantity}`}>
                      {row.price} cr
                    </LabeledList.Item>
                  ))}
                </LabeledList>
              )}
              {!!data.has_quote && <Box bold mt={1}>Sale total: {credits(data.sale_total ?? 0)}</Box>}
              {!!data.rejected && (
                <Box>{data.rejected} unsupported or locked object(s) will return on the platform.</Box>
              )}
            </Section>
          </Stack.Item>
          <Stack.Item>
            <Section>
              {data.status_report && <Box color="average">{data.status_report}</Box>}
              {last_order != null && <Box color="good">Order #{last_order} paid.</Box>}
              {last_sale != null && last_sale > 0 && <Box color="good">Last sale: +{last_sale} cr</Box>}
              <Box>Delivery crate: {credits(count ? data.packaging_fee : 0)}</Box>
              <Box bold>Total: {credits(total)}</Box>
              {confirm ? (
                <>
                  <Button onClick={() => setConfirm(false)}>Cancel</Button>
                  <Button
                    disabled={!checkout}
                    onClick={() => {
                      setConfirm(false);
                      act('dispatch', { cart, total, account_id, version });
                    }}
                  >
                    Dispatch {credits(total)}
                  </Button>
                </>
              ) : (
                <Button fluid disabled={!checkout} onClick={() => setConfirm(true)}>
                  Dispatch elevator
                </Button>
              )}
            </Section>
          </Stack.Item>
        </Stack>
      </Stack.Item>
    </Stack>
  );
}
