import type { ReactNode } from 'react';
import { Icon } from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';
import { Window } from '../../../layouts';
import '../../styles/Spaceport.scss';

export type Dock = {
  id: string;
  name: string;
  width: number;
  height: number;
  ship: string | null;
  available: BooleanLike;
};

export function Terminal(props: {
  title: string;
  status: string;
  tabs: ReactNode;
  children: ReactNode;
}) {
  return (
    <Window width={870} height={586} title={props.title}>
      <Window.Content>
        <div className="Spaceport">
          <header>
            <div className="Spaceport__brand">
              <Icon name="satellite-dish" /> Horizon
              <span> / {props.title}</span>
            </div>
            <span className="Spaceport__status">{props.status}</span>
          </header>
          <nav>{props.tabs}</nav>
          {props.children}
        </div>
      </Window.Content>
    </Window>
  );
}

export function DockList(props: {
  docks: Dock[];
  hull?: { width: number; height: number };
  selected?: string;
  onPick?: (id: string) => void;
}) {
  const { docks, hull, selected, onPick } = props;
  return (
    <div className="Spaceport__scroll">
      {docks.map((dock) => {
        const fits = !hull || fitsDock(hull, dock);
        const label =
          dock.ship ||
          (!dock.available ? 'Reserved' : fits ? 'Free' : 'Too small');
        const row = (
          <>
            <Icon name="warehouse" />
            <strong>{dock.name}</strong>
            <small>
              {dock.width} × {dock.height}
            </small>
            <span>{label}</span>
          </>
        );
        return onPick ? (
          <button
            key={dock.id}
            className="Spaceport__dock"
            disabled={!dock.available || !fits}
            aria-pressed={selected === dock.id}
            onClick={() => onPick(dock.id)}
          >
            {row}
          </button>
        ) : (
          <div className="Spaceport__dock" key={dock.id}>
            {row}
          </div>
        );
      })}
      {!docks.length && <p>No hangars assigned.</p>}
    </div>
  );
}

export function fitsDock(hull: { width: number; height: number }, dock: Dock) {
  return (
    Math.max(hull.width, hull.height) <= dock.width &&
    Math.min(hull.width, hull.height) <= dock.height
  );
}
