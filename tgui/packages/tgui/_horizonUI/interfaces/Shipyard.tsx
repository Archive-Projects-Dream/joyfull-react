import { useState } from 'react';
import {
  Box,
  Button,
  Dropdown,
  Icon,
  Section,
  Stack,
} from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';

import { useBackend } from '../../backend';
import { Window } from '../../layouts';

// ---------------------------------------------------------------------------
// Data contracts (spaceport sales.dm ui_data / ui_static_data merged)
// ---------------------------------------------------------------------------

type FittingOption = {
  id: string;
  name: string;
  description: string;
  tiles: [number, number][];
};

type SectionData = {
  id: string;
  name: string;
  options: FittingOption[];
};

type Model = {
  id: string;
  name: string;
  cost: number;
  width: number;
  height: number;
  sections: SectionData[];
};

type Dock = {
  id: string;
  name: string;
  width: number;
  height: number;
  ship: string | null;
  available: BooleanLike;
};

type Data = {
  models?: Model[];
  balance: number | null;
  busy: BooleanLike;
  docks?: Dock[];
};

// ---------------------------------------------------------------------------
// Model detail with fittings and berth selection
// ---------------------------------------------------------------------------

function ModelDetail(props: { model: Model; docks: Dock[]; busy: boolean }) {
  const { act, data } = useBackend<Data>();
  const { model, docks, busy } = props;
  const [fittings, setFittings] = useState<Record<string, string>>({});
  const [berth, setBerth] = useState<string | null>(null);
  const freeDocks = docks.filter((dock) => dock.available);
  const hasAccount = data.balance !== null && data.balance !== undefined;

  return (
    <Section
      fill
      scrollable
      title={
        <Box inline>
          <Icon name="rocket" mr={1} />
          {model.name}
        </Box>
      }
      buttons={
        <Box color="good" bold>
          {model.cost} cr
        </Box>
      }
    >
      <Box color="label" mb={1}>
        <Icon name="expand" mr={0.5} />
        {model.width}&times;{model.height} hull
      </Box>
      {model.sections.map((section) => {
        const selected = fittings[section.id] || section.options[0]?.id;
        const option =
          section.options.find((entry) => entry.id === selected) ||
          section.options[0];
        return (
          <Stack key={section.id} mb={1} align="baseline">
            <Stack.Item width="130px" color="label">
              {section.name}
            </Stack.Item>
            <Stack.Item grow>
              <Dropdown
                fluid
                selected={option?.id}
                options={section.options.map((entry) => ({
                  displayText: entry.name,
                  value: entry.id,
                }))}
                onSelected={(value: string) =>
                  setFittings({ ...fittings, [section.id]: value })
                }
              />
              {option && (
                <Box fontSize="11px" color="label" mt={0.5}>
                  {option.description}
                </Box>
              )}
            </Stack.Item>
          </Stack>
        );
      })}
      <Stack mt={2} align="baseline">
        <Stack.Item width="130px" color="label">
          Delivery hangar
        </Stack.Item>
        <Stack.Item grow>
          <Dropdown
            fluid
            selected={berth}
            placeholder="Auto-assign a free hangar"
            options={freeDocks.map((dock) => ({
              displayText: `${dock.name} (${dock.width}x${dock.height})`,
              value: dock.id,
            }))}
            onSelected={(value: string) => setBerth(value)}
          />
        </Stack.Item>
      </Stack>
      <Button
        fluid
        mt={2}
        icon="shopping-cart"
        color="green"
        textAlign="center"
        disabled={busy || !hasAccount}
        tooltip={
          !hasAccount
            ? 'Present an ID with a linked bank account'
            : busy
              ? 'A hangar is being prepared'
              : `Charged to the linked account: ${data.balance} cr available`
        }
        onClick={() =>
          act('purchase', {
            model: model.id,
            fittings: fittings,
            dock: berth ?? undefined,
          })
        }
      >
        Purchase for {model.cost} cr
      </Button>
    </Section>
  );
}

// ---------------------------------------------------------------------------
// Root
// ---------------------------------------------------------------------------

export function Shipyard(props) {
  const { data } = useBackend<Data>();
  const [selected, setSelected] = useState<string | null>(null);
  const models = data.models || [];
  const model = models.find((entry) => entry.id === selected);

  return (
    <Window width={640} height={520} title="Spaceport shipyard">
      <Window.Content>
        <Stack fill>
          <Stack.Item width="220px">
            <Section fill scrollable title="Catalog">
              <Stack vertical>
                {models.map((entry) => (
                  <Stack.Item key={entry.id}>
                    <Button
                      fluid
                      selected={entry.id === selected}
                      onClick={() => setSelected(entry.id)}
                    >
                      <Box>{entry.name}</Box>
                      <Box fontSize="10px" color="label" textAlign="right">
                        {entry.width}&times;{entry.height} - {entry.cost} cr
                      </Box>
                    </Button>
                  </Stack.Item>
                ))}
              </Stack>
            </Section>
          </Stack.Item>
          <Stack.Item grow basis="60%">
            {model ? (
              <ModelDetail
                model={model}
                docks={data.docks || []}
                busy={!!data.busy}
              />
            ) : (
              <Section fill>
                <Box color="label" textAlign="center" my={4}>
                  <Icon name="warehouse" size={2} mb={2} />
                  <br />
                  Select a hull from the catalog.
                  <br />
                  Paid purchases are charged to your ID&apos;s bank account.
                </Box>
              </Section>
            )}
          </Stack.Item>
        </Stack>
      </Window.Content>
    </Window>
  );
}
