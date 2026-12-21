// [HORIZON-EDIT] orbital-signals
import { useBackend } from '../../backend';
import { Window } from '../../layouts';
import { SignalHardware } from './SupercruiseMap/screens/SignalHardware';
import type { SupercruiseMapData } from './SupercruiseMap/types';
import '../styles/OrbitalMap.scss';

export function OrbitalInstrument() {
  const { data, act } = useBackend<SupercruiseMapData>();
  return (
    <Window width={310} height={420} theme="Orbital_Map">
      <Window.Content>
        <div className="orbital-layout-3d orbital-local-instrument">
          <SignalHardware data={data} act={act} />
        </div>
      </Window.Content>
    </Window>
  );
}
// [/HORIZON-EDIT]
