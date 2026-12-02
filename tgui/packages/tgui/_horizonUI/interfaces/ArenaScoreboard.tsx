import { Box, Section, Stack, Table } from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';

import { useBackend } from '../../backend';
import { Window } from '../../layouts';

type Member = {
  name: string;
  kills: number;
  deaths: number;
  alive: BooleanLike;
  playing: BooleanLike;
};

type Team = {
  id: string;
  name: string;
  wins: number;
  round_kills: number;
  members: Member[];
};

type Data = {
  stage: string;
  time_left: number;
  round: number;
  rounds: number;
  draws: number;
  map: string | null;
  teams: Team[];
};

const TEAM_COLORS: Record<string, string> = {
  red: 'bad',
  blue: 'blue',
};

const formatTime = (deciseconds: number) => {
  const total = Math.ceil(deciseconds / 10);
  const minutes = Math.floor(total / 60);
  const seconds = total % 60;
  return `${minutes}:${seconds < 10 ? '0' : ''}${seconds}`;
};

export const ArenaScoreboard = () => {
  const { data } = useBackend<Data>();
  const { round, rounds, draws, map, stage, time_left, teams } = data;

  return (
    <Window title="Arena" width={620} height={520}>
      <Window.Content scrollable>
        <Stack vertical>
          <Stack.Item>
            <Section
              title={`Round ${round}/${rounds}${map ? `, ${map}` : ''}`}
              buttons={
                stage === 'active' || stage === 'prep' ? (
                  <Box>{formatTime(time_left)}</Box>
                ) : null
              }
            >
              <Stack textAlign="center" fontSize="2em">
                {teams.map((team, index) => (
                  <Stack.Item key={team.id} grow basis={0}>
                    <Box color={TEAM_COLORS[team.id]}>
                      {team.name} {team.wins}
                    </Box>
                    {index === 0 && (
                      <Box fontSize="0.4em" color="label">
                        draws: {draws}
                      </Box>
                    )}
                  </Stack.Item>
                ))}
              </Stack>
            </Section>
          </Stack.Item>
          {teams.map((team) => (
            <Stack.Item key={team.id}>
              <Section
                title={<Box color={TEAM_COLORS[team.id]}>{team.name}</Box>}
                buttons={<Box>Kills in the round: {team.round_kills}</Box>}
              >
                <Table>
                  <Table.Row header>
                    <Table.Cell>Player</Table.Cell>
                    <Table.Cell collapsing>Kills</Table.Cell>
                    <Table.Cell collapsing>Deaths</Table.Cell>
                  </Table.Row>
                  {team.members.map((member) => (
                    <Table.Row key={member.name}>
                      <Table.Cell
                        color={
                          member.playing && !member.alive ? 'grey' : undefined
                        }
                      >
                        {member.name}
                      </Table.Cell>
                      <Table.Cell collapsing>{member.kills}</Table.Cell>
                      <Table.Cell collapsing>{member.deaths}</Table.Cell>
                    </Table.Row>
                  ))}
                </Table>
              </Section>
            </Stack.Item>
          ))}
        </Stack>
      </Window.Content>
    </Window>
  );
};
