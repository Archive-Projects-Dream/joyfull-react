// [HORIZON-EDIT] orbital-signals
import type { SignalLayers } from '../components/OrbitalSignalLayers';

export function OrbitalSignalControls({ layers, onChange, sensorRange, beaconRange,
  bearingCount, receiverOnline, beaconOnline, frequency, beaconCount, tightbeamOnline,
  aimStatus, showAim = true, sectorOnly, baseSensorRange, onFit }: {
  layers: SignalLayers;
  onChange: (layer: keyof SignalLayers) => void;
  sensorRange: number;
  beaconRange: number;
  bearingCount: number;
  receiverOnline: boolean;
  beaconOnline: boolean;
  frequency?: number;
  beaconCount?: number;
  tightbeamOnline: boolean;
  aimStatus: string;
  showAim?: boolean;
  sectorOnly?: boolean;
  baseSensorRange?: number;
  onFit: () => void;
}) {
  return (
    <section className="orbital-signal-controls" aria-label="Orbital signal layers">
      <div className="orbital-hud-heading">
        <h2>Layers</h2>
        <button type="button" onClick={onFit} disabled={!sensorRange}>Fit ranges</button>
      </div>
      <label className="is-radar">
        <input type="checkbox" checked={layers.radar} onChange={() => onChange('radar')} />
        <span>Radar coverage{sectorOnly && <small>{baseSensorRange} km + 60° sector</small>}</span>
      </label>
      <label className="is-beacon">
        <input type="checkbox" checked={layers.beacon} onChange={() => onChange('beacon')} />
        <span>Beacon coverage<small>{beaconOnline
          ? `${beaconRange} km · ${beaconCount && beaconCount > 1 ? beaconCount + ' channels' : frequency + ' MHz'}`
          : 'Beacon off'}</small></span>
      </label>
      <label className="is-transponder">
        <input type="checkbox" checked={layers.transponders} onChange={() => onChange('transponders')} />
        <span>Transponders<small>{receiverOnline ? 'Receiver online' : 'Receiver offline'}</small></span>
      </label>
      <label className="is-bearing">
        <input type="checkbox" checked={layers.bearings} onChange={() => onChange('bearings')} />
        <span>Radar emissions<small>{bearingCount} unknown {bearingCount === 1 ? 'bearing' : 'bearings'}</small></span>
      </label>
      {showAim && <label className="is-tightbeam">
        <input type="checkbox" checked={layers.tightbeam} onChange={() => onChange('tightbeam')} />
        <span>Tightbeam aim<small>{tightbeamOnline ? aimStatus : 'Antenna offline'}</small></span>
      </label>}
    </section>
  );
}
// [/HORIZON-EDIT]
