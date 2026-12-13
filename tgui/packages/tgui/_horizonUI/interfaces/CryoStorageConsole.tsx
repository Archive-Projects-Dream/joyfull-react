import { useState } from 'react';
import { Box, Button, Icon, Input, Section, Stack } from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';
import { useBackend } from '../../backend';
import { Window } from '../../layouts';

type CryoData = {
  ship?: string;
  canManage: BooleanLike;
  awakening: BooleanLike;
  available: number;
  pods: number;
  memo: string;
  cooldown: number;
  jobs: { name: string; slots: number; limit: number; locked: BooleanLike }[];
};

export function CryoStorageConsole() {
  const { act, data } = useBackend<CryoData>();
  const { ship, canManage, awakening, available, pods, jobs, cooldown } = data;
  const [draft, setDraft] = useState<string>();
  const saveMemo = () => {
    if (canManage && draft !== undefined && draft !== data.memo) {
      act('setMemo', { newName: draft });
      setDraft(undefined);
    }
  };

  return (
    <Window width={390} height={425} title="Cryogenic oversight">
      <Window.Content scrollable>
        {!ship ? (
          <Section color="bad">No ship connected.</Section>
        ) : (
          <>
            <Section
              title={ship}
              buttons={
                <Button
                  disabled={!canManage}
                  icon={awakening ? 'pause' : 'play'}
                  onClick={() => act('toggleAwakening')}
                >
                  {awakening ? 'Pause' : 'Recruit'}
                </Button>
              }
            >
              <Stack>
                <Stack.Item grow color={awakening ? 'good' : 'label'}>
                  <Icon name="snowflake" mr={1} />
                  {awakening ? 'Recruiting' : 'Recruitment paused'}
                </Stack.Item>
                <Stack.Item color={available ? 'good' : 'average'}>
                  {available} / {pods} pods ready
                </Stack.Item>
              </Stack>
              {!canManage && (
                <Box mt={1} color="label">
                  Controls require the buyer’s ID or captain access.
                </Box>
              )}
            </Section>
            <Section title="Message for arrivals">
              <Stack>
                <Stack.Item grow>
                  <Input
                    fluid
                    disabled={!canManage}
                    placeholder="Shown when choosing a ship"
                    maxLength={200}
                    value={draft ?? data.memo}
                    onChange={setDraft}
                    onEnter={saveMemo}
                  />
                </Stack.Item>
                <Stack.Item>
                  <Button
                    icon="save"
                    disabled={!canManage || draft === undefined || draft === data.memo}
                    onClick={saveMemo}
                  >
                    Save
                  </Button>
                </Stack.Item>
              </Stack>
            </Section>
            <Section
              title="Open positions"
              buttons={
                cooldown > 0 && (
                  <Box color="average">
                    <Icon name="clock" /> Changes in {cooldown}s
                  </Box>
                )
              }
            >
              <Stack vertical>
                {jobs.map(({ name, slots, limit, locked }) => (
                  <Stack key={name} align="center">
                    <Stack.Item grow color={slots ? 'white' : 'label'}>
                      {name}
                    </Stack.Item>
                    <Stack.Item>
                      <Button
                        icon={locked ? 'lock' : 'minus'}
                        tooltip={locked ? 'Fixed position' : 'Remove a position'}
                        disabled={!canManage || !!locked || cooldown > 0 || !slots}
                        onClick={() => act('adjustJobSlot', { toAdjust: name, delta: -1 })}
                      />
                    </Stack.Item>
                    <Stack.Item width="2em" textAlign="center" bold>
                      {slots}
                    </Stack.Item>
                    <Stack.Item>
                      <Button
                        icon="plus"
                        tooltip="Add a position"
                        disabled={!canManage || !!locked || cooldown > 0 || slots >= limit}
                        onClick={() => act('adjustJobSlot', { toAdjust: name, delta: 1 })}
                      />
                    </Stack.Item>
                  </Stack>
                ))}
              </Stack>
            </Section>
          </>
        )}
      </Window.Content>
    </Window>
  );
}
