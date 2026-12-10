import { useEffect, useRef, useState } from 'react';
import { useBackend } from '../../../backend';
import { Box, Button, Flex, NoticeBox } from 'tgui-core/components';
import { Window } from '../../../layouts';
import { SupercruiseMapCanvas } from './components/MapCanvas';
import { OrbitalPanelIcon } from './components/OrbitalPanelIcon';
import {
  ThreeOrbitalScene,
  type ThreeOrbitalSceneProps,
} from './components/ThreeOrbitalScene';
import { FlightControls } from './screens/FlightControls';
import { NavigationStatus } from './screens/NavigationStatus';
import { NearbyContacts } from './screens/NearbyContacts';
import { JumpDrivePanel } from './screens/JumpDrivePanel';
import { EnginePanel } from './screens/EnginePanel';
import { EngineMiniGraph } from './screens/EngineMiniGraph';
import { FlightAssists } from './screens/FlightAssists';
import { FlightReadout } from './screens/FlightReadout';
import { objectRange, OrbitalObjectDetails } from './screens/OrbitalObjectDetails';
import { describeFlightState } from './flight';
import { useShuttleControls } from './ShuttleControls';
import type { SupercruiseMapData } from './types';
import '../../styles/OrbitalMap.scss';

const hudPanels = [
  { id: 'vessel', label: 'Vessel' },
  { id: 'engines', label: 'Engines' },
  { id: 'sensors', label: 'Sensors' },
  { id: 'navigation', label: 'Navigation' },
  { id: 'objects', label: 'Objects' },
] as const;

export const SupercruiseMap = () => {
  const { act, data } = useBackend<SupercruiseMapData>();
  const [showEnginePanel, setShowEnginePanel] = useState(false);
  const {
    map_objects = [],
    linkedToShuttle = false,
    shuttleName = '',
    shuttleAngle = 0,
    shuttlePitch = 0,
    shuttleThrust = 0,
    shuttleHeading = 0,
    shuttleHeadingPitch = 0,
    shuttleMaxSpeed = 50,
    shuttleVelX = 0,
    shuttleVelY = 0,
    shuttleVelZ = 0,
    update_index = 0,
    ourObject = null,
    autopilotEnabled = false,
    targetX = null,
    targetY = null,
    targetZ = null,
    hasPendingTarget = false,
    pendingTargetX = null,
    pendingTargetY = null,
    pendingTargetZ = null,
    isDocked = false,
    dockedStation = null,
    hasJumpDrive = false,
    isJumping = false,
    jumpReady = true,
    jumpCooldownRemaining = 0,
    jumpDestinations = [],
    currentSystemName = 'Unknown',
    lastActionError = '',
    autopilotMode = 0,
    targetObjectId = null,
    engineInfo = [],
    estThrust = 0,
    autopilotPhase = 'idle',
    brakingDistance = 0,
    currentAcceleration = 0,
    primaryBodyName = null,
    sasMode,
    rcsMode,
  } = data;

  const [selectedJumpDestination, setSelectedJumpDestination] = useState<string | null>(null);
  const [actionError, setActionError] = useState('');
  const [showPanel, setShowPanel] = useState(true);
  const [hoveredContactId, setHoveredContactId] = useState<string | null>(null);
  const [selectedObjectId, setSelectedObjectId] = useState<string | null>(null);
  const [useThreeScene, setUseThreeScene] = useState(true);
  const leftPanelRef = useRef<HTMLElement>(null);
  const rightPanelRef = useRef<HTMLElement>(null);
  const [activePanel, setActivePanel] =
    useState<(typeof hudPanels)[number]['id'] | null>('objects');

  useEffect(() => {
    if (lastActionError) {
      setActionError(lastActionError);
      const timer = setTimeout(() => setActionError(''), 3000);
      return () => clearTimeout(timer);
    }
  }, [lastActionError, update_index]);

  const { cameraYaw, cameraPitch, zoomScale, rotateCamera, handleZoom, activeKeys } = useShuttleControls(act, linkedToShuttle, isDocked, shuttleAngle, shuttlePitch, shuttleThrust);
  const ourPos = ourObject ? [ourObject.position_x || 0, ourObject.position_y || 0, ourObject.position_z || 0] : [0, 0, 0];
  const focusX = linkedToShuttle ? ourPos[0] : 0;
  const focusY = linkedToShuttle ? ourPos[1] : 0;
  const focusZ = linkedToShuttle ? ourPos[2] : 0;

  const selectedObject = map_objects.find((object) => object.id === selectedObjectId);
  const range = selectedObject && ourObject ? objectRange(ourObject, selectedObject) : undefined;
  const canMatchVelocity = !!linkedToShuttle && !isDocked && !!selectedObject &&
    selectedObject.id !== ourObject?.id;
  const canDock = selectedObject?.render_mode === 'station' &&
    !selectedObject.occupied && range !== undefined && range <= (selectedObject.docking_range ?? 20);

  const handleMapClick: ThreeOrbitalSceneProps['onMapClick'] = (
    worldX, worldY, clickType, altKey, objectId, clickZ,
  ) => {
    if (isDocked) return;
    switch (clickType) {
      case 'cancel':
        act('clearPendingTarget');
        break;
      case 'right':
        if (useThreeScene && !altKey) setActivePanel('navigation');
        act('setTargetCoords', { x: worldX, y: worldY, z: clickZ ?? focusZ, altKey, objectId });
        break;
      case 'double':
        if (objectId) act('dock', { stationId: objectId });
        break;
    }
  };

  const mapProps = {
    map_objects, update_index, zoomScale, shuttleAngle, shuttlePitch, shuttleThrust,
    shuttleHeading, shuttleHeadingPitch, shuttleMaxSpeed, ourObject,
    targetX, targetY, targetZ, pendingTargetX, pendingTargetY, pendingTargetZ,
    hasPendingTarget, autopilotEnabled, cameraYaw, cameraPitch, focusX, focusY, focusZ,
    shuttleVelX, shuttleVelY, shuttleVelZ, onRotate: rotateCamera, onZoom: handleZoom,
    onMapClick: handleMapClick,
  };
  const flightControls = (
    <FlightControls
      isDocked={isDocked}
      shuttleAngle={shuttleAngle}
      shuttlePitch={shuttlePitch}
      shuttleThrust={shuttleThrust}
      act={act}
      activeKeys={activeKeys}
    />
  );
  const navigation = (
    <NavigationStatus
      compact={useThreeScene}
      isDocked={isDocked}
      dockedStation={dockedStation}
      hasPendingTarget={hasPendingTarget}
      pendingTargetX={pendingTargetX}
      pendingTargetY={pendingTargetY}
      pendingTargetZ={pendingTargetZ}
      autopilotMode={autopilotMode}
      targetObjectId={targetObjectId}
      targetX={targetX}
      targetY={targetY}
      targetZ={targetZ}
      act={act}
    />
  );
  const jumpDrive = (
    <JumpDrivePanel
      hasJumpDrive={hasJumpDrive}
      currentSystemName={currentSystemName}
      isJumping={isJumping}
      jumpReady={jumpReady}
      isDocked={isDocked}
      jumpDestinations={jumpDestinations}
      jumpCooldownRemaining={jumpCooldownRemaining}
      selectedJumpDestination={selectedJumpDestination}
      setSelectedJumpDestination={setSelectedJumpDestination}
      act={act}
    />
  );
  const engineDetails = (
    <EnginePanel
      compact={useThreeScene}
      engineInfo={engineInfo}
      estThrust={estThrust}
      act={act}
      isDocked={isDocked}
    />
  );

  if (useThreeScene) {
    const panel = hudPanels.find(({ id }) => id === activePanel);
    const flightState = describeFlightState({
      isDocked: !!isDocked,
      autopilotEnabled: !!autopilotEnabled,
      hasPendingTarget: !!hasPendingTarget,
      phase: autopilotPhase,
      thrust: shuttleThrust,
    });
    return (
      <Window width={1100} height={750} theme="Orbital_Map">
        <Window.Content>
          <div className="orbital-layout-3d">
            <ThreeOrbitalScene
              {...mapProps}
              leftPanelRef={leftPanelRef}
              rightPanelRef={rightPanelRef}
              brakingDistance={brakingDistance}
              selectedObjectId={selectedObjectId}
              hoveredObjectId={hoveredContactId}
              onObjectSelect={setSelectedObjectId}
              onHoverObject={setHoveredContactId}
              onUnavailable={() => {
                setUseThreeScene(false);
                setSelectedObjectId(null);
                setHoveredContactId(null);
              }}
            />
            <header className="orbital-hud-header">
              <span>Horizon / Orbital navigation</span>
              <div className="orbital-hud-center">
                <div
                  className={`orbital-hud-status ${actionError ? 'is-red' : flightState.tone}`}
                  role="status"
                >
                  {actionError || flightState.label}
                </div>
                {!!linkedToShuttle && !isDocked && (
                  <FlightReadout
                    brakingDistance={brakingDistance}
                    brakeAcceleration={currentAcceleration}
                    primaryBodyName={primaryBodyName}
                  />
                )}
              </div>
              <div className="orbital-hud-view">
                <span>{currentSystemName === 'Unknown' ? 'Local space' : currentSystemName}</span>
                <button type="button" aria-label="Zoom out" onClick={() => handleZoom(0.7)}>−</button>
                <span>{zoomScale.toFixed(1)}×</span>
                <button type="button" aria-label="Zoom in" onClick={() => handleZoom(1.3)}>+</button>
              </div>
            </header>

            {panel && (
              <aside
                key={panel.id}
                ref={leftPanelRef}
                className="orbital-hud-rail orbital-contacts-rail"
                id="orbital-hud-panel"
                aria-label={panel.label}
                data-panel={panel.id}
              >
                {activePanel !== 'objects' && (
                  <h2 className="orbital-hud-heading">{panel.label}</h2>
                )}
                {activePanel === 'objects' && (
                  <NearbyContacts
                    map_objects={map_objects}
                    ourObject={ourObject}
                    act={act}
                    selectedContactId={selectedObjectId}
                    onContactSelect={setSelectedObjectId}
                    onContactHover={setHoveredContactId}
                  />
                )}
                {activePanel === 'sensors' && (
                  <p className="orbital-hud-note">No sensor feed available.</p>
                )}
                {activePanel === 'vessel' && (
                  !linkedToShuttle ? <p className="orbital-hud-note">No shuttle linked.</p> : (
                    <>
                      <h3>{shuttleName}</h3>
                      <div className="orbital-stat-tiles">
                        <div className="orbital-stat">
                          <b>{Math.hypot(shuttleVelX, shuttleVelY, shuttleVelZ).toFixed(1)}</b>
                          <i>Speed km/s</i>
                        </div>
                        <div className="orbital-stat">
                          <b>{shuttleHeading.toFixed(0)}°</b>
                          <i>Heading</i>
                        </div>
                      </div>
                      <dl className="orbital-hud-data">
                        <dt>Position</dt><dd>{ourPos.map((value) => value.toFixed(0)).join(' / ')}</dd>
                      </dl>
                      {flightControls}
                      <FlightAssists act={act} sasMode={sasMode} rcsMode={rcsMode} />
                    </>
                  )
                )}
                {activePanel === 'engines' && engineDetails}
                {activePanel === 'navigation' && <>{navigation}{jumpDrive}</>}
              </aside>
            )}
            {selectedObject && (
              <aside ref={rightPanelRef} className="orbital-hud-rail orbital-detail-rail">
                <OrbitalObjectDetails object={selectedObject} range={range} />
              </aside>
            )}

            <nav className="orbital-hud-toolbar orbital-hud-tabs" aria-label="Orbital panels">
              {hudPanels.map(({ id, label }) => (
                <button
                  key={id}
                  type="button"
                  aria-label={label}
                  aria-expanded={activePanel === id}
                  aria-controls={panel ? 'orbital-hud-panel' : undefined}
                  onClick={() => {
                    setHoveredContactId(null);
                    setActivePanel((current) => current === id ? null : id);
                  }}
                >
                  <OrbitalPanelIcon panel={id} />
                </button>
              ))}
            </nav>
            <div className="orbital-hud-toolbar orbital-hud-actions" role="group" aria-label="Flight commands">
              <button type="button" disabled={!linkedToShuttle || isDocked} onClick={() => {
                setActivePanel('navigation');
                if (selectedObject && !hasPendingTarget) {
                  handleMapClick(selectedObject.position_x, selectedObject.position_y, 'right', false, selectedObject.id, selectedObject.position_z);
                }
              }}>Course</button>
              <button type="button" className="is-danger" title="Brake to a full stop" disabled={!linkedToShuttle || isDocked} onClick={() => act('full_stop')}>Stop</button>
              <button
                type="button"
                title="Burn until the selected contact's velocity is matched"
                disabled={!canMatchVelocity}
                onClick={() => selectedObject && act('match_velocity', { objectId: selectedObject.id })}
              >Match</button>
              <button type="button" disabled={!linkedToShuttle || (!isDocked && !canDock)} onClick={() => {
                if (isDocked) act('undock');
                else if (canDock && selectedObject) act('dock', { stationId: selectedObject.id });
              }}>{isDocked ? 'Undock' : 'Dock'}</button>
            </div>
          </div>
        </Window.Content>
      </Window>
    );
  }

  return (
    <Window width={1100} height={750} theme="Orbital_Map">
      <Window.Content>
        <Flex height="100%">
          <Flex.Item grow>
            <Box position="relative" height="100%" backgroundColor="#0a0a1a">
              {/* === HTML СТАТУС АВТОПИЛОТА / ДОКИНГА === */}
              {(isDocked || autopilotEnabled || hasPendingTarget || '') && (
                <Box
                  position="absolute"
                  top="15px"
                  left="50%"
                  style={{
                    transform: 'translateX(-50%)',
                    zIndex: 10,
                    pointerEvents: 'none',
                    textShadow: `0 0 8px ${isDocked ? '#ff5050' : autopilotEnabled ? '#32ff32' : '#ffc800'}`,
                    fontWeight: 'bold',
                    letterSpacing: '1px',
                    backgroundColor: 'rgba(10, 15, 30, 0.85)',
                    border: `1px solid ${isDocked ? 'rgba(255, 80, 80, 0.5)' : autopilotEnabled ? 'rgba(50, 255, 50, 0.5)' : 'rgba(255, 200, 0, 0.5)'}`,
                    padding: '4px 32px',
                    fontFamily: 'monospace',
                    fontSize: '0.9em',
                    color: isDocked ? '#ff5050' : autopilotEnabled ? '#32ff32' : '#ffc800',
                  }}
                >
                  {isDocked ? 'DOCKED' : autopilotEnabled ? 'AUTOPILOT ENGAGED' : hasPendingTarget ? 'COURSE PENDING' : ''}
                </Box>
              )}

              {/* Кнопка сворачивания панели */}
              <Button
                icon={showPanel ? 'angle-double-right' : 'angle-double-left'}
                tooltip={showPanel ? 'Скрыть панель управления' : 'Показать панель управления'}
                style={{ position: 'absolute', top: '10px', right: '10px', zIndex: 10 }}
                color="primary"
                onClick={() => setShowPanel(!showPanel)}
              />
              <Flex style={{ position: 'absolute', top: '10px', right: '40px', zIndex: 10 }}>
                <Button compact icon="search-plus" onClick={() => handleZoom(1.3)} tooltip="Zoom In" />
                <Button compact icon="search-minus" onClick={() => handleZoom(0.7)} tooltip="Zoom Out" />
                <Box as="span" ml={1} fontSize="0.8em" color="label" lineHeight="22px">
                  Zoom: {zoomScale.toFixed(1)}x
                </Box>
              </Flex>

              {/* === МИНИ-ГРАФИК ДВИГАТЕЛЕЙ === */}
              <EngineMiniGraph
                engineInfo={engineInfo}
                onTogglePanel={() => setShowEnginePanel(!showEnginePanel)}
                panelOpen={showEnginePanel}
              />

              {showEnginePanel && (
                <Box position="absolute" bottom="100px" left="calc(50% - 170px)" style={{ zIndex: 20 }}>
                  {engineDetails}
                </Box>
              )}

              <SupercruiseMapCanvas
                {...mapProps}
                cameraDistance={600}
                shuttleAlt={ourPos[2]}
                isDocked={isDocked}
                highlightedObjectId={hoveredContactId}
              />
            </Box>
          </Flex.Item>

          {showPanel && (
            <Flex.Item
              width="260px"
              style={{
                maxHeight: '100%',
                backgroundColor: 'rgba(5, 10, 20, 0.9)',
                borderLeft: '1px solid rgba(0, 255, 255, 0.1)',
                display: 'flex',
                flexDirection: 'column',
              }}
            >
              <Box p={1} style={{ display: 'flex', flexDirection: 'column', height: '100%', overflowY: 'auto' }}>
                {!linkedToShuttle ? (
                  <NoticeBox>No shuttle linked</NoticeBox>
                ) : (
                  <>
                    {actionError && <NoticeBox color="red" mb={0.5} fontSize="0.8em">{actionError}</NoticeBox>}
                    <Box mb={1} style={{
                      backgroundColor: 'rgba(10, 20, 40, 0.7)',
                      border: '1px solid rgba(0, 255, 255, 0.2)',
                      borderRadius: '0px',
                      boxShadow: 'inset 0 0 10px rgba(0, 255, 255, 0.1)',
                      padding: '8px 12px',
                    }}>
                      <Box bold fontSize="1.3em" color="cyan" mb={0.5} style={{ textShadow: '0 0 5px rgba(0, 255, 255, 0.5)' }}>{shuttleName}</Box>
                      <Box fontSize="0.8em" color="#88ddff" fontFamily="monospace" style={{ letterSpacing: '1px' }} bold mb={0.5}>◉ Venture-Class</Box>
                      <Box fontFamily="monospace" fontSize="0.75em" color="label">
                        X: {ourPos[0]?.toFixed(0)} | Y: {ourPos[1]?.toFixed(0)} | Z: {ourPos[2]?.toFixed(0)}
                      </Box>
                    </Box>

                    {flightControls}

                    {navigation}
                    <NearbyContacts
                      map_objects={map_objects}
                      ourObject={ourObject}
                      act={act}
                      onContactHover={setHoveredContactId}
                    />

                    {jumpDrive}
                  </>
                )}
              </Box>
            </Flex.Item>
          )}
        </Flex>
      </Window.Content>
    </Window>
  );
};
