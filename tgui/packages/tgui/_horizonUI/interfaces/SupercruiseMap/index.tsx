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
import { FlightCommands } from './screens/FlightCommands';
import { FlightReadout } from './screens/FlightReadout';
import { VesselReadout } from './screens/VesselReadout';
import { objectRange, OrbitalObjectDetails } from './screens/OrbitalObjectDetails';
// [HORIZON-EDIT] orbital-signals
import { OrbitalSignalControls } from './screens/OrbitalSignalControls';
import { ContactMemory, LostDetails, useContactMemory } from './screens/ContactMemory';
import { dragSight } from './components/ContactOverlay';
import { pointingCommand, SignalHardware } from './screens/SignalHardware';
import { aimAngles, canAimTightbeam, coverageZoom, type SignalLayers } from './components/OrbitalSignalLayers';
import type { AimAngles, SignalDevice } from './types';
// [/HORIZON-EDIT]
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
    landingPlanet = null,
    landingSite = null,
    landingDescent = false,
    stratospherePlanet = null,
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
  // [HORIZON-EDIT] orbital-signals
  const signalConsole = !!data.signalConsole;
  const panels = signalConsole
    ? hudPanels.filter(({ id }) => id === 'sensors' || id === 'objects')
    : hudPanels;
  const [signalLayers, setSignalLayers] = useState<SignalLayers>({
    radar: true, beacon: true, transponders: true, bearings: true, tightbeam: signalConsole,
  });
  const [mountId, setMountId] = useState<string>();
  const [trackLayers, setTrackLayers] = useState({ prediction: true, zone: true });
  const [sight, setSight] = useState<{
    id: string; ship: string; revision?: number; angles: AimAngles;
  }>();
  const mounts = data.signalHardware?.filter((device) =>
    device.kind !== 'transponder' && device.state === 'Ready' && !!device.enabled);
  const mount = mountId ? mounts?.find((device) => device.id === mountId)
    : mounts?.find((device) => device.kind === 'tightbeam');
  const focusMount = (device: SignalDevice) => {
    setMountId(device.id);
    setActivePanel('sensors');
    setSignalLayers((current) => ({ ...current, [device.kind]: true }));
  };
  // [/HORIZON-EDIT]
  const [useThreeScene, setUseThreeScene] = useState(true);
  const leftPanelRef = useRef<HTMLElement>(null);
  const rightPanelRef = useRef<HTMLElement>(null);
  // [HORIZON-EDIT] orbital-signals
  const [activePanel, setActivePanel] =
    useState<(typeof hudPanels)[number]['id'] | null>(signalConsole ? 'sensors' : 'objects');
  // [/HORIZON-EDIT]

  useEffect(() => {
    if (lastActionError) {
      setActionError(lastActionError);
    }
  }, [lastActionError]);

  useEffect(() => {
    if (!actionError) return;
    const timer = setTimeout(() => setActionError(''), 3000);
    return () => clearTimeout(timer);
  }, [actionError]);

  // [HORIZON-EDIT] orbital-signals
  const flightLocked = signalConsole || isDocked || !!landingPlanet;
  const initialZoom = signalConsole ? coverageZoom(Math.max(
    data.sensorRange ?? 0,
    data.beaconOnline ? data.beaconRange ?? 0 : 0,
    data.radarBearings?.length ? data.bearingRange ?? 0 : 0,
  )) : 1;
  // [/HORIZON-EDIT]
  const landingDestination = landingSite || landingPlanet;
  const landingStatus = landingDescent ? `Descending to ${landingDestination}` : `Preparing landing at ${landingDestination}`;
  const stratosphereStatus = stratospherePlanet && `Stratosphere · ${stratospherePlanet}`;
  // [HORIZON-EDIT] orbital-flight-6dof
  const { cameraYaw, cameraPitch, zoomScale, rotateCamera, handleZoom, activeKeys } =
    // [HORIZON-EDIT] orbital-signals
    useShuttleControls(act, linkedToShuttle, flightLocked, shuttleAngle, shuttlePitch, shuttleThrust, useThreeScene, initialZoom);
    // [/HORIZON-EDIT]
  // [/HORIZON-EDIT]
  const ourPos = ourObject ? [ourObject.position_x || 0, ourObject.position_y || 0, ourObject.position_z || 0] : [0, 0, 0];
  const focusX = linkedToShuttle ? ourPos[0] : 0;
  const focusY = linkedToShuttle ? ourPos[1] : 0;
  const focusZ = linkedToShuttle ? ourPos[2] : 0;

  // [HORIZON-EDIT] orbital-signals
  const visibleObjects = map_objects.filter((object) => {
    if (object.render_mode === 'transponder') return !useThreeScene || signalLayers.transponders;
    return !useThreeScene || object.render_mode !== 'shuttle' ||
      (!object.is_docked && !(isDocked && object.id === ourObject?.id));
  });
  // [/HORIZON-EDIT]
  const selectedObject = visibleObjects.find((object) => object.id === selectedObjectId);
  // [HORIZON-EDIT] orbital-signals
  const tracks = { ...useContactMemory(data, selectedObjectId, selectedObject), ...trackLayers };
  useEffect(() => {
    if (selectedObjectId && !selectedObject && !tracks.forecast) setSelectedObjectId(null);
  }, [selectedObject, selectedObjectId, tracks.forecast]);
  const sightActive = !!(sight && signalConsole && useThreeScene && activePanel === 'sensors'
    && mount?.id === sight.id && mount.revision === sight.revision && ourObject?.id === sight.ship);
  useEffect(() => {
    if (!sightActive) setSight(undefined);
  }, [sightActive]);
  const confirmSight = () => {
    if (!mount || !sightActive || !sight) return;
    act('point_instrument', pointingCommand(mount, sight.angles));
    if (mount.kind === 'tightbeam') setSelectedObjectId(null);
    setSight(undefined);
  };
  // [/HORIZON-EDIT]
  // [HORIZON-EDIT] orbital-flight-6dof
  useEffect(() => {
    if (hoveredContactId && !visibleObjects.some((object) => object.id === hoveredContactId)) {
      setHoveredContactId(null);
    }
  }, [hoveredContactId, visibleObjects]);
  const range = selectedObject && ourObject
    ? selectedObject.contact_range ?? objectRange(ourObject, selectedObject)
    : undefined;
  // [/HORIZON-EDIT]
  const canMatchVelocity = !!linkedToShuttle && !flightLocked && !!selectedObject &&
    // [HORIZON-EDIT] orbital-signals
    selectedObject.id !== ourObject?.id && selectedObject.render_mode !== 'transponder';
    // [/HORIZON-EDIT]
  const canDock = selectedObject?.render_mode === 'station' &&
    !selectedObject.occupied && (selectedObject.docking_available ?? true) &&
    range !== undefined && range <= (selectedObject.docking_range ?? 20);

  const handleMapClick: ThreeOrbitalSceneProps['onMapClick'] = (
    worldX, worldY, clickType, altKey, objectId, clickZ,
  ) => {
    // [HORIZON-EDIT] orbital-signals
    if (signalConsole && mount && ourObject && clickType === 'right' && activePanel === 'sensors') {
      const hit = visibleObjects.find((object) => object.id === objectId);
      const angles = aimAngles(
        (hit?.position_x ?? worldX) - focusX, (hit?.position_y ?? worldY) - focusY,
        (hit?.position_z ?? clickZ ?? focusZ) - focusZ,
      );
      if (angles) {
        focusMount(mount);
        if (mount.kind === 'tightbeam') setSelectedObjectId(null);
        act('point_instrument', pointingCommand(mount, angles));
      }
      return;
    }
    // [/HORIZON-EDIT]
    if (flightLocked) return;
    switch (clickType) {
      case 'cancel':
        act('clearPendingTarget');
        break;
      case 'right':
        // [HORIZON-EDIT] orbital-signals
        if (!altKey && visibleObjects.some((object) => object.id === objectId && object.render_mode === 'transponder')) return;
        // [/HORIZON-EDIT]
        if (useThreeScene && !altKey) setActivePanel('navigation');
        act('setTargetCoords', { x: worldX, y: worldY, z: clickZ ?? focusZ, altKey, objectId });
        break;
      case 'double':
        if (objectId && (!useThreeScene || visibleObjects.some((object) =>
          object.id === objectId &&
          (object.render_mode === 'planet' || (
            object.render_mode === 'station' && (object.docking_available ?? !object.occupied)
          )),
        ))) {
          act('dock', { stationId: objectId });
        }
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
      // [HORIZON-EDIT] orbital-flight-6dof
      orbitPlan={useThreeScene ? data.orbitPlan : undefined}
      onSetOrbit={useThreeScene && targetObjectId && map_objects.some(
        (item) => item.id === targetObjectId && item.render_mode === 'planet',
      ) ? () => setSelectedObjectId(targetObjectId) : undefined}
      // [/HORIZON-EDIT]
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
      // [HORIZON-EDIT] orbital-flight-6dof
      rcsInfo={data.rcsInfo}
      thrustOffset={data.thrustOffset}
      // [/HORIZON-EDIT]
      estThrust={estThrust}
      act={act}
      isDocked={isDocked}
    />
  );

  // [HORIZON-EDIT] orbital-signals
  if (useThreeScene || signalConsole) {
    const panel = panels.find(({ id }) => id === activePanel);
    // [/HORIZON-EDIT]
    const canFly = linkedToShuttle && !flightLocked;
    // [HORIZON-EDIT] orbital-signals
    const tightbeamRange = data.tightbeamRange ?? 0;
    const dish = mount?.kind === 'tightbeam' ? mount : undefined;
    const contactAim = selectedObject && ourObject && (!dish ||
      canAimTightbeam(ourObject, selectedObject, tightbeamRange))
      ? aimAngles(selectedObject.position_x - focusX, selectedObject.position_y - focusY,
        selectedObject.position_z - focusZ) : undefined;
    const following = dish && contactAim && selectedObject &&
      (selectedObject.render_mode === 'shuttle' || selectedObject.render_mode === 'transponder')
      ? selectedObject : undefined;
    const hasSector = !!data.radarSectors?.length;
    const sphereRange = hasSector && !data.radarOmni ? data.baseSensorRange : data.sensorRange;
    const signalView = activePanel === 'sensors' && ourObject ? {
      radarRange: signalLayers.radar ? sphereRange ?? 0 : 0,
      sectors: signalLayers.radar ? data.radarSectors : undefined,
      sectorRange: signalLayers.radar && hasSector ? data.sensorRange ?? 0 : 0,
      beaconRange: signalLayers.beacon && data.beaconOnline ? data.beaconRange ?? 0 : 0,
      bearingRange: data.bearingRange ?? 0,
      bearings: signalLayers.bearings && data.receiverOnline ? data.radarBearings ?? [] : [],
      tightbeamRange: signalLayers.tightbeam && dish && !tracks.forecast ? tightbeamRange : 0,
      manualAim: following ? contactAim :
        dish ? [dish.azimuth ?? 0, dish.elevation ?? 0] as AimAngles : undefined,
    } : undefined;
    const fitSignals = () => {
      const radius = Math.max(signalView?.radarRange ?? 0, signalView?.beaconRange ?? 0,
        signalView?.bearings.length ? signalView.bearingRange : 0,
        signalView?.sectorRange ?? 0, signalView?.tightbeamRange ?? 0);
      if (radius > 0) handleZoom(coverageZoom(radius) / zoomScale);
    };
    // [/HORIZON-EDIT]
    const matchVelocity = canMatchVelocity && selectedObject
      ? () => act('match_velocity', { objectId: selectedObject.id })
      : undefined;
    const plotCourse = () => {
      setActivePanel('navigation');
      // [HORIZON-EDIT] orbital-signals
      if (selectedObject && selectedObject.render_mode !== 'transponder' && !hasPendingTarget) {
      // [/HORIZON-EDIT]
        handleMapClick(
          selectedObject.position_x, selectedObject.position_y, 'right',
          false, selectedObject.id, selectedObject.position_z,
        );
      }
    };
    const toggleDock = () => {
      if (isDocked) act('undock');
      else if (canDock && selectedObject) act('dock', { stationId: selectedObject.id });
    };
    const flightState = describeFlightState({
      isDocked: !!isDocked,
      autopilotEnabled: !!autopilotEnabled,
      hasPendingTarget: !!hasPendingTarget,
      phase: autopilotPhase,
      thrust: shuttleThrust,
      // [HORIZON-EDIT] orbital-flight-6dof
      sasMode,
      rcsModules: data.rcsModules,
      angularVelocity: ourObject?.angular_velocity,
      // [/HORIZON-EDIT]
    });
    return (
      <Window width={1100} height={750} theme="Orbital_Map">
        <Window.Content>
          <div className="orbital-layout-3d">
            {/* [HORIZON-EDIT] orbital-signals */}
            {useThreeScene ? <ThreeOrbitalScene
              {...mapProps}
              /* [HORIZON-EDIT] orbital-flight-6dof */
              shuttleThrust={ourObject?.applied_power ?? shuttleThrust}
              /* [/HORIZON-EDIT] */
              map_objects={visibleObjects}
              /* [HORIZON-EDIT] orbital-signals */
              signalView={signalView}
              tracks={activePanel === 'sensors' || tracks.forecast || tracks.recovery ? tracks : undefined}
              sight={sightActive ? sight?.angles : undefined}
              sightHalfAngle={mount?.kind === 'radar' ? 30 : 2}
              onSightConfirm={confirmSight}
              onRotate={sightActive ? (dx, dy) => setSight((old) =>
                old && { ...old, angles: dragSight(old.angles, dx, dy) }) : rotateCamera}
              /* [/HORIZON-EDIT] */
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
            /> : (
              <SupercruiseMapCanvas {...mapProps} cameraDistance={600}
                shuttleAlt={ourPos[2]} isDocked={isDocked} highlightedObjectId={hoveredContactId} />
            )}
            {sightActive && sight && <div className="orbital-sight">
              <span>{mount?.kind === 'radar' ? 'Radar · 60°' : 'Tightbeam'} · Drag to aim</span>
              <button type="button" onClick={confirmSight}>Apply · RMB</button>
              <button type="button" onClick={() => setSight(undefined)}>Cancel</button>
            </div>}
            {/* [/HORIZON-EDIT] */}
            <header className="orbital-hud-header">
              {/* [HORIZON-EDIT] orbital-signals */}
              <span>{signalConsole ? 'Orbital signals' : 'Orbital navigation'}
                {!!data.signalSilence && <strong className="orbital-silent-flag"> · SILENT</strong>}
              </span>
              {signalConsole ? (
                <div className="orbital-station-name" title={shuttleName}>
                  {shuttleName || 'No ship linked'}
                </div>
              ) : (
              <div className="orbital-hud-center">
                <div
                  className={`orbital-hud-status ${actionError ? 'is-red' : flightState.tone}`}
                  role="status"
                >
                  {/* [HORIZON-EDIT] orbital-flight-6dof */}
                  {actionError || (landingPlanet ? landingStatus
                    : data.orbitPlan ? flightState.label : stratosphereStatus || flightState.label)}
                  {/* [/HORIZON-EDIT] */}
                </div>
                {!!linkedToShuttle && !isDocked && (
                  <FlightReadout
                    // [HORIZON-EDIT] orbital-flight-6dof
                    brakingDistance={data.travelStopDistance ?? brakingDistance}
                    turnSeconds={data.turnSeconds}
                    // [/HORIZON-EDIT]
                    brakeAcceleration={currentAcceleration}
                    primaryBodyName={primaryBodyName}
                  />
                )}
              </div>
              )}
              <div className="orbital-hud-view">
                <span>{currentSystemName === 'Unknown' ? 'Local space' : currentSystemName}</span>
                {sightActive && sight ? <span>AZ {sight.angles[0].toFixed(1)}° · EL {sight.angles[1].toFixed(1)}°</span>
                  : <>
                    <button type="button" aria-label="Zoom out" onClick={() => handleZoom(0.7)}>−</button>
                    <span>{zoomScale.toFixed(zoomScale < 0.1 ? 2 : 1)}×</span>
                    <button type="button" aria-label="Zoom in" onClick={() => handleZoom(1.3)}>+</button>
                  </>}
              </div>
              {/* [/HORIZON-EDIT] */}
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
                {/* [HORIZON-EDIT] orbital-flight-6dof */}
                {activePanel !== 'objects' && activePanel !== 'sensors' && (
                  <h2 className="orbital-hud-heading">{panel.label}</h2>
                )}
                {(activePanel === 'objects' || activePanel === 'sensors') && (
                  <NearbyContacts
                    key={activePanel}
                    sensorsOnly={activePanel === 'sensors'}
                    sensorRange={data.sensorRange}
                    radarOnline={!!data.radarOnline}
                    map_objects={visibleObjects}
                    ourObject={ourObject}
                    act={act}
                    selectedContactId={selectedObjectId}
                    onContactSelect={setSelectedObjectId}
                    onContactHover={setHoveredContactId}
                  />
                )}
                {/* [/HORIZON-EDIT] */}
                {/* [HORIZON-EDIT] orbital-signals */}
                {activePanel === 'sensors' && !!linkedToShuttle && (
                  <ContactMemory data={data} track={tracks} select={setSelectedObjectId}
                    toggle={(layer) => setTrackLayers((old) => ({ ...old, [layer]: !old[layer] }))} />
                )}
                {useThreeScene && activePanel === 'sensors' && !!linkedToShuttle && (
                  <OrbitalSignalControls layers={signalLayers}
                    onChange={(layer) => setSignalLayers((current) => ({ ...current, [layer]: !current[layer] }))}
                    sensorRange={data.sensorRange ?? 0} beaconRange={data.beaconRange ?? 0}
                    sectorOnly={hasSector && !data.radarOmni} baseSensorRange={data.baseSensorRange}
                    bearingCount={data.radarBearings?.length ?? 0}
                    receiverOnline={!!data.receiverOnline} beaconOnline={!!data.beaconOnline}
                    frequency={data.beaconFrequency} beaconCount={data.beaconCount}
                    tightbeamOnline={!!data.tightbeamOnline}
                    showAim={signalConsole}
                    aimStatus={following ? 'Tracking ' + following.name : tracks.forecast ? 'Contact lost'
                      : dish ? `AZ ${dish.azimuth}° · EL ${dish.elevation}°` : 'Select antenna'}
                    onFit={fitSignals} />
                )}
                {/* [/HORIZON-EDIT] */}
                {activePanel === 'vessel' && (
                  !linkedToShuttle ? <p className="orbital-hud-note">No shuttle linked.</p> : (
                    <>
                      <VesselReadout
                        name={shuttleName}
                        speed={Math.hypot(shuttleVelX, shuttleVelY, shuttleVelZ)}
                        brakingDistance={data.brakingDistance}
                        acceleration={data.currentAcceleration}
                      />
                      <details className="orbital-assist-panel" open>
                        <summary>Flight assist</summary>
                        {/* [HORIZON-EDIT] orbital-flight-6dof */}
                        <FlightAssists act={act} sasMode={sasMode} rcsMode={rcsMode} disabled={!!flightLocked} />
                        {/* [/HORIZON-EDIT] */}
                        <button
                          type="button"
                          className="orbital-match-velocity"
                          disabled={!matchVelocity}
                          onClick={matchVelocity}
                        >
                          Match velocity
                        </button>
                      </details>
                      <dl className="orbital-hud-data">
                        <dt>Heading</dt><dd>{shuttleHeading.toFixed(0)}°</dd>
                        {/* [HORIZON-EDIT] orbital-flight-6dof */}
                        <dt>Roll · Z / C</dt>
                        <dd>{(ourObject?.heading_roll ?? 0).toFixed(0)}° · {(ourObject?.angular_velocity?.[0] ?? 0).toFixed(1)}°/s</dd>
                        <dt>RCS pods</dt><dd>{data.rcsModules ?? '—'}</dd>
                        {/* [/HORIZON-EDIT] */}
                        <dt>Position</dt><dd>{ourPos.map((value) => value.toFixed(0)).join(' / ')}</dd>
                      </dl>
                      {flightControls}
                    </>
                  )
                )}
                {activePanel === 'engines' && engineDetails}
                {activePanel === 'navigation' && <>{navigation}{jumpDrive}</>}
              </aside>
            )}
            {/* [HORIZON-EDIT] orbital-signals */}
            {(signalConsole || selectedObject || tracks.forecast) && (
              <aside ref={rightPanelRef} className={`orbital-hud-rail orbital-detail-rail${signalConsole ? ' orbital-signal-rail' : ''}`}>
                <LostDetails track={tracks} onClear={() => setSelectedObjectId(null)} />
                {signalConsole && <SignalHardware data={data} act={act} focused={mount}
                  following={following} lost={!!tracks.forecast} aiming={sightActive}
                  onManual={() => setSelectedObjectId(null)}
                  onSight={useThreeScene && mount && ourObject ? () => {
                    focusMount(mount);
                    setSight({ id: mount.id, ship: ourObject.id, revision: mount.revision,
                      angles: (following && contactAim) || [mount.azimuth ?? 0, mount.elevation ?? 0] });
                  } : undefined}
                  onFocus={focusMount} contactAim={contactAim} />}
                {selectedObject && <OrbitalObjectDetails
                  object={selectedObject}
                  range={range}
                  orbitCenterName={selectedObject.orbit_center_id
                    ? map_objects.find((object) => object.id === selectedObject.orbit_center_id)?.name
                    : undefined}
                  // [HORIZON-EDIT] orbital-flight-6dof
                  orbitPlan={data.orbitPlan}
                  onOrbit={canFly && selectedObject.render_mode === 'planet'
                    ? (settings) => act('orbit_planet', { planetId: selectedObject.id, ...settings })
                    : undefined}
                  onLeaveOrbit={canFly ? () => act('leave_orbit') : undefined}
                  // [/HORIZON-EDIT]
                  onLand={canFly && range !== undefined && range <= (selectedObject.landing_range ?? 0)
                    ? (siteId) => act('land_at_site', { planetId: selectedObject.id, siteId })
                    : undefined}
                />}
              </aside>
            )}
            {/* [/HORIZON-EDIT] */}

            <nav className="orbital-hud-toolbar orbital-hud-tabs" aria-label="Orbital panels">
              {/* [HORIZON-EDIT] orbital-signals */}
              {panels.map(({ id, label }) => (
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
              {/* [/HORIZON-EDIT] */}
            </nav>
            {/* [HORIZON-EDIT] orbital-signals */}
            {!signalConsole && <FlightCommands
              docked={!!isDocked}
              onCourse={canFly ? plotCourse : undefined}
              onStop={canFly ? () => act('full_stop') : undefined}
              onMatch={matchVelocity}
              onDock={linkedToShuttle && !landingPlanet && (isDocked || canDock) ? toggleDock : undefined}
            />}
            {/* [/HORIZON-EDIT] */}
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
              {(landingPlanet || isDocked || autopilotEnabled || hasPendingTarget || '') && (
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
                  {landingPlanet ? `LANDING AT ${landingDestination}` : isDocked ? 'DOCKED' : autopilotEnabled ? 'AUTOPILOT ENGAGED' : hasPendingTarget ? 'COURSE PENDING' : ''}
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
                /* [HORIZON-EDIT] orbital-signals */
                map_objects={visibleObjects}
                /* [/HORIZON-EDIT] */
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
                      /* [HORIZON-EDIT] orbital-signals */
                      map_objects={visibleObjects}
                      /* [/HORIZON-EDIT] */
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
