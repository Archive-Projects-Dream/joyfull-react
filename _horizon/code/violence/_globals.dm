/// List of all /datum/job typepaths that belong to the red combatant team.
/// Populated by SSjob during setup_occupations(); used by SSviolence to filter
/// job listings and by the spawn menu to render team-colored entries.
GLOBAL_LIST_EMPTY(combatant_red_positions)

/// List of all /datum/job typepaths that belong to the blue combatant team.
/// Populated by SSjob during setup_occupations(); used by SSviolence to filter
/// job listings and by the spawn menu to render team-colored entries.
GLOBAL_LIST_EMPTY(combatant_blue_positions)

/// When TRUE, the killcounter HUD overlay is enabled for all mobs.
/// Set by SSviolence.setup_everything() during the violence round.
GLOBAL_VAR_INIT(prikol_mode, FALSE)

/// When TRUE, applies tournament-mode rules (no random events, no economy, etc.).
/// Set by SSviolence.setup_everything() during the violence round.
GLOBAL_VAR_INIT(is_tournament_rules, FALSE)

/// When TRUE, station-side event subsystems are forced to skip fire even if
/// their ss_flags are not directly touched. Acts as a global kill switch for
/// station content during the violence round.
GLOBAL_VAR_INIT(disable_fucking_station_shit_please, FALSE)

/// Forces a specific parallax type for the duration of the violence round.
/// 0 means 'use the player's preference'. Non-zero values map to the parallax
/// type indices used by /datum/parallax.
GLOBAL_VAR_INIT(forced_parallax_type, 0)
