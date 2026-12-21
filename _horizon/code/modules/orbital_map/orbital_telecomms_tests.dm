#ifdef ORBITAL_FLIGHT_BASELINE
/datum/orbital_flight_baseline
	var/list/ship_calls = list()

/datum/orbital_flight_baseline/proc/observe_ship_call(obj/item/radio/source, list/data)
	SIGNAL_HANDLER
	ship_calls += list(list(source, data["message"], data["frequency_name"]))

/datum/orbital_flight_baseline/proc/count_calls(obj/item/radio/receiver, text, channel)
	var/count = 0
	for(var/list/record as anything in ship_calls)
		if(record[1] == receiver && record[2] == text && record[3] == channel)
			count++
	return count

/// Real Delta hardware and radios. The second ship uses the compiled mining_box
/// on another Z. No rounds, clients or station telecomms are initialized.
/datum/orbital_flight_baseline/proc/test_ship_telecomms(datum/orbital_object/shuttle/ship, datum/orbital_object/shuttle/other, obj/machinery/computer/orbital_signals/console, obj/machinery/computer/shuttle_flight/helm, turf/remote_deck)
	var/datum/ship_radio_network/local = ship.radio_network()
	check("Delta telecomms installed and powered", local.internal_ready() && local.can_receive() && local.can_transmit(ship))
	if(!local.can_receive())
		return
	check("Delta bus and server flank the bridge", local.bus.x == 12 && local.bus.y == 11 && local.server.x == 12 && local.server.y == 7)
	check("Delta relay on starboard hull", local.relay.x == 18 && local.relay.y == 6 && local.relay.dir == NORTH && !local.relay.density)
	for(var/y in 6 to 12)
		var/turf/tile = locate(13, y, helm.z)
		var/clear = !tile.density
		for(var/obj/obstacle in tile)
			if(obstacle.density)
				clear = FALSE
		check("Delta central passage clear at 13,[y]", clear)
	check("signals post only, no radio controls on helm", console.ui_data()["shipRadio"]?["txReady"] && !("shipRadio" in helm.ui_data()))
	check("local bus cannot tune or control relay", !local.bus.ui_data()["shipRadio"]?["relayId"] && !local.bus.ui_data()["shipRadio"]?["serverId"])
	var/list/tune = list("shipId" = ship.unique_id, "id" = REF(local.server), "channel" = 1461, "previous" = FREQ_COMMON)
	var/obj/item/card/id/card = new
	check("ship carrier locked to command", !console.configure_device("tune_ship_radio", tune, card))
	card.access = list(ACCESS_CAPTAIN)
	for(var/bad in list(1440, 1491, 1460, 1461.5, "1461"))
		tune["channel"] = bad
		check("invalid fleet carrier [bad] rejected", !console.configure_device("tune_ship_radio", tune, card))
	tune["channel"] = 1461
	check("captain retunes radio", console.configure_device("tune_ship_radio", tune, card) && local.server.carrier == 1461)
	check("stale radio edit refused", !console.configure_device("tune_ship_radio", tune, card))
	tune["previous"] = 1461
	tune["channel"] = FREQ_COMMON
	console.set_machine_stat(NOPOWER)
	check("console loss leaves ship service online", !console.configure_device("tune_ship_radio", tune, card) && ship.radio_network().internal_ready())
	check("only matching server accepts local tune", !ship.control_signal_device(local.bus, "tune_ship_radio", tune, card) && ship.control_signal_device(local.server, "tune_ship_radio", tune, card))
	console.set_machine_stat(NONE)
	qdel(card)

	SSshuttle.mobile_docking_ports += other.shuttle_port
	SSsupercruise.orbital_shuttles_by_port[other.shuttle_port] = other
	var/obj/machinery/orbital_signal/telecomms/bus/bus = new(remote_deck)
	var/obj/machinery/orbital_signal/telecomms/server/server = new(remote_deck)
	var/obj/machinery/orbital_signal/telecomms/relay/relay = new(remote_deck)
	for(var/obj/machinery/unit as anything in list(bus, server, relay))
		if(!(unit.flags_1 & INITIALIZED_1))
			unit.Initialize(TRUE)
		unit.LateInitialize()
	var/obj/item/radio/ship/remote = new(remote_deck)
	var/obj/item/radio/ship/handset = locate() in locate(7, 8, helm.z)
	var/obj/item/radio/intercom/ship/intercom = locate() in locate(7, 10, helm.z)
	var/obj/item/radio/headset/ship/headset = locate() in locate(7, 8, helm.z)
	check("bridge handset, intercom and headset", handset && intercom && headset)
	var/list/terminals = list(remote, handset, intercom, headset)
	for(var/obj/item/radio/terminal as anything in terminals)
		if(!(terminal.flags_1 & INITIALIZED_1))
			terminal.Initialize(TRUE)
		// The runner has no spatial grid. Exercise real receipt on the tile.
		terminal.canhear_range = 0
		RegisterSignal(terminal, COMSIG_RADIO_RECEIVE_MESSAGE, PROC_REF(observe_ship_call))
	check("ship terminals isolated from station Common", !(handset in GLOB.all_radios["[FREQ_COMMON]"]) && (intercom in GLOB.all_radios[SHIP_RADIO_BUS]))
	check("unequipped headset is quiet", !headset.get_listening())
	check("fleet prefix and Russian layout", GLOB.department_radio_keys["f"] == SHIP_RADIO_FLEET && GLOB.department_radio_keys["а"] == SHIP_RADIO_FLEET)
	check("radio UI follows server, not station channels", handset.ui_data()["shipTerminal"] && handset.ui_data()["frequency"] == FREQ_COMMON)
	check("matching fleet carriers at 4500 km", remote in ship.ship_radio_receivers(FREQ_COMMON, TRUE))
	check("internal channel stays on own port", !(remote in ship.ship_radio_receivers(FREQ_COMMON, FALSE)))
	other.set_position(1, 0, SHIP_RADIO_RANGE + 1)
	check("out of range in Z", !(remote in ship.ship_radio_receivers(FREQ_COMMON, TRUE)))
	other.set_position(0, 0, SHIP_RADIO_RANGE)
	server.carrier = 1461
	check("different carrier cannot hear fleet", !(remote in ship.ship_radio_receivers(FREQ_COMMON, TRUE)))
	server.carrier = FREQ_COMMON
	other.signal_silence = TRUE
	check("silent recipient hears fleet", remote in ship.ship_radio_receivers(FREQ_COMMON, TRUE))
	other.signal_silence = FALSE
	for(var/obj/machinery/unit as anything in list(bus, server, relay))
		unit.set_machine_stat(NOPOWER)
		check("receiver needs powered [unit.name]", !(remote in ship.ship_radio_receivers(FREQ_COMMON, TRUE)))
		unit.set_machine_stat(NONE)
	remote.set_listening(FALSE)
	check("muted radio skips fleet", !(remote in ship.ship_radio_receivers(FREQ_COMMON, TRUE)))
	remote.set_listening(TRUE)
	remote.wires.cut(WIRE_RX)
	check("cut receiver cannot hear fleet", !(remote in ship.ship_radio_receivers(FREQ_COMMON, TRUE)))
	remote.wires.cut(WIRE_RX)
	remote.forceMove(locate(28, 17, helm.z))
	check("same Z outside the hull gets no crew or fleet", !(remote in ship.ship_radio_receivers(FREQ_COMMON, FALSE)) && !(remote in ship.ship_radio_receivers(FREQ_COMMON, TRUE)))
	remote.forceMove(remote_deck)
	var/list/toggle = list("shipId" = ship.unique_id, "id" = REF(local.relay), "path" = "rx", "enabled" = FALSE)
	check("receiver switch independent of transmit", console.configure_device("set_ship_relay", toggle) && !local.can_receive() && local.can_transmit(ship))
	toggle["enabled"] = TRUE
	check("local relay restores reception", ship.control_signal_device(local.relay, "set_ship_relay", toggle) && local.can_receive())
	toggle["path"] = "tx"
	toggle["enabled"] = FALSE
	check("local relay blocks transmit", ship.control_signal_device(local.relay, "set_ship_relay", toggle) && local.can_receive() && !local.can_transmit(ship))
	local.relay.transmit_enabled = TRUE
	local.relay.set_anchored(FALSE)
	check("loose relay preserves crew", !local.can_receive() && local.internal_ready())
	local.relay.set_anchored(TRUE)
	local.server.toggle_panel_open()
	check("open panel takes server offline", !local.internal_ready())
	local.server.toggle_panel_open()

	var/list/fleet = list(RADIO_EXTENSION = SHIP_RADIO_FLEET)
	handset.talk_into_impl(helm, "crew", null, list(), /datum/language/common, list())
	check("real crew call reaches bridge intercom once", length(ship_calls) == 2 && count_calls(intercom, "crew", "Ship") == 1 && count_calls(handset, "crew", "Ship") == 1)
	ship_calls.Cut()
	handset.talk_into_impl(helm, "external", null, list(), /datum/language/common, fleet)
	check("real fleet call reaches remote handset once", length(ship_calls) == 3 && count_calls(remote, "external", "Fleet 145.9") == 1)
	ship_calls.Cut()
	handset.wires.cut(WIRE_TX)
	handset.talk_into_impl(helm, "broken", null, list(), /datum/language/common, fleet)
	check("cut handset transmitter stops fleet", !length(ship_calls))
	handset.wires.cut(WIRE_TX)
	// Exercise normal prefix parsing and the human radio dispatch, without
	// starting a login, spawning an outfit or creating a player session.
	var/mob/living/carbon/human/operator = new(get_turf(helm))
	operator.ears = headset
	headset.forceMove(operator)
	var/list/crew_mods = list()
	var/crew_text = operator.get_message_mods(";headset", crew_mods)
	operator.radio(crew_text, crew_mods, list(), /datum/language/common)
	check("crew headset reaches handset without leaking", count_calls(handset, "headset", "Ship") == 1 && length(ship_calls) == 3)
	ship_calls.Cut()
	for(var/prefix in list(":f", ":а"))
		var/list/mods = list()
		var/text = operator.get_message_mods("[prefix] relay", mods)
		operator.radio(text, mods, list(), /datum/language/common)
		check("[prefix] via worn ship headset reaches fleet", length(ship_calls) == 4 && count_calls(remote, "relay", "Fleet 145.9") == 1)
		ship_calls.Cut()
	ship.signal_silence = TRUE
	handset.talk_into_impl(helm, "silent", null, list(), /datum/language/common, fleet)
	check("silence drops outbound radio only", !length(ship_calls) && local.can_receive() && local.internal_ready())
	remote.talk_into_impl(remote, "incoming", null, list(), /datum/language/common, fleet)
	check("incoming fleet traffic remains audible during silence", count_calls(headset, "incoming", "Fleet 145.9") == 1)
	ship_calls.Cut()
	intercom.talk_into_impl(helm, "intercom", null, list(), /datum/language/common, list())
	check("silent ship retains intercom and headset", length(ship_calls) == 3 && count_calls(headset, "intercom", "Ship") == 1)
	ship_calls.Cut()
	operator.ears = null
	headset.forceMove(get_turf(handset))
	check("removing headset disconnects operator", !operator.get_ship_transmitter() && !headset.get_listening())
	// Like the uninitialized helm, this fixture lives until world shutdown.
	// There is no species or gravity subsystem for a character Z transition.
	ship.signal_silence = FALSE
	local.server.set_machine_stat(BROKEN)
	handset.talk_into_impl(helm, "blocked", null, list(), /datum/language/common, list())
	check("broken server stops crew", !length(ship_calls))
	local.server.set_machine_stat(NONE)
	local.bus.set_machine_stat(NOPOWER)
	check("power failure disables local and fleet services", !local.internal_ready() && !local.can_receive() && !local.can_transmit(ship))
	local.bus.set_machine_stat(NONE)
	local.relay.forceMove(remote_deck)
	check("moved relay immediately leaves old ship", !ship.radio_network().can_receive() && !console.configure_device("set_ship_relay", toggle))
	local.relay.forceMove(locate(18, 6, helm.z))
	check("restored relay reconnects", ship.radio_network().can_receive())
	for(var/obj/item/radio/terminal as anything in terminals)
		UnregisterSignal(terminal, COMSIG_RADIO_RECEIVE_MESSAGE)
	for(var/obj/unit as anything in list(bus, server, relay, remote))
		qdel(unit)
	SSsupercruise.orbital_shuttles_by_port -= other.shuttle_port
	SSshuttle.mobile_docking_ports -= other.shuttle_port
#endif
