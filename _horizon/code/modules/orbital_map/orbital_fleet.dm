/// The credential is the edition datum itself. Its public number and faction
/// are display data only. Never serialize a credential or its ref for TGUI.
/datum/fleet_edition
	var/faction
	var/version
	/// Stable private identity, used for archive access across world processes.
	var/credential_id

/datum/fleet_edition/New(faction_name, generation, persisted_id)
	faction = faction_name
	version = generation
	credential_id = persisted_id || rustg_generate_uuid_v4()

/proc/fleet_edition_matches(datum/fleet_edition/first, datum/fleet_edition/second)
	return first?.credential_id && second && first.credential_id == second.credential_id && first.faction == second.faction && first.version == second.version

/// A registration proposal from a fleet terminal. Nothing binds until the
/// ship command accepts the offer at the onboard signals console.
/datum/fleet_offer
	var/datum/fleet_edition/edition
	var/datum/weakref/server

/datum/fleet_offer/New(datum/fleet_edition/offered_edition, obj/machinery/orbital_signal/telecomms/server/offered_server)
	edition = offered_edition
	server = WEAKREF(offered_server)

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

1. Buy a ship and leave it at the port. Ask fleet command to offer registration using the matching fleet command ID; accept it at the ship's Orbital Signals console with your purchaser or captain ID.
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
	if(!get_ship_fleet_preset(faction))
		return null
	if(!GLOB.ship_fleet_editions[faction])
		var/path = "data/ship_fleet_[lowertext(faction)].json"
		var/datum/fleet_edition/current
		if(fexists(path) || fexists("[path].pending"))
			var/source = fexists(path) ? path : "[path].pending"
			var/list/saved
			try
				saved = json_decode(file2text(source))
			catch
				return null
			if(!islist(saved) || saved["faction"] != faction || !isnum(saved["version"]) || saved["version"] < 1 || round(saved["version"]) != saved["version"] || !valid_ship_archive_uuid(saved["credential"]))
				return null
			current = new(faction, saved["version"], saved["credential"])
		else
			current = new(faction, 1)
			if(!persist_fleet_edition(current))
				return null
		GLOB.ship_fleet_editions[faction] = current
	return GLOB.ship_fleet_editions[faction]

/proc/persist_fleet_edition(datum/fleet_edition/edition)
	if(!edition || !get_ship_fleet_preset(edition.faction) || !valid_ship_archive_uuid(edition.credential_id))
		return FALSE
	var/path = "data/ship_fleet_[lowertext(edition.faction)].json"
	var/pending = "[path].pending"
	var/payload = json_encode(list("faction" = edition.faction, "version" = edition.version, "credential" = edition.credential_id))
	if(length(rustg_file_write(payload, pending)) || file2text(pending) != payload)
		return FALSE
	if(!fcopy(pending, path) || file2text(path) != payload)
		return FALSE
	fdel(pending)
	return TRUE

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
	if(istype(tool, /obj/item/disk/ship_archive))
		var/obj/item/disk/ship_archive/disk = tool
		if(loaded_archive || !archive_authorized(user) || !disk.prepare_storage() || !user.transferItemToLoc(disk, src))
			return ITEM_INTERACT_BLOCKING
		loaded_archive = disk
		balloon_alert(user, "archive cartridge inserted")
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

/obj/machinery/computer/orbital_signals/Exited(atom/movable/gone, direction)
	. = ..()
	if(gone == loaded_key)
		loaded_key = null
	if(gone == loaded_archive)
		loaded_archive = null

// Keep a mechanical release even when the post has lost power or the hull link.
/obj/machinery/computer/orbital_signals/attack_hand_secondary(mob/living/user, list/modifiers)
	if(!loaded_key && !loaded_archive)
		return ..()
	if(user.Adjacent(src) && !user.incapacitated)
		user.put_in_hands(loaded_key ? loaded_key : loaded_archive)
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
		"update" = linked && current && !fleet_edition_matches(current, installed) ? current.version : null,
		"outdated" = !!installed && !fleet_edition_matches(installed, current),
		"replaced" = !installed && !!port.fleet_edition,
		"matches" = fleet_edition_matches(loaded_key?.edition, installed),
		"offer" = port.offered_edition(network.server)?.faction,
		"offerVersion" = port.offered_edition(network.server)?.version,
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
		if(!current || fleet_edition_matches(current, installed) || params["version"] != current.version)
			return FALSE
		port.fleet_edition = current
		port.fleet_revision++
		ship.archive_event("Fleet server synchronized to [current.faction] v[current.version].")
		return TRUE
	if(action in list("accept_fleet", "decline_fleet"))
		var/datum/fleet_edition/offered = port.offered_edition(network.server)
		if(!offered || params["faction"] != offered.faction || params["version"] != offered.version)
			return FALSE
		if(action == "decline_fleet")
			port.fleet_offer = null
			port.fleet_revision++
			ship.archive_event("Fleet registration offer from [offered.faction] declined.")
			return TRUE
		if(!port.accept_fleet_offer(network.server))
			return FALSE
		port.fleet_revision++
		ship.archive_event("Fleet server registered to [offered.faction] v[offered.version].")
		return TRUE
	if(!loaded_key || loaded_key.loc != src || params["serial"] != loaded_key.serial || params["label"] != loaded_key.label())
		return FALSE
	if(action == "erase_key")
		ship.archive_event("Personal key [loaded_key.serial] erased.")
		loaded_key.edition = null
		return TRUE
	var/datum/fleet_edition/edition = port.active_edition(network.server)
	if(action != "program_key" || !edition || params["version"] != edition.version)
		return FALSE
	loaded_key.edition = edition
	ship.archive_event("Personal key [loaded_key.serial] programmed for [edition.faction] v[edition.version].")
	return TRUE

/// A registration binds a specific server to a physical hull. Moving the server,
/// rebuilding it or copying a frequency does not carry the registration over.
/obj/docking_port/mobile
	var/datum/weakref/fleet_server
	var/datum/fleet_edition/fleet_edition
	var/datum/fleet_offer/fleet_offer
	var/fleet_registered_name
	var/fleet_revision = 0

/obj/docking_port/mobile/proc/bound_edition(obj/machinery/orbital_signal/telecomms/server/server)
	if(server && fleet_server?.resolve() == server)
		return fleet_edition

/obj/docking_port/mobile/proc/active_edition(obj/machinery/orbital_signal/telecomms/server/server)
	var/datum/fleet_edition/edition = bound_edition(server)
	if(edition && fleet_edition_matches(edition, current_fleet_edition(edition.faction)))
		return edition

/// Resolve the pending offer only when it still targets this physical server.
/obj/docking_port/mobile/proc/offered_edition(obj/machinery/orbital_signal/telecomms/server/server)
	var/datum/fleet_offer/offer = fleet_offer
	if(!offer || offer.server?.resolve() != server)
		return null
	if(fleet_edition_matches(offer.edition, current_fleet_edition(offer.edition?.faction)))
		return offer.edition

/// Claim the hull on the owner's command. Only one proposal may stand at a time;
/// a competing fleet terminal must withdraw the old offer before proposing its own.
/obj/docking_port/mobile/proc/accept_fleet_offer(obj/machinery/orbital_signal/telecomms/server/server)
	var/datum/fleet_edition/offered = offered_edition(server)
	if(!offered)
		return FALSE
	fleet_server = WEAKREF(server)
	fleet_edition = offered
	fleet_offer = null
	fleet_registered_name = name
	return TRUE

/// The offer is only accepted by a command ID holder aboard the hull. Tell
/// everyone currently on the ship instead of silently waiting for the owner
/// to guess that an offer is standing.
/datum/orbital_object/shuttle/proc/notify_command_holders(message)
	for(var/mob/living/crew in GLOB.mob_list)
		if(!crew.client || crew.incapacitated || !shuttle_port?.is_in_shuttle_bounds(crew))
			continue
		to_chat(crew, span_notice(message))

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
				var/offered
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
					// The pending offer targets this hull's server, whenever it was made.
					offered = port.offered_edition(network.server) == current
				ships += list(list(
					"serverId" = server_id,
					"id" = ship.unique_id,
					"name" = port.fleet_registered_name || ship.name,
					"revision" = port.fleet_revision,
					"member" = !!port.fleet_edition,
					"offered" = offered,
				))
	return list("faction" = fleet_name, "authorized" = allowed && !!current, "version" = current?.version, "ships" = ships, "preset" = get_ship_fleet_preset(fleet_name))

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
	if(!current || params["version"] != current.version)
		return FALSE
	if(action == "rotate")
		if(params["confirm"] != TRUE)
			return FALSE
		var/datum/fleet_edition/replacement = new(fleet_name, current.version + 1)
		if(!persist_fleet_edition(replacement))
			return FALSE
		GLOB.ship_fleet_editions[fleet_name] = replacement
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
				if(port.fleet_offer)
					// Replace a stale or competing proposal. The owner never
					// confirms a hidden offer made against an abandoned terminal.
					if(port.fleet_offer.edition?.faction == fleet_name && !fleet_edition_matches(port.fleet_offer.edition, current_fleet_edition(fleet_name)))
						port.fleet_revision++
						port.fleet_offer = null
					else
						return FALSE
				port.fleet_offer = new /datum/fleet_offer(current, network.server)
				ship.archive_event("Fleet registration offered by [fleet_name] v[current.version]. Accept it at the signals console.")
				ship.notify_command_holders("[fleet_name] fleet command offers to register [ship.name]. Accept or decline at the Orbital Signals console with a purchaser or captain ID.")
			if("withdraw")
				if(port.fleet_offer?.edition?.faction != fleet_name)
					return FALSE
				port.fleet_offer = null
				ship.archive_event("Fleet registration offer withdrawn by [fleet_name].")
			if("revoke")
				if(port.fleet_edition?.faction != fleet_name || params["confirm"] != TRUE)
					return FALSE
				port.fleet_server = null
				port.fleet_edition = null
				port.fleet_registered_name = null
				port.fleet_offer = null
				ship.archive_event("Fleet registration revoked.")
			else
				return FALSE
		port.fleet_revision++
		return TRUE
	return FALSE
