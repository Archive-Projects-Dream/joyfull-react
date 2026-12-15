// [HORIZON-ADD] Ship catalogue ported from Voidcrew (https://github.com/voidcrew/Voidcrew).
// Six classes: Box, Kilo, Meta, Honk, Pubby, Dwayne.
// Maps live in _maps/_horizon/shuttle/. Object paths inside those maps were adapted
// to this codebase (helm -> shuttle_flight console, heater tank -> fueled heater,
// ship defense turret -> weak centcom turret, power cells -> power_store cells).
// Crew roles follow the ship_delta template contract in machinery/ship.dm.

// ---------------------------------------------------------------------------
// Box-class Hospital Ship
// ---------------------------------------------------------------------------

/obj/docking_port/mobile/shiphorizon/box
	name = "Box-class Hospital Ship"
	area_type = /area/shuttle/horizon/box
	port_direction = WEST
	preferred_direction = EAST

/area/shuttle/horizon/box/engine
	name = "Engine"
	icon_state = "engie"

/area/shuttle/horizon/box/medbay
	name = "Medbay"
	icon_state = "medbay"

/area/shuttle/horizon/box/bridge
	name = "Bridge"
	icon_state = "bridge"

/area/shuttle/horizon/box/crew_quarters
	name = "Crew Quarters"
	icon_state = "commons"

/area/shuttle/horizon/box/cargo
	name = "Cargo"
	icon_state = "quart"

/datum/map_template/shuttle/horizon/box
	name = "Box-class Hospital Ship"
	prefix = "_maps/_horizon/shuttle/"
	port_id = "ship"
	suffix = "box"
	who_can_purchase = null
	short_name = "BOX"
	description = "A small flying hospital. Three cryopods, a fully stocked medbay and \
		enough bunks for a relief crew."
	job_slots = list(
		"Chief Medical Officer" = list(
			"job" = JOB_CHIEF_MEDICAL_OFFICER,
			"officer" = TRUE,
			"outfit" = /datum/outfit/job/cmo,
			"slots" = 1,
		),
		"Medical Doctor" = list(
			"job" = JOB_MEDICAL_DOCTOR,
			"outfit" = /datum/outfit/job/doctor,
			"slots" = 3,
		),
		"Paramedic" = list(
			"job" = JOB_PARAMEDIC,
			"outfit" = /datum/outfit/job/paramedic,
			"slots" = 2,
		),
		"Assistant" = list(
			"job" = JOB_ASSISTANT,
			"outfit" = /datum/outfit/job/assistant,
			"slots" = 3,
		),
	)

// ---------------------------------------------------------------------------
// Kilo-class Mining Ship (Dust Hauler theme)
// ---------------------------------------------------------------------------

/obj/docking_port/mobile/shiphorizon/kilo
	name = "Kilo-class Mining Ship"
	area_type = /area/shuttle/horizon/kilo
	port_direction = WEST
	preferred_direction = EAST

/// The kilo hulls are themed; the map carries the "a" (Dust Hauler) variant port.
/obj/docking_port/mobile/shiphorizon/kilo/a
	name = "Kilo-class Mining Ship"

/area/shuttle/horizon/kilo/bridge
	name = "Bridge"
	icon_state = "bridge"

/area/shuttle/horizon/kilo/bridge/a

/area/shuttle/horizon/kilo/cargo
	name = "Cargo Bay"
	icon_state = "cargo_bay"

/area/shuttle/horizon/kilo/cargo/a

/area/shuttle/horizon/kilo/cargo/mining_dock
	name = "Mining Dock"
	icon_state = "mining"

/area/shuttle/horizon/kilo/cargo/mining_dock/a

/area/shuttle/horizon/kilo/engineering
	name = "Engineering"
	icon_state = "engine"

/area/shuttle/horizon/kilo/engineering/a

/area/shuttle/horizon/kilo/cafe
	name = "Service Bay"
	icon_state = "cafeteria"

/area/shuttle/horizon/kilo/cafe/a

/area/shuttle/horizon/kilo/dorms
	name = "Dormitories"
	icon_state = "dorms"

/area/shuttle/horizon/kilo/dorms/a

/datum/map_template/shuttle/horizon/kilo
	name = "Kilo-class Mining Ship"
	prefix = "_maps/_horizon/shuttle/"
	port_id = "ship"
	suffix = "kilo"
	who_can_purchase = null
	short_name = "KILO"
	description = "A frontier mining barge built around an east-side cargo hold and an \
		external dock prep strip. Helm, engine column, SMES bay and cryopods are all \
		permanent, so the bare hull flies as bought."
	job_slots = list(
		"Captain" = list(
			"job" = JOB_CAPTAIN,
			"officer" = TRUE,
			"outfit" = /datum/outfit/job/captain,
			"slots" = 1,
		),
		"Foreman" = list(
			"job" = JOB_QUARTERMASTER,
			"outfit" = /datum/outfit/job/quartermaster,
			"slots" = 1,
		),
		"Ship's Engineer" = list(
			"job" = JOB_STATION_ENGINEER,
			"outfit" = /datum/outfit/job/engineer,
			"slots" = 1,
		),
		"Asteroid Miner" = list(
			"job" = JOB_SHAFT_MINER,
			"outfit" = /datum/outfit/job/miner,
			"slots" = 2,
		),
		"Deckhand" = list(
			"job" = JOB_ASSISTANT,
			"outfit" = /datum/outfit/job/assistant,
			"slots" = 2,
		),
	)

// ---------------------------------------------------------------------------
// Meta-class Freighter
// ---------------------------------------------------------------------------

/obj/docking_port/mobile/shiphorizon/meta
	name = "Meta-class Freighter"
	area_type = /area/shuttle/horizon/meta
	port_direction = WEST
	preferred_direction = SOUTH

/area/shuttle/horizon/meta/bridge
	name = "Bridge"
	icon_state = "bridge"

/area/shuttle/horizon/meta/cargo
	name = "Cargo Bay"
	icon_state = "cargo_bay"

/area/shuttle/horizon/meta/engineering
	name = "Engineering"
	icon_state = "engine"

/area/shuttle/horizon/meta/dorms
	name = "Dormitories"
	icon_state = "dorms"

/area/shuttle/horizon/meta/cafeteria
	name = "Cafeteria"
	icon_state = "cafeteria"

/area/shuttle/horizon/meta/kitchen
	name = "Kitchen"
	icon_state = "kitchen"

/datum/map_template/shuttle/horizon/meta
	name = "Meta-class Freighter"
	prefix = "_maps/_horizon/shuttle/"
	port_id = "ship"
	suffix = "meta"
	who_can_purchase = null
	short_name = "META"
	description = "A full-sized freighter with a kitchen, dormitories and a proper \
		medical corner. Room for a large crew and their cargo."
	job_slots = list(
		"Captain" = list(
			"job" = JOB_CAPTAIN,
			"officer" = TRUE,
			"outfit" = /datum/outfit/job/captain,
			"slots" = 1,
		),
		"Quartermaster" = list(
			"job" = JOB_QUARTERMASTER,
			"outfit" = /datum/outfit/job/quartermaster,
			"slots" = 1,
		),
		"Medical Doctor" = list(
			"job" = JOB_MEDICAL_DOCTOR,
			"outfit" = /datum/outfit/job/doctor,
			"slots" = 1,
		),
		"Station Engineer" = list(
			"job" = JOB_STATION_ENGINEER,
			"outfit" = /datum/outfit/job/engineer,
			"slots" = 1,
		),
		"Cook" = list(
			"job" = JOB_COOK,
			"outfit" = /datum/outfit/job/cook,
			"slots" = 1,
		),
		"Shaft Miner" = list(
			"job" = JOB_SHAFT_MINER,
			"outfit" = /datum/outfit/job/miner,
			"slots" = 2,
		),
		"Assistant" = list(
			"job" = JOB_ASSISTANT,
			"outfit" = /datum/outfit/job/assistant,
			"slots" = 3,
		),
	)

// ---------------------------------------------------------------------------
// Honk-class Boe Nah Nah
// ---------------------------------------------------------------------------

/obj/docking_port/mobile/shiphorizon/honk
	name = "Honk-class Boe Nah Nah"
	area_type = /area/shuttle/horizon/honk

/area/shuttle/horizon/honk
	name = "POTASSIUM"
	icon_state = "station"

/area/shuttle/horizon/honk/bridge
	name = "HONKER CONTROL!!!!"
	icon_state = "bridge"

/area/shuttle/horizon/honk/supermatter
	name = "FUNNY ZONE PRIME"
	icon_state = "engine_sm"

/datum/map_template/shuttle/horizon/honk
	name = "Honk-class Boe Nah Nah"
	prefix = "_maps/_horizon/shuttle/"
	port_id = "ship"
	suffix = "honk"
	who_can_purchase = null
	short_name = "HONK"
	description = "A banana-yellow pleasure cruiser. Contains a bridge, a bar, a \
		medbay and one (1) funnier-than-average supermatter engine."
	job_slots = list(
		"Mime" = list(
			"job" = JOB_MIME,
			"officer" = TRUE,
			"outfit" = /datum/outfit/job/mime,
			"slots" = 1,
		),
		"Clown" = list(
			"job" = JOB_CLOWN,
			"outfit" = /datum/outfit/job/clown,
			"slots" = 7,
		),
	)

// ---------------------------------------------------------------------------
// Pubby-class Light Carrier
// ---------------------------------------------------------------------------

/obj/docking_port/mobile/shiphorizon/pubby
	name = "Pubby-class Light Carrier"
	area_type = /area/shuttle/horizon/pubby
	port_direction = WEST
	preferred_direction = EAST

/area/shuttle/horizon/pubby/bridge
	name = "Bridge"
	icon_state = "bridge"

/area/shuttle/horizon/pubby/cargo
	name = "Cargo Bay"
	icon_state = "cargo_bay"

/area/shuttle/horizon/pubby/engineering
	name = "Engineering"
	icon_state = "engine"

/datum/map_template/shuttle/horizon/pubby
	name = "Pubby-class Light Carrier"
	prefix = "_maps/_horizon/shuttle/"
	port_id = "ship"
	suffix = "pubby"
	who_can_purchase = null
	short_name = "PUBBY"
	description = "A compact multi-role hull with a wide cargo bay and a roomy \
		bridge. A dependable first ship for a small crew."
	job_slots = list(
		"Captain" = list(
			"job" = JOB_CAPTAIN,
			"officer" = TRUE,
			"outfit" = /datum/outfit/job/captain,
			"slots" = 1,
		),
		"Quartermaster" = list(
			"job" = JOB_QUARTERMASTER,
			"outfit" = /datum/outfit/job/quartermaster,
			"slots" = 1,
		),
		"Medical Doctor" = list(
			"job" = JOB_MEDICAL_DOCTOR,
			"outfit" = /datum/outfit/job/doctor,
			"slots" = 1,
		),
		"Station Engineer" = list(
			"job" = JOB_STATION_ENGINEER,
			"outfit" = /datum/outfit/job/engineer,
			"slots" = 1,
		),
		"Shaft Miner" = list(
			"job" = JOB_SHAFT_MINER,
			"outfit" = /datum/outfit/job/miner,
			"slots" = 2,
		),
		"Assistant" = list(
			"job" = JOB_ASSISTANT,
			"outfit" = /datum/outfit/job/assistant,
			"slots" = 2,
		),
	)

// ---------------------------------------------------------------------------
// Dwayne-class Long Range Mining Transport
// ---------------------------------------------------------------------------

/obj/docking_port/mobile/shiphorizon/dwayne
	name = "Dwayne-class Long Range Mining Transport"
	area_type = /area/shuttle/horizon/dwayne
	port_direction = WEST
	preferred_direction = EAST

/area/shuttle/horizon/dwayne/bridge
	name = "Bridge"
	icon_state = "bridge"

/area/shuttle/horizon/dwayne/medbay
	name = "Medbay"
	icon_state = "medbay"

/area/shuttle/horizon/dwayne/cargo_bay
	name = "Cargo Bay"
	icon_state = "cargo_bay"

/area/shuttle/horizon/dwayne/engineering
	name = "Engineering"
	icon_state = "engine"

/area/shuttle/horizon/dwayne/crew
	name = "Crew Commons"
	icon_state = "dorms"

/datum/map_template/shuttle/horizon/dwayne
	name = "Dwayne-class Long Range Mining Transport"
	prefix = "_maps/_horizon/shuttle/"
	port_id = "ship"
	suffix = "dwayne"
	who_can_purchase = null
	short_name = "DWAYNE"
	description = "A rock-solid long range transporter. The cargo hold, the medbay and \
		the crew commons are all sized for the long haul."
	job_slots = list(
		"Captain" = list(
			"job" = JOB_CAPTAIN,
			"officer" = TRUE,
			"outfit" = /datum/outfit/job/captain,
			"slots" = 1,
		),
		"Foreman" = list(
			"job" = JOB_QUARTERMASTER,
			"outfit" = /datum/outfit/job/quartermaster,
			"slots" = 1,
		),
		"Medical Doctor" = list(
			"job" = JOB_MEDICAL_DOCTOR,
			"outfit" = /datum/outfit/job/doctor,
			"slots" = 1,
		),
		"Station Engineer" = list(
			"job" = JOB_STATION_ENGINEER,
			"outfit" = /datum/outfit/job/engineer,
			"slots" = 1,
		),
		"Asteroid Miner" = list(
			"job" = JOB_SHAFT_MINER,
			"outfit" = /datum/outfit/job/miner,
			"slots" = 2,
		),
		"Deckhand" = list(
			"job" = JOB_ASSISTANT,
			"outfit" = /datum/outfit/job/assistant,
			"slots" = 3,
		),
	)
