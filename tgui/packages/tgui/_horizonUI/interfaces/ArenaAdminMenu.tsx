import { Box, Button, NoticeBox, Section, Stack } from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';

import { useBackend } from '../../backend';
import { Window } from '../../layouts';

type ArenaMap = {
  id: string;
  name: string;
  mode: string;
  description: string;
  broken: BooleanLike;
  min_players: number;
  max_players: number;
  selected: BooleanLike;
};

type Data = {
  mode_active: BooleanLike;
  stage: string;
  round_number: number;
  rounds: number;
  can_force_start: BooleanLike;
  can_spectate: BooleanLike;
  rotation_enabled: BooleanLike;
  map_category: string;
  current_map: string;
  next_map: string;
  has_forced_map: BooleanLike;
  maps: ArenaMap[];
};

export const ArenaAdminMenu = () => {
  const { act, data } = useBackend<Data>();

  return (
    <Window title="Arena Control Panel" width={560} height={740}>
      <Window.Content scrollable>
        <Stack vertical fill>
          <Stack.Item>
            <Section title="Round controls">
              <NoticeBox info>
                {data.mode_active
                  ? `Arena is active · ${data.stage} · round ${data.round_number}/${data.rounds}.`
                  : 'Arena mode is not running. Round controls are unavailable.'}
              </NoticeBox>
              <NoticeBox warning>
                Force start skips team population and map player limits. If a Team Deathmatch team is empty, the round stays active until its timer expires.
              </NoticeBox>
              <Stack>
                <Stack.Item grow>
                  <Button
                    fluid
                    color="average"
                    disabled={!data.can_force_start}
                    onClick={() => act('force_start_round')}
                  >
                    Force start round
                  </Button>
                </Stack.Item>
                <Stack.Item grow>
                  <Button
                    fluid
                    disabled={!data.can_spectate}
                    onClick={() => act('spectate')}
                  >
                    Leave Arena as observer
                  </Button>
                </Stack.Item>
              </Stack>
            </Section>
          </Stack.Item>
          <Stack.Item>
            <Section title="Map rotation">
              <NoticeBox info>
                Rotation is currently {data.rotation_enabled ? 'enabled' : 'disabled'}.
                {data.rotation_enabled
                  ? ' A different eligible map is selected for each round.'
                  : ' The same map is kept for the whole series.'}
              </NoticeBox>
              <Stack>
                <Stack.Item grow>
                  <Button
                    fluid
                    selected={!data.rotation_enabled}
                    onClick={() => act('set_rotation', { enabled: false })}
                  >
                    One map per series
                  </Button>
                </Stack.Item>
                <Stack.Item grow>
                  <Button
                    fluid
                    selected={!!data.rotation_enabled}
                    onClick={() => act('set_rotation', { enabled: true })}
                  >
                    Rotate every round
                  </Button>
                </Stack.Item>
              </Stack>
              <Stack mt={1}>
                <Stack.Item grow>
                  <Button
                    fluid
                    selected={data.map_category === 'all'}
                    onClick={() => act('set_map_category', { category: 'all' })}
                  >
                    All categories
                  </Button>
                </Stack.Item>
                <Stack.Item grow>
                  <Button
                    fluid
                    selected={data.map_category === 'ctf'}
                    onClick={() => act('set_map_category', { category: 'ctf' })}
                  >
                    CTF
                  </Button>
                </Stack.Item>
                <Stack.Item grow>
                  <Button
                    fluid
                    selected={data.map_category === 'deathmatch'}
                    onClick={() => act('set_map_category', { category: 'deathmatch' })}
                  >
                    Deathmatch
                  </Button>
                </Stack.Item>
              </Stack>
            </Section>
          </Stack.Item>
          <Stack.Item>
            <Section title="Current and next map">
              <Box>
                <Box color="label">Current map</Box>
                <Box bold>{data.current_map}</Box>
              </Box>
              <Box mt={1}>
                <Box color="label">Next round</Box>
                <Box bold>{data.next_map}</Box>
              </Box>
              {!!data.has_forced_map && (
                <Button
                  mt={1}
                  color="average"
                  onClick={() => act('clear_next_map')}
                >
                  Clear forced map
                </Button>
              )}
            </Section>
          </Stack.Item>
          <Stack.Item grow>
            <Section title="Available maps">
              <Stack vertical>
                {data.maps.map((map) => (
                  <Stack.Item key={map.id}>
                    <Section title={map.name}>
                      <Stack align="center">
                        <Stack.Item grow>
                          <Box color="label">
                            {map.mode}
                            {!!map.min_players && ' · min ' + map.min_players}
                            {!!map.max_players && ' · max ' + map.max_players}
                          </Box>
                          <Box>{map.description}</Box>
                          {!!map.broken && (
                            <NoticeBox danger>
                              This map failed to load and is disabled for this series.
                            </NoticeBox>
                          )}
                        </Stack.Item>
                        <Stack.Item>
                          <Button
                            disabled={!!map.broken}
                            selected={!!map.selected}
                            onClick={() => act('set_next_map', { map: map.id })}
                          >
                            {map.selected ? 'Queued' : 'Use next round'}
                          </Button>
                        </Stack.Item>
                      </Stack>
                    </Section>
                  </Stack.Item>
                ))}
              </Stack>
            </Section>
          </Stack.Item>
        </Stack>
      </Window.Content>
    </Window>
  );
};
