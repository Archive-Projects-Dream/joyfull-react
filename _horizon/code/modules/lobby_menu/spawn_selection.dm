// [HORIZON-ADD] Sector Deployment — spawn point selection made in the lobby.
// The choice is stored on the new_player mob and applied when the character is
// created: arrivals are filtered to the chosen station when that station
// offers any, otherwise the default spawn logic runs unchanged. With a single
// spawn point this is behavior-neutral; the architecture covers more.

/mob/dead/new_player
	/// unique_id of the orbital station chosen in the lobby sector view.
	var/spawn_point_id

/// Arrival landmarks for a rank restricted to the chosen station, or null.
/mob/dead/new_player/proc/spawn_arrival_for(rank)
	var/list/arrivals = GLOB.jobspawn_overrides[rank]
	if(!length(arrivals) || !spawn_point_id)
		return null
	var/datum/orbital_object/station/station = SSsupercruise.find_object(spawn_point_id)
	if(!istype(station) || !station.station_level)
		return null
	var/list/station_arrivals = list()
	for(var/obj/effect/landmark/outpost/arrival/arrival as anything in arrivals)
		if(station.station_level.is_in_bounds(arrival))
			station_arrivals += arrival
	return length(station_arrivals) ? pick(station_arrivals) : null

/// Roundstart destination with the lobby selection applied.
/mob/dead/new_player/proc/get_roundstart_destination()
	var/atom/chosen = spawn_arrival_for(mind.assigned_role.title)
	return chosen || mind.assigned_role.get_roundstart_spawn_point()
// [/HORIZON-ADD]
