import { useBackend } from '../../backend';
import { Window } from '../../layouts';
import '../styles/OrbitalMap.scss';

type Flag = boolean | number;
type ArchiveRow = {
  sequence: number;
  time: string;
  kind: 'crew' | 'fleet' | 'beam' | 'event';
  direction?: string;
  frequency?: number;
  bearing?: string;
  version?: number;
  locked: Flag;
  text?: string;
  source?: string;
  faction?: string;
};

export type ArchiveData = {
  authorized: Flag;
  hasRecorder: Flag;
  recording: Flag;
  localMedia?: string | null;
  recoveredMedia?: string | null;
  keyLabel?: string | null;
  keySerial?: string | null;
  recovered: Flag;
  filter: string;
  source?: string | null;
  fault: Flag;
  capacity: number;
  used: number;
  history?: { rows: ArchiveRow[]; total: number; page: number; pageSize: number } | null;
};

const kinds = { crew: 'Crew', fleet: 'Fleet', beam: 'Tightbeam', event: 'System' };

export function ArchivePanel({ data, act }: {
  data: ArchiveData;
  act: (action: string, params: Record<string, unknown>) => void;
}) {
  const { history, authorized, recovered, hasRecorder } = data;
  const totalPages = Math.max(1, Math.ceil((history?.total ?? 0) / (history?.pageSize ?? 40)));
  return (
    <section className="orbital-hardware ship-archive" aria-label="Black Box archive">
      <header className="orbital-hud-heading"><h2>Black Box / Archive</h2></header>
      <div className="archive-status">
        {!!hasRecorder && (
          <div className="orbital-device">
            <div className="orbital-device-header">
              <strong>Onboard recorder</strong>
              <span className={data.recording ? 'is-live' : 'is-warning'}>
                {data.recording ? 'REC' : 'REC OFF'} · {data.localMedia ?? 'Empty'}
              </span>
            </div>
            {!data.recording && <small className="is-warning">External transmission blocked</small>}
            <small>Insert or release the local cartridge at the recorder.</small>
          </div>
        )}
        <div className="orbital-device">
          <div className="orbital-device-header">
            <strong>Recovered cartridge</strong>
            <span>{data.recoveredMedia ?? 'Empty slot'}</span>
            <button type="button" disabled={!authorized || !data.recoveredMedia}
              onClick={() => act('archive_eject_media', { serial: data.recoveredMedia })}>Eject cartridge</button>
          </div>
          {!!hasRecorder && (
            <div className="orbital-device-header">
              <button type="button" disabled={!authorized} aria-pressed={!recovered}
                onClick={() => act('archive_source', { recovered: 0 })}>Onboard</button>
              <button type="button" disabled={!authorized} aria-pressed={!!recovered}
                onClick={() => act('archive_source', { recovered: 1 })}>Recovered</button>
            </div>
          )}
        </div>
      </div>
      <div className="orbital-device">
        <div className="orbital-device-header">
          <strong>Reader key</strong>
          <span>{data.keyLabel ?? 'No key'}</span>
          <button type="button" disabled={!authorized || !data.keySerial}
            onClick={() => act('archive_eject_key', { serial: data.keySerial })}>Eject key</button>
        </div>
        <small>{data.keySerial ?? 'Use a physical fleet key on the terminal.'}</small>
        <small className={authorized ? 'is-live' : 'is-warning'}>
          {authorized ? 'Command ID verified' : 'Command ID required'}
        </small>
      </div>
      {!!authorized && (
        <>
          <div className="archive-list-header">
            <strong>{data.source ?? 'No cartridge'}</strong>
            {!!data.source && (
              <span className={data.fault ? 'is-warning' : ''}>
                {data.used} / {data.capacity}{data.fault ? ' · Read only / storage fault' : ''}
              </span>
            )}
            <label>
              <span>Type </span>
              <select aria-label="Archive record type" value={data.filter ?? 'all'}
                onChange={(event) => act('archive_filter', { filter: event.target.value })}>
                <option value="all">All events</option>
                {Object.entries(kinds).map(([id, name]) => <option value={id} key={id}>{name}</option>)}
              </select>
            </label>
          </div>
          {!history?.rows?.length && <p>{data.source ? 'No records available.' : 'Insert a cartridge to read the archive.'}</p>}
          {(history?.rows ?? []).map((row) => (
            <div key={row.sequence} className={'archive-entry' + (row.locked ? ' archive-locked' : '')}>
              <time>{row.time}</time>
              <div>
                <strong className={'archive-kind archive-' + row.kind}>
                  {kinds[row.kind]}{row.direction ? ' · ' + row.direction : ''}
                </strong>
                <small>
                  {row.frequency != null ? (row.frequency / 10).toFixed(1) + ' MHz' : row.bearing}
                  {row.version != null ? ' · v' + row.version : ''}
                </small>
              </div>
              <div className="archive-message">
                {row.locked ? 'Encrypted packet · sender unknown' : (
                  <>{row.source && <strong>{row.source} · </strong>}{row.text}</>
                )}
              </div>
              <span className={row.locked ? 'is-warning' : 'is-live'}>
                {row.locked ? 'Locked' : row.version != null ? (row.faction ?? '') + ' · Read' : 'Record'}
              </span>
            </div>
          ))}
          {!!history && (
            <div className="archive-list-header">
              <span>{history.total} records · {history.page + 1} / {totalPages}</span>
              <div>
                <button type="button" disabled={!history.page}
                  onClick={() => act('archive_page', { page: history.page - 1 })}>Newer</button>
                <button type="button" disabled={history.page + 1 >= totalPages}
                  onClick={() => act('archive_page', { page: history.page + 1 })}>Older</button>
              </div>
            </div>
          )}
        </>
      )}
    </section>
  );
}

export function ShipArchive() {
  const { data, act } = useBackend<ArchiveData>();
  return (
    <Window width={700} height={540} theme="Orbital_Map">
      <Window.Content scrollable>
        <div className="orbital-layout-3d orbital-local-instrument">
          <ArchivePanel data={data} act={act} />
        </div>
      </Window.Content>
    </Window>
  );
}
