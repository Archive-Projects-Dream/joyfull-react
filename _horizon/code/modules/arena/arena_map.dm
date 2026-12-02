/// A map the arena can play on. Loaded into a turf reservation (any number of z-levels), freed when the match ends.
/datum/lazy_template/arena
	map_dir = "_maps/minigame/arena"
	/// Shown in the announcement
	var/name = "Arena"
	var/description = ""
	var/mode = ARENA_MODE_TEAMFIGHT
	/// Chance to be picked relative to the other maps
	var/weight = 10
	/// Players needed to pick this map, 0 for no limit
	var/min_players = 0
	/// Players this map can hold, 0 for no limit
	var/max_players = 0

/datum/lazy_template/arena/proc/fits(player_count)
	if(min_players && player_count < min_players)
		return FALSE
	if(max_players && player_count > max_players)
		return FALSE
	return TRUE

// MARK: Team fight
/datum/lazy_template/arena/teamfight
	mode = ARENA_MODE_TEAMFIGHT

/datum/lazy_template/arena/teamfight/training_ground
	key = "arena_training_ground"
	map_name = "training_ground"
	name = "Training Ground"
	description = "Two spawns, a yard and some wooden cover."
	max_players = 24

/// Fullbright, no power, nobody can teleport out
/area/arena
	name = "Arena"
	icon_state = "ctf"
	requires_power = FALSE
	static_lighting = FALSE
	base_lighting_alpha = 255
	default_gravity = STANDARD_GRAVITY
	flags_1 = NONE
	area_flags = NOTELEPORT | NO_DEATH_MESSAGE | BLOCK_SUICIDE

/// The only place of the hub map, ghosts wait here between the rounds
/area/arena/hub
	name = "Arena Hub"

// MARK: CTF, the maps are the ones of the ghost CTF
/datum/lazy_template/arena/ctf
	map_dir = "_maps/minigame/CTF"
	mode = ARENA_MODE_CTF
	/// Score needed to win
	var/points_to_win = 3

/datum/lazy_template/arena/ctf/classic
	key = "arena_ctf_classic"
	map_name = "classic"
	name = "Classic"
	description = "The original CTF map."

/datum/lazy_template/arena/ctf/downtown
	key = "arena_ctf_downtown"
	map_name = "downtown"
	name = "Downtown"
	description = "A CTF map that takes place in a terrestrial city."

/datum/lazy_template/arena/ctf/cruiser
	key = "arena_ctf_cruiser"
	map_name = "cruiser"
	name = "Cruiser"
	description = "A CTF map that takes place across multiple space ships."

/datum/lazy_template/arena/ctf/turbine
	key = "arena_ctf_turbine"
	map_name = "turbine"
	name = "Turbine"
	description = "A CTF map that takes place in a familiar facility."

// MARK: Spawn points
/// Where a team fight team appears. CTF maps use their own spawner machines.
/obj/effect/landmark/arena_spawn
	name = "Arena spawn"
	var/team = ARENA_TEAM_RED

/obj/effect/landmark/arena_spawn/Initialize(mapload)
	. = ..()
	SSarena.register_spawn(src)

/obj/effect/landmark/arena_spawn/Destroy()
	SSarena.unregister_spawn(src)
	return ..()

/obj/effect/landmark/arena_spawn/red
	name = "Arena spawn (red)"
	team = ARENA_TEAM_RED
	color = "#ff0000"

/obj/effect/landmark/arena_spawn/blue
	name = "Arena spawn (blue)"
	team = ARENA_TEAM_BLUE
	color = "#0000ff"
