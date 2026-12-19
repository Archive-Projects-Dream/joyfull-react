# Orbital flight baseline

This benchmark records the flight model before the 6DOF rework. Run it against the same scenarios after each change. The simulation uses orbital units (ou), seconds and degrees.

The reference results below are historical. See [six degrees of freedom](FLIGHT-6DOF.md) for the current controls, new pod fixture and measurements.

## Running the suite

Use a checkout with the usual BYOND build assets and runtime libraries. From the repository root in PowerShell, run the following command with the path to your BYOND installation. Omit `-ByondBin` if `dm.exe` is on PATH.

```powershell
.\_horizon\tools\orbital\run_baseline.ps1 -ByondBin 'F:\Games\BYOND\byond\bin'
```

The [runner](../../_horizon/tools/orbital/run_baseline.ps1) compiles a uniquely named wrapper around `tgstation.dme`. Only this wrapper defines `ORBITAL_FLIGHT_BASELINE` and supplies the test world's entry point. DreamDaemon runs in a fresh folder under `tmp` with its own data directory. The suite creates temporary systems in memory and skips round initialization and persistent catalog loading. For the [water-fed RCS checks](FLIGHT-6DOF.md#water-fed-rcs) the wrapper includes the ten flight templates on separate levels. The tests initialize their plumbing hardware and assign the hull areas to the mapped ports. The runner prints the path to the JSON report. A failed check, missing report or build error fails the command.

The [suite](../../_horizon/code/modules/orbital_map/orbital_flight_baseline.dm) reuses the [four physics self-checks](../../_horizon/code/modules/orbital_map/orbital_physics_tests.dm). Additional checks cover three-axis drift, grid membership, trail length, prediction side effects, engine loss, cancellation, loss of a target, gravity capture and release, powered approach and arrival, snapshot completeness and cleanup. Exact timings, control authority, braking and orbit maintenance are observations. Keeping them separate from assertions lets later fixes change the observed behavior.

## Measurement method

- [Flight](../../_horizon/code/modules/orbital_map/orbital_shuttle.dm) runs at 0.1 s per step. The harness advances the existing navigation and prediction gates every 0.2 s and 1 s of simulated time, starting on step one. It bypasses the master controller. In the live [subsystem](../../_horizon/code/controllers/subsystem/OrbitalMap.dm), the accumulator adds the configured wait on each call. Scheduler lag and missed updates require a separate server measurement.
- A test shuttle supplies 100 hull turfs and engine power 4 to the usual [acceleration formula](../../_horizon/code/modules/orbital_map/orbital_shuttle_flight.dm). Unlimited power keeps repeated runs comparable. The integral of throttle over time gives equivalent seconds at full power. Actual fuel, engine power supply and hull scanning require a physical shuttle.
- The [autopilot](../../_horizon/code/modules/orbital_map/orbital_shuttle_autopilot.dm) starts from rest. The short route uses the fixed coordinates of Test Station Alpha and Sol Shipyard, with a star at the origin in one run. The other distances are fixed straight segments along X in empty space. All destinations are points. These runs exclude moving targets, docking and landing.
- `hold_s` marks the first completed step in HOLD. `settled_s` marks the start of the first two continuous seconds within 5 ou and at most 0.5 ou/s. An absent value means the condition was never met within the 600 s observation window. The two-second duration is a benchmark criterion.
- Each load scenario has one star, eight planets on rails and parallel autopilot courses. All shuttles refresh prediction together. After 50 warm-up steps the suite times 100 calls to [process_objects](../../_horizon/code/modules/orbital_map/overmap_star_system.dm) and ten separate calls to `get_map_data()` plus JSON encoding. Timings are elapsed milliseconds measured with rust-g. Snapshot size covers the full uncompressed system JSON. Client updates, network transport and 3D rendering are outside this measurement.

## Reference results

Measured on `ship-late` at `056a58e2893` with the local `SSsupercruise.wait = 1` decisecond setting, BYOND 516.1688 and `ORBITAL_G = 20`. Two independent runs produced identical route, control, gravity and maneuver data. The final suite passed 30 checks. The reference ship reached 18.4254 ou/s² at full thrust.

| Course | Distance (ou) | First HOLD (s) | Speed at HOLD (ou/s) | Settled (s) | Peak speed (ou/s) |
| --- | ---: | ---: | ---: | ---: | ---: |
| Station coordinates, empty space | 625.46 | 10.1 | 39.15 | 103.0 | 103.18 |
| Station coordinates, stellar gravity | 625.46 | 10.1 | 37.04 | 96.7 | 104.81 |
| Medium | 1,912 | 19.1 | 43.09 | 147.8 | 150.00 |
| Long | 4,178 | 34.3 | 41.26 | 164.2 | 150.00 |

### Findings to track

- **Arrival.** `autopilot_travel()` switches to HOLD on proximity alone. At that instant all four runs still exceed the 0.5 ou/s tolerance. The short route spends 86.6–92.9 s settling after the switch. Use separate travel and braking times when tuning system size.
- **Gravity.** Stellar pull at the home coordinates was 0.6992 ou/s². A rocky planet at a low orbit radius of 78 ou produced 0.6575 ou/s². The short route settled with and without gravity. Recheck both values with lower thrust ships before changing the constant.
- **Stopping.** From +60 ou/s on X, a single `command_full_stop()` left the ship at 150 ou/s and 100% thrust ten seconds later. The command engages retrograde SAS and sets thrust once. The flight loop has no continuing stop condition for this order. The legacy stopping-distance check tests arithmetic in isolation.
- **Control axes.** A ship with zero RCS modules turned 30° manually in one second. Prograde SAS starting at +X with velocity along +Y stayed at 0°. Compare `attitude_from_direction()` with the argument order of [ATAN2](../../code/__DEFINES/maths.dm). A full right strafe at yaw 90° produced Δv (+0.029, −1.050, 0) ou/s. The lateral basis in `apply_rcs_thrust()` converts degrees to radians before calling BYOND's degree-based trigonometric functions.
- **Coasting.** With engines off, one step cut speed from 180 to 150 ou/s via `clamp_speed()`. The lower-speed three-axis drift preserved velocity through a turn.
- **Orbit.** The existing ballistic test drifted 0.6% over one revolution at 200 ou. Starting at that radius with circular velocity along −Y, the orbit controller used 24.22 equivalent full-power seconds over 60 s and reached a maximum radius error of 66 ou. The controller points its radial vector toward the target and negates the radius error, directing its correction outward when already too far away.

### Load

Values below are from the final run. The first run averaged 17.40 ms per step and 11.22 ms per snapshot at 100 ships. Timing varies with the host.

| Ships | Mean step (ms) | Peak step (ms) | Mean snapshot (ms) | Mean JSON size (bytes) |
| ---: | ---: | ---: | ---: | ---: |
| 10 | 1.33 | 2.10 | 1.24 | 29,955 |
| 30 | 4.39 | 7.81 | 3.48 | 77,248 |
| 50 | 7.60 | 12.08 | 5.66 | 125,368 |
| 100 | 17.13 | 26.66 | 11.08 | 246,052 |

The [physics loop](../../_horizon/code/modules/orbital_map/orbital_map_components/orbital_physics.dm) scans system objects for gravity sources. Each shuttle also searches for nearby atmospheric volumes. Each full map includes up to 50 history points and 48 predicted points per shuttle. Profile these paths with multiple consoles open before setting a live player capacity.

## Constraints for comparing later versions

The agreed model uses three translation axes and independent yaw, pitch and roll. Without operational RCS, manual control, SAS and autopilot lose rotational authority. Existing angular momentum persists. Gravity stays enabled. Reassess its strength against measured ship acceleration and approach behavior before any small adjustment.

Entry and changes to a conditional orbit use thrust. Stable arcs support engine-off flight with independent attitude. Departure preserves the body's velocity plus the ship's tangential velocity. Keep the existing map centered on the player's ship from the close view (25–35% of the width) to the system view. These are future acceptance criteria. This suite runs without a camera or a client.
