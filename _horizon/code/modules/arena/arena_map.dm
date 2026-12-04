/// A map the arena can play on. Loaded into a turf reservation, freed when the match ends. The levels of a multi-Z map are real linked z levels, see arena_stack.dm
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
	description = "Two spawns behind shutters, a yard and some wooden cover."
	max_players = 24

/datum/lazy_template/arena/teamfight/multiz_2z15p
	turf_reservation_type = /datum/turf_reservation/arena_stack
	key = "arena_2z15p"
	map_name = "2Z15P"
	name = "2Z15P"
	description = "A two level map with shutters on the spawns."

/datum/lazy_template/arena/teamfight/multiz_3zdocs
	turf_reservation_type = /datum/turf_reservation/arena_stack
	key = "arena_3zdocs"
	map_name = "3ZDocs"
	name = "3ZDocs"
	description = "A three level map with shutters on the spawns."

/datum/lazy_template/arena/teamfight/multiz_3zhotel
	turf_reservation_type = /datum/turf_reservation/arena_stack
	key = "arena_3zhotel"
	map_name = "3ZHotel"
	name = "3ZHotel"
	description = "A three level hotel with shutters on the spawns."

/datum/lazy_template/arena/teamfight/multiz_4zlevel11p
	turf_reservation_type = /datum/turf_reservation/arena_stack
	key = "arena_4zlevel11p"
	map_name = "4Zlevel11P"
	name = "4Zlevel11P"
	description = "A four level map with shutters on the spawns."

/datum/lazy_template/arena/teamfight/multiz_5z15p
	turf_reservation_type = /datum/turf_reservation/arena_stack
	key = "arena_5z15p"
	map_name = "5Z15P"
	name = "5Z15P"
	description = "A five level map with shutters on the spawns."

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

/area/arena/Initialize(mapload)
	. = ..()
	RegisterSignal(SSmapping, COMSIG_PLANE_OFFSET_INCREASE, PROC_REF(on_plane_offset_increase))

/// The base lighting (the fullbright of this area) has one appearance for every plane offset and is built once, when the area is created.
/// The z stacks of the arena are made later, a taller stack brings new offsets: without them its lower levels are not lit.
/area/arena/proc/on_plane_offset_increase(datum/source, old_offset, new_offset)
	SIGNAL_HANDLER
	update_base_lighting()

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
