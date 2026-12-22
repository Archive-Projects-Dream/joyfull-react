/// Ship radio is a physical, port-local signal instrument. It shares mounting,
/// power, maintenance and local controls with the optical instruments. It never
/// joins the station telecomms links (which allow fallback broadcasting).
/obj/machinery/orbital_signal/telecomms
	abstract_type = /obj/machinery/orbital_signal/telecomms
	icon = 'icons/obj/machines/telecomms.dmi'
	density = TRUE
	layer = OBJ_LAYER

/obj/machinery/orbital_signal/telecomms/bus
	name = "ship telecomms bus"
	desc = "Connects ship headsets, handsets and intercoms to the onboard radio server."
	icon_state = "bus"
	circuit = /obj/item/circuitboard/machine/telecomms/bus/ship

/obj/machinery/orbital_signal/telecomms/server
	name = "ship telecomms server"
	desc = "Routes crew calls on this hull. Stores the single fleet carrier used by the radio relay."
	icon_state = "comm_server"
	circuit = /obj/item/circuitboard/machine/telecomms/server/ship
	var/carrier = FREQ_COMMON

/obj/machinery/orbital_signal/telecomms/relay
	name = "ship radio relay"
	desc = "Sends and receives fleet radio traffic. Independent of the optical tightbeam antenna."
	icon_state = "relay"
	density = FALSE
	circuit = /obj/item/circuitboard/machine/telecomms/relay/ship
	var/receive_enabled = TRUE
	var/transmit_enabled = TRUE

MAPPING_DIRECTIONAL_HELPERS(/obj/machinery/orbital_signal/telecomms/relay, 8)

/obj/machinery/orbital_signal/telecomms/update_icon_state()
	icon_state = "[initial(icon_state)][panel_open ? "_o" : ""][is_ready() ? "" : "_off"]"
	return ..()

/obj/machinery/orbital_signal/telecomms/on_set_panel_open(old_value)
	. = ..()
	update_appearance(UPDATE_ICON_STATE)

/obj/machinery/orbital_signal/telecomms/on_set_machine_stat(old_value)
	. = ..()
	update_appearance(UPDATE_ICON_STATE)

/obj/machinery/orbital_signal/telecomms/set_anchored(anchorvalue)
	. = ..()
	update_appearance(UPDATE_ICON_STATE)

/obj/machinery/orbital_signal/telecomms/screwdriver_act(mob/living/user, obj/item/tool)
	return default_deconstruction_screwdriver(user, tool)

/obj/machinery/orbital_signal/telecomms/crowbar_act(mob/living/user, obj/item/tool)
	return default_deconstruction_crowbar(user, tool)

/obj/item/circuitboard/machine/telecomms/bus/ship
	name = "Ship Telecomms Bus"
	build_path = /obj/machinery/orbital_signal/telecomms/bus

/obj/item/circuitboard/machine/telecomms/server/ship
	name = "Ship Telecomms Server"
	build_path = /obj/machinery/orbital_signal/telecomms/server

/obj/item/circuitboard/machine/telecomms/relay/ship
	name = "Ship Radio Relay"
	build_path = /obj/machinery/orbital_signal/telecomms/relay

/// Resolve one active chain per hull on demand. No per-tick world scan,
/// retained device refs or delayed callbacks across a transfer between ships.
/datum/ship_radio_network
	var/obj/machinery/orbital_signal/telecomms/bus/bus
	var/obj/machinery/orbital_signal/telecomms/server/server
	var/obj/machinery/orbital_signal/telecomms/relay/relay
	var/obj/machinery/blackbox_recorder/recorder

/datum/orbital_object/shuttle/proc/radio_network()
	var/datum/ship_radio_network/network = new
	for(var/area/hull as anything in shuttle_port?.shuttle_areas)
		for(var/obj/machinery/unit in hull.orbital_signal_hardware)
			if(QDELETED(unit) || !isturf(unit.loc) || get_area(unit) != hull || !shuttle_port.is_in_shuttle_bounds(unit))
				continue
			if(istype(unit, /obj/machinery/orbital_signal/telecomms/bus) && !network.bus?.is_ready())
				network.bus = unit
			else if(istype(unit, /obj/machinery/orbital_signal/telecomms/server) && !network.server?.is_ready())
				network.server = unit
			else if(istype(unit, /obj/machinery/orbital_signal/telecomms/relay) && !network.relay?.is_ready())
				network.relay = unit
			else if(istype(unit, /obj/machinery/blackbox_recorder) && !network.recorder?.recording_ready())
				network.recorder = unit
	return network

/datum/ship_radio_network/proc/internal_ready()
	return bus?.is_ready() && server?.is_ready()

/datum/ship_radio_network/proc/can_receive()
	return internal_ready() && relay?.is_ready() && relay.receive_enabled

/datum/ship_radio_network/proc/can_transmit(datum/orbital_object/shuttle/ship)
	return archive_ready() && relay?.is_ready() && relay.transmit_enabled && !ship.signal_silence && ship.star_system != null

/datum/ship_radio_network/proc/panel_data(datum/orbital_object/shuttle/ship, obj/machinery/source)
	var/station = istype(source, /obj/machinery/computer/ship_radio) || istype(source, /obj/machinery/computer/orbital_signals)
	var/datum/fleet_edition/registration = ship.shuttle_port.bound_edition(server)
	var/datum/fleet_edition/edition = ship.shuttle_port.active_edition(server)
	return list(
		"bus" = bus ? ship.signal_device_state(bus) : "Missing",
		"server" = server ? ship.signal_device_state(server) : "Missing",
		"relay" = relay ? ship.signal_device_state(relay) : "Missing",
		"recorder" = recorder ? ship.signal_device_state(recorder) : "Missing",
		"archiveReady" = archive_ready(),
		"serverId" = (station || server == source) && server?.is_ready() ? REF(server) : null,
		"relayId" = (station || relay == source) && relay?.is_ready() ? REF(relay) : null,
		"profile" = edition?.faction,
		"preset" = registration ? get_ship_fleet_preset(registration.faction) : null,
		"channel" = server?.carrier,
		"min" = MIN_FREQ,
		"max" = MAX_FREQ,
		"range" = SHIP_RADIO_RANGE,
		"rx" = relay?.receive_enabled,
		"tx" = relay?.transmit_enabled,
		"localReady" = internal_ready(),
		"rxReady" = can_receive(),
		"txReady" = !!edition && can_transmit(ship),
	)

/datum/orbital_object/shuttle/proc/control_ship_radio(obj/machinery/source, action, list/params, obj/item/card/id/card)
	if(params["shipId"] != unique_id)
		return FALSE
	// Only the fitting console may retune the carrier from a station post.
	var/is_fitting = istype(source, /obj/machinery/computer/ship_radio)
	var/obj/machinery/computer/ship_radio/fitting = source
	var/datum/ship_radio_network/network = radio_network()
	if(action == "tune_ship_radio")
		var/obj/machinery/orbital_signal/telecomms/server/server = network.server
		if(!server?.is_ready() || params["id"] != REF(server) || params["previous"] != server.carrier)
			return FALSE
		if(is_fitting ? !fitting.can_tune(src, card) : (source != server || !has_command_id(card)))
			return FALSE
		var/channel = params["channel"]
		if(!IS_FINITE(channel) || sanitize_frequency(channel) != channel)
			return FALSE
		server.carrier = channel
		network.store_archive("event", null, "Fleet radio tuned to [format_frequency(channel)] MHz.")
		return TRUE
	var/obj/machinery/orbital_signal/telecomms/relay/relay = network.relay
	if(!relay?.is_ready() || params["id"] != REF(relay) || (!is_fitting && source != relay))
		return FALSE
	var/enabled = params["enabled"]
	if(!isnum(enabled) || !(enabled in list(TRUE, FALSE)))
		return FALSE
	switch(params["path"])
		if("rx")
			relay.receive_enabled = enabled
		if("tx")
			relay.transmit_enabled = enabled
		else
			return FALSE
	network.store_archive("event", null, "Radio relay [params["path"]] [enabled ? "enabled" : "disabled"].")
	return TRUE

/// Dedicated terminals follow the physical server when it is retuned.
/// Normal station radios never enter the ship receiver index.
/obj/item/radio
	var/ship_terminal = FALSE
	var/last_fleet_header

/obj/item/radio/ship
	name = "ship handset"
	desc = "Use :l or :r in hand for crew and :f for fleet. Remove the personal key with a screwdriver."
	ship_terminal = TRUE
	freqlock = RADIO_FREQENCY_LOCKED
	keyslot = /obj/item/encryptionkey/ship
	keylock = RADIO_KEYSLOT_UNLOCKED

/obj/item/radio/intercom/ship
	name = "ship intercom"
	desc = "A wired crew intercom. Use :i nearby to speak to this ship."
	ship_terminal = TRUE
	freqlock = RADIO_FREQENCY_LOCKED
	keylock = RADIO_KEYSLOT_LOCKED

/obj/item/radio/intercom/ship/unscrewed
	unscrewed = TRUE

/obj/item/radio/intercom/ship/atom_deconstruct(disassembled)
	new /obj/item/wallframe/intercom/ship(get_turf(src))

/obj/item/wallframe/intercom/ship
	name = "ship intercom frame"
	result_path = /obj/item/radio/intercom/ship/unscrewed

/obj/item/radio/headset/ship
	name = "ship headset"
	desc = "Use the headset channel for crew and :f for fleet. Remove the personal key with a screwdriver."
	ship_terminal = TRUE
	freqlock = RADIO_FREQENCY_LOCKED
	keyslot = /obj/item/encryptionkey/ship
	keylock = RADIO_KEYSLOT_UNLOCKED

/mob/living/proc/get_ship_transmitter()
	var/obj/item/radio/headset/ship/headset = get_item_by_slot(ITEM_SLOT_EARS)
	if(istype(headset))
		return headset
	for(var/obj/item/radio/ship/handset in held_items)
		return handset

/obj/item/radio/proc/radio_ship()
	var/obj/docking_port/mobile/port = SSshuttle.get_containing_shuttle(src)
	if(QDELETED(port))
		return null
	var/datum/orbital_object/shuttle/ship = SSsupercruise.orbital_shuttles_by_port[port]
	if(!QDELETED(ship) && ship.shuttle_port == port)
		return ship

/obj/item/radio/proc/ship_carrier()
	var/datum/orbital_object/shuttle/ship = radio_ship()
	var/datum/ship_radio_network/network = ship?.radio_network()
	return network?.internal_ready() ? network.server.carrier : 0

/datum/signal/subspace/vocal
	var/list/ship_receivers

/// Fleet is a single hop. Silence only inhibits outgoing RF. Evaluate each
/// destination once, including the Z component of its orbital separation.
/datum/orbital_object/shuttle/proc/ship_radio_receivers(carrier, fleet, datum/fleet_edition/transmission, datum/signal/subspace/vocal/packet)
	var/list/recipients = list()
	var/list/reachable = list()
	var/datum/fleet_edition/edition = transmission
	if(fleet && !edition)
		var/datum/ship_radio_network/source = radio_network()
		edition = shuttle_port.active_edition(source.server)
		if(!edition)
			return recipients
	// Reception at the relay is independent of headsets, keys and playback.
	// Persist a packet once per receiving hull even when every terminal is off.
	if(fleet && star_system)
		for(var/datum/orbital_object/shuttle/other as anything in star_system.get_shuttles())
			if(other == src || QDELETED(other) || other.star_system != star_system || !other.shuttle_port || position.DistanceTo(other.position) > SHIP_RADIO_RANGE)
				continue
			if(SSsupercruise.orbital_shuttles_by_port[other.shuttle_port] != other)
				continue
			var/datum/ship_radio_network/network = other.radio_network()
			if(!network.can_receive() || network.server.carrier != carrier)
				continue
			reachable[other] = TRUE
			if(packet)
				network.store_archive("fleet", "RX", packet.data["message"], carrier, edition, packet.data["name"], packet.language)
	for(var/obj/item/radio/terminal as anything in GLOB.all_radios[SHIP_RADIO_BUS])
		if(QDELETED(terminal) || !terminal.ship_terminal || !terminal.is_on() || !terminal.get_listening() || terminal.wires.is_cut(WIRE_RX))
			continue
		var/local = shuttle_port.is_in_shuttle_bounds(terminal)
		if(!fleet)
			if(local)
				recipients += terminal
			continue
		if(istype(terminal, /obj/item/radio/intercom))
			continue
		if(!local)
			var/datum/orbital_object/shuttle/other = terminal.radio_ship()
			if(!other || !reachable[other])
				continue
		// A captured key works for reception until rotation. Never send the
		// vocal signal, sender or language to an unkeyed radio, even locally.
		if(fleet_edition_matches(terminal.personal_key()?.edition, edition))
			recipients += terminal
		else if(transmission)
			terminal.last_fleet_header = "[format_frequency(carrier)] MHz · v[edition.version]"
	return recipients

/obj/item/radio/proc/route_ship_call(datum/signal/subspace/vocal/signal, atom/movable/speaker, fleet)
	var/datum/orbital_object/shuttle/ship = radio_ship()
	if(!ship || !ship.shuttle_port.is_in_shuttle_bounds(speaker))
		return FALSE
	var/datum/ship_radio_network/network = ship.radio_network()
	if(!network.internal_ready())
		return FALSE
	var/datum/fleet_edition/edition
	if(fleet)
		edition = ship.shuttle_port.active_edition(network.server)
		if(!edition || !network.can_transmit(ship) || !fleet_edition_matches(personal_key()?.edition, edition))
			return FALSE
	signal.frequency = network.server.carrier
	if(fleet)
		if(!network.store_archive("fleet", "TX", signal.data["message"], signal.frequency, edition, signal.data["name"], signal.language))
			return FALSE
	else
		network.store_archive("crew", "LOCAL", signal.data["message"], null, null, signal.data["name"], signal.language)
	signal.data["frequency_name"] = fleet ? "Fleet [format_frequency(signal.frequency)]" : "Ship"
	signal.data["compression"] = 0
	signal.transmission_method = TRANSMISSION_SHIP
	signal.ship_receivers = ship.ship_radio_receivers(signal.frequency, fleet, edition, signal)
	signal.broadcast()
	return TRUE
