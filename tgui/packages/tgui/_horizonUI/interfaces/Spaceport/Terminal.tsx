// [HORIZON-EDIT] spaceport-ui
import type { ReactNode } from 'react';
import type { BooleanLike } from 'tgui-core/react';
// [/HORIZON-EDIT]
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
  // [HORIZON-EDIT] spaceport-ui
  status: ReactNode;
  tabs?: ReactNode;
  // [/HORIZON-EDIT]
  children: ReactNode;
}) {
  return (
    <Window width={870} height={586} title={props.title}>
      <Window.Content>
        <div className="Spaceport">
          <header>
            <div className="Spaceport__brand">
              {/* [HORIZON-EDIT] spaceport-ui */}
              <b aria-hidden="true">=][=</b> Horizon
              <span aria-hidden="true">/</span> {props.title}
              {/* [/HORIZON-EDIT] */}
            </div>
            <span className="Spaceport__status">{props.status}</span>
          </header>
          {/* [HORIZON-EDIT] spaceport-ui */}
          {props.tabs && <nav>{props.tabs}</nav>}
          {/* [/HORIZON-EDIT] */}
          {props.children}
        </div>
      </Window.Content>
    </Window>
  );
}

// [HORIZON-EDIT] spaceport-ui
export function DockList(props: { docks: Dock[] }) {
  const { docks } = props;
  return (
    <div className="Spaceport__scroll">
      {docks.map((dock) => (
        <div className="Spaceport__dock" key={dock.id}>
          <strong>{dock.name}</strong>
          <small>
            {dock.width} × {dock.height}
          </small>
          <span>{dock.ship || (dock.available ? 'Free' : 'Reserved')}</span>
        </div>
      ))}
      {!docks.length && <small>No hangars assigned.</small>}
    </div>
  );
}
// [/HORIZON-EDIT]

export function fitsDock(hull: { width: number; height: number }, dock: Dock) {
  return (
    Math.max(hull.width, hull.height) <= dock.width &&
    Math.min(hull.width, hull.height) <= dock.height
  );
}
