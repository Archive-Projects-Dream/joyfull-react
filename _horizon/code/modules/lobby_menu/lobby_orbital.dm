// [HORIZON-ADD] Sector Deployment — sanitized orbital map for the lobby.
// Only the star, planets and public stations reach the client. Player ships,
// hidden objects, procedural landing sites and flight state stay server-side.
// The renderer is shared with the SupercruiseMap Three.js scene: the payload
// below uses the same map_object contract, minus everything the lobby must
// not see.

/datum/lobby_menu
	/// The sector view is open on the client; process() keeps it fed.
	var/orbital_subscribed = FALSE
	/// Bumped on every pushed frame so the scene can spot stale data.
	var/map_sequence = 0

/// Star-system snapshot for the lobby sector view.
/datum/lobby_menu/proc/get_lobby_map_data()
	var/datum/overmap_star_system/system = SSsupercruise.get_default_system()
	if(!system)
		return list()
	var/list/map_objects = list()
	for(var/datum/orbital_object/obj in system.orbital_objects)
		// Player ships are never sent to the lobby client.
		if(istype(obj, /datum/orbital_object/shuttle))
			continue
		// Hidden orbital objects are never exposed either.
		if(obj.hidden)
			continue
		var/list/entry
		if(istype(obj, /datum/orbital_object/station))
			var/datum/orbital_object/station/station = obj
			entry = station.get_lobby_map_data()
		else if(istype(obj, /datum/orbital_object/star) || istype(obj, /datum/orbital_object/planet))
			entry = obj.get_map_data()
			// Procedural points of interest stay server-side.
			entry -= "landing_sites"
			entry -= "landing_range"
		else
			// Radar relays, beacons and other markers stay server-side.
			continue
		// Physics and flight-only fields never reach the lobby.
		entry -= "soi_radius"
		entry -= "mu"
		entry -= "position_history"
		entry -= "predicted_path"
		entry -= "thrust_x"
		entry -= "thrust_y"
		entry -= "thrust_z"
		map_objects += list(entry)
	map_sequence++
	return list(
		"systemName" = system.system_name,
		"mapObjects" = map_objects,
		"mapSequence" = map_sequence,
	)

/// The lobby selection restored on every login.
/datum/lobby_menu/proc/get_selected_spawn_point()
	var/mob/dead/new_player/player = client?.mob
	return istype(player) ? player.spawn_point_id : null

/// Whether a station id is a currently valid spawn point.
/datum/lobby_menu/proc/valid_spawn_point(object_id)
	if(!istext(object_id))
		return null
	var/datum/orbital_object/station/station = SSsupercruise.find_object(object_id)
	return istype(station) && station.spawn_point ? station : null
// [/HORIZON-ADD]
