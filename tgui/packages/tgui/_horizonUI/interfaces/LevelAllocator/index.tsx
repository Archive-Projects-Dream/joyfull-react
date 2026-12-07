import { useState } from 'react';
import {
  Box,
  Button,
  Icon,
  Input,
  LabeledList,
  NoticeBox,
  NumberInput,
  Section,
  Stack,
  Table,
  Tabs,
} from 'tgui-core/components';
import { useBackend } from '../../../backend';
import { Window } from '../../../layouts';
import { AllocatorCanvas } from './AllocatorCanvas';
import { ClaimInspector } from './ClaimInspector';
import type { ClaimKind, LevelAllocatorData, Root } from './types';
import { claimKey, KIND_STYLES, percent, rootLabel, zRange } from './utils';

type Tab = 'inspect' | 'claims' | 'allocate';

const LEGEND_KINDS: ClaimKind[] = ['flat', 'stack', 'releasing', 'orphan'];

const LegendSwatch = (props: { label: string; style: React.CSSProperties }) => (
  <Stack.Item>
    <span
      style={{
        display: 'inline-block',
        width: '12px',
        height: '12px',
        marginRight: '4px',
        verticalAlign: 'middle',
        ...props.style,
      }}
    />
    {props.label}
  </Stack.Item>
);

const Legend = () => (
  <Stack wrap>
    {LEGEND_KINDS.map((kind) => (
      <LegendSwatch
        key={kind}
        label={KIND_STYLES[kind].label}
        style={{
          background: KIND_STYLES[kind].fill,
          border: `1px solid ${KIND_STYLES[kind].stroke}`,
        }}
      />
    ))}
    <LegendSwatch
      label="Free"
      style={{ border: '1px dashed rgba(255, 255, 255, 0.5)' }}
    />
    <LegendSwatch
      label="Held by an exclusive claim"
      style={{
        background:
          'repeating-linear-gradient(135deg, rgba(160, 165, 175, 0.5) 0 1px, transparent 1px 4px)',
      }}
    />
  </Stack>
);

const AllocateForm = () => {
  const { act, data } = useBackend<LevelAllocatorData>();
  const { world_width, world_height, min_size } = data;
  const [name, setName] = useState('');
  const [width, setWidth] = useState(32);
  const [height, setHeight] = useState(32);

  return (
    <>
      <LabeledList>
        <LabeledList.Item label="Name">
          <Input
            fluid
            value={name}
            maxLength={64}
            placeholder="Admin Level"
            onChange={setName}
          />
        </LabeledList.Item>
        <LabeledList.Item label="Width">
          <NumberInput
            value={width}
            minValue={min_size}
            maxValue={world_width}
            step={1}
            onChange={setWidth}
          />
        </LabeledList.Item>
        <LabeledList.Item label="Height">
          <NumberInput
            value={height}
            minValue={min_size}
            maxValue={world_height}
            step={1}
            onChange={setHeight}
          />
        </LabeledList.Item>
      </LabeledList>
      <Button
        mt={1}
        icon="plus"
        color="good"
        onClick={() => act('create', { name, width, height })}
      >
        Allocate level
      </Button>
      <Box mt={1} color="label">
        The level is empty and gets a map zone of its own. Jump to its claim to
        build in it, delete it when it is not needed.
      </Box>
    </>
  );
};

export const LevelAllocator = () => {
  const { data } = useBackend<LevelAllocatorData>();
  const { world_width, world_height, roots = [], scrubbing } = data;
  const [rootId, setRootId] = useState<number | null>(null);
  const [selectedKey, setSelectedKey] = useState<string | null>(null);
  const [tab, setTab] = useState<Tab>('inspect');

  const root: Root | undefined =
    roots.find((entry) => entry.id === rootId) ?? roots[0];
  const claims = roots.flatMap((entry) =>
    entry.claims.map((claim) => ({ root: entry, claim })),
  );
  const selected = claims.find(
    (entry) => claimKey(entry.root.id, entry.claim) === selectedKey,
  );
  const ownedCount = claims.filter(
    (entry) => entry.claim.kind === 'flat' || entry.claim.kind === 'stack',
  ).length;
  const leakedCount = claims.filter(
    (entry) => entry.claim.kind === 'orphan',
  ).length;
  const levelCount = roots.reduce((sum, entry) => sum + entry.depth, 0);

  return (
    <Window title="Level Allocator" width={1040} height={720}>
      <Window.Content>
        <Stack fill>
          <Stack.Item grow>
            <Stack fill vertical>
              <Stack.Item>
                <Section>
                  <Stack wrap>
                    {roots.map((entry) => {
                      const leaked = entry.claims.some(
                        (claim) => claim.kind === 'orphan',
                      );
                      return (
                        <Stack.Item key={entry.id}>
                          <Button
                            selected={entry.id === root?.id}
                            color={leaked ? 'red' : undefined}
                            icon={leaked ? 'triangle-exclamation' : undefined}
                            tooltip={`${zRange(entry)}, ${percent(entry.area - entry.free_area, entry.area)}% used`}
                            onClick={() => setRootId(entry.id)}
                          >
                            {rootLabel(entry)}
                          </Button>
                        </Stack.Item>
                      );
                    })}
                    {roots.length === 0 && (
                      <Stack.Item color="label">
                        Nothing is allocated yet.
                      </Stack.Item>
                    )}
                  </Stack>
                </Section>
              </Stack.Item>
              <Stack.Item grow>
                {root ? (
                  <AllocatorCanvas
                    root={root}
                    worldWidth={world_width}
                    worldHeight={world_height}
                    selectedKey={selectedKey}
                    onSelect={(claim) => {
                      setSelectedKey(claim ? claimKey(root.id, claim) : null);
                      if (claim) {
                        setTab('inspect');
                      }
                    }}
                  />
                ) : (
                  <NoticeBox info>
                    The allocator has no roots yet. Allocate a level to create
                    the first one.
                  </NoticeBox>
                )}
              </Stack.Item>
              <Stack.Item>
                <Section>
                  {root && (
                    <Box mb={1}>
                      {rootLabel(root)}, {zRange(root)}:{' '}
                      {percent(root.area - root.free_area, root.area)}% used,
                      largest free block{' '}
                      {root.largest_free.width > 0
                        ? `${root.largest_free.width} x ${root.largest_free.height}`
                        : 'none'}
                    </Box>
                  )}
                  <Legend />
                </Section>
              </Stack.Item>
            </Stack>
          </Stack.Item>
          <Stack.Item basis="360px" shrink={0}>
            <Stack fill vertical>
              <Stack.Item>
                <Section title="Overview">
                  <LabeledList>
                    <LabeledList.Item label="Roots">
                      {roots.length} ({levelCount} z-levels)
                    </LabeledList.Item>
                    <LabeledList.Item label="Claims">
                      {ownedCount}
                    </LabeledList.Item>
                    <LabeledList.Item label="Scrubbing">
                      <Box color={scrubbing > 0 ? 'average' : 'label'}>
                        {scrubbing}
                      </Box>
                    </LabeledList.Item>
                    <LabeledList.Item label="Leaked">
                      <Box color={leakedCount > 0 ? 'bad' : 'good'}>
                        {leakedCount}
                      </Box>
                    </LabeledList.Item>
                  </LabeledList>
                </Section>
              </Stack.Item>
              <Stack.Item>
                <Tabs fluid>
                  <Tabs.Tab
                    selected={tab === 'inspect'}
                    onClick={() => setTab('inspect')}
                  >
                    Inspect
                  </Tabs.Tab>
                  <Tabs.Tab
                    selected={tab === 'claims'}
                    onClick={() => setTab('claims')}
                  >
                    Claims ({claims.length})
                  </Tabs.Tab>
                  <Tabs.Tab
                    selected={tab === 'allocate'}
                    onClick={() => setTab('allocate')}
                  >
                    Allocate
                  </Tabs.Tab>
                </Tabs>
              </Stack.Item>
              <Stack.Item grow>
                <Section fill scrollable>
                  {tab === 'inspect' &&
                    (selected ? (
                      <ClaimInspector
                        root={selected.root}
                        claim={selected.claim}
                      />
                    ) : (
                      <Box color="label">
                        Click a claim on the map or in the list to see it.
                      </Box>
                    ))}
                  {tab === 'claims' && (
                    <Table>
                      <Table.Row header>
                        <Table.Cell>Name</Table.Cell>
                        <Table.Cell collapsing>Root</Table.Cell>
                        <Table.Cell collapsing>Size</Table.Cell>
                        <Table.Cell collapsing>Plr</Table.Cell>
                      </Table.Row>
                      {claims.map(({ root: owner, claim }) => {
                        const key = claimKey(owner.id, claim);
                        return (
                          <Table.Row
                            key={key}
                            className="candystripe"
                            style={{
                              cursor: 'pointer',
                              background:
                                key === selectedKey
                                  ? 'rgba(255, 255, 255, 0.14)'
                                  : undefined,
                            }}
                            onClick={() => {
                              setRootId(owner.id);
                              setSelectedKey(key);
                              setTab('inspect');
                            }}
                          >
                            <Table.Cell>
                              <Icon
                                name="square"
                                mr={1}
                                color={KIND_STYLES[claim.kind].color}
                              />
                              {claim.name}
                            </Table.Cell>
                            <Table.Cell collapsing>
                              {rootLabel(owner)}
                            </Table.Cell>
                            <Table.Cell collapsing>
                              {claim.width}x{claim.height}
                            </Table.Cell>
                            <Table.Cell collapsing>{claim.players}</Table.Cell>
                          </Table.Row>
                        );
                      })}
                    </Table>
                  )}
                  {tab === 'allocate' && <AllocateForm />}
                </Section>
              </Stack.Item>
            </Stack>
          </Stack.Item>
        </Stack>
      </Window.Content>
    </Window>
  );
};
