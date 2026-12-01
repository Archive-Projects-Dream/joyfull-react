/// A map the arena can play on. Loaded into a turf reservation and freed after each match.
/datum/lazy_template/arena
	map_dir = "_maps/minigame/arena"
	var/name = "Arena"
	var/description = ""
	var/mode = ARENA_MODE_TEAMFIGHT
	/// Teams in the order used by the lobby's Team A / Team B preferences.
	var/list/team_order = list(ARENA_TEAM_RED, ARENA_TEAM_BLUE)
	/// Chance to be picked relative to other compatible maps.
	var/weight = 10
	var/min_players = 0
	var/max_players = 0

/datum/lazy_template/arena/proc/fits(player_count)
	if(min_players && player_count < min_players)
		return FALSE
	if(max_players && player_count > max_players)
		return FALSE
	return length(team_order) >= 2

// MARK: Team fight
/datum/lazy_template/arena/teamfight
	mode = ARENA_MODE_TEAMFIGHT

/datum/lazy_template/arena/teamfight/training_ground
	key = "arena_training_ground"
	map_name = "training_ground"
	name = "Training Ground"
	description = "Two spawns, a yard and wooden cover."
	max_players = 24

/// Arena maps are no-power spaces, with teleportation and suicide disabled.
/area/arena
	name = "Arena"
	icon_state = "ctf"
	requires_power = FALSE
	static_lighting = FALSE
	base_lighting_alpha = 255
	default_gravity = STANDARD_GRAVITY
	flags_1 = NONE
	area_flags = NOTELEPORT | NO_DEATH_MESSAGE | BLOCK_SUICIDE

/area/arena/ctf
	name = "Arena CTF"

// MARK: CTF
/datum/lazy_template/arena/ctf
	map_dir = "_maps/minigame/arena_ctf"
	mode = ARENA_MODE_CTF
	var/points_to_win = 3

/datum/lazy_template/arena/ctf/classic
	key = "arena_ctf_classic"
	map_name = "classic"
	name = "Classic"
	description = "The original two-team CTF map."
	team_order = list("Red", "Blue")

/datum/lazy_template/arena/ctf/downtown
	key = "arena_ctf_downtown"
	map_name = "downtown"
	name = "Downtown"
	description = "A CTF map set in a terrestrial city."
	team_order = list("Red", "Blue")

/datum/lazy_template/arena/ctf/cruiser
	key = "arena_ctf_cruiser"
	map_name = "cruiser"
	name = "Cruiser"
	description = "A CTF map spread across multiple spacecraft."
	team_order = list("Red", "Green")

/datum/lazy_template/arena/ctf/turbine
	key = "arena_ctf_turbine"
	map_name = "turbine"
	name = "Turbine"
	description = "A CTF map set in a familiar facility."
	team_order = list("Red", "Blue")

// MARK: Teamfight spawns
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

// MARK: Isolated CTF spawners
// These use their own controller so arena matches never mutate the regular Ghost CTF game.
/obj/machinery/ctf/spawner/arena/red
	parent_type = /obj/machinery/ctf/spawner/red
	game_id = CTF_ARENA_GAME_ID

/obj/machinery/ctf/spawner/arena/blue
	parent_type = /obj/machinery/ctf/spawner/blue
	game_id = CTF_ARENA_GAME_ID

/obj/machinery/ctf/spawner/arena/green
	parent_type = /obj/machinery/ctf/spawner/green
	game_id = CTF_ARENA_GAME_ID
