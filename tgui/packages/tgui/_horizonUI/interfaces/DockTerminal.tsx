import { useState } from 'react';
import { toMerged } from 'es-toolkit';
import { Color } from 'tgui-core/color';
import {
  Box,
  Button,
  Icon,
  NoticeBox,
  Section,
  Stack,
  StyleableSection,
  Tabs,
} from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';

import { useBackend } from '../../backend';
import { Window } from '../../layouts';

// ---------------------------------------------------------------------------
// Data contracts (latejoin_menu.dm ui_data / ui_static_data)
// ---------------------------------------------------------------------------

type Role = {
  name: string;
  job: string;
  slots: number;
  officer: BooleanLike;
};

type Ship = {
  id: string;
  name: string;
  memo: string | null;
  dock: string | null;
  roles: Role[];
};

type Claimable = {
  id: string;
  name: string;
  desc: string | null;
  crew: number;
  width: number;
  height: number;
  claimed: BooleanLike;
  available: BooleanLike;
};

type Dock = {
  id: string;
  name: string;
  width: number;
  height: number;
  ship: string | null;
  available: BooleanLike;
};

type Job = {
  unavailable_reason: string | null;
  command: BooleanLike;
  open_slots: number;
  used_slots: number;
  prioritized: BooleanLike;
  description: string;
  jobIcon: string;
};

type Department = {
  color: string;
  jobs: Record<string, Job>;
  open_slots: number;
};

type Data = {
  departments: Record<string, Department>;
  departments_static: Record<string, Department>;
  shuttle_status?: string;
  round_duration: string;
  disable_jobs_for_non_observers: BooleanLike;
  outpost?: string;
  outpost_job: string;
  outpost_open: BooleanLike;
  ships?: Ship[];
  claimable?: Claimable[];
  docks?: Dock[];
};

// ---------------------------------------------------------------------------
// Ships tab
// ---------------------------------------------------------------------------

function ClaimCard(props: { model: Claimable }) {
  const { act } = useBackend<Data>();
  const { model } = props;
  const free = !!model.available && !model.claimed;

  return (
    <Section
      title={
        <Box inline color={model.available ? 'white' : 'label'}>
          <Icon name="rocket" mr={1} />
          {model.name}
        </Box>
      }
    >
      <Stack vertical fill height="100%">
        <Stack.Item grow>
          <Box color="label" fontSize="12px" minHeight="48px">
            {model.desc}
          </Box>
          <Box mt={1} fontSize="11px" color="label">
            <Icon name="users" mr={0.5} />
            {model.crew} bunks
            <Icon name="expand" ml={2} mr={0.5} />
            {model.width}&times;{model.height}
          </Box>
        </Stack.Item>
        <Stack.Item>
          <Button
            fluid
            icon="sign-in-alt"
            color="good"
            textAlign="center"
            disabled={!free}
            tooltip={
              model.claimed
                ? 'You already took a ship this round'
                : model.available
                  ? 'Spawn this ship in a free hangar and take command'
                  : 'No hangar can take this hull right now'
            }
            onClick={() => act('claim_ship', { model: model.id })}
          >
            Take command
          </Button>
        </Stack.Item>
      </Stack>
    </Section>
  );
}

function ShipCard(props: { ship: Ship }) {
  const { act } = useBackend<Data>();
  const { ship } = props;
  const roles = ship.roles || [];

  return (
    <Section
      title={
        <Box inline>
          <Icon name="user-astronaut" mr={1} />
          {ship.name}
        </Box>
      }
      buttons={
        ship.dock ? (
          <Box color="label" fontSize="11px" mr={1}>
            <Icon name="warehouse" mr={0.5} />
            {ship.dock}
          </Box>
        ) : undefined
      }
    >
      {ship.memo && (
        <Box italic color="label" mb={1}>
          &ldquo;{ship.memo}&rdquo;
        </Box>
      )}
      <Stack wrap>
        {roles.map((role) => (
          <Stack.Item key={role.name} grow basis="46%">
            <Button
              fluid
              color={role.officer ? 'blue' : undefined}
              disabled={role.slots <= 0}
              tooltip={
                role.slots <= 0
                  ? 'No slots open on this role'
                  : `Spawns as ${role.job}`
              }
              onClick={() =>
                act('join_ship', { ship: ship.id, role: role.name })
              }
            >
              <Box>
                {role.officer && <Icon name="star" mr={0.5} />}
                {role.name}
              </Box>
              <Box fontSize="10px" color="label" textAlign="right">
                {role.slots} open
              </Box>
            </Button>
          </Stack.Item>
        ))}
      </Stack>
    </Section>
  );
}

function ShipsTab(props: { data: Data }) {
  const { act } = useBackend<Data>();
  const { data } = props;
  const claimable = data.claimable || [];
  const ships = data.ships || [];
  const docks = data.docks || [];

  return (
    <Stack vertical fill>
      <Stack.Item>
        <Section
          title={
            <Box inline>
              <Icon name="rocket" mr={1} />
              Take command of a new ship
            </Box>
          }
        >
          <Stack>
            {claimable.slice(0, 3).map((model) => (
              <Stack.Item key={model.id} grow basis="32%">
                <ClaimCard model={model} />
              </Stack.Item>
            ))}
          </Stack>
          {claimable.length > 3 && (
            <Stack mt={1}>
              {claimable.slice(3, 6).map((model) => (
                <Stack.Item key={model.id} grow basis="32%">
                  <ClaimCard model={model} />
                </Stack.Item>
              ))}
            </Stack>
          )}
          <Box mt={1} color="label" fontSize="11px">
            Free at the dock terminal: one ship per crew per round. Larger
            hulls are sold at the shipyard console on the outpost.
          </Box>
        </Section>
      </Stack.Item>
      <Stack.Item>
        <Section
          title={
            <Box inline>
              <Icon name="users" mr={1} />
              Join a crew
              <Box inline color="label" ml={1} fontSize="12px">
                ({ships.length} {ships.length === 1 ? 'ship' : 'ships'}{' '}
                recruiting)
              </Box>
            </Box>
          }
        >
          {ships.length === 0 ? (
            <Box color="label" textAlign="center" my={2}>
              <Icon name="ghost" size={2} mb={1} />
              <br />
              No ships are recruiting right now. Take command of your own
              above, or arrive at the outpost.
            </Box>
          ) : (
            <Stack vertical>
              {ships.map((ship) => (
                <Stack.Item key={ship.id}>
                  <ShipCard ship={ship} />
                </Stack.Item>
              ))}
            </Stack>
          )}
        </Section>
      </Stack.Item>
      <Stack.Item>
        <Section
          title={
            <Box inline>
              <Icon name="warehouse" mr={1} />
              Hangars
            </Box>
          }
        >
          <Stack wrap>
            {docks.map((dock) => (
              <Stack.Item key={dock.id} grow basis="30%">
                <Box
                  p={0.5}
                  style={{
                    background: 'rgba(255, 255, 255, 0.05)',
                    borderRadius: '4px',
                  }}
                  fontSize="11px"
                >
                  <Box color={dock.available ? 'good' : 'label'}>
                    <Icon name="circle" mr={0.5} />
                    {dock.name}
                  </Box>
                  <Box color="label">
                    {dock.width}&times;{dock.height}
                    {dock.ship ? ` - ${dock.ship}` : ' - free'}
                  </Box>
                </Box>
              </Stack.Item>
            ))}
          </Stack>
        </Section>
      </Stack.Item>
      <Stack.Item>
        <Section
          title={
            <Box inline>
              <Icon name="building" mr={1} />
              {data.outpost}
            </Box>
          }
        >
          <Button
            icon="door-open"
            color="average"
            disabled={!data.outpost_open}
            tooltip={
              data.outpost_open
                ? 'Arrive at the outpost with a general-access position'
                : 'The outpost is not accepting arrivals right now'
            }
            onClick={() => act('join_outpost')}
          >
            Arrive at the outpost
          </Button>
        </Section>
      </Stack.Item>
    </Stack>
  );
}

// ---------------------------------------------------------------------------
// Jobs tab (station jobs, JobSelection layout)
// ---------------------------------------------------------------------------

function JobEntry(props: {
  jobName: string;
  job: Job;
  department: Department;
  onClick: () => void;
}) {
  const { jobName, job, department, onClick } = props;

  return (
    <Button
      fluid
      style={{
        backgroundColor: job.unavailable_reason
          ? '#949494'
          : job.prioritized
            ? '#16fc0f'
            : Color.fromHex(department.color).darken(10).toString(),
        color: job.unavailable_reason
          ? '#616161'
          : Color.fromHex(department.color).darken(90).toString(),
        fontSize: '1.1rem',
        cursor: job.unavailable_reason ? 'initial' : 'pointer',
      }}
      tooltip={
        job.unavailable_reason ||
        (job.prioritized ? (
          <>
            <p style={{ marginTop: '0px' }}>
              <b>The HoP wants more people in this job!</b>
            </p>
            {job.description}
          </>
        ) : (
          job.description
        ))
      }
      tooltipPosition="top"
      onClick={() => {
        !job.unavailable_reason && onClick();
      }}
    >
      <Stack fill>
        {job.jobIcon && (
          <Stack.Item>
            <Icon name={job.jobIcon} />
          </Stack.Item>
        )}
        <Stack.Item grow>
          {job.command ? <b>{jobName}</b> : jobName}
        </Stack.Item>
        <Stack.Item>
          <span style={{ whiteSpace: 'nowrap' }}>
            {job.used_slots} / {job.open_slots}
          </span>
        </Stack.Item>
      </Stack>
    </Button>
  );
}

function DepartmentEntry(props: {
  name: string;
  department: Department;
  onClick: (job: string) => void;
}) {
  const { name, department, onClick } = props;

  return (
    <Box minWidth="30%">
      <StyleableSection
        title={
          <>
            {name}
            <span
              style={{
                fontSize: '1rem',
                whiteSpace: 'nowrap',
                position: 'absolute',
                right: '1em',
                color: Color.fromHex(department.color).darken(60).toString(),
              }}
            >
              {department.open_slots +
                (department.open_slots === 1 ? ' slot' : ' slots') +
                ' available'}
            </span>
          </>
        }
        style={{
          backgroundColor: department.color,
          marginBottom: '1em',
          breakInside: 'avoid-column',
        }}
        titleStyle={{
          'border-bottom-color': Color.fromHex(department.color)
            .darken(50)
            .toString(),
        }}
        textStyle={{
          color: Color.fromHex(department.color).darken(80).toString(),
        }}
      >
        <Stack vertical>
          {Object.entries(department.jobs).map(([jobName, job]) => (
            <Stack.Item key={jobName}>
              <JobEntry
                jobName={jobName}
                job={job}
                department={department}
                onClick={() => onClick(jobName)}
              />
            </Stack.Item>
          ))}
        </Stack>
      </StyleableSection>
    </Box>
  );
}

function JobsTab(props: { data: Data }) {
  const { act, data } = useBackend<Data>();
  if (!data?.departments_static) {
    return null;
  }
  const departments: Record<string, Department> = toMerged(
    data.departments,
    data.departments_static,
  );

  return (
    <Section fill scrollable>
      <Box mb={1} color="label">
        Station positions arrive through the {data.outpost} dock terminal.
      </Box>
      <Box style={{ columns: '20em' }}>
        {Object.entries(departments).map(([name, department]) => (
          <DepartmentEntry
            key={name}
            name={name}
            department={department}
            onClick={(job) => act('select_job', { job })}
          />
        ))}
      </Box>
    </Section>
  );
}

// ---------------------------------------------------------------------------
// Root
// ---------------------------------------------------------------------------

export function DockTerminal(props) {
  const { data } = useBackend<Data>();
  const [tab, setTab] = useState(1);

  return (
    <Window width={900} height={680} title="Dock terminal">
      <Window.Content scrollable>
        {data.shuttle_status && <NoticeBox info>{data.shuttle_status}</NoticeBox>}
        <Tabs>
          <Tabs.Tab
            selected={tab === 1}
            icon="rocket"
            onClick={() => setTab(1)}
          >
            Ships
          </Tabs.Tab>
          <Tabs.Tab
            selected={tab === 2}
            icon="briefcase"
            onClick={() => setTab(2)}
          >
            Outpost jobs
          </Tabs.Tab>
        </Tabs>
        {tab === 1 ? <ShipsTab data={data} /> : <JobsTab data={data} />}
      </Window.Content>
    </Window>
  );
}
