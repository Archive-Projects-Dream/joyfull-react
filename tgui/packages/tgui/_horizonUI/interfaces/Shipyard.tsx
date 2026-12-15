import { useState } from 'react';
import { Icon } from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';
import { useBackend } from '../../backend';
import {
  DeckPlan,
  type Fittings,
  type Hull,
  selectedRoom,
} from './Spaceport/DeckPlan';
import { type Dock, DockList, fitsDock, Terminal } from './Spaceport/Terminal';

type Data = {
  models: Hull[];
  docks: Dock[];
  busy: BooleanLike;
  balance: number | null;
};

const steps = ['Hull', 'Fit', 'Dock', 'Bill'];

export function Shipyard() {
  const { data, act } = useBackend<Data>();
  const { models = [], balance, busy, docks = [] } = data;
  const [model, setModel] = useState('');
  const [page, setPage] = useState('Hull');
  const [slotId, setSlot] = useState('');
  const [fittings, setFittings] = useState<Fittings>({});
  const [dockId, setDock] = useState('');
  const hull = models.find((item) => item.id === model) || models[0];
  const slot =
    hull?.sections.find((item) => item.id === slotId) || hull?.sections[0];
  const dock = docks.find((item) => item.id === dockId);
  const dockBlocked = dockId && (!dock?.available || !fitsDock(hull, dock));
  const restriction = busy
    ? 'Port busy'
    : balance == null
      ? 'Present linked ID'
      : dockBlocked
        ? 'Select another hangar'
        : balance < hull?.cost
          ? 'Insufficient funds'
          : '';

  function editRoom(id: string) {
    setSlot(id);
    setPage('Fit');
  }

  return (
    <Terminal
      title="Shipyard"
      status={balance == null ? 'ID required' : `Account · ${balance} cr`}
      tabs={steps.map((step, index) => (
        <button
          key={step}
          disabled={!hull || (step === 'Fit' && !slot)}
          aria-pressed={page === step}
          onClick={() => setPage(step)}
        >
          0{index + 1} / {step}
        </button>
      ))}
    >
      {!hull ? (
        <p>No hulls available.</p>
      ) : (
        <main>
          <aside>
            {page === 'Hull' && (
              <>
                <div className="Spaceport__label">Available hulls</div>
                <div className="Spaceport__scroll">
                  {models.map((item) => (
                    <button
                      className="Spaceport__row"
                      key={item.id}
                      aria-pressed={item === hull}
                      onClick={() => {
                        if (item !== hull) {
                          setModel(item.id);
                          setFittings({});
                          setDock('');
                          setSlot('');
                        }
                      }}
                    >
                      <strong>{item.name}</strong>
                      <span>{item.cost} cr</span>
                    </button>
                  ))}
                </div>
                <small>
                  {slot
                    ? 'Select a highlighted room on the deck to change it.'
                    : 'Fixed deck layout.'}
                </small>
              </>
            )}
            {page === 'Fit' && slot && (
              <>
                <div className="Spaceport__label">Room selection</div>
                <div className="Spaceport__switch">
                  {hull.sections.map((item) => (
                    <button
                      key={item.id}
                      aria-pressed={item === slot}
                      onClick={() => editRoom(item.id)}
                    >
                      {item.name}
                    </button>
                  ))}
                </div>
                <div className="Spaceport__scroll">
                  {slot.options.map((room) => (
                    <button
                      className="Spaceport__option"
                      aria-pressed={selectedRoom(slot, fittings) === room}
                      key={room.id}
                      onClick={() =>
                        setFittings({ ...fittings, [slot.id]: room.id })
                      }
                    >
                      <strong>{room.name}</strong>
                      <small>{room.description}</small>
                      {room.jobs.length > 0 && (
                        <span>{room.jobs.join(' · ')}</span>
                      )}
                    </button>
                  ))}
                </div>
              </>
            )}
            {page === 'Dock' && (
              <>
                <div className="Spaceport__label">Delivery hangar</div>
                <button
                  className="Spaceport__option"
                  aria-pressed={!dockId}
                  onClick={() => setDock('')}
                >
                  <strong>Automatic assignment</strong>
                  <small>Reserve a suitable hangar or open a new one.</small>
                </button>
                <DockList
                  docks={docks}
                  hull={hull}
                  selected={dockId}
                  onPick={setDock}
                />
              </>
            )}
            {page === 'Bill' && (
              <>
                <div className="Spaceport__label">Order summary</div>
                <div className="Spaceport__scroll">
                  <div className="Spaceport__line">
                    <strong>{hull.name}</strong>
                    <span>{hull.cost} cr</span>
                  </div>
                  {hull.sections.map((item) => {
                    const room = selectedRoom(item, fittings);
                    return (
                      <div key={item.id} className="Spaceport__line">
                        {room.name}
                        <small>Included</small>
                      </div>
                    );
                  })}
                  <div className="Spaceport__line">
                    {dockId ? dock?.name || 'Unavailable' : 'Automatic hangar'}
                  </div>
                  <div className="Spaceport__line">
                    Total<span>{hull.cost} cr</span>
                  </div>
                  {balance != null && balance >= hull.cost && (
                    <small>
                      Balance after order · {balance - hull.cost} cr
                    </small>
                  )}
                </div>
                <small>
                  Collect your ship via the assigned lift. Open recruitment at
                  its cryo console.
                </small>
              </>
            )}
            {dockBlocked && (
              <div className="Spaceport__warning">
                Hangar unavailable. Choose a new dock.
              </div>
            )}
            {page === 'Bill' ? (
              <button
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
                {restriction || `Purchase · ${hull.cost} cr`}
              </button>
            ) : (
              <button
                className="Spaceport__primary"
                disabled={!!dockBlocked && page === 'Dock'}
                onClick={() =>
                  setPage(
                    page === 'Hull' && slot
                      ? 'Fit'
                      : page === 'Dock'
                        ? 'Bill'
                        : 'Dock',
                  )
                }
              >
                {page === 'Hull' && slot
                  ? 'Configure rooms'
                  : page === 'Dock'
                    ? 'Review bill'
                    : 'Select dock'}
                <Icon name="chevron-right" />
              </button>
            )}
          </aside>
          <section>
            <div className="Spaceport__label">
              Deck plan · {hull.width} × {hull.height}
            </div>
            <h2>{hull.name}</h2>
            <DeckPlan
              hull={hull}
              fittings={fittings}
              active={page === 'Fit' ? slot?.id : undefined}
              onPick={editRoom}
            />
            <footer>
              {hull.sections.map((item) => (
                <button
                  key={item.id}
                  className="Spaceport__row"
                  onClick={() => editRoom(item.id)}
                  aria-pressed={page === 'Fit' && slot === item}
                >
                  <small>{item.name}</small>
                  <strong>{selectedRoom(item, fittings).name}</strong>
                  <Icon name="chevron-right" />
                </button>
              ))}
            </footer>
          </section>
        </main>
      )}
    </Terminal>
  );
}
