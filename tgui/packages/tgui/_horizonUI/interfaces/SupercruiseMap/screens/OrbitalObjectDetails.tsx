import type { MapObject } from '../types';

const objectTypes: Record<string, string> = {
  planet: 'Planet',
  shuttle: 'Shuttle',
  station: 'Station',
  star: 'Star',
  sun: 'Star',
};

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
  const type = objectTypes[object.render_mode] || 'Object';
  const speed = Math.hypot(object.velocity_x, object.velocity_y, object.velocity_z);
  const preview = object.render_mode === 'sun' ? 'star' : object.render_mode;

  return (
    <section className="orbital-contact-details" aria-label="Selected object">
      <h2 className="orbital-hud-heading">Contact intelligence</h2>
      <div className="orbital-contact-preview" aria-hidden="true">
        <span className={`orbital-contact-silhouette is-${preview}`} />
      </div>
      <h3>{object.name || 'Unknown object'}</h3>
      <dl className="orbital-hud-data">
        <dt>Type</dt><dd>{type}</dd>
        {range !== undefined && <><dt>Range</dt><dd>{range.toFixed(1)} km</dd></>}
        {Number.isFinite(speed) && <><dt>Speed</dt><dd>{speed.toFixed(1)} km/s</dd></>}
        {object.render_mode === 'station' && object.occupied !== undefined && (
          <><dt>Dock</dt><dd>{object.occupied ? 'Occupied' : 'Available'}</dd></>
        )}
        <dt>Position</dt>
        <dd>{[object.position_x, object.position_y, object.position_z].map((value) => value.toFixed(1)).join(' / ')}</dd>
      </dl>
    </section>
  );
};
