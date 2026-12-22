/**
 * Research designs for the orbital map.
 *
 * NOTE: /datum/techweb_node/mining/New() is overridden HERE and nowhere else.
 * DM silently keeps only the last compiled definition of a duplicated proc, so
 * every design hooked onto an existing node must be accumulated in this single
 * override instead of overriding the node again next to each design.
 */

/datum/design/board/supercruise_flight
	name = "Supercruise Flight Console"
	desc = "A console for controlling a vessel in supercruise, the missing piece of every ship assembled in the shipyard."
	build_path = /obj/item/circuitboard/computer/supercruise_flight
	category = list(
		RND_CATEGORY_COMPUTER + RND_SUBCATEGORY_COMPUTER_ENGINEERING
	)
	departmental_flags = DEPARTMENT_BITFLAG_ENGINEERING

/datum/design/board/orbital_signals
	name = "Orbital Signals Console"
	desc = "A radar and transponder control station for a ship's bridge."
	build_path = /obj/item/circuitboard/computer/orbital_signals
	category = list(RND_CATEGORY_COMPUTER + RND_SUBCATEGORY_COMPUTER_ENGINEERING)
	departmental_flags = DEPARTMENT_BITFLAG_ENGINEERING

/datum/design/board/telecomms_bus/ship
	name = "Ship Telecomms Bus"
	desc = "Connects crew terminals to the onboard radio server."
	build_path = /obj/item/circuitboard/machine/telecomms/bus/ship

/datum/design/board/telecomms_server/ship
	name = "Ship Telecomms Server"
	desc = "Routes crew calls and selects a fleet frequency."
	build_path = /obj/item/circuitboard/machine/telecomms/server/ship

/datum/design/board/telecomms_relay/ship
	name = "Ship Radio Relay"
	desc = "An external radio transceiver for a ship's telecomms server."
	build_path = /obj/item/circuitboard/machine/telecomms/relay/ship

/datum/design/board/telecomms_server/ship_recorder
	name = "Ship Black Box"
	desc = "Record communications to a removable archive cartridge."
	build_path = /obj/item/circuitboard/machine/telecomms/server/ship_recorder

// Replacement crew radios use the same lathe recipes as their station counterparts.
/datum/design/radio_headset/ship
	name = "Ship Headset"
	build_path = /obj/item/radio/headset/ship

/datum/design/bounced_radio/ship
	name = "Ship Handset"
	build_path = /obj/item/radio/ship

/datum/design/radio_headset/ship_key
	name = "Blank Personal Fleet Key"
	build_path = /obj/item/encryptionkey/ship

/datum/design/radio_headset/ship_archive
	name = "Blank Black Box Cartridge"
	build_path = /obj/item/disk/ship_archive

/datum/techweb_node/office_equip/New()
	. = ..()
	unlocked_designs += list(/datum/design/radio_headset/ship, /datum/design/bounced_radio/ship, /datum/design/radio_headset/ship_key, /datum/design/radio_headset/ship_archive)

/datum/techweb_node/mining/New()
	. = ..()
	unlocked_designs += list(
		/datum/design/board/supercruise_flight,
		/datum/design/board/orbital_signals,
		/datum/design/board/telecomms_bus/ship,
		/datum/design/board/telecomms_server/ship,
		/datum/design/board/telecomms_relay/ship,
		/datum/design/board/telecomms_server/ship_recorder,
		/datum/design/board/salvage_computer,
		/datum/design/board/salvage_docking_clamp,
	)
	return .
