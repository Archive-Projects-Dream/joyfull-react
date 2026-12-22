// [HORIZON-EDIT] spaceport-ui
import { useState } from 'react';
import type { BooleanLike } from 'tgui-core/react';
import { useBackend } from '../../backend';
import {
  DeckPlan,
  type Fittings,
  type Hull,
  selectedRoom,
} from './Spaceport/DeckPlan';
import { type Dock, fitsDock, Terminal } from './Spaceport/Terminal';

type Data = {
  models: Hull[];
  docks: Dock[];
  busy: BooleanLike;
  balance: number | null;
  yours?: { name: string; ship: string; lift?: string | null }[];
};

export function Shipyard() {
  const { data } = useBackend<Data>();
  const { models = [], balance, yours = [] } = data;
  const [model, setModel] = useState('');
  const hull = models.find((item) => item.id === model) || models[0];

  return (
    <Terminal
      title="Shipyard"
      status={
        balance == null ? (
          'ID required'
        ) : (
          <>
            Account <strong>{balance} cr</strong>
          </>
        )
      }
    >
      {hull ? (
        <ShipyardOrder key={hull.id} hull={hull} onPickModel={setModel} />
      ) : (
        <div className="Spaceport__empty">No hulls available.</div>
      )}
    </Terminal>
  );
}

function ShipyardOrder(props: {
  hull: Hull;
  onPickModel: (id: string) => void;
}) {
  const { hull, onPickModel } = props;
  const { data, act } = useBackend<Data>();
  const { models = [], balance, busy, docks = [], yours = [] } = data;
  const [slotId, setSlot] = useState('');
  const [fittings, setFittings] = useState<Fittings>({});
  const [dockId, setDock] = useState('');
  const slot =
    hull.sections.find((item) => item.id === slotId) || hull.sections[0];
  const room = slot && selectedRoom(slot, fittings);
  const dock = docks.find((item) => item.id === dockId);
  const dockBlocked = !!dockId && (!dock?.available || !fitsDock(hull, dock));
  const restriction = busy
    ? 'Port busy'
    : balance == null
      ? 'Linked ID required'
      : dockBlocked
        ? 'Select another hangar'
        : balance < hull.cost
          ? 'Insufficient funds'
          : '';

  return (
    <>
      <main className="Spaceport__layout Spaceport__layout--shipyard">
        <aside className="Spaceport__sidebar">
          <div className="Spaceport__label">Available vessels</div>
          <div className="Spaceport__scroll">
            {models.map((item) => (
              <button
                className="Spaceport__row Spaceport__vessel"
                type="button"
                key={item.id}
                aria-pressed={item.id === hull.id}
                onClick={() => onPickModel(item.id)}
              >
                <strong>{item.name}</strong>
                <small>
                  {item.width} × {item.height} · {item.cost} cr
                </small>
              </button>
            ))}
          </div>
          <div className="Spaceport__delivery">
            <label className="Spaceport__label" htmlFor="shipyard-delivery">
              Delivery hangar
            </label>
            <select
              id="shipyard-delivery"
              value={dockId}
              onChange={(event) => setDock(event.target.value)}
            >
              <option value="">Automatic assignment</option>
              {dockId && !dock && (
                <option value={dockId} disabled>
                  Hangar unavailable
                </option>
              )}
              {docks.map((item) => {
                const fits = fitsDock(hull, item);
                let note = '';
                if (!item.available) {
                  note = item.ship ? ' · Occupied' : ' · Reserved';
                } else if (!fits) {
                  note = ' · Too small';
                }
                return (
                  <option
                    key={item.id}
                    value={item.id}
                    disabled={!item.available || !fits}
                  >
                    {item.name} · {item.width}×{item.height}
                    {note}
                  </option>
                );
              })}
            </select>
            <small>Collect your ship via the assigned lift.</small>
          </div>
          {yours.length > 0 && (
            <div className="Spaceport__delivery">
              <div className="Spaceport__label">Your vessels</div>
              {yours.map((item) => (
                <div className="Spaceport__owned" key={item.name}>
                  <strong>{item.ship}</strong>
                  <small>
                    {item.name}
                    {item.lift != null && ` · Lift ${item.lift}`}
                  </small>
                </div>
              ))}
            </div>
          )}
        </aside>
        <section className="Spaceport__content Spaceport__hull">
          <div className="Spaceport__heading">
            <h2>{hull.name}</h2>
            <small>{hull.width} × {hull.height}</small>
          </div>
          <DeckPlan
            hull={hull}
            fittings={fittings}
            active={slot?.id}
            onPick={setSlot}
          />
          {slot && room ? (
            <div className="Spaceport__fittings">
              <div className="Spaceport__rooms">
                {hull.sections.map((item) => (
                  <button
                    key={item.id}
                    type="button"
                    className="Spaceport__room-tab"
                    onClick={() => setSlot(item.id)}
                    aria-pressed={slot.id === item.id}
                  >
                    <small>{item.name}</small>
                    <strong>{selectedRoom(item, fittings).name}</strong>
                  </button>
                ))}
              </div>
              <div className="Spaceport__variants">
                {slot.options.map((option) => (
                  <button
                    type="button"
                    key={option.id}
                    aria-pressed={room.id === option.id}
                    title={[option.description, ...option.jobs]
                      .filter(Boolean)
                      .join('\n')}
                    onClick={() =>
                      setFittings({ ...fittings, [slot.id]: option.id })
                    }
                  >
                    {option.name}
                  </button>
                ))}
              </div>
              <small className="Spaceport__fitting-note">
                {room.description}
                {room.jobs.length > 0 && (
                  <span>{room.jobs.join(' · ')}</span>
                )}
              </small>
            </div>
          ) : (
            <small>Fixed layout</small>
          )}
        </section>
      </main>
      <footer className="Spaceport__footer">
        <div className="Spaceport__summary">
          <small>Total</small>
          <strong>{hull.cost} cr</strong>
          {balance != null && balance >= hull.cost && (
            <small>After purchase {balance - hull.cost} cr</small>
          )}
        </div>
        <div className="Spaceport__action">
          {!!restriction && (
            <small className="Spaceport__notice" role="status">
              {restriction}
            </small>
          )}
          <button
            type="button"
            className="Spaceport__primary"
            disabled={!!restriction}
            onClick={() =>
              act('purchase', {
                model: hull.id,
                fittings,
                dock: dockId || null,
              })
            }
          >
            Purchase ship <span aria-hidden="true">→</span>
          </button>
        </div>
      </footer>
    </>
  );
}
// [/HORIZON-EDIT]
