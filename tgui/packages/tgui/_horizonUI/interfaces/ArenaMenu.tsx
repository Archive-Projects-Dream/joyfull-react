import { Box, Button, NoticeBox, ProgressBar, Section, Stack } from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';

import { useBackend } from '../../backend';
import { Window } from '../../layouts';

type Team = {
  id: string;
  name: string;
  count: number;
  closed: BooleanLike;
};

type ArenaClass = {
  id: string;
  name: string;
  desc: string;
};

type Data = {
  stage: string;
  time_left: number;
  round: number;
  rounds: number;
  team: string | null;
  class: string | null;
  ctf: BooleanLike;
  can_pick_class: BooleanLike;
  can_enter: BooleanLike;
  switch_team: string | null;
  can_switch_team: BooleanLike;
  switch_team_count: number;
  teams: Team[];
  classes: ArenaClass[];
};

const TEAM_COLORS: Record<string, string> = {
  red: 'bad',
  blue: 'blue',
};

const PREP_TIME = 100;

export const ArenaMenu = () => {
  const { data } = useBackend<Data>();
  const { team, can_pick_class, can_enter } = data;

  return (
    <Window title="Arena" width={460} height={team ? 420 : 260}>
      <Window.Content scrollable>
        <Stack vertical fill>
          <Stack.Item>
            <Status />
          </Stack.Item>
          <Stack.Item grow>
            {!team && <TeamStep />}
            {!!team && !!can_pick_class && <ClassStep />}
            {!!team && !can_pick_class && !!can_enter && <EnterStep />}
            {!!team && !can_pick_class && !can_enter && <QueueStep />}
          </Stack.Item>
        </Stack>
      </Window.Content>
    </Window>
  );
};

const Status = () => {
  const { data } = useBackend<Data>();
  const { stage, time_left, round, rounds } = data;
  const seconds = Math.ceil(time_left / 10);

  if (stage === 'prep') {
    return (
      <Section title={`Round ${round}/${rounds}`}>
        <ProgressBar
          value={time_left}
          minValue={0}
          maxValue={PREP_TIME}
          color="average"
        >
          Preparation ends in {seconds} s
        </ProgressBar>
      </Section>
    );
  }
  if (stage === 'active') {
    return (
      <Section title={`Round ${round}/${rounds}`}>
        The fight is on. New players enter during the next preparation.
      </Section>
    );
  }
  return (
    <Section title="Arena">
      {stage === 'over'
        ? 'The series is over.'
        : 'The next round starts soon.'}
    </Section>
  );
};

const TeamStep = () => {
  const { act, data } = useBackend<Data>();
  return (
    <Section title="Choose a team">
      <Stack>
        {data.teams.map((team) => (
          <Stack.Item key={team.id} grow basis={0}>
            <Button
              fluid
              textAlign="center"
              color={TEAM_COLORS[team.id]}
              disabled={!!team.closed}
              onClick={() => act('join_team', { team: team.id })}
            >
              <Box fontSize="1.4em" py={1}>
                {team.name}
              </Box>
              <Box>{team.count} players</Box>
              {!!team.closed && <Box>Team is full</Box>}
            </Button>
          </Stack.Item>
        ))}
      </Stack>
    </Section>
  );
};

const ClassStep = () => {
  const { act, data } = useBackend<Data>();
  return (
    <Section title="Choose your equipment">
      <Stack vertical>
        {data.classes.map((arenaClass) => (
          <Stack.Item key={arenaClass.id}>
            <Button
              fluid
              selected={data.class === arenaClass.id}
              onClick={() => act('pick_class', { class: arenaClass.id })}
            >
              <Box bold>{arenaClass.name}</Box>
              <Box color="label">{arenaClass.desc}</Box>
            </Button>
          </Stack.Item>
        ))}
      </Stack>
    </Section>
  );
};

const EnterStep = () => {
  const { act, data } = useBackend<Data>();
  return (
    <Section title={`Team ${data.team}`}>
      <Button fluid textAlign="center" onClick={() => act('enter')}>
        Enter the arena
      </Button>
    </Section>
  );
};

const QueueStep = () => {
  const { act, data } = useBackend<Data>();
  return (
    <Stack vertical>
      <NoticeBox info>
        {data.ctf
          ? `You are in the ${data.team} team. You respawn automatically; choose your equipment at your team's beacon.`
          : `You are in the ${data.team} team. Choose a loadout at the beacon near your spawn during preparation. Changes made during a fight apply next round.`}
      </NoticeBox>
      <Section title="Team">
        <Button
          fluid
          color={TEAM_COLORS[data.switch_team || 'red']}
          disabled={!data.can_switch_team || !data.switch_team}
          onClick={() => act('switch_team', { team: data.switch_team })}
        >
          Switch to {data.switch_team} ({data.switch_team_count} players)
        </Button>
        <Box color="label">
          Teams are kept within one player of each other. Switching is locked while the fight is active.
        </Box>
      </Section>
    </Stack>
  );
};
