/**
 * Supercruise physics constants.
 *
 * UNITS. Every orbital value in the codebase uses this one scale:
 *   length        orbital unit (ou)
 *   time          second
 *   velocity      ou/s
 *   acceleration  ou/s^2
 *   mass          orbital mass unit, a star is 5000, a planet is 200
 *   mu            ou^3/s^2, equals mass * ORBITAL_G
 *   angles        degrees at the BYOND boundary, radians inside maths helpers
 *
 * Do not introduce a second scale. Every "magic" tuning multiplier that used
 * to live in the autopilot existed only because thrust, gravity and orbital
 * speed were measured in three different scales.
 */

/// Length of one physics step in seconds. The subsystem fires every 0.2 s and
/// runs two of these; a fixed step keeps results identical under server lag.
#define ORBITAL_PHYSICS_STEP 0.1
/// Hard cap on steps per fire(). A two second hitch must not teleport a ship.
#define ORBITAL_PHYSICS_MAX_SUBSTEPS 5

/// Gravitational constant in orbital units. Picked so that a stand-off orbit
/// around a planet (mu 4000, r 50) runs at ~8.9 ou/s and around a star
/// (mu 100000, r 200) at ~22 ou/s, both comfortably inside ship top speed.
#define ORBITAL_G 20

/// Permanent virtual level holding a station service module and its berth.
#define ZTRAIT_ORBITAL_STATION "Orbital Station"

/// Returns the standard gravitational parameter of a mass.
#define ORBITAL_MU(mass_value) ((mass_value) * ORBITAL_G)

/// Celestial bodies run on rails at a slower tempo than ships so a planet
/// takes roughly half an hour per revolution instead of under two minutes.
/// This is a deliberate gameplay compromise: body motion is kinematic and is
/// NOT consistent with ORBITAL_G. Ships are the only Newtonian objects.
#define ORBITAL_BODY_TIME_SCALE 0.05

/// Sphere of influence hysteresis. Capture below enter, release above exit.
/// Without the gap an object on the boundary flip-flops every single tick.
#define ORBITAL_SOI_ENTER_FACTOR 0.95
#define ORBITAL_SOI_EXIT_FACTOR 1.05

/// Floor on distance used in the gravity divisor, stops a division blow-up
/// when something passes through the centre of a body.
#define ORBITAL_MIN_GRAVITY_DISTANCE 0.5

/// Below this acceleration a pull is not worth integrating.
#define ORBITAL_MIN_GRAVITY_ACCEL 0.0001

/// SOI radius of a planet as a fraction of its orbit radius, clamped into a
/// playable band. Derived from the mass ratio, same shape as the real
/// Hill sphere but tuned rather than exact.
#define ORBITAL_SOI_MIN 60
#define ORBITAL_SOI_MAX 400

/// Guidance gains for the assisted flight controller, see the PD controller
/// in orbital_shuttle_autopilot.dm. Tuning values, not physical constants.
#define ORBITAL_GUIDANCE_POSITION_GAIN 0.015
#define ORBITAL_GUIDANCE_VELOCITY_GAIN 0.35

/// Safety factor on the computed stopping distance. Covers subsystem latency,
/// a moving target and imperfect attitude control.
#define ORBITAL_BRAKE_SAFETY 1.2

/// Position and velocity tolerances for "we have arrived".
#define ORBITAL_ARRIVAL_POSITION_TOLERANCE 5
#define ORBITAL_ARRIVAL_VELOCITY_TOLERANCE 0.5

/// Slowest and fastest stand-off orbit the autopilot will fly. The floor
/// exists because a strictly Keplerian speed around a light body is too slow
/// to read on the map; it replaces the old ORBITAL_AUTOPILOT_ORBIT_SPEED_SCALE.
#define ORBITAL_MIN_ORBIT_SPEED 6
#define ORBITAL_MAX_ORBIT_SPEED_FRACTION 0.5

/// Spherical ship detection ranges in orbital units. Panels provide redundancy.
#define ORBITAL_SENSOR_RANGE 750
#define ORBITAL_RADAR_RANGE 1500

/// Prototype orbital identification beacons and passive radar emission detection.
#define ORBITAL_TRANSPONDER_RANGE 4500
#define ORBITAL_RADAR_EMISSION_RANGE 3000
/// Independent of telecomms. Integer tenths of MHz keep channel matching exact.
#define ORBITAL_CHANNEL_DEFAULT 1300
#define ORBITAL_CHANNEL_MIN 1200
#define ORBITAL_CHANNEL_MAX 1400
#define ORBITAL_RADAR_HALF_ANGLE 30
#define ORBITAL_TIGHTBEAM_RANGE 6000
#define ORBITAL_TIGHTBEAM_HALF_ANGLE 2
#define ORBITAL_TIGHTBEAM_TEXT_LIMIT 160

/// The ship bus is a private receiver index, never a station radio frequency.
#define SHIP_RADIO_BUS "ship_bus"
#define SHIP_RADIO_FLEET "ship_fleet"
#define SHIP_RADIO_RANGE 4500
#define TRANSMISSION_SHIP 4

/// Guidance recompute interval. The physics runs at 10 Hz, navigation does not
/// need to.
#define ORBITAL_GUIDANCE_INTERVAL (2)

/// Trajectory prediction sent to the UI.
#define ORBITAL_PREDICTION_STEPS 48
#define ORBITAL_PREDICTION_STEP_SECONDS 1.5
/// Prediction is expensive relative to everything else here, so rebuild it at
/// most this often.
#define ORBITAL_PREDICTION_INTERVAL (10)

/// Autopilot states. The old mode constants stay valid, these describe the
/// phase inside a mode so the console can explain itself to the player.
#define ORBITAL_PHASE_IDLE "idle"
#define ORBITAL_PHASE_ALIGN "align"
#define ORBITAL_PHASE_ACCELERATE "accelerate"
#define ORBITAL_PHASE_CRUISE "cruise"
#define ORBITAL_PHASE_TURN "turn"
#define ORBITAL_PHASE_BRAKE "brake"
#define ORBITAL_PHASE_MATCH "match"
#define ORBITAL_PHASE_APPROACH "approach"
#define ORBITAL_PHASE_INSERT "insert"
#define ORBITAL_PHASE_ORBIT "orbit"
#define ORBITAL_PHASE_HOLD "hold"
#define ORBITAL_PHASE_NO_THRUST "no_thrust"
#define ORBITAL_PHASE_NO_RCS "no_rcs"
