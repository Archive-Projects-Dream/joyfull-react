// [HORIZON-EDIT] orbital-telecomms
import { useBackend } from '../../backend';
import { Window } from '../../layouts';
import { FleetCodes, type FleetData } from './SupercruiseMap/screens/FleetCodes';
import '../styles/OrbitalMap.scss';

export function FleetCommand() {
  const { data, act } = useBackend<FleetData>();
  return (
    <Window width={440} height={430} theme="Orbital_Map">
      <Window.Content>
        <div className="orbital-layout-3d orbital-local-instrument">
          <FleetCodes data={data} act={act} />
        </div>
      </Window.Content>
    </Window>
  );
}
// [/HORIZON-EDIT]
