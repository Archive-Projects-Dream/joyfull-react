export type StationModel = 'horizon' | 'shipyard' | 'fuel' | 'mining' | 'radar' | 'trade';
export type StarClass = 'yellow_dwarf' | 'orange_dwarf';
export type PlanetSurface = 'rocky' | 'oceanic' | 'gas_giant';
export interface PlanetLandingSite {
  id: string;
  name: string;
  x: number;
  y: number;
  type: 'expedition' | 'special';
  status: 'charted' | 'loading' | 'available' | 'occupied' | 'unloading' | 'cooldown';
}

export interface MapObject {
  id: string;
  name: string;
  position_x: number;
  position_y: number;
  position_z: number;
  velocity_x: number;
  velocity_y: number;
  velocity_z: number;
  radius: number;
  render_mode: string;
  vel_mult: number;
  priority: number;
  supercruise_color: string;
  star_class?: StarClass;
  planet_surface?: PlanetSurface;
  planet_surface_seed?: number;
  atmosphere_radius?: number;
  // [HORIZON-EDIT] orbital-flight-6dof
  contact_range?: number;
  relative_speed?: number;
  closing_speed?: number;
  low_orbit_radius?: number;
  max_orbit_radius?: number;
  // [/HORIZON-EDIT]
  // [HORIZON-EDIT] orbital-signals
  beacon_frequency?: number;
  // [/HORIZON-EDIT]
  landing_sites?: PlanetLandingSite[];
  landing_range?: number;
  system_id?: string;
  docking_range?: number;
  docking_available?: boolean;
  station_model?: StationModel;
  station_visual_radius?: number;
  is_docked?: boolean;
  occupied?: boolean;
  position_history?: Array<number>;
  predicted_path?: Array<number>;
  thrust_x?: number;
  thrust_y?: number;
  thrust_z?: number;
  thrust_angle?: number;
  thrust_pitch?: number;
  thrust_power?: number;
  heading?: number;
  heading_pitch?: number;
  // [HORIZON-EDIT] orbital-flight-6dof
  attitude?: [number, number, number, number];
  heading_roll?: number;
  angular_velocity?: [number, number, number];
  applied_power?: number;
  // [/HORIZON-EDIT]
  max_speed?: number;
  autopilot_phase?: string;
  primary_body?: string | null;
  braking_distance?: number;
  acceleration?: number;
  autopilot_enabled?: boolean;
  hasPendingTarget?: boolean;
  pendingTargetX?: number;
  pendingTargetY?: number;
  pendingTargetZ?: number;
  orbit_center_id?: string;
  orbit_radius?: number;
  orbit_inclination?: number;
  orbit_ascension?: number;
  landable?: boolean;
}

export interface NearbyObject {
  id: string;
  name: string;
  distance: number;
  type: string;
  occupied: boolean;
}

export interface JumpDestination {
  id: string;
  name: string;
  description: string;
}

// [HORIZON-EDIT] orbital-flight-6dof
export interface OrbitSettings {
  orbitRadius: number;
  inclination: number;
  direction: 1 | -1;
}

export interface OrbitPlan {
  id: string;
  name: string;
  radius: number;
  inclination: number;
  direction: 1 | -1;
  speed: number;
  locked: boolean | number;
}

export interface RcsInfo {
  ready: number;
  water: number;
  capacity: number;
  lines: { water: number; capacity: number }[];
  pods: {
    face: string;
    status: 'Ready' | 'Dry' | 'Loose' | 'Blocked';
    arm: number;
    line: number;
  }[];
}
// [/HORIZON-EDIT]

export interface EngineInfo {
  // [HORIZON-EDIT] orbital-flight-6dof
  mount?: 'Clear' | 'Blocked' | 'Unwelded' | 'Misaligned';
  face?: string;
  fixed?: boolean;
  // [/HORIZON-EDIT]
  name: string;
  fuel: number;
  maxFuel: number;
  enabled: boolean;
  connected: boolean;
  hasSmes: boolean;
  ref: string;
}

// [HORIZON-EDIT] orbital-signals
export type AimAngles = [azimuth: number, elevation: number];
export type SensorPoint = [number, number, number];
export type LostContact = {
  id: string;
  name: string;
  seen: number;
  source: 'Sensor' | 'Radar' | 'Beacon';
  point: SensorPoint;
  motion: SensorPoint;
};
export type SensorReport = [name: string, source: string, seen: number, point: SensorPoint];
export type BeamEntry = {
  text: string;
  outgoing: number | boolean;
  azimuth: number;
  elevation: number;
};
export type SignalDevice = {
  id: string;
  kind: 'radar' | 'transponder' | 'tightbeam';
  enabled: number | boolean;
  state: string;
  channel?: number;
  sector?: number | boolean;
  azimuth?: number;
  elevation?: number;
  revision?: number;
};
// [/HORIZON-EDIT]

// [HORIZON-EDIT] orbital-telecomms
export type FleetPreset = {
  faction: string;
  carrier: number;
  transponder: number;
};
// [/HORIZON-EDIT]

export interface SupercruiseMapData {
  // [HORIZON-EDIT] orbital-telecomms
  fleetKeys?: {
    serial?: string | null;
    label?: string | null;
    faction?: string | null;
    version?: number | null;
    revision: number;
    update?: number | null;
    authorized: boolean | number | null;
    matches: boolean | number;
    replaced: boolean | number;
    outdated: boolean | number;
  };
  shipRadio?: {
    bus: string;
    server: string;
    relay: string;
    serverId?: string | null;
    relayId?: string | null;
    profile?: string | null;
    preset?: FleetPreset | null;
    channel?: number | null;
    min: number;
    max: number;
    range: number;
    rx?: number | boolean | null;
    tx?: number | boolean | null;
    localReady: number | boolean;
    rxReady: number | boolean;
    txReady: number | boolean;
  };
  // [/HORIZON-EDIT]
  map_objects: MapObject[];
  linkedToShuttle: boolean;
  shuttleName: string;
  shuttleAngle: number;
  shuttlePitch: number;
  shuttleThrust: number;
  shuttleHeading: number;
  shuttleHeadingPitch: number;
  // [HORIZON-EDIT] orbital-flight-6dof
  sensorRange?: number | null;
  radarOnline?: number | boolean;
  rcsModules?: number;
  rcsInfo?: RcsInfo;
  thrustOffset?: number | null;
  // [/HORIZON-EDIT]
  // [HORIZON-EDIT] orbital-signals
  signalConsole?: number | boolean;
  sensorTime?: number;
  lostContacts?: LostContact[];
  sensorJournal?: SensorReport[] | null;
  signalShipId?: string;
  signalSilence?: number | boolean;
  baseSensorRange?: number;
  radarSectors?: AimAngles[];
  radarOmni?: number | boolean;
  beamLog?: BeamEntry[] | null;
  beamCooling?: number | boolean;
  beamTextLimit?: number;
  signalHardware?: SignalDevice[];
  canTune?: number | boolean;
  tuningBypassed?: number | boolean;
  minChannel?: number;
  maxChannel?: number;
  receiverOnline?: number | boolean;
  beaconOnline?: number | boolean;
  beaconRange?: number;
  beaconFrequency?: number;
  beaconCount?: number;
  bearingRange?: number;
  radarBearings?: [number, number, number][];
  tightbeamOnline?: number | boolean;
  tightbeamRange?: number;
  // [/HORIZON-EDIT]
  shuttleMaxSpeed: number;
  shuttleVelX: number;
  shuttleVelY: number;
  shuttleVelZ: number;
  update_index: number;
  ourObject: MapObject | null;
  autopilotEnabled: boolean;
  targetX: number | null;
  targetY: number | null;
  targetZ: number | null;
  hasPendingTarget: boolean;
  pendingTargetX: number | null;
  pendingTargetY: number | null;
  pendingTargetZ: number | null;
  isDocked: boolean;
  landingPlanet?: string | null;
  landingSite?: string | null;
  landingDescent?: boolean;
  stratospherePlanet?: string | null;
  dockedStation: string | null;
  nearbyStations: NearbyObject[];
  nearbyObjects: NearbyObject[];
  hasJumpDrive: boolean;
  isJumping: boolean;
  jumpCooldown: number;
  jumpReady: boolean;
  jumpCooldownRemaining: number;
  jumpDestinations: JumpDestination[];
  currentSystemName: string;
  lastActionError: string;
  autopilotMode?: number;
  targetObjectId?: string | null;
  engineInfo?: EngineInfo[];
  estThrust?: number;
  // Flight telemetry from the console (see get_flight_data in the DM module).
  autopilotPhase?: string;
  predictedPath?: Array<number>;
  // INFINITY (1e31) when the engines cannot brake the ship.
  brakingDistance?: number;
  // [HORIZON-EDIT] orbital-flight-6dof
  orbitPlan?: OrbitPlan;
  travelStopDistance?: number | null;
  turnSeconds?: number | null;
  // [/HORIZON-EDIT]
  // Engine acceleration at full power in ou/s^2, which is what braking has.
  currentAcceleration?: number;
  primaryBodyName?: string | null;
  primaryBodyId?: string | null;
  speed?: number;
  // SAS_* and RCS_* modes, absent until the console reports them.
  sasMode?: number;
  rcsMode?: number;
}
