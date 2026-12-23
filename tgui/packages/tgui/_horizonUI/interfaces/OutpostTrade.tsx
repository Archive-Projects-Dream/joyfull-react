import { Suspense, useEffect, useState } from 'react';
import {
  AnimatedNumber,
  Box,
  Button,
  Icon,
  LabeledList,
  Section,
  Stack,
} from 'tgui-core/components';
import { formatMoney } from 'tgui-core/format';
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
  status_report?: string;
  has_quote?: BooleanLike;
  rows?: { name: string; quantity: number; price: number }[];
  sale_total?: number;
  rejected?: number;
  last_order?: number | null;
  last_sale?: number | null;
  displayed_currency_name?: string;
  displayed_currency_full_name?: string;
};

export function OutpostTrade() {
  const { data } = useBackend<Data>();
  return (
    <Window width={1000} height={600} title="Outpost Trade">
      <Window.Content>
        <Stack fill vertical>
          <Stack.Item>
            <TradeStatus />
          </Stack.Item>
          <Stack.Item grow>
            {data.catalogue ? <LoadedShop /> : <LoadingScreen />}
          </Stack.Item>
        </Stack>
      </Window.Content>
    </Window>
  );
}

/** Mirrors CargoStatus: an account header with an animated balance readout. */
function TradeStatus(props) {
  const { data } = useBackend<Data>();
  const { account, balance } = data;
  const currency = data.displayed_currency_name ?? ' cr';

  return (
    <Section
      title={account ?? 'Present an ID with a linked bank account.'}
      buttons={
        balance != null && (
          <Box inline bold verticalAlign="middle">
            <AnimatedNumber
              value={balance}
              format={(value) => formatMoney(value)}
            />
            {currency}
          </Box>
        )
      }
    >
      <LabeledList>
        <LabeledList.Item label="Terminal">
          {data.cycling ? (
            <Box color="average">Freight elevator in transit</Box>
          ) : (
            'Ready for dispatch'
          )}
        </LabeledList.Item>
        {!!data.status_report && (
          <LabeledList.Item label="Last Report">
            {data.status_report}
          </LabeledList.Item>
        )}
        {data.last_order != null && (
          <LabeledList.Item label="Last Order">
            <Box color="good">Order #{data.last_order} paid</Box>
          </LabeledList.Item>
        )}
        {data.last_sale != null && data.last_sale > 0 && (
          <LabeledList.Item label="Last Sale">
            <Box color="good">+{formatMoney(data.last_sale)}{currency}</Box>
          </LabeledList.Item>
        )}
      </LabeledList>
    </Section>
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
  const {
    offers = {}, account_id, balance, version, last_order, last_sale, max_packs = 10,
    packaging_fee = 0, displayed_currency_name: currency = ' cr',
  } = data;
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
  const total = selected.reduce((sum, pack) => sum + (offers[pack.id]?.price ?? 0) * cart[pack.id], count ? packaging_fee : 0);
  const unavailable = Object.entries(cart).some(([id, quantity]) => !products.some((pack) => pack.id === id) || (offers[id]?.stock ?? 0) < quantity);
  // One dispatch rides the whole elevator cycle: the ordered crate up, the accepted batch down.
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
                cart={selected.map((pack, index) => ({
                  id: String(index + 1),
                  orderer: data.account ?? '',
                  object: pack.name,
                  amount: cart[pack.id],
                  cost: (offers[pack.id]?.price ?? 0) * cart[pack.id],
                  cost_type: currency,
                  paid: false,
                  dep_order: false,
                  can_be_cancelled: true,
                }))}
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
                <Button
                  icon="scan"
                  disabled={!data.pad || !!data.cycling}
                  onClick={() => { setConfirm(false); act('recalc', { account_id: data.account_id }); }}
                >
                  Scan pad
                </Button>
              }
            >
              {!data.has_quote && (
                <Box>Stack cargo on the marked pad tiles, then scan to appraise the batch.</Box>
              )}
              {!!data.cycling && <Box color="average">The freight elevator is in transit.</Box>}
              {!!data.rows?.length && (
                <LabeledList>
                  {data.rows.map((row, index) => (
                    <LabeledList.Item key={index} label={`${row.name} ×${row.quantity}`}>
                      {formatMoney(row.price)}{currency}
                    </LabeledList.Item>
                  ))}
                </LabeledList>
              )}
              {!!data.has_quote && <Box bold mt={1}>Sale total: {formatMoney(data.sale_total ?? 0)}{currency}</Box>}
              {!!data.rejected && (
                <Box>{data.rejected} unsupported or locked object(s) will return on the platform.</Box>
              )}
            </Section>
          </Stack.Item>
          <Stack.Item>
            <Section>
              <Stack align="center">
                <Stack.Item grow>
                  <Box>Delivery crate: {formatMoney(count ? packaging_fee : 0)}{currency}</Box>
                  <Box bold>Total: {formatMoney(total)}{currency}</Box>
                </Stack.Item>
                {!checkout && (
                  <Stack.Item>
                    <Icon
                      mr={0.5}
                      size={1.5}
                      color="blue"
                      name="toolbox"
                      spin
                    />
                  </Stack.Item>
                )}
                {confirm ? (
                  <>
                    <Button onClick={() => setConfirm(false)}>Cancel</Button>
                    <Button
                      color="green"
                      disabled={!checkout}
                      onClick={() => {
                        setConfirm(false);
                        act('dispatch', { cart, total, account_id, version });
                      }}
                    >
                      Dispatch {formatMoney(total)}{currency}
                    </Button>
                  </>
                ) : (
                  <Button
                    color="green"
                    disabled={!checkout}
                    onClick={() => setConfirm(true)}
                  >
                    Dispatch elevator
                  </Button>
                )}
              </Stack>
            </Section>
          </Stack.Item>
        </Stack>
      </Stack.Item>
    </Stack>
  );
}
