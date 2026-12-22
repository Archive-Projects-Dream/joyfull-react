/// The radio fitting station. A separate console beside the ship's telecomms
/// hardware: tunes the fleet carrier, programs the personal keys and answers
/// fleet registration offers. Optical instruments have their own console.
/obj/item/circuitboard/computer/ship_radio
	name = "Ship Radio Console"
	greyscale_colors = CIRCUIT_COLOR_ENGINEERING
	build_path = /obj/machinery/computer/ship_radio

/obj/machinery/computer/ship_radio
	name = "ship radio console"
	desc = "Fits the ship radio: tunes the fleet carrier, programs personal keys and answers fleet registration offers. Insert a personal key or black box with a ship buyer or captain ID. Right-click to release them."
	icon_screen = "comm_server"
	icon_keyboard = "tech_key"
	circuit = /obj/item/circuitboard/computer/ship_radio
	var/obj/docking_port/mobile/linked_port
	var/obj/item/encryptionkey/ship/loaded_key
	var/obj/item/blackbox/loaded_archive

/obj/machinery/computer/ship_radio/proc/connected_ship()
	if(!anchored || !isturf(loc) || !is_operational || panel_open)
		return null
	if(QDELETED(linked_port) || !linked_port.registered || !linked_port.is_in_shuttle_bounds(src))
		linked_port = SSshuttle.get_containing_shuttle(src)
	if(!linked_port)
		return null
	var/datum/orbital_object/shuttle/ship = SSsupercruise.orbital_shuttles_by_port[linked_port]
	if(!QDELETED(ship) && ship.shuttle_port == linked_port)
		return ship

/obj/machinery/computer/ship_radio/ui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "ShipRadioStation", name)
		ui.open()

/obj/machinery/computer/ship_radio/ui_data(mob/user)
	var/datum/orbital_object/shuttle/ship = connected_ship()
	var/list/data = list("linkedToShuttle" = !!ship, "signalShipId" = ship?.unique_id)
	if(!ship)
		return data
	ship.add_signal_hardware(data, src, user)
	data["canArchive"] = istype(user) && archive_authorized(user)
	return data

/obj/machinery/computer/ship_radio/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	var/mob/living/operator = ui.user
	if(!istype(operator) || !operator.Adjacent(src) || operator.incapacitated)
		return FALSE
	if(action == "open_archive")
		if(!archive_authorized(operator))
			return FALSE
		open_archive(operator)
		return TRUE
	if(action == "eject_key")
		if(!loaded_key || loaded_key.loc != src || params["serial"] != loaded_key.serial)
			return FALSE
		operator.put_in_hands(loaded_key)
		return TRUE
	return configure_device(action, params, operator.get_idcard(TRUE), operator)

/obj/machinery/computer/ship_radio/proc/configure_device(action, list/params, obj/item/card/id/card, mob/living/operator)
	var/datum/orbital_object/shuttle/ship = connected_ship()
	if(!ship)
		return FALSE
	if(action in list("sync_fleet", "program_key", "erase_key", "accept_fleet", "decline_fleet"))
		return manage_key(ship, action, params, card)
	return ship.control_signal_device(src, action, params, card, operator)

/obj/machinery/computer/ship_radio/can_tune(datum/orbital_object/shuttle/ship, obj/item/card/id/card)
	return ship.has_command_id(card)

/obj/machinery/computer/ship_radio/archive_authorized(mob/living/user)
	var/datum/orbital_object/shuttle/ship = connected_ship()
	return ship && user && !user.incapacitated && user.Adjacent(src) && ship.has_command_id(user.get_idcard(TRUE))

/obj/machinery/computer/ship_radio/archive_recorder()
	var/datum/orbital_object/shuttle/ship = connected_ship()
	var/datum/ship_radio_network/network = ship?.radio_network()
	return network?.recorder

/obj/machinery/computer/ship_radio/archive_local_available()
	var/datum/orbital_object/shuttle/ship = connected_ship()
	var/datum/ship_radio_network/network = ship?.radio_network()
	return network?.internal_ready() && network.recorder?.is_ready()

/obj/machinery/computer/ship_radio/archive_cartridge()
	return loaded_archive?.loc == src ? loaded_archive : null

/obj/machinery/computer/ship_radio/archive_key()
	return loaded_key?.loc == src ? loaded_key : null

/obj/machinery/computer/ship_radio/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	if(istype(tool, /obj/item/blackbox))
		var/obj/item/blackbox/disk = tool
		if(loaded_archive || !archive_authorized(user) || !disk.prepare_storage() || !user.transferItemToLoc(disk, src))
			return ITEM_INTERACT_BLOCKING
		loaded_archive = disk
		balloon_alert(user, "black box inserted")
		return ITEM_INTERACT_SUCCESS
	if(!istype(tool, /obj/item/encryptionkey/ship))
		return ..()
	if(loaded_key)
		balloon_alert(user, "remove the loaded key first")
		return ITEM_INTERACT_BLOCKING
	if(!connected_ship() || !user.Adjacent(src) || user.incapacitated || !user.transferItemToLoc(tool, src))
		return ITEM_INTERACT_BLOCKING
	loaded_key = tool
	balloon_alert(user, "key inserted")
	SStgui.update_uis(src)
	return ITEM_INTERACT_SUCCESS

/obj/machinery/computer/ship_radio/Exited(atom/movable/gone, direction)
	. = ..()
	if(gone == loaded_key)
		loaded_key = null
	if(gone == loaded_archive)
		loaded_archive = null

// Keep a mechanical release even when the post has lost power or the hull link.
/obj/machinery/computer/ship_radio/attack_hand_secondary(mob/living/user, list/modifiers)
	if(!loaded_key && !loaded_archive)
		return ..()
	if(user.Adjacent(src) && !user.incapacitated)
		user.put_in_hands(loaded_key ? loaded_key : loaded_archive)
	return SECONDARY_ATTACK_CANCEL_ATTACK_CHAIN

/obj/machinery/computer/ship_radio/Destroy()
	SStgui.close_uis(src)
	if(loaded_key?.loc == src)
		loaded_key.forceMove(drop_location())
	if(loaded_archive?.loc == src)
		loaded_archive.forceMove(drop_location())
	linked_port = null
	return ..()
