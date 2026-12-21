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
	check("signals post only, unregistered hull has local radio", console.ui_data()["shipRadio"]?["localReady"] && !console.ui_data()["shipRadio"]?["txReady"] && !("shipRadio" in helm.ui_data()) && !("fleetKeys" in helm.ui_data()))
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
		var/obj/item/encryptionkey/ship/blank = terminal.personal_key()
		if(blank && !(blank.flags_1 & INITIALIZED_1))
			// No greyscale subsystem runs in the isolated orbital world.
			blank.greyscale_config = null
			blank.Initialize(TRUE)
		// The runner has no spatial grid. Exercise real receipt on the tile.
		terminal.canhear_range = 0
		RegisterSignal(terminal, COMSIG_RADIO_RECEIVE_MESSAGE, PROC_REF(observe_ship_call))
	check("ship terminals isolated from station Common", !(handset in GLOB.all_radios["[FREQ_COMMON]"]) && (intercom in GLOB.all_radios[SHIP_RADIO_BUS]))
	check("unequipped headset is quiet", !headset.get_listening())
	check("fleet prefix and Russian layout", GLOB.department_radio_keys["f"] == SHIP_RADIO_FLEET && GLOB.department_radio_keys["а"] == SHIP_RADIO_FLEET)
	check("radio UI follows server, not station channels", handset.ui_data()["shipTerminal"] && handset.ui_data()["frequency"] == FREQ_COMMON)
	var/obj/machinery/computer/fleet_command/nt = new /obj/machinery/computer/fleet_command/nanotrasen/runtime(get_turf(helm))
	var/obj/machinery/computer/fleet_command/synd = new /obj/machinery/computer/fleet_command/syndicate/runtime(remote_deck)
	for(var/obj/machinery/computer/fleet_command/fixture as anything in list(nt, synd))
		if(!(fixture.flags_1 & INITIALIZED_1))
			fixture.Initialize(TRUE)
		fixture.LateInitialize()
	var/obj/item/card/id/fleet_command/nanotrasen/nt_id = new
	var/obj/item/card/id/fleet_command/syndicate/synd_id = new
	var/datum/orbital_object/station/original_home = SSsupercruise.home_station
	var/datum/orbital_object/station/home = new(0, 0, 0, "Test Port", ship.star_system)
	SSsupercruise.home_station = home
	var/datum/fleet_edition/nt_code = current_fleet_edition(nt.fleet_name)
	var/datum/fleet_edition/synd_code = current_fleet_edition(synd.fleet_name)
	var/list/nt_preset = nt.ui_data()["preset"]
	var/list/synd_preset = synd.ui_data()["preset"]
	var/nt_carrier = nt_preset["carrier"]
	var/synd_carrier = synd_preset["carrier"]
	var/nt_channel_name = "Fleet [format_frequency(nt_carrier)]"
	var/nt_header = "[format_frequency(nt_carrier)] MHz"
	check("port presets are distinct valid radio and transponder channels", nt_carrier != synd_carrier && nt_carrier != FREQ_COMMON && synd_carrier != FREQ_COMMON && sanitize_frequency(nt_carrier) == nt_carrier && sanitize_frequency(synd_carrier) == synd_carrier && nt_preset["transponder"] != synd_preset["transponder"] && ISINRANGE(nt_preset["transponder"], ORBITAL_CHANNEL_MIN, ORBITAL_CHANNEL_MAX) && ISINRANGE(synd_preset["transponder"], ORBITAL_CHANNEL_MIN, ORBITAL_CHANNEL_MAX))
	var/datum/bank_account/purchaser = new("NT Buyer", null, player_account = FALSE)
	purchaser.account_id = 123456
	var/obj/item/card/id/purchaser_id = new
	purchaser_id.registered_account = purchaser
	// The sale calls setup_crew after delivery. A neutral hull without preassigned roles
	// still has a buyer, and its fleet membership remains empty until port registration.
	ship.setup_crew(null, purchaser)
	check("neutral purchase grants buyer command but no fleet registration", ship.has_command_id(purchaser_id) && !other.has_command_id(purchaser_id) && !ship.shuttle_port.fleet_edition && !console.ui_data()["shipRadio"]?["preset"])
	var/list/registration = list("version" = nt_code.version, "id" = ship.unique_id, "revision" = 0, "serverId" = REF(local.server))
	var/list/fleet = list(RADIO_EXTENSION = SHIP_RADIO_FLEET)
	handset.talk_into_impl(helm, "neutral", null, list(), /datum/language/common, fleet)
	check("no open Fleet fallback on neutral ships", !length(ship_calls))
	check("enroll requires physical berth", !nt.manage_fleet("enroll", registration, nt_id))
	ship.set_docked_at(home)
	check("uncredentialed port UI hides dock list", !length(nt.ui_data()["ships"]))
	check("captain ID and enemy ID cannot enroll", !nt.manage_fleet("enroll", registration, card) && !nt.manage_fleet("enroll", registration, synd_id))
	check("command card valid only at its own port", synd.authorized(synd_id) && !synd.authorized(nt_id) && nt.manage_fleet("enroll", registration, nt_id))
	check("enrolled ship has live transmit hardware", console.ui_data()["shipRadio"]?["txReady"])
	check("NT registration publishes own preset without retuning", console.ui_data()["shipRadio"]?["preset"]?["carrier"] == nt_carrier && local.server.carrier == FREQ_COMMON)
	var/list/preset_tune = list("shipId" = ship.unique_id, "id" = REF(local.server), "previous" = FREQ_COMMON, "channel" = nt_carrier)
	check("port command ID has no implied ship tuning authority", !console.configure_device("tune_ship_radio", preset_tune, nt_id))
	check("purchaser tunes NT ship to preset", console.configure_device("tune_ship_radio", preset_tune, purchaser_id) && handset.ship_carrier() == nt_carrier)
	check("stale preset tune rejected", !console.configure_device("tune_ship_radio", preset_tune, purchaser_id))
	ship.set_docked_at(null)
	registration["id"] = other.unique_id
	registration["serverId"] = REF(server)
	other.set_docked_at(home)
	check("second ship enrolled", nt.manage_fleet("enroll", registration, nt_id))
	var/list/remote_tune = list("shipId" = other.unique_id, "id" = REF(server), "previous" = FREQ_COMMON, "channel" = nt_carrier)
	check("second captain tunes same NT preset at server", !other.control_ship_radio(server, "tune_ship_radio", remote_tune, purchaser_id) && other.control_ship_radio(server, "tune_ship_radio", remote_tune, card))
	other.set_docked_at(null)
	check("registration binds exact server", !ship.shuttle_port.active_edition(server) && ship.shuttle_port.active_edition(local.server) == nt_code)
	var/obj/item/encryptionkey/ship/first = handset.personal_key()
	var/obj/item/encryptionkey/ship/second = remote.personal_key()
	check("blank personal keys with unique serials", first?.serial && second?.serial && first.serial != second.serial && !first.edition && !second.edition && !intercom.personal_key())
	handset.talk_into_impl(helm, "blank", null, list(), /datum/language/common, fleet)
	check("enrolled hull still needs key", !length(ship_calls))
	var/list/write = list("shipId" = ship.unique_id, "id" = REF(local.server), "revision" = 1, "version" = nt_code.version, "label" = "Blank")
	for(var/obj/item/radio/unit as anything in list(handset, headset, remote))
		var/obj/item/encryptionkey/ship/key = unit.personal_key()
		key.forceMove(console)
		console.loaded_key = key
		check("no ghost key in [unit.name]", !unit.keyslot && !unit.personal_key())
		check("stale write cannot program next [unit.name] key", !console.configure_device("program_key", write, card))
		write["serial"] = key.serial
		check("port ID cannot program [unit.name] aboard", !console.configure_device("program_key", write, nt_id))
		check("purchaser programs [unit.name] aboard", console.configure_device("program_key", write, purchaser_id) && key.edition == nt_code)
		key.forceMove(unit)
		unit.keyslot = key
		check("programmer releases same [unit.name] key", !console.loaded_key && unit.personal_key() == key)
	check("matching fleet carriers at 4500 km", remote in ship.ship_radio_receivers(nt_carrier, TRUE))
	check("internal channel stays on own port", !(remote in ship.ship_radio_receivers(nt_carrier, FALSE)))
	other.set_position(1, 0, SHIP_RADIO_RANGE + 1)
	check("out of range in Z", !(remote in ship.ship_radio_receivers(nt_carrier, TRUE)))
	other.set_position(0, 0, SHIP_RADIO_RANGE)
	server.carrier = synd_carrier
	check("different carrier cannot hear fleet", !(remote in ship.ship_radio_receivers(nt_carrier, TRUE)))
	server.carrier = nt_carrier
	other.signal_silence = TRUE
	check("silent recipient hears fleet", remote in ship.ship_radio_receivers(nt_carrier, TRUE))
	other.signal_silence = FALSE
	for(var/obj/machinery/unit as anything in list(bus, server, relay))
		unit.set_machine_stat(NOPOWER)
		check("receiver needs powered [unit.name]", !(remote in ship.ship_radio_receivers(nt_carrier, TRUE)))
		unit.set_machine_stat(NONE)
	remote.set_listening(FALSE)
	check("muted radio skips fleet", !(remote in ship.ship_radio_receivers(nt_carrier, TRUE)))
	remote.set_listening(TRUE)
	remote.wires.cut(WIRE_RX)
	check("cut receiver cannot hear fleet", !(remote in ship.ship_radio_receivers(nt_carrier, TRUE)))
	remote.wires.cut(WIRE_RX)
	remote.forceMove(locate(28, 17, helm.z))
	check("same Z outside the hull gets no crew or fleet", !(remote in ship.ship_radio_receivers(nt_carrier, FALSE)) && !(remote in ship.ship_radio_receivers(nt_carrier, TRUE)))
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

	handset.talk_into_impl(helm, "crew", null, list(), /datum/language/common, list())
	check("real crew call reaches bridge intercom once", length(ship_calls) == 2 && count_calls(intercom, "crew", "Ship") == 1 && count_calls(handset, "crew", "Ship") == 1)
	ship_calls.Cut()
	handset.talk_into_impl(helm, "external", null, list(), /datum/language/common, fleet)
	check("fleet reaches remote once, never the intercom", length(ship_calls) == 2 && count_calls(remote, "external", nt_channel_name) == 1 && !count_calls(intercom, "external", nt_channel_name))
	ship_calls.Cut()
	second.edition = synd_code
	handset.talk_into_impl(helm, "secret", null, list(), /datum/language/common, fleet)
	check("same carrier and generation in another faction gets header only", length(ship_calls) == 1 && !count_calls(remote, "secret", nt_channel_name) && remote.last_fleet_header == "[nt_header] · v1")
	second.edition = nt_code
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
		check("[prefix] via worn ship headset reaches fleet", length(ship_calls) == 3 && count_calls(remote, "relay", nt_channel_name) == 1)
		ship_calls.Cut()
	ship.signal_silence = TRUE
	handset.talk_into_impl(helm, "silent", null, list(), /datum/language/common, fleet)
	check("silence drops outbound radio only", !length(ship_calls) && local.can_receive() && local.internal_ready())
	remote.talk_into_impl(remote, "incoming", null, list(), /datum/language/common, fleet)
	check("incoming fleet traffic remains audible during silence", count_calls(headset, "incoming", nt_channel_name) == 1)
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
	registration["revision"] = 1
	registration["confirm"] = TRUE
	check("foreign terminal cannot revoke or rotate", !synd.manage_fleet("revoke", registration, synd_id) && !nt.manage_fleet("rotate", registration, synd_id) && !nt.manage_fleet("rotate", registration, card))
	check("command can revoke a lost ship", nt.manage_fleet("revoke", registration, nt_id))
	remote.talk_into_impl(remote, "revoked", null, list(), /datum/language/common, fleet)
	check("revoked ship cannot transmit with captured key", !length(ship_calls))
	handset.talk_into_impl(helm, "captured", null, list(), /datum/language/common, fleet)
	check("captured key still hears before rotation", count_calls(remote, "captured", nt_channel_name) == 1)
	ship_calls.Cut()
	check("rotation needs confirmation", !nt.manage_fleet("rotate", list("version" = nt_code.version), nt_id))
	check("rotation applies exactly once", nt.manage_fleet("rotate", registration, nt_id) && !nt.manage_fleet("rotate", registration, nt_id))
	check("second faction unchanged", current_fleet_edition(synd.fleet_name) == synd_code)
	handset.talk_into_impl(helm, "stale", null, list(), /datum/language/common, fleet)
	check("stale server stops fleet transmission", !length(ship_calls) && !ship.shuttle_port.active_edition(local.server))
	handset.talk_into_impl(helm, "local", null, list(), /datum/language/common, list())
	check("rotation leaves crew online", count_calls(intercom, "local", "Ship") == 1)
	ship_calls.Cut()
	write["version"] = nt_code.version + 1
	local.relay.receive_enabled = FALSE
	check("no remote rekey without reception", !console.configure_device("sync_fleet", write, card))
	local.relay.receive_enabled = TRUE
	home.set_position(0, 0, SHIP_RADIO_RANGE + 1)
	check("no remote rekey beyond port range", !console.configure_device("sync_fleet", write, card))
	home.set_position(0, 0, SHIP_RADIO_RANGE)
	check("port update at range boundary needs a real ship ID", !console.configure_device("sync_fleet", write, nt_id) && console.ui_data()["fleetKeys"]?["update"] == write["version"])
	check("captain accepts new code", console.configure_device("sync_fleet", write, card) && first.edition == nt_code && ship.shuttle_port.active_edition(local.server) != nt_code)
	handset.talk_into_impl(helm, "old key", null, list(), /datum/language/common, fleet)
	check("server update alone leaves old key blocked", !length(ship_calls))
	first.forceMove(console)
	console.loaded_key = first
	write["serial"] = first.serial
	write["revision"] = 2
	write["label"] = first.label()
	local.bus.set_machine_stat(NOPOWER)
	check("cannot erase with unpowered bus", !console.configure_device("erase_key", write, card) && first.edition == nt_code)
	local.bus.set_machine_stat(NONE)
	check("erase old key in place", console.configure_device("erase_key", write, card) && !first.edition)
	write["label"] = first.label()
	check("reissue just one key", console.configure_device("program_key", write, card) && first.edition == current_fleet_edition(nt.fleet_name))
	first.forceMove(handset)
	handset.keyslot = first
	handset.talk_into_impl(helm, "rotated", null, list(), /datum/language/common, fleet)
	check("captured key now gets only new header", length(ship_calls) == 1 && !count_calls(remote, "rotated", nt_channel_name) && remote.last_fleet_header == "[nt_header] · v2" && second.edition == nt_code)
	ship_calls.Cut()
	var/list/synd_registration = list("version" = synd_code.version, "id" = other.unique_id, "revision" = 2, "serverId" = REF(server))
	other.set_docked_at(home)
	check("second faction claims released hull at port", synd.manage_fleet("enroll", synd_registration, synd_id) && other.shuttle_port.active_edition(server) == synd_code)
	check("second faction advertises Syndicate preset", server.ui_data()["shipRadio"]?["preset"]?["carrier"] == synd_carrier)
	other.set_docked_at(null)
	second.edition = synd_code
	remote.talk_into_impl(remote, "other fleet", null, list(), /datum/language/common, fleet)
	check("Syndicate transmit isolated from Nanotrasen", count_calls(remote, "other fleet", nt_channel_name) == 1 && length(ship_calls) == 1 && handset.last_fleet_header == "[nt_header] · v1")
	ship_calls.Cut()
	remote_tune["previous"] = nt_carrier
	remote_tune["channel"] = synd_carrier
	check("Syndicate captain selects its own carrier", other.control_ship_radio(server, "tune_ship_radio", remote_tune, card) && remote.ship_carrier() == synd_carrier)
	handset.last_fleet_header = null
	remote.talk_into_impl(remote, "syndicate preset", null, list(), /datum/language/common, fleet)
	check("separate carrier prevents even header on NT receiver", count_calls(remote, "syndicate preset", "Fleet [format_frequency(synd_carrier)]") == 1 && length(ship_calls) == 1 && !handset.last_fleet_header)
	ship_calls.Cut()
	purchaser_id.registered_account = null
	ship.purchaser_account_id = null
	qdel(purchaser_id)
	qdel(purchaser)
	SSsupercruise.home_station = original_home
	for(var/datum/used as anything in list(home, nt, synd, nt_id, synd_id, card))
		qdel(used)
	for(var/obj/item/radio/terminal as anything in terminals)
		UnregisterSignal(terminal, COMSIG_RADIO_RECEIVE_MESSAGE)
	for(var/obj/unit as anything in list(bus, server, relay, remote))
		qdel(unit)
	SSsupercruise.orbital_shuttles_by_port -= other.shuttle_port
	SSshuttle.mobile_docking_ports -= other.shuttle_port
#endif
