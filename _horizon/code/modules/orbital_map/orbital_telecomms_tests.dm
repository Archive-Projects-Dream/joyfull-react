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
	check("Delta has live physical Black Box and cartridge", local.archive_ready() && local.recorder.media.loc == local.recorder)
	if(!local.can_receive())
		return
	check("Delta bus and server flank the bridge", local.bus.x == 11 && local.bus.y == 12 && local.server.x == 11 && local.server.y == 6)
	check("Delta relay on starboard hull", local.relay.x == 18 && local.relay.y == 5 && local.relay.dir == NORTH && !local.relay.density)
	check("Delta Black Box beside server without blocking passage", local.recorder.x == 12 && local.recorder.y == 6 && !local.recorder.density)
	for(var/y in 6 to 12)
		var/turf/tile = locate(13, y, helm.z)
		var/clear = !tile.density
		for(var/obj/obstacle in tile)
			if(obstacle.density)
				clear = FALSE
		check("Delta central passage clear at 13,[y]", clear)
	// The radio fitting console is a separate post beside the telecomms hardware.
	var/obj/machinery/computer/ship_radio/radio = new(get_turf(helm))
	if(!(radio.flags_1 & INITIALIZED_1))
		radio.Initialize(TRUE)
		radio.LateInitialize()
	radio.linked_port = ship.shuttle_port
	check("radio fitting post serves radio and keys, not optical devices", radio.ui_data()["shipRadio"]?["serverId"] && radio.ui_data()["fleetKeys"] != null && !("signalHardware" in radio.ui_data()))
	check("signals post only, unregistered hull has local radio", console.ui_data()["shipRadio"]?["localReady"] && !console.ui_data()["shipRadio"]?["txReady"] && !("shipRadio" in helm.ui_data()) && !("fleetKeys" in helm.ui_data()))
	check("local bus cannot tune or control relay", !local.bus.ui_data()["shipRadio"]?["relayId"] && !local.bus.ui_data()["shipRadio"]?["serverId"])
	var/list/tune = list("shipId" = ship.unique_id, "id" = REF(local.server), "channel" = 1461, "previous" = FREQ_COMMON)
	var/obj/item/card/id/card = new
	check("ship carrier locked to command", !radio.configure_device("tune_ship_radio", tune, card))
	check("signals console cannot retune the carrier", !console.configure_device("tune_ship_radio", tune, card))
	card.access = list(ACCESS_CAPTAIN)
	for(var/bad in list(1440, 1491, 1460, 1461.5, "1461"))
		tune["channel"] = bad
		check("invalid fleet carrier [bad] rejected", !radio.configure_device("tune_ship_radio", tune, card))
	tune["channel"] = 1461
	check("captain retunes radio", radio.configure_device("tune_ship_radio", tune, card) && local.server.carrier == 1461)
	check("stale radio edit refused", !radio.configure_device("tune_ship_radio", tune, card))
	tune["previous"] = 1461
	tune["channel"] = FREQ_COMMON
	console.set_machine_stat(NOPOWER)
	check("console loss leaves ship service online", !console.configure_device("tune_ship_radio", tune, card) && ship.radio_network().internal_ready())
	check("only matching server accepts local tune", !ship.control_signal_device(local.bus, "tune_ship_radio", tune, card) && ship.control_signal_device(local.server, "tune_ship_radio", tune, card))
	console.set_machine_stat(NONE)

	SSshuttle.mobile_docking_ports += other.shuttle_port
	SSsupercruise.orbital_shuttles_by_port[other.shuttle_port] = other
	var/datum/ship_radio_network/remote_network = other.radio_network()
	var/obj/machinery/orbital_signal/telecomms/bus/bus = remote_network.bus
	var/obj/machinery/orbital_signal/telecomms/server/server = remote_network.server
	var/obj/machinery/orbital_signal/telecomms/relay/relay = remote_network.relay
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
	var/list/accept = list("shipId" = ship.unique_id, "id" = REF(local.server), "revision" = 1, "faction" = "Nanotrasen", "version" = nt_code.version)
	check("enroll only offers; owner command is still needed", nt.manage_fleet("enroll", registration, nt_id) && !ship.shuttle_port.fleet_edition && radio.ui_data()["fleetKeys"]?["offer"] == "Nanotrasen" && !console.ui_data()["fleetKeys"])
	check("enemy ID cannot accept the offer", !radio.configure_device("accept_fleet", accept, synd_id))
	check("purchaser accepts the fleet offer", radio.configure_device("accept_fleet", accept, purchaser_id) && ship.shuttle_port.active_edition(local.server) == nt_code)
	check("repeated accept rejected as stale revision", !radio.configure_device("accept_fleet", accept, purchaser_id))
	check("enrolled ship has live transmit hardware", console.ui_data()["shipRadio"]?["txReady"])
	check("NT registration publishes own preset without retuning", console.ui_data()["shipRadio"]?["preset"]?["carrier"] == nt_carrier && local.server.carrier == FREQ_COMMON)
	var/list/preset_tune = list("shipId" = ship.unique_id, "id" = REF(local.server), "previous" = FREQ_COMMON, "channel" = nt_carrier)
	check("port command ID has no implied ship tuning authority", !radio.configure_device("tune_ship_radio", preset_tune, nt_id))
	check("purchaser tunes NT ship to preset", radio.configure_device("tune_ship_radio", preset_tune, purchaser_id) && handset.ship_carrier() == nt_carrier)
	check("stale preset tune rejected", !radio.configure_device("tune_ship_radio", preset_tune, purchaser_id))
	ship.set_docked_at(null)
	registration["id"] = other.unique_id
	registration["serverId"] = REF(server)
	other.set_docked_at(home)
	var/obj/machinery/computer/orbital_signals/remote_console = new(remote_deck)
	if(!(remote_console.flags_1 & INITIALIZED_1))
		remote_console.Initialize(TRUE)
		remote_console.LateInitialize()
	remote_console.linked_port = other.shuttle_port
	var/obj/machinery/computer/ship_radio/remote_radio = new(remote_deck)
	if(!(remote_radio.flags_1 & INITIALIZED_1))
		remote_radio.Initialize(TRUE)
		remote_radio.LateInitialize()
	remote_radio.linked_port = other.shuttle_port
	// A competing faction may not force its proposal over a standing offer.
	var/list/synd_intrusion = list("version" = synd_code.version, "id" = other.unique_id, "revision" = 0, "serverId" = REF(server))
	check("competing offer cannot displace a standing one", nt.manage_fleet("enroll", registration, nt_id) && !synd.manage_fleet("enroll", synd_intrusion, synd_id) && remote_radio.ui_data()["fleetKeys"]?["offer"] == "Nanotrasen")
	// The owner declines: the hull stays neutral and the offer disappears.
	var/list/remote_decline = list("shipId" = other.unique_id, "id" = REF(server), "revision" = 1, "faction" = "Nanotrasen", "version" = nt_code.version)
	check("owner can decline a standing offer", remote_radio.configure_device("decline_fleet", remote_decline, card) && !other.shuttle_port.fleet_edition && !other.shuttle_port.fleet_offer && !remote_radio.ui_data()["fleetKeys"]?["offer"])
	// NT offers again, then withdraws its own proposal before acceptance.
	var/list/nt_offer_again = list("version" = nt_code.version, "id" = other.unique_id, "revision" = 2, "serverId" = REF(server))
	check("enroll again offers after decline", nt.manage_fleet("enroll", nt_offer_again, nt_id) && other.shuttle_port.fleet_offer && !other.shuttle_port.fleet_edition)
	check("withdraw clears the standing offer", nt.manage_fleet("withdraw", list("version" = nt_code.version, "id" = other.unique_id, "revision" = 3), nt_id) && !other.shuttle_port.fleet_offer)
	// The final NT offer is accepted by the crew: the ship becomes a fleet member.
	var/list/remote_accept = list("shipId" = other.unique_id, "id" = REF(server), "revision" = 5, "faction" = "Nanotrasen", "version" = nt_code.version)
	check("second ship enrolled after offer and acceptance", nt.manage_fleet("enroll", list("version" = nt_code.version, "id" = other.unique_id, "revision" = 4, "serverId" = REF(server)), nt_id) && remote_radio.configure_device("accept_fleet", remote_accept, card))
	var/list/remote_tune = list("shipId" = other.unique_id, "id" = REF(server), "previous" = FREQ_COMMON, "channel" = nt_carrier)
	check("second captain tunes same NT preset at server", !other.control_ship_radio(server, "tune_ship_radio", remote_tune, purchaser_id) && other.control_ship_radio(server, "tune_ship_radio", remote_tune, card))
	other.set_docked_at(null)
	check("registration binds exact server", !ship.shuttle_port.active_edition(server) && ship.shuttle_port.active_edition(local.server) == nt_code)
	var/obj/item/encryptionkey/ship/first = handset.personal_key()
	var/obj/item/encryptionkey/ship/second = remote.personal_key()
	check("blank personal keys with unique serials", first?.serial && second?.serial && first.serial != second.serial && !first.edition && !second.edition && !intercom.personal_key())
	handset.talk_into_impl(helm, "blank", null, list(), /datum/language/common, fleet)
	check("enrolled hull still needs key", !length(ship_calls))
	var/list/write = list("shipId" = ship.unique_id, "id" = REF(local.server), "revision" = 2, "version" = nt_code.version, "label" = "Blank")
	for(var/obj/item/radio/unit as anything in list(handset, headset, remote))
		var/obj/item/encryptionkey/ship/key = unit.personal_key()
		key.forceMove(radio)
		radio.loaded_key = key
		check("no ghost key in [unit.name]", !unit.keyslot && !unit.personal_key())
		check("stale write cannot program next [unit.name] key", !radio.configure_device("program_key", write, card))
		write["serial"] = key.serial
		check("port ID cannot program [unit.name] aboard", !radio.configure_device("program_key", write, nt_id))
		check("purchaser programs [unit.name] aboard", radio.configure_device("program_key", write, purchaser_id) && key.edition == nt_code)
		key.forceMove(unit)
		unit.keyslot = key
		check("programmer releases same [unit.name] key", !radio.loaded_key && unit.personal_key() == key)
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
	check("receiver switch independent of transmit", radio.configure_device("set_ship_relay", toggle) && !local.can_receive() && local.can_transmit(ship))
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
	var/obj/item/blackbox/local_archive = local.recorder.media
	var/obj/item/blackbox/remote_archive = remote_network.recorder.media
	check("one Fleet TX and one RX logged per physical hull", archive_count(local_archive, "external", "TX") == 1 && archive_count(remote_archive, "external", "RX") == 1)
	var/list/locked_page = remote_archive.page_data(null, null, "fleet", 0)
	check("unkeyed archive payload and credential withheld", !findtext(json_encode(locked_page), "external") && !findtext(json_encode(locked_page), nt_code.credential_id))
	check("same edition reads captured packet", findtext(json_encode(remote_archive.page_data(second, null, "fleet", 0)), "external"))
	ship_calls.Cut()
	remote.set_listening(FALSE)
	handset.talk_into_impl(helm, "passive capture", null, list(), /datum/language/common, fleet)
	check("relay records even with all personal receivers disabled", archive_count(remote_archive, "passive capture", "RX") == 1 && !count_calls(remote, "passive capture", nt_channel_name))
	remote.set_listening(TRUE)
	ship_calls.Cut()
	local.recorder.set_machine_stat(NOPOWER)
	handset.talk_into_impl(helm, "no recorder", null, list(), /datum/language/common, fleet)
	check("unpowered recorder blocks Fleet TX", !length(ship_calls) && !local.can_transmit(ship) && local.can_receive())
	remote.talk_into_impl(remote, "incoming without recorder", null, list(), /datum/language/common, fleet)
	check("recorder outage preserves incoming voice but no local recording", count_calls(handset, "incoming without recorder", nt_channel_name) == 1 && !archive_count(local_archive, "incoming without recorder", "RX"))
	ship_calls.Cut()
	handset.talk_into_impl(helm, "crew without recorder", null, list(), /datum/language/common, list())
	check("recorder outage preserves local crew", count_calls(intercom, "crew without recorder", "Ship") == 1)
	ship_calls.Cut()
	local.recorder.set_machine_stat(NONE)
	local_archive.forceMove(get_turf(local.recorder))
	handset.talk_into_impl(helm, "missing cassette", null, list(), /datum/language/common, fleet)
	check("removing cassette closes external transmit gate", !local.recorder.media && !length(ship_calls) && !local.can_transmit(ship))
	local_archive.forceMove(local.recorder)
	local.recorder.media = local_archive
	check("same cartridge restores gate and retains records", local.can_transmit(ship) && archive_count(local_archive, "external", "TX") == 1)
	ship_calls.Cut()
	second.edition = synd_code
	check("same version in another faction cannot read NT archive", !findtext(json_encode(remote_archive.page_data(second, null, "fleet", 0)), "external"))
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
	var/turf/relay_home = get_turf(local.relay)
	local.relay.forceMove(remote_deck)
	check("moved relay immediately leaves old ship", !ship.radio_network().can_receive() && !radio.configure_device("set_ship_relay", toggle))
	local.relay.forceMove(relay_home)
	check("restored relay reconnects", ship.radio_network().can_receive())
	registration["revision"] = 6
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
	check("no remote rekey without reception", !radio.configure_device("sync_fleet", write, card))
	local.relay.receive_enabled = TRUE
	home.set_position(0, 0, SHIP_RADIO_RANGE + 1)
	check("no remote rekey beyond port range", !radio.configure_device("sync_fleet", write, card))
	home.set_position(0, 0, SHIP_RADIO_RANGE)
	check("port update at range boundary needs a real ship ID", !radio.configure_device("sync_fleet", write, nt_id) && radio.ui_data()["fleetKeys"]?["update"] == write["version"])
	check("captain accepts new code", radio.configure_device("sync_fleet", write, card) && first.edition == nt_code && ship.shuttle_port.active_edition(local.server) != nt_code)
	handset.talk_into_impl(helm, "old key", null, list(), /datum/language/common, fleet)
	check("server update alone leaves old key blocked", !length(ship_calls))
	first.forceMove(radio)
	radio.loaded_key = first
	write["serial"] = first.serial
	write["revision"] = 3
	write["label"] = first.label()
	local.bus.set_machine_stat(NOPOWER)
	check("cannot erase with unpowered bus", !radio.configure_device("erase_key", write, card) && first.edition == nt_code)
	local.bus.set_machine_stat(NONE)
	check("erase old key in place", radio.configure_device("erase_key", write, card) && !first.edition)
	write["label"] = first.label()
	check("reissue just one key", radio.configure_device("program_key", write, card) && first.edition == current_fleet_edition(nt.fleet_name))
	first.forceMove(handset)
	handset.keyslot = first
	handset.talk_into_impl(helm, "rotated", null, list(), /datum/language/common, fleet)
	check("captured key now gets only new header", length(ship_calls) == 1 && !count_calls(remote, "rotated", nt_channel_name) && remote.last_fleet_header == "[nt_header] · v2" && second.edition == nt_code)
	var/old_read = json_encode(remote_archive.page_data(second, null, "fleet", 0))
	var/new_read = json_encode(remote_archive.page_data(first, null, "fleet", 0))
	check("old captured key decrypts only archived original edition", findtext(old_read, "external") && !findtext(old_read, "rotated"))
	check("new key decrypts only records of new edition", findtext(new_read, "rotated") && !findtext(new_read, "external"))
	check("decrypted archive never serializes credentials", !findtext(new_read, first.edition.credential_id) && !findtext(old_read, nt_code.credential_id))
	var/datum/fleet_edition/current = first.edition
	GLOB.ship_fleet_editions -= nt.fleet_name
	var/datum/fleet_edition/reloaded = current_fleet_edition(nt.fleet_name)
	check("fleet edition persists and restored identity still authorizes same key", reloaded != current && fleet_edition_matches(reloaded, current) && ship.shuttle_port.active_edition(local.server))
	ship_calls.Cut()
	var/list/synd_registration = list("version" = synd_code.version, "id" = other.unique_id, "revision" = 7, "serverId" = REF(server))
	other.set_docked_at(home)
	var/list/synd_accept = list("shipId" = other.unique_id, "id" = REF(server), "revision" = 8, "faction" = "Syndicate", "version" = synd_code.version)
	check("second faction claims released hull at port", synd.manage_fleet("enroll", synd_registration, synd_id) && remote_radio.configure_device("accept_fleet", synd_accept, card) && other.shuttle_port.active_edition(server) == synd_code)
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
	qdel(remote)
	SSsupercruise.orbital_shuttles_by_port -= other.shuttle_port
	SSshuttle.mobile_docking_ports -= other.shuttle_port
	test_archive_storage()

/datum/orbital_flight_baseline/proc/archive_count(obj/item/blackbox/disk, message, direction)
	var/count = 0
	for(var/list/record as anything in disk.records)
		if(record["text"] == message && record["direction"] == direction)
			count++
	return count

/datum/orbital_flight_baseline/proc/test_archive_storage()
	var/obj/item/blackbox/cartridge = new
	var/success = TRUE
	for(var/i in 1 to 4100)
		if(!cartridge.append_record(list("kind" = "event", "text" = "Test [i]")))
			success = FALSE
			break
	check("cassette ring stores exactly 4096 newest events", success && length(cartridge.records) == 4096 && cartridge.records[1]["sequence"] == 5 && cartridge.next_sequence == 4101)
	var/id = cartridge.archive_id
	// A second live item must never mount a copied media identity.
	var/obj/item/blackbox/duplicate = new
	if(duplicate.archive_id)
		GLOB.loaded_ship_archives -= duplicate.archive_id
	duplicate.archive_id = id
	duplicate.storage_loaded = FALSE
	check("duplicate live cartridge identity rejected", !duplicate.prepare_storage())
	qdel(duplicate)
	qdel(cartridge)
	var/obj/item/blackbox/restored = new
	if(restored.archive_id)
		GLOB.loaded_ship_archives -= restored.archive_id
	restored.archive_id = id
	restored.storage_loaded = FALSE
	check("persistent cassette reloads newest entries and sequence", restored.prepare_storage() && length(restored.records) == 4096 && restored.records[1]["sequence"] == 5 && restored.next_sequence == 4101)
	check("archive pages return bounded newest records", length(restored.page_data(null, null, "all", 0)["rows"]) == 40)
	check("restored disk resumes appending without sequence collision", restored.append_record(list("kind" = "event", "text" = "After restart")) && restored.next_sequence == 4102 && restored.records[1]["sequence"] == 6)
	qdel(restored)
#endif
