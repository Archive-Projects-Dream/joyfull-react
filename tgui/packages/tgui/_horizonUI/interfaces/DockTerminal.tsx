import { useEffect, useState } from 'react';
import { Icon } from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';
import { useBackend } from '../../backend';
import { JobSelection } from '../../interfaces/JobSelection';
import { type Dock, DockList, Terminal } from './Spaceport/Terminal';

type Role = {
  name: string;
  job: string;
  slots: number;
  officer: BooleanLike;
};

type Ship = {
  id: string;
  name: string;
  dock: string | null;
  memo: string;
  roles: Role[];
};

type Data = {
  outpost: string;
  outpost_job: string;
  outpost_open: BooleanLike;
  ships: Ship[];
  docks: Dock[];
  round_duration: string;
  shuttle_status?: string;
  disable_jobs_for_non_observers: BooleanLike;
  departments: Record<string, { jobs: Record<string, { jobIcon: string }> }>;
  departments_static: Record<
    string,
    { jobs: Record<string, { description: string }> }
  >;
};

export function DockTerminal() {
  const { data, act } = useBackend<Data>();
  const [page, setPage] = useState('crews');
  const [shipId, setShip] = useState('');
  const [title, setTitle] = useState('');
  const { ships = [], docks = [], outpost, outpost_job, outpost_open } = data;
  const ship = ships.find((vessel) => vessel.id === shipId);
  const role = ship?.roles.find((item) => item.name === title);
  const locked = !!data.disable_jobs_for_non_observers;
  const jobs = Object.assign(
    {},
    ...Object.values(data.departments || {}).map((dept) => dept.jobs),
  );
  const description =
    role &&
    Object.values(data.departments_static || {}).find(
      (department) => department.jobs[role.job],
    )?.jobs[role.job].description;

  useEffect(() => {
    act('ui_mounted_with_no_bluescreen');
  }, [act]);

  if (page === 'jobs') {
    return <JobSelection onBack={() => setPage('crews')} />;
  }

  return (
    <Terminal
      title="Dock terminal"
      status={`${data.round_duration} into shift`}
      tabs={
        <>
          <button
            aria-pressed={page === 'crews'}
            onClick={() => setPage('crews')}
          >
            <Icon name="users" /> Crews · {ships.length}
          </button>
          <button
            aria-pressed={page === 'docks'}
            onClick={() => setPage('docks')}
          >
            <Icon name="warehouse" /> Docks · {docks.length}
          </button>
          <button className="Spaceport__end" onClick={() => setPage('jobs')}>
            Other jobs <Icon name="chevron-right" />
          </button>
        </>
      }
    >
      {(locked || data.shuttle_status) && (
        <div className="Spaceport__warning">
          {locked
            ? 'Arrivals suspended by administration.'
            : data.shuttle_status}
        </div>
      )}
      <main>
        <aside>
          <div className="Spaceport__label">01 / Destination</div>
          <button
            className="Spaceport__primary"
            disabled={locked || !outpost_open}
            onClick={() => act('join_outpost')}
          >
            <Icon name="sign-in-alt" /> Join outpost
          </button>
          <small>
            {outpost} · {outpost_job}
            {!outpost_open && ' unavailable'}
          </small>
          <div className="Spaceport__label">Recruiting vessels</div>
          <div className="Spaceport__scroll">
            {ships.map((vessel) => (
              <button
                className="Spaceport__row"
                key={vessel.id}
                aria-pressed={ship === vessel && page === 'crews'}
                onClick={() => {
                  setShip(vessel.id);
                  setTitle('');
                  setPage('crews');
                }}
              >
                <Icon name="space-shuttle" />
                <strong>{vessel.name}</strong>
                <span>{vessel.roles.reduce((n, r) => n + r.slots, 0)}</span>
              </button>
            ))}
            {!ships.length && <p>No ships are recruiting for you right now.</p>}
          </div>
        </aside>
        {page === 'docks' ? (
          <section>
            <div className="Spaceport__label">Hangar directory</div>
            <h2>{outpost}</h2>
            <p>Use the indicated lift at the outpost to reach your ship.</p>
            <DockList docks={docks} />
          </section>
        ) : ship ? (
          <section>
            <div className="Spaceport__label">
              02 / Crew roster · {ship.dock || 'Away from port'}
            </div>
            <h2>{ship.name}</h2>
            {ship.memo && <p className="Spaceport__memo">{ship.memo}</p>}
            <div className="Spaceport__scroll">
              {ship.roles.map((item) => (
                <button
                  className="Spaceport__row"
                  key={item.name}
                  aria-pressed={item === role}
                  onClick={() => setTitle(item.name)}
                >
                  <Icon
                    name={
                      item.officer ? 'star' : jobs[item.job]?.jobIcon || 'user'
                    }
                  />
                  <strong>{item.name}</strong>
                  {item.name !== item.job && <small>{item.job}</small>}
                  <span>{item.slots} open</span>
                </button>
              ))}
            </div>
            <footer>
              <p className="Spaceport__memo">
                {role
                  ? description
                  : title
                    ? 'Role unavailable. Choose another.'
                    : 'Select a role to board.'}
              </p>
              <button
                className="Spaceport__primary"
                disabled={!role || locked}
                onClick={() => act('join_ship', { ship: ship.id, role: title })}
              >
                <Icon name="snowflake" />{' '}
                {role ? `Board as ${role.name}` : 'Board vessel'}
              </button>
            </footer>
          </section>
        ) : (
          <section className="Spaceport__welcome">
            <div className="Spaceport__label">Arrival point</div>
            <h2>{outpost}</h2>
            <p>
              {shipId
                ? 'This vessel has stopped recruiting. Select another ship or join the outpost.'
                : 'Select a recruiting vessel to see its open roles, or wake up at the outpost.'}
            </p>
            <p>
              To buy a ship, present your ID at the spaceport sales terminal.
            </p>
          </section>
        )}
      </main>
    </Terminal>
  );
}
