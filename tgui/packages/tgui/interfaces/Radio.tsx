import { map } from 'es-toolkit/compat';
import {
  Box,
  Button,
  LabeledList,
  NumberInput,
  Section,
  Stack,
} from 'tgui-core/components';
import { toFixed } from 'tgui-core/math';
import type { BooleanLike } from 'tgui-core/react';

import { useBackend } from '../backend';
import { RADIO_CHANNELS } from '../constants';
import { Window } from '../layouts';

type RadioData = {
  // [HORIZON-EDIT] orbital-telecomms
  shipTerminal?: BooleanLike;
  headset?: BooleanLike;
  shipIntercom?: BooleanLike;
  fleetKey?: string | null;
  fleetHeader?: string | null;
  // [/HORIZON-EDIT]
  freqlock: BooleanLike;
  frequency: number;
  minFrequency: number;
  maxFrequency: number;
  listening: BooleanLike;
  broadcasting: BooleanLike;
  command: BooleanLike;
  useCommand: BooleanLike;
  subspace: BooleanLike;
  subspaceSwitchable: BooleanLike;
  channels: Record<string, BooleanLike>;
};

export const Radio = (props) => {
  const { act, data } = useBackend<RadioData>();
  const {
    freqlock,
    frequency,
    minFrequency,
    maxFrequency,
    listening,
    broadcasting,
    command,
    useCommand,
    subspace,
    subspaceSwitchable,
  } = data;
  // [HORIZON-EDIT] orbital-telecomms
  const tunedChannel = !data.shipTerminal && RADIO_CHANNELS.find(
    (channel) => channel.freq === frequency,
  );
  // [/HORIZON-EDIT]
  const channels = map(data.channels, (value, key) => ({
    name: key,
    status: !!value,
  }));
  // Calculate window height
  let height = 105;
  if (channels.length > 0) {
    height += channels.length * 25 + 8;
  // [HORIZON-EDIT] orbital-telecomms
  } else if (subspace || data.shipTerminal) {
  // [/HORIZON-EDIT]
    height += 24;
  }
  // [HORIZON-EDIT] orbital-telecomms
  if (data.shipTerminal && !data.shipIntercom) {
    height += data.fleetHeader ? 48 : 24;
  }
  // [/HORIZON-EDIT]
  return (
    <Window width={330} height={height}>
      <Window.Content>
        <Section>
          <LabeledList>
            <LabeledList.Item label="Frequency">
              {(freqlock && (
                <Box inline color="light-gray">
                  {/* [HORIZON-EDIT] orbital-telecomms */}
                  {data.shipTerminal
                    ? frequency ? `${toFixed(frequency / 10, 1)} MHz · Ship` : 'Ship offline'
                    : `${toFixed(frequency / 10, 1)} kHz`}
                  {/* [/HORIZON-EDIT] */}
                </Box>
              )) || (
                <NumberInput
                  animated
                  tickWhileDragging
                  unit="kHz"
                  step={0.2}
                  stepPixelSize={10}
                  minValue={minFrequency / 10}
                  maxValue={maxFrequency / 10}
                  value={frequency / 10}
                  format={(value) => toFixed(value, 1)}
                  onChange={(value) =>
                    act('frequency', {
                      adjust: value - frequency / 10,
                    })
                  }
                />
              )}
              {tunedChannel && (
                <Box inline color={tunedChannel.color} ml={2}>
                  [{tunedChannel.name}]
                </Box>
              )}
            </LabeledList.Item>
            <LabeledList.Item label="Audio">
              <Button
                textAlign="center"
                width="37px"
                icon={listening ? 'volume-up' : 'volume-mute'}
                selected={listening}
                onClick={() => act('listen')}
              />
              <Button
                textAlign="center"
                width="37px"
                icon={broadcasting ? 'microphone' : 'microphone-slash'}
                selected={broadcasting}
                onClick={() => act('broadcast')}
              />
              {!!command && (
                <Button
                  ml={1}
                  icon="bullhorn"
                  selected={useCommand}
                  content={`High volume ${useCommand ? 'ON' : 'OFF'}`}
                  onClick={() => act('command')}
                />
              )}
              {!!subspaceSwitchable && (
                <Button
                  ml={1}
                  icon="bullhorn"
                  selected={subspace}
                  content={`Subspace Tx ${subspace ? 'ON' : 'OFF'}`}
                  onClick={() => act('subspace')}
                />
              )}
            </LabeledList.Item>
            {/* [HORIZON-EDIT] orbital-telecomms */}
            {!!data.shipTerminal && (
              <LabeledList.Item label="Talk">
                {data.shipIntercom ? ':i Crew' : data.headset
                  ? '; Crew · :f Fleet' : ':l / :r Crew · :f Fleet'}
              </LabeledList.Item>
            )}
            {!!data.shipTerminal && !data.shipIntercom && (
              <LabeledList.Item label="Fleet key">{data.fleetKey ?? 'Missing'}</LabeledList.Item>
            )}
            {!!data.fleetHeader && (
              <LabeledList.Item label="Last locked">{data.fleetHeader}</LabeledList.Item>
            )}
            {!data.shipTerminal && (!!subspace || channels.length > 0) && (
              <LabeledList.Item label="Channels">
                {channels.length === 0 && (
                  <Box inline color="bad">
                    No encryption keys installed.
                  </Box>
                )}
                <Stack vertical>
                  {channels.map((channel) => (
                    <Box key={channel.name}>
                      <Button
                        icon={channel.status ? 'check-square-o' : 'square-o'}
                        selected={channel.status}
                        content={channel.name}
                        onClick={() =>
                          act('channel', {
                            channel: channel.name,
                          })
                        }
                      />
                      {!subspace && !freqlock && (
                        <Button
                          icon="walkie-talkie"
                          ml={1}
                          disabled={
                            RADIO_CHANNELS.find((c) => c.name === channel.name)
                              ?.freq === frequency
                          }
                          onClick={() =>
                            act('tune_to_channel', {
                              channel: channel.name,
                            })
                          }
                        >
                          Tune
                        </Button>
                      )}
                    </Box>
                  ))}
                </Stack>
              </LabeledList.Item>
            )}
            {/* [/HORIZON-EDIT] */}
          </LabeledList>
        </Section>
      </Window.Content>
    </Window>
  );
};
