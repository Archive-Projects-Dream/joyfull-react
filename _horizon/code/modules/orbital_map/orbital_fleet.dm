/// The credential is the edition datum itself. Its public number and faction
/// are display data only. Never serialize a credential or its ref for TGUI.
/datum/fleet_edition
	var/faction
	var/version

/datum/fleet_edition/New(faction_name, generation)
	faction = faction_name
	version = generation

GLOBAL_LIST_EMPTY(ship_fleet_editions)

/// Published port presets. Carrier and transponder channels are independent
/// recommendations; neither channel grants fleet membership or decryption.
GLOBAL_LIST_INIT(ship_fleet_presets, list(
	"Nanotrasen" = list("faction" = "Nanotrasen", "carrier" = 1461, "transponder" = 1310),
	"Syndicate" = list("faction" = "Syndicate", "carrier" = 1479, "transponder" = 1320),
))

/proc/get_ship_fleet_preset(fleet_name)
	if(!fleet_name)
		return null
	var/list/preset = GLOB.ship_fleet_presets[fleet_name]
	return preset?.Copy()

/obj/item/paper/fleet_preset
	name = "fleet communications preset"
	desc = "A port-issued frequency and setup reference for ship operators."
	can_become_message_in_bottle = FALSE
	var/fleet_name

/obj/item/paper/fleet_preset/Initialize(mapload)
	var/list/preset = get_ship_fleet_preset(fleet_name)
	if(preset)
		default_raw_text = {"# [fleet_name] — Port communications

**Fleet radio:** [format_frequency(preset["carrier"])] MHz

**Transponder:** [format_frequency(preset["transponder"])] MHz

1. Buy a ship and leave it at the port. Ask fleet command to register its powered server using the matching fleet command ID.
2. On board, present your ship purchaser or captain ID. Open Orbital Signals > Radio, select the fleet preset or enter its carrier, and check RX and TX.
3. In Hardware, tune the transponder separately using the port's navigation frequency. Enable broadcasting as required.
4. Remove each personal key with a screwdriver, insert it into Orbital Signals, open Keys and program the key. Eject and refit it into the ship radio.
5. Test Crew with the headset prefix ; and Fleet with :f. Fleet needs the current key and code. Keep the relay powered and end radio silence when transmitting."}
	return ..()

/obj/item/paper/fleet_preset/nanotrasen
	name = "Nanotrasen fleet frequency preset"
	fleet_name = "Nanotrasen"

/obj/item/paper/fleet_preset/syndicate
	name = "Syndicate fleet frequency preset"
	fleet_name = "Syndicate"

/proc/current_fleet_edition(faction)
	if(!faction)
		return null
	if(!GLOB.ship_fleet_editions[faction])
		GLOB.ship_fleet_editions[faction] = new /datum/fleet_edition(faction, 1)
	return GLOB.ship_fleet_editions[faction]

/obj/item/encryptionkey/ship
	name = "personal fleet key"
	desc = "Insert into Orbital Signals for programming. Fits a ship handset or headset. Remove with a screwdriver."
	greyscale_colors = "#263d52#43e6db"
	var/serial
	var/datum/fleet_edition/edition

/obj/item/encryptionkey/ship/Initialize(mapload)
	. = ..()
	var/static/next_serial = 0
	serial = "FK-[++next_serial]"

/obj/item/encryptionkey/ship/proc/label()
	return edition ? "[edition.faction] v[edition.version]" : "Blank"

/obj/item/radio/proc/personal_key()
	var/obj/item/encryptionkey/ship/key = keyslot
	if(istype(key) && !QDELETED(key) && key.loc == src)
		return key

/obj/machinery/computer/orbital_signals/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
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

/obj/machinery/computer/orbital_signals/Exited(atom/movable/gone, direction)
	. = ..()
	if(gone == loaded_key)
		loaded_key = null

// Keep a mechanical release even when the post has lost power or the hull link.
/obj/machinery/computer/orbital_signals/attack_hand_secondary(mob/living/user, list/modifiers)
	if(!loaded_key)
		return ..()
	if(user.Adjacent(src) && !user.incapacitated)
		user.put_in_hands(loaded_key)
	return SECONDARY_ATTACK_CANCEL_ATTACK_CHAIN

/datum/ship_radio_network/proc/has_port_link(datum/orbital_object/shuttle/ship)
	var/datum/orbital_object/station/home = SSsupercruise.home_station
	if(!home || !internal_ready())
		return FALSE
	return ship.docked_at == home || (can_receive() && ship.star_system == home.star_system && ship.position.DistanceTo(home.position) <= SHIP_RADIO_RANGE)

/obj/machinery/computer/orbital_signals/proc/key_panel(datum/orbital_object/shuttle/ship, datum/ship_radio_network/network, obj/item/card/id/card)
	var/obj/docking_port/mobile/port = ship.shuttle_port
	var/datum/fleet_edition/installed = port.bound_edition(network.server)
	var/datum/fleet_edition/current = installed ? current_fleet_edition(installed.faction) : null
	var/linked = installed && network.has_port_link(ship)
	return list(
		"serial" = loaded_key?.serial,
		"label" = loaded_key?.label(),
		"authorized" = ship.has_command_id(card),
		"revision" = port.fleet_revision,
		"faction" = installed?.faction,
		"version" = installed?.version,
		"update" = linked && current != installed ? current.version : null,
		"outdated" = installed != current,
		"replaced" = !installed && !!port.fleet_edition,
		"matches" = !!installed && loaded_key?.edition == installed,
	)

/obj/machinery/computer/orbital_signals/proc/manage_key(datum/orbital_object/shuttle/ship, action, list/params, obj/item/card/id/card)
	var/obj/docking_port/mobile/port = ship.shuttle_port
	var/datum/ship_radio_network/network = ship.radio_network()
	if(!ship.has_command_id(card) || !network.internal_ready() || params["shipId"] != ship.unique_id || params["id"] != REF(network.server) || params["revision"] != port.fleet_revision)
		return FALSE
	if(action == "sync_fleet")
		var/datum/fleet_edition/installed = port.bound_edition(network.server)
		if(!installed || !network.has_port_link(ship))
			return FALSE
		var/datum/fleet_edition/current = current_fleet_edition(installed.faction)
		if(current == installed || params["version"] != current.version)
			return FALSE
		port.fleet_edition = current
		port.fleet_revision++
		return TRUE
	if(!loaded_key || loaded_key.loc != src || params["serial"] != loaded_key.serial || params["label"] != loaded_key.label())
		return FALSE
	if(action == "erase_key")
		loaded_key.edition = null
		return TRUE
	var/datum/fleet_edition/edition = port.active_edition(network.server)
	if(action != "program_key" || !edition || params["version"] != edition.version)
		return FALSE
	loaded_key.edition = edition
	return TRUE

/// A registration binds a specific server to a physical hull. Moving the server,
/// rebuilding it or copying a frequency does not carry the registration over.
/obj/docking_port/mobile
	var/datum/weakref/fleet_server
	var/datum/fleet_edition/fleet_edition
	var/fleet_registered_name
	var/fleet_revision = 0

/obj/docking_port/mobile/proc/bound_edition(obj/machinery/orbital_signal/telecomms/server/server)
	if(server && fleet_server?.resolve() == server)
		return fleet_edition

/obj/docking_port/mobile/proc/active_edition(obj/machinery/orbital_signal/telecomms/server/server)
	var/datum/fleet_edition/edition = bound_edition(server)
	if(edition && edition == current_fleet_edition(edition.faction))
		return edition

/obj/item/card/id/fleet_command
	name = "fleet command ID"
	desc = "Present this credential at the corresponding port terminal to manage fleet codes and ship registrations."

/obj/item/card/id/fleet_command/nanotrasen
	name = "Nanotrasen fleet command ID"
	icon_state = "card_silver"

/obj/item/card/id/fleet_command/syndicate
	name = "Syndicate fleet command ID"
	icon_state = "card_black"

/obj/machinery/computer/fleet_command
	name = "fleet command terminal"
	desc = "Registers docked ship servers and changes the fleet code. Requires a matching fleet command ID."
	icon_screen = "comm_monitor"
	icon_keyboard = "generic_key"
	breakable_without_circuit = TRUE
	var/fleet_name = "Unassigned"
	var/command_card

/obj/machinery/computer/fleet_command/nanotrasen
	name = "Nanotrasen fleet command terminal"
	fleet_name = "Nanotrasen"
	command_card = /obj/item/card/id/fleet_command/nanotrasen

/obj/machinery/computer/fleet_command/syndicate
	name = "Syndicate fleet command terminal"
	fleet_name = "Syndicate"
	command_card = /obj/item/card/id/fleet_command/syndicate

// The runtime elevator lobby has no APC. Keep the exception local to that fixture.
/obj/machinery/computer/fleet_command/nanotrasen/runtime
	use_power = NO_POWER_USE

/obj/machinery/computer/fleet_command/syndicate/runtime
	use_power = NO_POWER_USE

/obj/machinery/computer/fleet_command/proc/authorized(obj/item/card/id/card)
	return fleet_name && !QDELETED(card) && card.type == command_card && is_operational && anchored && isturf(loc) && !panel_open

/obj/machinery/computer/fleet_command/proc/docked_here(datum/orbital_object/shuttle/ship)
	return SSsupercruise.home_station && ship.docked_at == SSsupercruise.home_station

/obj/machinery/computer/fleet_command/ui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "FleetCommand", name)
		ui.open()

/obj/machinery/computer/fleet_command/ui_data(mob/user)
	var/mob/living/operator = user
	var/allowed = istype(operator) && operator.Adjacent(src) && !operator.incapacitated && authorized(operator.get_idcard(TRUE))
	var/list/ships = list()
	var/datum/fleet_edition/current = current_fleet_edition(fleet_name)
	if(allowed)
		for(var/obj/docking_port/mobile/port as anything in SSsupercruise.orbital_shuttles_by_port)
			var/datum/orbital_object/shuttle/ship = SSsupercruise.orbital_shuttles_by_port[port]
			if(QDELETED(ship) || QDELETED(port) || ship.shuttle_port != port)
				continue
			// Only show the original registration for remote members. No live telemetry.
			var/server_id
			if(port.fleet_edition)
				if(port.fleet_edition.faction != fleet_name)
					continue
			else
				if(!docked_here(ship))
					continue
				var/datum/ship_radio_network/network = ship.radio_network()
				if(!network.internal_ready())
					continue
				server_id = REF(network.server)
			ships += list(list(
				"serverId" = server_id,
				"id" = ship.unique_id,
				"name" = port.fleet_registered_name || ship.name,
				"revision" = port.fleet_revision,
				"member" = !!port.fleet_edition,
			))
	return list("faction" = fleet_name, "authorized" = allowed, "version" = current.version, "ships" = ships, "preset" = get_ship_fleet_preset(fleet_name))

/obj/machinery/computer/fleet_command/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	var/mob/living/operator = ui.user
	if(!istype(operator) || !operator.Adjacent(src) || operator.incapacitated)
		return FALSE
	return manage_fleet(action, params, operator.get_idcard(TRUE))

/obj/machinery/computer/fleet_command/proc/manage_fleet(action, list/params, obj/item/card/id/card)
	if(!authorized(card))
		return FALSE
	var/datum/fleet_edition/current = current_fleet_edition(fleet_name)
	if(params["version"] != current.version)
		return FALSE
	if(action == "rotate")
		if(params["confirm"] != TRUE)
			return FALSE
		GLOB.ship_fleet_editions[fleet_name] = new /datum/fleet_edition(fleet_name, current.version + 1)
		return TRUE
	for(var/obj/docking_port/mobile/port as anything in SSsupercruise.orbital_shuttles_by_port)
		var/datum/orbital_object/shuttle/ship = SSsupercruise.orbital_shuttles_by_port[port]
		if(QDELETED(port) || QDELETED(ship) || ship.shuttle_port != port || ship.unique_id != params["id"])
			continue
		if(port.fleet_revision != params["revision"])
			return FALSE
		switch(action)
			if("enroll")
				if(port.fleet_edition || !docked_here(ship))
					return FALSE
				var/datum/ship_radio_network/network = ship.radio_network()
				if(!network.internal_ready() || params["serverId"] != REF(network.server))
					return FALSE
				port.fleet_server = WEAKREF(network.server)
				port.fleet_edition = current
				port.fleet_registered_name = ship.name
			if("revoke")
				if(port.fleet_edition?.faction != fleet_name || params["confirm"] != TRUE)
					return FALSE
				port.fleet_server = null
				port.fleet_edition = null
				port.fleet_registered_name = null
			else
				return FALSE
		port.fleet_revision++
		return TRUE
	return FALSE
