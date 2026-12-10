import {
  Box,
  Button,
  LabeledList,
  NoticeBox,
  Stack,
} from 'tgui-core/components';
import { useBackend } from '../../../backend';
import type { Claim, LevelAllocatorData, Root } from './types';
import { centerOf, KIND_STYLES } from './utils';

type Props = {
  root: Root;
  claim: Claim;
};

/** Details of the selected claim and what an admin can do with it. */
export const ClaimInspector = (props: Props) => {
  const { act } = useBackend<LevelAllocatorData>();
  const { root, claim } = props;
  const style = KIND_STYLES[claim.kind];
  const center = centerOf(claim);
  // A planet names its own levels, the root only knows the physical ones.
  const levels = claim.levels ?? root.levels;

  const jump = (zIndex: number) =>
    act('jump', { root: root.id, z_index: zIndex, x: center.x, y: center.y });

  return (
    <>
      <LabeledList>
        <LabeledList.Item label="Kind">
          <Box color={style.color}>{style.label}</Box>
        </LabeledList.Item>
        <LabeledList.Item label="Name">{claim.name}</LabeledList.Item>
        {claim.kind === 'flat' && (
          <LabeledList.Item label="Map zone">{claim.owner}</LabeledList.Item>
        )}
        <LabeledList.Item label="Size">
          {claim.width} x {claim.height}
        </LabeledList.Item>
        <LabeledList.Item label="X">
          {claim.x} to {claim.x + claim.width - 1}
        </LabeledList.Item>
        <LabeledList.Item label="Y">
          {claim.y} to {claim.y + claim.height - 1}
        </LabeledList.Item>
        <LabeledList.Item label="Players">
          <Box color={claim.players > 0 ? 'good' : 'label'}>
            {claim.players}
          </Box>
        </LabeledList.Item>
        {root.depth === 1 ? (
          <LabeledList.Item label="Level">z{levels[0]?.z}</LabeledList.Item>
        ) : (
          levels.map((level) => (
            <LabeledList.Item key={level.index} label={`Level ${level.index}`}>
              <Stack align="center">
                <Stack.Item grow>
                  {level.name} (z{level.z})
                </Stack.Item>
                <Stack.Item>
                  <Button
                    compact
                    icon="arrow-right-to-bracket"
                    tooltip="Jump to the middle of this level"
                    onClick={() => jump(level.index)}
                  />
                </Stack.Item>
              </Stack>
            </LabeledList.Item>
          ))
        )}
      </LabeledList>
      {claim.kind === 'releasing' && (
        <NoticeBox info mt={1}>
          The space returns to the pool when the scrub is done.
        </NoticeBox>
      )}
      {claim.kind === 'orphan' && (
        <NoticeBox danger mt={1}>
          Nothing owns this claim, so it is a leak. Reclaiming deletes
          everything inside it and gives the space back.
        </NoticeBox>
      )}
      <Stack mt={1} wrap>
        {root.depth === 1 && (
          <Stack.Item>
            <Button
              icon="arrow-right-to-bracket"
              color="blue"
              onClick={() => jump(1)}
            >
              Jump
            </Button>
          </Stack.Item>
        )}
        {claim.kind === 'flat' && (
          <Stack.Item>
            <Button
              icon="trash"
              color="red"
              onClick={() => act('delete', { kind: claim.kind, id: claim.id })}
            >
              Delete
            </Button>
          </Stack.Item>
        )}
        {claim.kind === 'stack' && (
          <Stack.Item>
            <Button
              icon="trash"
              color="red"
              tooltip="Unloads this planetary landing site"
              onClick={() => act('delete', { kind: claim.kind, id: claim.id })}
            >
              Unload
            </Button>
          </Stack.Item>
        )}
        {claim.kind === 'orphan' && (
          <Stack.Item>
            <Button
              icon="recycle"
              color="orange"
              onClick={() =>
                act('reclaim', { root: root.id, x: claim.x, y: claim.y })
              }
            >
              Reclaim
            </Button>
          </Stack.Item>
        )}
      </Stack>
    </>
  );
};
