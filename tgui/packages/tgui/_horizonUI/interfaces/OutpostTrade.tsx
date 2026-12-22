import { useEffect, useState } from 'react';
import {
  Box,
  Button,
  Input,
  Section,
  Stack,
  Table,
} from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';
import { useBackend } from '../../backend';
import { Window } from '../../layouts';

type Product = {
  id: string;
  name: string;
  description: string;
  group: string;
};

type Offer = { price: number; stock: number };

type Data = {
  mode: 'buy' | 'sell';
  account: string | null;
  account_id: number | null;
  balance: number | null;
  version: number;
  catalogue?: Product[];
  offers?: Record<string, Offer>;
  packaging_fee?: number;
  max_packs?: number;
  outlet_status?: string;
  can_order?: BooleanLike;
  last_order?: number | null;
  pad_ready?: BooleanLike;
  has_quote?: BooleanLike;
  rows?: { name: string; quantity: number; price: number }[];
  total?: number;
  rejected?: number;
  last_sale?: number | null;
};

const credits = (value: number) => `${value.toLocaleString('en-US')} cr`;

export function OutpostTrade() {
  const { data } = useBackend<Data>();
  const buying = data.mode === 'buy';

  return (
    <Window
      width={buying ? 850 : 560}
      height={560}
      title={buying ? 'Outpost Supply' : 'Outpost Cargo Sales'}
    >
      <Window.Content>
        <Stack fill vertical>
          <Stack.Item>
            <Section>
              <Stack align="center">
                <Stack.Item grow>
                  {data.account ?? 'Present an ID with a linked bank account.'}
                </Stack.Item>
                {data.balance != null && (
                  <Stack.Item bold color="good">
                    {credits(data.balance)}
                  </Stack.Item>
                )}
              </Stack>
            </Section>
          </Stack.Item>
          <Stack.Item grow>{buying ? <Shop /> : <CargoSales />}</Stack.Item>
        </Stack>
      </Window.Content>
    </Window>
  );
}

function Shop() {
  const { act, data } = useBackend<Data>();
  const {
    catalogue = [],
    offers = {},
    max_packs = 10,
    balance,
    account_id,
    version,
    last_order,
  } = data;
  const [cart, setCart] = useState<Record<string, number>>({});
  const [search, setSearch] = useState('');
  const [category, setCategory] = useState('All');
  const [confirm, setConfirm] = useState(false);

  useEffect(() => {
    setCart({});
    setConfirm(false);
  }, [account_id]);

  useEffect(() => {
    if (last_order != null) {
      setCart({});
      setConfirm(false);
    }
  }, [last_order]);

  const categories = [
    'All',
    ...new Set(catalogue.map((product) => product.group)),
  ];
  const visible = catalogue.filter(
    (product) =>
      (category === 'All' || category === product.group) &&
      `${product.name} ${product.description}`
        .toLowerCase()
        .includes(search.toLowerCase()),
  );
  const selected = catalogue.filter((product) => cart[product.id]);
  const count = Object.values(cart).reduce((sum, value) => sum + value, 0);
  const contentsTotal = selected.reduce(
    (sum, product) => sum + (offers[product.id]?.price ?? 0) * cart[product.id],
    0,
  );
  const packagingFee = count > 0 ? (data.packaging_fee ?? 0) : 0;
  const total = contentsTotal + packagingFee;
  const unavailable = selected.some(
    (product) => (offers[product.id]?.stock ?? 0) < cart[product.id],
  );
  const checkout =
    count > 0 &&
    !unavailable &&
    total > 0 &&
    balance != null &&
    balance >= total &&
    !!data.can_order;

  const changeQuantity = (id: string, delta: number) => {
    setConfirm(false);
    setCart((previous) => {
      const next = { ...previous };
      const quantity = (next[id] ?? 0) + delta;
      if (quantity > 0) {
        next[id] = quantity;
      } else {
        delete next[id];
      }
      return next;
    });
  };

  return (
    <Stack fill>
      <Stack.Item grow basis={0}>
        <Section fill title="Catalogue" scrollable>
          <Input
            fluid
            placeholder="Search supplies"
            value={search}
            onChange={setSearch}
          />
          <Box my={1}>
            {categories.map((group) => (
              <Button
                key={group}
                selected={category === group}
                onClick={() => setCategory(group)}
              >
                {group}
              </Button>
            ))}
          </Box>
          <Stack vertical>
            {visible.map((product) => {
              const offer = offers[product.id];
              const quantity = cart[product.id] ?? 0;
              return (
                <Stack.Item key={product.id}>
                  <Section>
                    <Stack align="center">
                      <Stack.Item grow>
                        <Box bold>{product.name}</Box>
                        <Box color="label" fontSize={0.9}>
                          {product.description}
                        </Box>
                      </Stack.Item>
                      <Stack.Item textAlign="right">
                        <Box bold>
                          {offer ? credits(offer.price) : 'Unavailable'}
                        </Box>
                        <Button
                          icon="plus"
                          disabled={
                            !offer ||
                            count >= max_packs ||
                            quantity >= offer.stock
                          }
                          onClick={() => changeQuantity(product.id, 1)}
                        >
                          Add
                        </Button>
                      </Stack.Item>
                    </Stack>
                  </Section>
                </Stack.Item>
              );
            })}
          </Stack>
          {visible.length === 0 && (
            <Box color="label">No matching supplies.</Box>
          )}
        </Section>
      </Stack.Item>
      <Stack.Item basis="300px">
        <Stack fill vertical>
          <Stack.Item grow>
            <Section fill scrollable title={`Cart (${count}/${max_packs})`}>
              {selected.length === 0 && (
                <Box color="label">Add supplies to your order.</Box>
              )}
              {selected.map((product) => (
                <Box key={product.id} mb={1}>
                  <Box bold>{product.name}</Box>
                  <Stack align="center">
                    <Stack.Item>
                      <Button
                        icon="minus"
                        onClick={() => changeQuantity(product.id, -1)}
                      />
                      <Box inline mx={1}>
                        {cart[product.id]}
                      </Box>
                      <Button
                        icon="plus"
                        disabled={
                          count >= max_packs ||
                          cart[product.id] >= (offers[product.id]?.stock ?? 0)
                        }
                        onClick={() => changeQuantity(product.id, 1)}
                      />
                    </Stack.Item>
                    <Stack.Item grow textAlign="right">
                      {credits(
                        (offers[product.id]?.price ?? 0) * cart[product.id],
                      )}
                    </Stack.Item>
                  </Stack>
                </Box>
              ))}
            </Section>
          </Stack.Item>
          <Stack.Item>
            <Section>
              <Stack>
                <Stack.Item grow color="label">
                  Delivery outlet
                </Stack.Item>
                <Stack.Item color={data.can_order ? 'good' : 'average'}>
                  {data.outlet_status}
                </Stack.Item>
              </Stack>
              {last_order != null && (
                <Box color="good" mt={0.5}>
                  Order #{last_order} paid.
                </Box>
              )}
              {unavailable && (
                <Box color="average">
                  Some quantities are no longer available.
                </Box>
              )}
              {packagingFee > 0 && (
                <Stack mt={0.5} color="label">
                  <Stack.Item grow>Delivery crate</Stack.Item>
                  <Stack.Item>{credits(packagingFee)}</Stack.Item>
                </Stack>
              )}
              <Stack mt={1} align="center">
                <Stack.Item grow>Total</Stack.Item>
                <Stack.Item bold fontSize={1.4}>
                  {credits(total)}
                </Stack.Item>
              </Stack>
              {balance != null && balance < total && (
                <Box color="bad">Insufficient funds.</Box>
              )}
              {confirm ? (
                <Stack mt={1}>
                  <Stack.Item>
                    <Button onClick={() => setConfirm(false)}>Cancel</Button>
                  </Stack.Item>
                  <Stack.Item grow>
                    <Button
                      fluid
                      color="good"
                      icon="check"
                      disabled={!checkout}
                      onClick={() => {
                        setConfirm(false);
                        act('purchase', { cart, total, account_id, version });
                      }}
                    >
                      Confirm {credits(total)}
                    </Button>
                  </Stack.Item>
                </Stack>
              ) : (
                <Button
                  fluid
                  mt={1}
                  icon="shopping-cart"
                  disabled={!checkout}
                  onClick={() => setConfirm(true)}
                >
                  Review purchase
                </Button>
              )}
            </Section>
          </Stack.Item>
        </Stack>
      </Stack.Item>
    </Stack>
  );
}

function CargoSales() {
  const { act, data } = useBackend<Data>();
  const { account_id, version, rows = [], total = 0, rejected = 0 } = data;

  return (
    <Stack fill vertical>
      <Stack.Item>
        <Section>
          <Box color="label">
            Place loose materials and resource crates on the six marked loading
            tiles.
          </Box>
          <Button
            mt={1}
            icon="barcode"
            disabled={account_id == null || !data.pad_ready}
            onClick={() => act('scan', { account_id })}
          >
            {data.has_quote ? 'Reappraise cargo' : 'Appraise cargo'}
          </Button>
          {!data.pad_ready && <Box color="bad">Loading pad unavailable.</Box>}
        </Section>
      </Stack.Item>
      <Stack.Item grow>
        <Section title="Appraisal" fill scrollable>
          {!data.has_quote ? (
            <Box color="label">Scan the loaded cargo to get an offer.</Box>
          ) : (
            <>
              <Table>
                <Table.Row header>
                  <Table.Cell>Material</Table.Cell>
                  <Table.Cell textAlign="right">Quantity</Table.Cell>
                  <Table.Cell textAlign="right">Value</Table.Cell>
                </Table.Row>
                {rows.map((row, index) => (
                  <Table.Row key={`${row.name}-${index}`}>
                    <Table.Cell>{row.name}</Table.Cell>
                    <Table.Cell textAlign="right">{row.quantity}</Table.Cell>
                    <Table.Cell textAlign="right">
                      {credits(row.price)}
                    </Table.Cell>
                  </Table.Row>
                ))}
              </Table>
              {rows.length === 0 && (
                <Box color="label" mt={1}>
                  No accepted resources found.
                </Box>
              )}
              {rejected > 0 && (
                <Box color="average" mt={1}>
                  {rejected} unsupported or locked object(s) will remain on the
                  pad.
                </Box>
              )}
            </>
          )}
        </Section>
      </Stack.Item>
      <Stack.Item>
        <Section>
          {data.last_sale != null && (
            <Box color="good" mb={1}>
              Last sale: {credits(data.last_sale)}
            </Box>
          )}
          <Stack align="center">
            <Stack.Item grow>Total offer</Stack.Item>
            <Stack.Item bold fontSize={1.5}>
              {credits(total)}
            </Stack.Item>
          </Stack>
          <Button
            mt={1}
            fluid
            color="good"
            icon="check"
            disabled={
              account_id == null ||
              !data.has_quote ||
              !data.pad_ready ||
              total <= 0
            }
            onClick={() => act('sell', { account_id, version })}
          >
            Confirm sale
          </Button>
        </Section>
      </Stack.Item>
    </Stack>
  );
}
