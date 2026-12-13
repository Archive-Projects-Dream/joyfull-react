/obj/machinery/rnd/server/ship

/obj/machinery/cryopod
/obj/machinery/computer/cryopod

/obj/docking_port/mobile/shiphorizon
	requires_power = TRUE

/obj/docking_port/mobile/shiphorizon/delta
	name = "Delta-class Frigate"
	area_type = /area/shuttle/horizon/delta
	port_direction = 8
	preferred_direction = 4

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
	suffix = "delta"
	short_name = "Delta-class"
	part_cost = 3

	job_slots = list(
		list(
			name = "Captain",
			officer = TRUE,
			outfit = /datum/outfit/job/captain,
			slots = 1,
		),
		list(
			name = "Quartermaster",
			outfit = /datum/outfit/job/quartermaster,
			slots = 1,
		),
		list(
			name = "Medical Doctor",
			outfit = /datum/outfit/job/doctor,
			slots = 1,
		),
		list(
			name = "Station Engineer",
			outfit = /datum/outfit/job/engineer,
			slots = 1,
		),
		list(
			name = "Shaft Miner",
			outfit = /datum/outfit/job/miner,
			slots = 2,
		),
		list(
			name = "Assistant",
			outfit = /datum/outfit/job/assistant,
			slots = 3,
		),
	)
