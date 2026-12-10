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
      <h2 className="orbital-hud-heading">{object.name || 'Unknown object'}</h2>
      <div className="orbital-contact-preview" aria-hidden="true">
        <OrbitalObjectGlyph mode={object.render_mode} detailed />
      </div>
      <dl className="orbital-hud-data">
        <dt>Type</dt><dd>{objectType(object.render_mode)}</dd>
        {range !== undefined && (
          <>
            <dt>Range</dt>
            <dd><strong>{formatOu(range)}</strong> km</dd>
          </>
        )}
        {Number.isFinite(speed) && <><dt>Speed</dt><dd>{formatOu(speed)} km/s</dd></>}
        {object.render_mode === 'station' && object.occupied !== undefined && (
          <><dt>Dock</dt><dd>{object.occupied ? 'Occupied' : 'Available'}</dd></>
        )}
      </dl>
      <dl className="orbital-coordinates" aria-label="Position">
        {(['x', 'y', 'z'] as const).map((axis) => (
          <div key={axis}>
            <dt>{axis}</dt>
            <dd>{object[`position_${axis}`].toFixed(1)}</dd>
          </div>
        ))}
      </dl>
    </section>
  );
};
