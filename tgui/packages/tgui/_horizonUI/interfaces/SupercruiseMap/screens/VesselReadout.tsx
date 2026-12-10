import { useState } from 'react';
import { OrbitalObjectGlyph } from '../components/OrbitalObjectGlyph';
import { canBrake, formatOu } from '../flight';

type VesselReadoutProps = {
  name: string;
  speed: number;
  brakingDistance?: number;
  acceleration?: number;
};

export function VesselReadout({ name, speed, brakingDistance, acceleration }: VesselReadoutProps) {
  const [showPreview, setShowPreview] = useState(true);
  const noBrake = acceleration === 0 || (brakingDistance != null && !canBrake(brakingDistance));
  const stats = [
    { label: 'Speed', unit: 'km/s', value: formatOu(speed, speed >= 1000 ? 0 : 1) },
    {
      label: 'Stop dist', unit: 'km',
      value: brakingDistance == null || !canBrake(brakingDistance)
        ? '—' : formatOu(brakingDistance, brakingDistance >= 100 ? 0 : 1),
    },
    {
      label: 'Brake', unit: 'km/s²', warning: noBrake,
      value: acceleration == null ? '—' : formatOu(acceleration, acceleration >= 10 ? 1 : 2),
    },
  ];

  return (
    <>
      {showPreview && (
        <div className="orbital-vessel-preview" title="Shuttle linked">
          <OrbitalObjectGlyph mode="shuttle" detailed />
          <h3>{name}</h3>
        </div>
      )}
      <button
        type="button"
        className="orbital-preview-toggle"
        aria-expanded={showPreview}
        onClick={() => setShowPreview(!showPreview)}
      >
        {showPreview ? 'Hide preview' : 'Show preview'}
      </button>
      <dl className="orbital-stat-tiles">
        {stats.map(({ label, unit, value, warning }) => (
          <div key={label} className={warning ? 'orbital-stat is-warning' : 'orbital-stat'}>
            <dt>{label} <small>{unit}</small></dt>
            <dd className={value.length > 4 ? 'is-long' : undefined}>{value}</dd>
          </div>
        ))}
      </dl>
    </>
  );
}
