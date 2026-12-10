import { objectType, OrbitalObjectGlyph } from '../components/OrbitalObjectGlyph';
import { formatOu } from '../flight';
import type { MapObject } from '../types';

export const objectRange = (origin: MapObject, target: MapObject) =>
  Math.hypot(
    origin.position_x - target.position_x,
    origin.position_y - target.position_y,
    origin.position_z - target.position_z,
  );

export const OrbitalObjectDetails = ({
  object,
  range,
}: {
  object: MapObject;
  range?: number;
}) => {
  const speed = Math.hypot(object.velocity_x, object.velocity_y, object.velocity_z);

  return (
    <section className="orbital-contact-details" aria-label="Selected object">
      <div className="orbital-detail-head">
        <OrbitalObjectGlyph mode={object.render_mode} />
        <span className="orbital-object-name">
          {object.name || 'Unknown object'}
          <small>{objectType(object.render_mode)}</small>
        </span>
        {range !== undefined && (
          <span className="orbital-object-range">
            {formatOu(range)} <small>km</small>
          </span>
        )}
      </div>
      <dl className="orbital-hud-data">
        {Number.isFinite(speed) && (
          <>
            <dt>Speed</dt>
            <dd>{formatOu(speed)} km/s</dd>
          </>
        )}
        {object.render_mode === 'station' && object.occupied !== undefined && (
          <>
            <dt>Dock</dt>
            <dd>{object.occupied ? 'Occupied' : 'Available'}</dd>
          </>
        )}
        <dt>Pos</dt>
        <dd>
          {[object.position_x, object.position_y, object.position_z]
            .map((value) => value.toFixed(0))
            .join(' / ')}
        </dd>
      </dl>
    </section>
  );
};
