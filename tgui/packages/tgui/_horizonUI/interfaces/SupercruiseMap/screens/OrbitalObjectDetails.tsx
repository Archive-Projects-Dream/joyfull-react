import { objectType, OrbitalObjectGlyph } from '../components/OrbitalObjectGlyph';
// [HORIZON-EDIT] orbital-flight-6dof
import { formatOu, rangeTrend } from '../flight';
import type { OrbitPlan, OrbitSettings } from '../types';
import { OrbitControls } from './OrbitControls';
// [/HORIZON-EDIT]
import type { MapObject, PlanetLandingSite, PlanetSurface, StarClass, StationModel } from '../types';

const stationLabels: Record<StationModel, string> = {
  horizon: 'Main station',
  shipyard: 'Shipyard',
  fuel: 'Fuel depot',
  mining: 'Mining station',
  radar: 'Radar outpost',
  trade: 'Trade outpost',
};
const planetLabels: Record<PlanetSurface, string> = {
  rocky: 'Rocky planet',
  oceanic: 'Oceanic planet',
  gas_giant: 'Gas giant',
};
const starLabels: Record<StarClass, string> = {
  yellow_dwarf: 'Yellow dwarf',
  orange_dwarf: 'Orange dwarf',
};
const landingLabels: Record<PlanetLandingSite['status'], string> = {
  charted: 'Charted',
  loading: 'Preparing',
  available: 'Available',
  occupied: 'Occupied',
  unloading: 'Unloading',
  cooldown: 'Cooldown',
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
  orbitCenterName,
  onLand,
  onOrbit,
  // [HORIZON-EDIT] orbital-flight-6dof
  orbitPlan,
  onLeaveOrbit,
  // [/HORIZON-EDIT]
}: {
  object: MapObject;
  range?: number;
  orbitCenterName?: string;
  onLand?: (siteId: string) => void;
  // [HORIZON-EDIT] orbital-flight-6dof
  onOrbit?: (settings: OrbitSettings) => void;
  orbitPlan?: OrbitPlan;
  onLeaveOrbit?: () => void;
  // [/HORIZON-EDIT]
}) => {
  const speed = Math.hypot(object.velocity_x, object.velocity_y, object.velocity_z);
  const isPlanet = object.render_mode === 'planet';
  const celestialClass = object.planet_surface ? planetLabels[object.planet_surface] :
    object.star_class ? starLabels[object.star_class] : undefined;
  // Planets are labelled with the map they generate (Mycelial Abyss, Rocky
  // Wastes, ...) — the surface texture class stays as a fallback.
  const typeLabel = object.station_model
    ? stationLabels[object.station_model]
    : object.planet_map_name ?? celestialClass ?? objectType(object.render_mode);

  return (
    <section className="orbital-contact-details" aria-label="Selected object">
      <div className="orbital-detail-head">
        <OrbitalObjectGlyph mode={object.render_mode} />
        <span className="orbital-object-name">
          {object.name || 'Unknown object'}
          <small>{typeLabel}</small>
        </span>
        {range !== undefined && (
          <span className="orbital-object-range">
            {formatOu(range)} <small>km</small>
          </span>
        )}
      </div>
      <dl className="orbital-hud-data">
        {/* [HORIZON-EDIT] orbital-signals */}
        {object.render_mode === 'transponder' && (
          <>
            <dt>Source</dt><dd>Reported</dd>
            <dt>Beacon</dt><dd>{object.beacon_frequency} MHz</dd>
          </>
        )}
        {/* [/HORIZON-EDIT] */}
        {/* [HORIZON-EDIT] orbital-flight-6dof */}
        {object.relative_speed != null && (
          <>
            <dt title="Magnitude of the velocity difference">Relative</dt>
            <dd>{formatOu(object.relative_speed)} km/s</dd>
            <dt title="Rate of change of the distance">{rangeTrend(object.closing_speed)}</dt>
            <dd>{object.closing_speed == null ? '—' : `${formatOu(Math.abs(object.closing_speed))} km/s`}</dd>
          </>
        )}
        {/* [/HORIZON-EDIT] */}
        {Number.isFinite(speed) && (
          <>
            {/* [HORIZON-EDIT] orbital-flight-6dof */}
            <dt>{object.relative_speed == null ? 'Speed' : 'Absolute'}</dt>
            {/* [/HORIZON-EDIT] */}
            <dd>{formatOu(speed)} km/s</dd>
          </>
        )}
        {object.render_mode === 'station' && object.occupied !== undefined && (
          <>
            <dt>Dock</dt>
            <dd>{object.occupied ? 'Occupied' : (object.docking_available ?? true) ? 'Available' : 'Unavailable'}</dd>
          </>
        )}
        {celestialClass && (
          <>
            <dt>Radius</dt>
            <dd>{formatOu(object.radius)} km</dd>
          </>
        )}
        {isPlanet && orbitCenterName && (
          <>
            <dt>Orbits</dt>
            <dd>{orbitCenterName}</dd>
          </>
        )}
        {isPlanet && typeof object.orbit_radius === 'number' && Number.isFinite(object.orbit_radius) && (
          <>
            <dt>Orbit radius</dt>
            <dd>{formatOu(object.orbit_radius)} km</dd>
          </>
        )}
        {isPlanet && object.landable != null && (
          <>
            <dt>Landing</dt>
            <dd>{object.landable ? 'Possible' : 'Unavailable'}</dd>
          </>
        )}
        <dt>Pos</dt>
        <dd>
          {[object.position_x, object.position_y, object.position_z]
            .map((value) => value.toFixed(0))
            .join(' / ')}
        </dd>
      </dl>
      {/* [HORIZON-EDIT] orbital-flight-6dof */}
      {isPlanet && onOrbit && (
        <OrbitControls
          key={object.id}
          planet={object}
          plan={orbitPlan?.id === object.id ? orbitPlan : undefined}
          onOrbit={onOrbit}
          onLeave={onLeaveOrbit}
        />
      )}
      {/* [/HORIZON-EDIT] */}
      {!!object.landing_sites?.length && (
        <section className="orbital-landing-sites" aria-label="Landing sites">
          <h3>Landing sites</h3>
          {object.landing_sites.map((site) => (
            <div className="orbital-landing-site" key={site.id}>
              <span>
                <strong>{site.name}</strong>
                <small>{site.type === 'special' ? 'Special · ' : ''}{landingLabels[site.status]}</small>
              </span>
              <button
                type="button"
                aria-label={`Land at ${site.name}`}
                disabled={!onLand || site.status === 'occupied' || site.status === 'cooldown' || site.status === 'unloading'}
                onClick={() => onLand?.(site.id)}
              >
                Land
              </button>
            </div>
          ))}
          {range !== undefined && object.landing_range !== undefined && range > object.landing_range && (
            <small>Approach within {formatOu(object.landing_range, 0)} km</small>
          )}
        </section>
      )}
    </section>
  );
};
