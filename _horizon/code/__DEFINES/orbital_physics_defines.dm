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

/// Autopilot tuning, see orbital_shuttle_autopilot.dm. These are tuning values,
/// not physical constants.

/// Time constant in seconds with which a velocity error is closed.
#define ORBITAL_AUTOPILOT_VELOCITY_TIME 0.6
/// Speed in ou/s the approach asks for per ou of remaining distance in the
/// last stretch, which makes the final metres a smooth exponential.
#define ORBITAL_AUTOPILOT_APPROACH_GAIN 0.8
/// Share of max_speed the autopilot cruises at, the rest is control margin.
#define ORBITAL_AUTOPILOT_CRUISE_FRACTION 0.9
/// Smallest braking acceleration the speed profile trusts, as a share of the
/// full thrust. Keeps it sane when gravity pulls against the brake.
#define ORBITAL_AUTOPILOT_MIN_BRAKE_FRACTION 0.2
/// Engine commands below this power in percent are dropped.
#define ORBITAL_AUTOPILOT_MIN_POWER 1.5
/// Share of full thrust a turn around an obstacle may use.
#define ORBITAL_AUTOPILOT_CORNER_ACCEL 0.5
/// Gap kept between the autopilot's path and the surface of a star or planet.
#define ORBITAL_AUTOPILOT_CLEARANCE 35
/// Docking range share a station approach stops at, so the ship ends up
/// inside the range and not on the edge of it.
#define ORBITAL_AUTOPILOT_DOCKING_FRACTION 0.6
/// Distance inside the landing range a planet approach stops at.
#define ORBITAL_AUTOPILOT_LANDING_MARGIN 7
/// Smallest radius the orbit mode will circle at.
#define ORBITAL_AUTOPILOT_MIN_ORBIT_RADIUS 50
/// Closing speed under which a travel counts as arrived.
#define ORBITAL_AUTOPILOT_ARRIVAL_SPEED 1
/// Share of the circular speed the sideways velocity needs before it is
/// trusted to say which plane the ship orbits in.
#define ORBITAL_AUTOPILOT_PLANE_SPEED_FRACTION 0.25
/// How far ahead along a keep-out zone the detour waypoint sits when the ship
/// is already inside the zone, in degrees.
#define ORBITAL_AUTOPILOT_DETOUR_LEAD 23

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
#define ORBITAL_PHASE_CRUISE "cruise"
#define ORBITAL_PHASE_BRAKE "brake"
#define ORBITAL_PHASE_MATCH "match"
#define ORBITAL_PHASE_APPROACH "approach"
#define ORBITAL_PHASE_HOLD "hold"
#define ORBITAL_PHASE_NO_THRUST "no_thrust"
