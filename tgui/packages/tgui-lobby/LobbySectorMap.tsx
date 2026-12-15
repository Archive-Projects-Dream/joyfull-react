import { useEffect, useMemo, useState } from 'react';
import { Box, Button, Icon } from 'tgui-core/components';
import { classes } from 'tgui-core/react';

import { playSelectSound } from './audio';
import { ThreeOrbitalScene } from 'tgui/_horizonUI/interfaces/SupercruiseMap/components/ThreeOrbitalScene';
import type { MapObject } from 'tgui/_horizonUI/interfaces/SupercruiseMap/types';

/**
 * Sector Deployment — simplified orbital map for the lobby.
 *
 * Reuses the SupercruiseMap Three.js scene unchanged. The server feeds it a
 * sanitized payload (star, planets, public stations, spawn points): player
 * ships, hidden objects, procedural sites and flight state never arrive here.
 */
type SectorMapProps = {
  mapObjects: MapObject[] | undefined;
  mapSequence: number | undefined;
  systemName: string | undefined;
  selectedSpawnId: string | null | undefined;
  onClose: () => void;
};

const CAM_PITCH_MIN = -85;
const CAM_PITCH_MAX = 85;
const ZOOM_MIN = 0.35;
const ZOOM_MAX = 6;

const clamp = (value: number, low: number, high: number) =>
  Math.min(high, Math.max(low, value));

function sendAction(action: string, payload?: Record<string, unknown>) {
  Byond.sendMessage('action', { action, ...payload });
}

export function LobbySectorMap(props: SectorMapProps) {
  const { mapObjects, mapSequence, systemName, selectedSpawnId, onClose } =
    props;

  const [cameraYaw, setCameraYaw] = useState(45);
  const [cameraPitch, setCameraPitch] = useState(28);
  const [zoomScale, setZoomScale] = useState(1);
  const [hoveredId, setHoveredId] = useState<string | null>(null);
  const [selectedId, setSelectedId] = useState<string | null>(null);

  // Live orbital feed: subscribe for the lifetime of the overlay only.
  useEffect(() => {
    sendAction('map_subscribe', { on: true });
    return () => {
      sendAction('map_subscribe', { on: false });
    };
  }, []);

  useEffect(() => {
    const onKey = (event: KeyboardEvent) => {
      if (event.key === 'Escape') {
        onClose();
      }
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [onClose]);

  const objects = mapObjects || [];
  const stations = useMemo(
    () => objects.filter((object) => object.render_mode === 'station'),
    [objects],
  );
  const selected = objects.find((object) => object.id === selectedId);

  const rotateCamera = (dx: number, dy: number) => {
    setCameraYaw((yaw) => (yaw + dx + 360) % 360);
    setCameraPitch((pitch) => clamp(pitch + dy, CAM_PITCH_MIN, CAM_PITCH_MAX));
  };

  const handleZoom = (factor: number) => {
    setZoomScale((scale) => clamp(scale * factor, ZOOM_MIN, ZOOM_MAX));
  };

  const handleObjectSelect = (objectId: string | null) => {
    setSelectedId(objectId);
  };

  const pickSpawn = (objectId: string) => {
    playSelectSound();
    sendAction('select_spawn', { id: objectId });
  };

  return (
    <div className="sectorMap">
      <div className="sectorMap__canvas">
        <ThreeOrbitalScene
          map_objects={objects}
          update_index={mapSequence || 0}
          selectedObjectId={selectedId}
          hoveredObjectId={hoveredId}
          ourObject={null}
          zoomScale={zoomScale}
          cameraYaw={cameraYaw}
          cameraPitch={cameraPitch}
          focusX={0}
          focusY={0}
          focusZ={0}
          shuttleAngle={0}
          shuttlePitch={0}
          shuttleThrust={0}
          shuttleHeading={0}
          shuttleHeadingPitch={0}
          shuttleMaxSpeed={0}
          shuttleVelX={0}
          shuttleVelY={0}
          shuttleVelZ={0}
          targetX={null}
          targetY={null}
          targetZ={null}
          pendingTargetX={null}
          pendingTargetY={null}
          pendingTargetZ={null}
          hasPendingTarget={false}
          autopilotEnabled={false}
          onRotate={rotateCamera}
          onZoom={handleZoom}
          onMapClick={() => {}}
          onObjectSelect={handleObjectSelect}
          onHoverObject={setHoveredId}
          onUnavailable={() => {}}
        />
        <div className="sectorMap__header">
          <div className="sectorMap__system">
            <Icon name="sun" mr={1} />
            {systemName || 'Star system'}
          </div>
          <Button icon="xmark" onClick={onClose}>
            Close
          </Button>
        </div>
        <div className="sectorMap__hint">
          Drag to rotate &middot; wheel to zoom &middot; click a station
        </div>
      </div>

      <div className="sectorMap__side">
        <div className="sectorMap__side-title">Deployment</div>
        <div className="sectorMap__stations">
          {stations.length === 0 && (
            <Box color="label" fontSize="12px" p={2}>
              No public stations reported in this system yet.
            </Box>
          )}
          {stations.map((station) => {
            const isSpawn = !!station.spawn_point;
            const isChosen = selectedSpawnId === station.id;
            const isPicked = selectedId === station.id;
            return (
              <div
                key={station.id}
                className={classes([
                  'sectorMap__station',
                  isPicked && 'sectorMap__station--picked',
                  isChosen && 'sectorMap__station--chosen',
                ])}
              >
                <div className="sectorMap__station-name">
                  {station.name}
                  {!!station.faction && (
                    <span className="sectorMap__station-faction">
                      {station.faction}
                    </span>
                  )}
                </div>
                <div className="sectorMap__station-tags">
                  {isSpawn ? (
                    <span className="sectorMap__tag sectorMap__tag--spawn">
                      spawn point
                    </span>
                  ) : (
                    <span className="sectorMap__tag">public station</span>
                  )}
                </div>
                {isSpawn && (
                  <Button
                    fluid
                    color={isChosen ? 'green' : 'blue'}
                    icon={isChosen ? 'check' : 'location-arrow'}
                    disabled={isChosen}
                    onClick={() => pickSpawn(station.id)}
                  >
                    {isChosen ? 'Deploying here' : 'Deploy here'}
                  </Button>
                )}
              </div>
            );
          })}
        </div>
        {selected && selected.render_mode !== 'station' && (
          <div className="sectorMap__inspect">
            <div className="sectorMap__station-name">{selected.name}</div>
            <Box color="label" fontSize="12px">
              {selected.render_mode === 'planet' ? 'Planet' : 'Stellar body'}
            </Box>
          </div>
        )}
        {selectedSpawnId && (
          <div className="sectorMap__chosen">
            <Icon name="location-crosshairs" mr={1} />
            Arrival station set
          </div>
        )}
      </div>
    </div>
  );
}
