// [HORIZON-EDIT] orbital-telecomms
import { useState } from 'react';
import { useBackend } from '../../backend';
import { Window } from '../../layouts';
import { KeyProgrammer, ShipRadio } from './SupercruiseMap/screens/SignalHardware';
import type { SupercruiseMapData } from './SupercruiseMap/types';
import '../styles/OrbitalMap.scss';

type Props = {
  data: Partial<SupercruiseMapData>;
  act: (action: string, params: Record<string, unknown>) => void;
};

/// The ship radio fitting post: carrier tuning, relay switching and key
/// programming. A separate console from the optical signals station.
export function ShipRadioStation(props: Partial<Props>) {
  const backend = useBackend<SupercruiseMapData>();
  const { data = backend.data, act = backend.act } = props;
  const [tab, setTab] = useState('Radio');
  const keys = !!data.fleetKeys && !!data.shipRadio;
  return (
    <Window width={350} height={430} theme="Orbital_Map" title={data.linkedToShuttle ? 'Ship radio' : 'No ship linked'}>
      <Window.Content scrollable>
        <div className="orbital-layout-3d orbital-local-instrument">
          <section className="orbital-hardware" aria-label="Ship radio">
            <div className="orbital-hud-heading">
              <div className="orbital-radio-tabs">
                {['Radio', ...(keys ? ['Keys'] : [])].map((name) => (
                  <button type="button" key={name} aria-pressed={tab === name} onClick={() => setTab(name)}>
                    {name}
                  </button>
                ))}
                {data.canArchive != null && (
                  <button type="button" disabled={!data.canArchive}
                    title="Owner or captain ID required"
                    onClick={() => act('open_archive', {})}>Archive</button>
                )}
              </div>
            </div>
            {!data.linkedToShuttle && <p>No ship linked.</p>}
            {tab === 'Radio' && data.shipRadio && <ShipRadio data={data} act={act} />}
            {tab === 'Keys' && keys && <KeyProgrammer data={data} act={act} />}
          </section>
        </div>
      </Window.Content>
    </Window>
  );
}
// [/HORIZON-EDIT]
