import { useState } from 'react';
import { Box, Button } from 'tgui-core/components';
// [HORIZON-EDIT] orbital-flight-6dof
import { formatOu, rangeTrend } from '../flight';
// [/HORIZON-EDIT]
import { objectType, OrbitalObjectGlyph } from '../components/OrbitalObjectGlyph';

const holoPanelStyle = {
  backgroundColor: 'rgba(10, 20, 40, 0.7)',
  border: '1px solid rgba(0, 255, 255, 0.2)',
  borderRadius: '0px',
  boxShadow: 'inset 0 0 10px rgba(0, 255, 255, 0.1)',
  padding: '8px',
  display: 'flex',
  flexDirection: 'column' as const,
  flexGrow: 1,
  minHeight: 0,
  flexShrink: 1,
};

const getContactInfo = (type: string) => {
  switch (type) {
    case 'station': return { icon: 'archway', color: '#4488ff' };
    case 'shuttle': return { icon: 'rocket', color: '#ffaa00' };
    case 'planet': return { icon: 'globe', color: '#33ff33' };
    case 'star': case 'sun': return { icon: 'sun', color: '#ffff00' };
    default: return { icon: 'circle', color: '#aaaaaa' };
  }
};

export const NearbyContacts = (props) => {
  const {
    map_objects = [], ourObject, act, onContactHover,
    title = 'SENSOR CONTACTS', selectedContactId, onContactSelect,
    // [HORIZON-EDIT] orbital-flight-6dof
    sensorsOnly = false, radarOnline, sensorRange,
    // [/HORIZON-EDIT]
  } = props;

  const [sortBy, setSortBy] = useState('distance');
  const [sortAsc, setSortAsc] = useState(true);
  const [filter, setFilter] = useState('all');

  const ourX = ourObject?.position_x || 0;
  const ourY = ourObject?.position_y || 0;
  const ourZ = ourObject?.position_z || 0;

  let processedObjects = map_objects
    .filter(obj => obj.id !== ourObject?.id)
    .filter(obj => {
      // [HORIZON-EDIT] orbital-flight-6dof
      // [HORIZON-EDIT] orbital-signals
      if (sensorsOnly) return (obj.render_mode === 'shuttle' && obj.relative_speed != null) || obj.render_mode === 'transponder';
      // [/HORIZON-EDIT]
      // [/HORIZON-EDIT]
      if (filter === 'all') return true;
      if (filter === 'other') return !['shuttle', 'station', 'planet', 'star', 'sun'].includes(obj.render_mode);
      return obj.render_mode === filter;
    })
    .map(obj => {
      // [HORIZON-EDIT] orbital-flight-6dof
      if (onContactSelect && obj.contact_range != null) return { ...obj, distance: obj.contact_range };
      // [/HORIZON-EDIT]
      const dx = (obj.position_x || 0) - ourX;
      const dy = (obj.position_y || 0) - ourY;
      const dz = (obj.position_z || 0) - ourZ;
      return { ...obj, distance: Math.hypot(dx, dy, dz) };
    });

  processedObjects.sort((a, b) => {
    // [HORIZON-EDIT] orbital-flight-6dof
    if (sortBy === 'relative') {
      // [HORIZON-EDIT] orbital-signals
      if (a.relative_speed == null) return b.relative_speed == null ? 0 : 1;
      if (b.relative_speed == null) return -1;
      return (a.relative_speed - b.relative_speed) * (sortAsc ? 1 : -1);
      // [/HORIZON-EDIT]
    }
    // [/HORIZON-EDIT]
    let valA, valB;
    if (sortBy === 'name') {
      valA = a.name || '';
      valB = b.name || '';
      return sortAsc ? valA.localeCompare(valB) : valB.localeCompare(valA);
    } else if (sortBy === 'type') {
      valA = a.render_mode || '';
      valB = b.render_mode || '';
      return sortAsc ? valA.localeCompare(valB) : valB.localeCompare(valA);
    } else {
      valA = a.distance;
      valB = b.distance;
      return sortAsc ? valA - valB : valB - valA;
    }
  });

  const toggleSort = (col) => {
    if (sortBy === col) setSortAsc(!sortAsc);
    else { setSortBy(col); setSortAsc(true); }
  };

  const filterButtons = [
    { id: 'all', label: 'ALL' },
    { id: 'shuttle', label: 'SHIPS' },
    { id: 'station', label: 'STATIONS' },
    { id: 'planet', label: 'PLANETS' },
    { id: 'other', label: 'OTHER' },
  ];

  if (onContactSelect) {
    // [HORIZON-EDIT] orbital-flight-6dof
    const columns = ['name', sensorsOnly ? 'relative' : 'type', 'distance'];
    // [/HORIZON-EDIT]
    return (
      <>
        {/* [HORIZON-EDIT] orbital-flight-6dof */}
        {sensorsOnly ? (
          <>
            <div className="orbital-hud-heading">
              <h2>Sensors</h2>
              <span className="orbital-track-count">{processedObjects.length}</span>
            </div>
            <div className="orbital-sensor-range">
              <span>{sensorRange == null ? 'No link' : radarOnline ? 'Radar panel' : 'Built-in'}</span>
              {sensorRange != null && <strong>{sensorRange} km</strong>}
            </div>
          </>
        ) : (
          <div className="orbital-hud-heading">
            <h2 title="Sensor contacts">Objects</h2>
            <select
              className="orbital-object-filter"
              aria-label="Filter objects"
              title="Filter contacts by type"
              value={filter}
              onChange={(event) => setFilter(event.target.value)}
            >
              {filterButtons.map(({ id, label }) => (
                <option key={id} value={id}>{label}</option>
              ))}
            </select>
          </div>
        )}
        <div className="orbital-object-sort" role="group" aria-label="Sort objects">
          {columns.map((column) => (
            <button
              key={column}
              type="button"
              title={column === 'relative' ? 'Sort by relative speed' : `Sort by ${column === 'distance' ? 'range' : column}`}
              aria-pressed={sortBy === column}
              onClick={() => toggleSort(column)}
            >
              {column === 'relative' ? 'Rel' : column === 'distance' ? 'Range' : column}
              {sortBy === column && (sortAsc ? ' ↑' : ' ↓')}
            </button>
          ))}
        </div>
        {/* [/HORIZON-EDIT] */}
        <div className="orbital-object-list">
          {processedObjects.length === 0 && (
            /* [HORIZON-EDIT] orbital-flight-6dof */
            <p className="orbital-hud-note">
              {sensorsOnly ? (sensorRange == null ? 'No ship linked.' : 'No ships in range.') : 'No matching objects.'}
            </p>
            /* [/HORIZON-EDIT] */
          )}
          {processedObjects.map((obj) => (
            <button
              key={obj.id}
              type="button"
              className="orbital-contact-select"
              /* [HORIZON-EDIT] orbital-signals */
              data-contact-type={obj.render_mode}
              /* [/HORIZON-EDIT] */
              aria-label={obj.name || 'Unknown object'}
              title={obj.name || 'Unknown object'}
              aria-pressed={obj.id === selectedContactId}
              onMouseEnter={() => onContactHover(obj.id)}
              onMouseLeave={() => onContactHover(null)}
              onClick={() => onContactSelect(obj.id)}
            >
              <OrbitalObjectGlyph mode={obj.render_mode} />
              {/* [HORIZON-EDIT] orbital-flight-6dof */}
              <span className="orbital-object-name">
                {obj.name || 'Unknown object'}
                <small>{obj.relative_speed == null ? objectType(obj.render_mode) : rangeTrend(obj.closing_speed)}</small>
              </span>
              <span className="orbital-object-range">
                {formatOu(obj.distance)} <small>km</small>
                {obj.relative_speed != null && (
                  <small className="orbital-track-speed" title="Relative speed">
                    REL {formatOu(obj.relative_speed)} km/s
                  </small>
                )}
              </span>
              {/* [/HORIZON-EDIT] */}
            </button>
          ))}
        </div>
      </>
    );
  }

  return (
    <Box style={holoPanelStyle}>
      <style>{`
        .radar-scroll::-webkit-scrollbar { width: 4px; }
        .radar-scroll::-webkit-scrollbar-track { background: rgba(0,0,0,0.2); }
        .radar-scroll::-webkit-scrollbar-thumb { background: rgba(0, 255, 255, 0.4); border-radius: 0px; }
        .radar-scroll { scrollbar-width: thin; scrollbar-color: rgba(0, 255, 255, 0.4) rgba(0,0,0,0.2); }
      `}</style>
      {title && <Box fontSize="0.7em" color="#88ddff" style={{ letterSpacing: '2px' }} mb={1}>{title}</Box>}
      <div style={{ display: 'flex', gap: '4px', flexWrap: 'wrap', marginBottom: '8px' }}>
        {filterButtons.map(f => (
          <Button
            key={f.id}
            compact
            fontSize="0.7em"
            color={filter === f.id ? 'cyan' : 'transparent'}
            onClick={() => setFilter(f.id)}
            style={{
              border: `1px solid ${filter === f.id ? '#00ffff' : '#2a4a6a'}`,
              color: filter === f.id ? '#ffffff' : '#88ddff',
              borderRadius: '0px',
              padding: '2px 6px',
            }}
          >
            {f.label}
          </Button>
        ))}
      </div>
      <div style={{
        display: 'flex',
        marginBottom: '2px',
        fontSize: '0.7em',
        color: 'label',
        fontFamily: 'monospace',
        borderBottom: '1px solid rgba(0, 255, 255, 0.1)',
        paddingBottom: '2px',
        gap: '8px'
      }}>
        <Box
          style={{ flex: 1.2, cursor: 'pointer' }}
          onClick={() => toggleSort('name')}
          color={sortBy === 'name' ? '#f2c230' : 'label'}
        >
          NAME {sortBy === 'name' ? (sortAsc ? '↑' : '↓') : ''}
        </Box>
        <Box
          style={{ flex: 1, cursor: 'pointer', textAlign: 'center' }}
          onClick={() => toggleSort('type')}
          color={sortBy === 'type' ? '#f2c230' : 'label'}
        >
          TYPE {sortBy === 'type' ? (sortAsc ? '↑' : '↓') : ''}
        </Box>
        <Box
          style={{ flex: 0.8, cursor: 'pointer', textAlign: 'right' }}
          onClick={() => toggleSort('distance')}
          color={sortBy === 'distance' ? '#f2c230' : 'label'}
        >
          DISTANCE {sortBy === 'distance' ? (sortAsc ? '↑' : '↓') : ''}
        </Box>
      </div>
      <div className="radar-scroll" style={{ display: 'flex', flexDirection: 'column', gap: '4px', flexGrow: 1, overflowY: 'auto', minHeight: '50px', paddingRight: '4px' }}>
        {processedObjects.length === 0 ? (
          <Box fontSize="0.8em" color="label" textAlign="center" fontFamily="monospace" py={1}>
            NO CONTACTS IN RANGE
          </Box>
        ) : (
          processedObjects.map((obj) => {
            const info = getContactInfo(obj.render_mode);
            const isStation = obj.render_mode === 'station';
            const outOfDockingRange = obj.distance > (obj.docking_range ?? 20);
            const berthUnavailable = obj.docking_available != null && !obj.docking_available;

            return (
              <div
                key={obj.id}
                onMouseEnter={() => onContactHover(obj.id)}
                onMouseLeave={() => onContactHover(null)}
                style={{
                  display: 'flex',
                  alignItems: 'center',
                  padding: '4px',
                  backgroundColor: 'rgba(20, 30, 50, 0.6)',
                  borderRadius: '0px',
                  flexShrink: 0,
                  gap: '8px'
                }}
              >
                {/* Колонки */}
                <div style={{ flex: 1.2, display: 'flex', alignItems: 'center', minWidth: 0 }}>
                  <Box color={info.color} fontSize="0.8em" mr="4px" style={{ flexShrink: 0 }}> <i className={`fa fa-${info.icon}`} /> </Box>
                  <Box fontSize="0.85em" color="white" style={{ whiteSpace: 'nowrap', overflow: 'hidden', textOverflow: 'ellipsis' }}> {obj.name || 'Unknown'} </Box>
                </div>
                <div style={{ flex: 1, textAlign: 'center', fontSize: '0.7em', color: 'label', fontFamily: 'monospace', textTransform: 'uppercase' }}> {obj.render_mode} </div>
                <div style={{ flex: 0.8, display: 'flex', flexDirection: 'column', alignItems: 'flex-end', gap: '2px' }}> <Box fontSize="0.7em" color="label" fontFamily="monospace"> {obj.distance.toFixed(1)} km </Box>
                  {isStation && (
                    <Button
                      compact
                      fontSize="0.65em"
                      color="transparent"
                      icon="anchor"
                      disabled={obj.occupied || berthUnavailable || outOfDockingRange}
                      onClick={() => act('dock', { stationId: obj.id })}
                      style={{ border: '1px solid #4488ff', color: '#4488ff', borderRadius: '0px', padding: '0 4px', height: '16px', lineHeight: '14px' }}
                    >
                      {obj.occupied || berthUnavailable ? 'LOCKED' : outOfDockingRange ? 'FAR' : 'DOCK'}
                    </Button>
                  )}
                </div>
              </div>
            );
          })
        )}
      </div>
    </Box>
  );
};
