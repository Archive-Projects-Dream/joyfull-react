// The first module for each root is also the default for spawns outside the shipyard.
/datum/map_template/shuttle/horizon/delta
	upgrade_layout = list(
		/obj/modular_map_root/ship_upgrade/delta_cafe = list(
			/datum/ship_upgrade_module/diner,
			/datum/ship_upgrade_module/greenhouse,
			/datum/ship_upgrade_module/bunks,
		),
		/obj/modular_map_root/ship_upgrade/delta_cargo = list(
			/datum/ship_upgrade_module/salvage,
			/datum/ship_upgrade_module/repair,
			/datum/ship_upgrade_module/mining,
		),
	)

/obj/modular_map_root/ship_upgrade/delta_cafe
	name = "Port wing"
	key = "delta_cafe"
	room_area = /area/shuttle/horizon/delta/cafe
	room_width = 7
	room_height = 5

/obj/modular_map_root/ship_upgrade/delta_cargo
	name = "Starboard hold"
	key = "delta_cargo"
	room_area = /area/shuttle/horizon/delta/cargo
	room_width = 7
	room_height = 5

/datum/ship_upgrade_module/diner
	id = "diner"
	name = "Diner"
	description = "A stocked galley, counter seating and a utility rack."

/datum/ship_upgrade_module/greenhouse
	id = "greenhouse"
	name = "Greenhouse"
	description = "Four hydroponics trays, seed and nutrient vendors, and a compact galley."
	jobs = list(
		"Botanist" = list("job" = JOB_BOTANIST, "outfit" = /datum/outfit/job/botanist, "slots" = 1),
	)

/datum/ship_upgrade_module/bunks
	id = "bunks"
	name = "Crew quarters"
	description = "Two extra beds and personal storage alongside the galley."

/datum/ship_upgrade_module/salvage
	id = "salvage"
	name = "Salvage hold"
	description = "General freight, science supplies and spare circuit boards."

/datum/ship_upgrade_module/repair
	id = "repair"
	name = "Workshop"
	description = "Tool locker, two workbenches, spare tools and emergency supplies."

/datum/ship_upgrade_module/mining
	id = "mining"
	name = "Mining bay"
	description = "Pickaxes, ore bags, a mineral scanner and extra freight storage."
