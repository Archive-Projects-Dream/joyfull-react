// [HORIZON-EDIT] spaceport-ui
import { useEffect, useState } from 'react';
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
      title="Arrivals"
      status={data.round_duration ? 'Shift · ' + data.round_duration : ''}
      tabs={
        <>
          <button
            type="button"
            aria-pressed={page === 'crews'}
            onClick={() => setPage('crews')}
          >
            Crews · {ships.length}
          </button>
          <button
            type="button"
            aria-pressed={page === 'docks'}
            onClick={() => setPage('docks')}
          >
            Docks · {docks.length}
          </button>
          <button
            type="button"
            className="Spaceport__end"
            onClick={() => setPage('jobs')}
          >
            Other jobs →
          </button>
        </>
      }
    >
      {(locked || !!data.shuttle_status) && (
        <div className="Spaceport__warning" role="status">
          {locked ? 'Arrivals suspended.' : data.shuttle_status}
        </div>
      )}
      <main className="Spaceport__layout">
        <aside className="Spaceport__sidebar">
          <div className="Spaceport__label">Arrival point</div>
          <button
            type="button"
            className="Spaceport__row Spaceport__vessel"
            aria-pressed={!shipId && page === 'crews'}
            onClick={() => {
              setShip('');
              setTitle('');
              setPage('crews');
            }}
          >
            <strong>{outpost || 'Outpost'}</strong>
            <small>{outpost_job || 'Assistant'}</small>
          </button>
          <div className="Spaceport__label">Recruiting vessels</div>
          <div className="Spaceport__scroll">
            {ships.map((vessel) => (
              <button
                type="button"
                className="Spaceport__row Spaceport__vessel"
                key={vessel.id}
                aria-pressed={ship?.id === vessel.id && page === 'crews'}
                onClick={() => {
                  if (shipId !== vessel.id) {
                    setShip(vessel.id);
                    setTitle('');
                  }
                  setPage('crews');
                }}
              >
                <strong>{vessel.name}</strong>
                <small>
                  {vessel.roles.reduce((n, item) => n + item.slots, 0)} open
                  {vessel.dock ? ' · ' + vessel.dock : ''}
                </small>
              </button>
            ))}
            {!ships.length && <small>No ships recruiting.</small>}
          </div>
        </aside>
        {page === 'docks' ? (
          <section className="Spaceport__content">
            <div className="Spaceport__heading">
              <h2>Hangars</h2>
              <small>{outpost}</small>
            </div>
            <small>Reach your ship via the assigned lift.</small>
            <DockList docks={docks} />
          </section>
        ) : ship ? (
          <section className="Spaceport__content">
            <div className="Spaceport__heading">
              <h2>{ship.name}</h2>
              <small>{ship.dock || 'Away from port'}</small>
            </div>
            {ship.memo && <p className="Spaceport__memo">{ship.memo}</p>}
            <div className="Spaceport__label">Open roles</div>
            <div className="Spaceport__scroll">
              {ship.roles.map((item) => (
                <button
                  type="button"
                  className="Spaceport__row Spaceport__role"
                  key={item.name}
                  aria-pressed={item.name === title}
                  disabled={item.slots <= 0}
                  onClick={() => setTitle(item.name)}
                >
                  <strong>{item.name}</strong>
                  {!!item.officer && (
                    <small className="Spaceport__officer">Officer</small>
                  )}
                  {item.name !== item.job && <small>{item.job}</small>}
                  <span>{item.slots} open</span>
                </button>
              ))}
            </div>
          </section>
        ) : (
          <section className="Spaceport__content Spaceport__welcome">
            <h2>{outpost || 'Outpost'}</h2>
            <p>
              {shipId
                ? 'Vessel unavailable. Choose another destination.'
                : 'Wake up at the outpost or select a vessel to join its crew.'}
            </p>
            <small>Buy ships at the sales terminal.</small>
          </section>
        )}
      </main>
      {page === 'crews' && (
        <footer className="Spaceport__footer">
          {ship ? (
            <>
              <p className="Spaceport__role-summary">
                {role && role.slots > 0
                  ? description || role.name
                  : title
                    ? 'Role unavailable.'
                    : 'Select a role.'}
              </p>
              <button
                type="button"
                className="Spaceport__primary"
                disabled={!role || role.slots <= 0 || locked}
                onClick={() => act('join_ship', { ship: ship.id, role: title })}
              >
                {role ? 'Board as ' + role.name : 'Board vessel'}
                <span aria-hidden="true">→</span>
              </button>
            </>
          ) : (
            <>
              <p className="Spaceport__role-summary">
                {shipId
                  ? 'Select the outpost or another vessel.'
                  : outpost_open
                    ? outpost_job
                    : 'Outpost unavailable.'}
              </p>
              <button
                type="button"
                className="Spaceport__primary"
                disabled={locked || !outpost_open || !!shipId}
                onClick={() => act('join_outpost')}
              >
                Join outpost <span aria-hidden="true">→</span>
              </button>
            </>
          )}
        </footer>
      )}
    </Terminal>
  );
}
// [/HORIZON-EDIT]
