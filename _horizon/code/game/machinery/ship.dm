/obj/machinery/rnd/server/ship

/// Recruitment belongs to the physical hull, even when its orbital object is docked.
/obj/docking_port/mobile/shiphorizon
	var/list/obj/machinery/cryopod/spawn_points = list()
	/// Remaining places by station job title. Never modify SSjob's limits from a ship console.
	var/list/job_slots = list()
	var/joining_allowed = FALSE
	var/memo = ""
	var/purchaser_account_id
	COOLDOWN_DECLARE(job_slot_adjustment_cooldown)

/obj/docking_port/mobile/shiphorizon/proc/available_pod(rank)
	if(!registered || !joining_allowed || !job_slots[rank] || !SSsupercruise.orbital_shuttles_by_port[src])
		return null
	for(var/obj/machinery/cryopod/pod as anything in spawn_points)
		if(pod.linked_ship == src && pod.ready_to_receive() && (get_area(pod) in shuttle_areas))
			return pod
	return null

/obj/docking_port/mobile/shiphorizon/delta
	name = "Delta-class Frigate"
	area_type = /area/shuttle/horizon/delta
	port_direction = WEST
	preferred_direction = EAST
	job_slots = list(
		JOB_CAPTAIN = 1,
		JOB_QUARTERMASTER = 1,
		JOB_MEDICAL_DOCTOR = 1,
		JOB_STATION_ENGINEER = 1,
		JOB_SHAFT_MINER = 2,
		JOB_ASSISTANT = 3,
	)

/area/shuttle/horizon/delta/airlock/port
	name = "Port Airlock"
	icon_state = "porthall"
/area/shuttle/horizon/delta/airlock/starboard
	name = "Starboard Airlock"
	icon_state = "starboardmaint"
/area/shuttle/horizon/delta/bridge
	name = "Bridge"
	icon_state = "bridge"
/area/shuttle/horizon/delta/cafe
	name = "Cafeteria"
	icon_state = "cafeteria"
/area/shuttle/horizon/delta/cargo
	name = "Cargo Bay"
	icon_state = "cargo_bay"
/area/shuttle/horizon/delta/dorms
	name = "Dormitories"
	icon_state = "dorms"
/area/shuttle/horizon/delta/engineering
	name = "Engineering"
	icon_state = "engine"
/area/shuttle/horizon/delta/hallway/central
	name = "Central Primary Hallway"
	icon_state = "centralhall"
/area/shuttle/horizon/delta/medbay
	name = "Medbay"
	icon_state = "medbay"


/datum/map_template/shuttle/horizon/delta
	name = "Delta-class Frigate"
	prefix = "_maps/_horizon/shuttle/"
	port_id = "ship"
	suffix = "delta"
	who_can_purchase = null
