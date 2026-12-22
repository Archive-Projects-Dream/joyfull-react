#ifdef ORBITAL_FLIGHT_BASELINE
/datum/orbital_flight_baseline/proc/map_contact(list/snapshot, datum/orbital_object/contact)
	for(var/list/entry as anything in snapshot["map_objects"])
		if(entry["id"] == contact.unique_id)
			return entry

/datum/orbital_flight_baseline/proc/test_orbital_signals(datum/orbital_object/shuttle/ship, obj/machinery/computer/shuttle_flight/helm, list/sensors, obj/docking_port/mobile/remote_port, turf/remote_deck)
	var/obj/machinery/orbital_signal/transponder/local_beacon = locate() in sensors
	var/obj/machinery/orbital_signal/tightbeam/dish = locate() in sensors
	var/obj/machinery/exoscanner/shuttle_part/radar_panel/local_radar = locate() in sensors
	check("Delta has three mapped orbital devices", local_beacon && dish && local_radar && remote_port && remote_deck)
	if(!local_beacon || !dish || !local_radar || !remote_port || !remote_deck)
		return
	var/datum/overmap_star_system/system = ship.star_system
	var/datum/orbital_object/shuttle/flight_probe/other = new(0, 0, ORBITAL_TRANSPONDER_RANGE, system)
	other.shuttle_port = remote_port
	var/obj/machinery/orbital_signal/transponder/remote_beacon = new(remote_deck)
	var/obj/machinery/exoscanner/shuttle_part/radar_panel/remote_radar = new(remote_deck)
	var/obj/machinery/orbital_signal/telecomms/bus/remote_bus = new(remote_deck)
	var/obj/machinery/orbital_signal/telecomms/server/remote_server = new(remote_deck)
	var/obj/machinery/orbital_signal/telecomms/relay/remote_relay = new(remote_deck)
	var/obj/machinery/orbital_signal/telecomms/recorder/mapped/remote_recorder = new(remote_deck)
	var/list/remote_hardware = list(remote_beacon, remote_radar, remote_bus, remote_server, remote_relay, remote_recorder)
	for(var/obj/machinery/device as anything in remote_hardware)
		if(!(device.flags_1 & INITIALIZED_1))
			device.Initialize(TRUE)
		device.LateInitialize()
	helm.controlled_shuttle = ship
	var/list/snapshot = helm.ui_data()
	var/list/contact = map_contact(snapshot, other)
	check("Delta exposes powered radar, receiver, beacon and dish", snapshot["radarOnline"] && snapshot["receiverOnline"] && snapshot["beaconOnline"] && snapshot["tightbeamOnline"])
	check("transponder boundary reveals self-reported navigation only", contact && contact["render_mode"] == "transponder" && contact["position_z"] == ORBITAL_TRANSPONDER_RANGE && !("attitude" in contact) && !("applied_power" in contact) && !("predicted_path" in contact))
	check("beacon is not a physical radar lock", !ship.resolve_contact(other.unique_id) && !ship.set_pending_object(other.unique_id))
	var/obj/machinery/computer/orbital_signals/console = locate() in get_step(helm, NORTH)
	check("Delta signals console beside helm", console && console.dir == WEST)
	if(console)
		var/obj/docking_port/mobile/port = ship.shuttle_port
		SSshuttle.mobile_docking_ports += port
		SSsupercruise.orbital_shuttles_by_port[port] = ship
		var/list/station_data = console.ui_data()
		test_ship_telecomms(ship, other, console, helm, remote_deck)
		check("signals station shares ship and three devices", station_data["signalConsole"] && station_data["linkedToShuttle"] && length(station_data["signalHardware"]) == 3 && map_contact(station_data, other))
		for(var/field in list("shuttleHeading", "shuttleHeadingPitch", "shuttleMaxSpeed", "shuttleVelX", "shuttleVelY", "shuttleVelZ", "currentSystemName"))
			check("both compasses receive [field]", (field in station_data) && station_data[field] == snapshot[field])
		var/list/tune = list("id" = REF(local_beacon), "channel" = ORBITAL_CHANNEL_DEFAULT + 1, "previous" = ORBITAL_CHANNEL_DEFAULT)
		var/obj/item/card/id/card = new
		check("crew ID cannot retune", !console.configure_device("tune_transponder", tune, card))
		var/datum/bank_account/buyer = new("Test Buyer", null, player_account = FALSE)
		buyer.account_id = 123456
		card.registered_account = buyer
		ship.purchaser_account_id = buyer.account_id
		check("buyer ID unlocks own ship only", console.can_tune(ship, card) && !console.can_tune(other, card))
		card.registered_account = null
		ship.purchaser_account_id = null
		qdel(buyer)
		card.access = list(ACCESS_CAPTAIN)
		check("captain retunes physical receiver", console.configure_device("tune_transponder", tune, card) && local_beacon.orbital_channel == ORBITAL_CHANNEL_DEFAULT + 1 && !map_contact(helm.ui_data(), other))
		check("stale tuning rejected", !console.configure_device("tune_transponder", tune, card))
		var/obj/machinery/orbital_signal/transponder/spare = new(get_turf(helm))
		if(!(spare.flags_1 & INITIALIZED_1))
			spare.Initialize(TRUE)
		spare.LateInitialize()
		check("second receiver on default channel restores contact", helm.ui_data()["beaconCount"] == 2 && map_contact(helm.ui_data(), other))
		spare.orbital_channel = local_beacon.orbital_channel
		check("redundant channels coalesce", helm.ui_data()["beaconCount"] == 1 && !map_contact(helm.ui_data(), other))
		spare.forceMove(remote_deck)
		var/list/stale = list("id" = REF(spare), "enabled" = FALSE)
		check("transferred beacon keeps frequency and drops old console", !console.configure_device("set_signal_device", stale) && map_contact(helm.ui_data(), other)?["beacon_frequency"] == local_beacon.orbital_channel / 10)
		qdel(spare)
		other.set_position(0, 0, 2000)
		check("frequency mismatch still allows passive bearings", length(console.ui_data()["radarBearings"]) == 1)
		other.set_position(0, 0, 1000)
		check("radar independent of tuning", map_contact(console.ui_data(), other)["render_mode"] == "shuttle")
		other.set_position(0, 0, ORBITAL_TRANSPONDER_RANGE)
		remote_beacon.orbital_channel = local_beacon.orbital_channel
		check("matching custom frequency identifies ship", map_contact(helm.ui_data(), other)?["beacon_frequency"] == (ORBITAL_CHANNEL_DEFAULT + 1) / 10)
		tune["previous"] = local_beacon.orbital_channel
		for(var/invalid in list("1300", ORBITAL_CHANNEL_MAX + 1, ORBITAL_CHANNEL_MIN - 1, ORBITAL_CHANNEL_DEFAULT + 0.5))
			tune["channel"] = invalid
			check("invalid channel [invalid] rejected", !console.configure_device("tune_transponder", tune, card))
		tune["channel"] = ORBITAL_CHANNEL_DEFAULT
		check("lost ID revokes tuning", !console.configure_device("tune_transponder", tune, null))
		check("emag unlocks only the local station", console.emag_act() && !console.emag_act() && console.configure_device("tune_transponder", tune, null) && !(helm.obj_flags & EMAGGED))
		remote_beacon.orbital_channel = ORBITAL_CHANNEL_DEFAULT
		var/list/switch_device = list("id" = REF(remote_beacon), "enabled" = FALSE)
		check("foreign hardware rejected", !console.configure_device("set_signal_device", switch_device) && remote_beacon.broadcast_enabled)
		switch_device["id"] = REF(local_radar)
		check("no helm commands on signals station", !console.configure_device("undock", switch_device))
		other.set_position(0, 0, 2000)
		check("radar standby removes emission and range", ship.radar_bearing(other.position) && console.configure_device("set_signal_device", switch_device) && ship.sensor_range() == ORBITAL_SENSOR_RANGE && !ship.radar_bearing(other.position))
		switch_device["enabled"] = TRUE
		check("radar returns", console.configure_device("set_signal_device", switch_device) && helm.ui_data()["radarOnline"])
		switch_device["id"] = REF(dish)
		switch_device["enabled"] = FALSE
		check("antenna standby removes aim at helm", console.configure_device("set_signal_device", switch_device) && !helm.ui_data()["tightbeamOnline"])
		dish.gimbal_enabled = TRUE
		switch_device["id"] = REF(local_beacon)
		local_beacon.set_machine_stat(NOPOWER)
		check("offline hardware rejects control", !console.configure_device("set_signal_device", switch_device))
		local_beacon.set_machine_stat(NONE)
		check("console can silence transmitter without losing reception", console.configure_device("set_signal_device", switch_device) && !helm.ui_data()["beaconOnline"] && map_contact(helm.ui_data(), other))
		local_beacon.broadcast_enabled = TRUE
		console.set_machine_stat(NOPOWER)
		check("dead console cannot change powered hardware", !console.configure_device("set_signal_device", switch_device) && local_beacon.broadcast_enabled)
		console.set_machine_stat(NONE)
		test_signal_station(ship, other, console, helm, local_radar, local_beacon, dish, remote_deck)
		SSsupercruise.orbital_shuttles_by_port -= port
		SSshuttle.mobile_docking_ports -= port
		qdel(card)
	other.set_position(2700, 0, 3600)
	check("transponder includes the diagonal boundary", map_contact(helm.ui_data(), other))
	// At 4500 km a one-km transverse offset is below BYOND's float precision.
	other.set_position(2700, 0, 3601)
	check("transponder uses spherical range", !map_contact(helm.ui_data(), other))
	other.set_position(0, 0, 2000)
	remote_beacon.broadcast_enabled = FALSE
	snapshot = helm.ui_data()
	var/list/bearings = snapshot["radarBearings"]
	var/list/bearing = length(bearings) ? bearings[1] : null
	check("radio silence with active radar exposes bearing only", !map_contact(snapshot, other) && length(bearings) == 1 && length(bearing) == 3 && bearing[3] == 1)
	remote_radar.set_machine_stat(NOPOWER)
	check("unpowered radar stops emitting", !length(helm.ui_data()["radarBearings"]))
	remote_radar.set_machine_stat(NONE)
	local_beacon.broadcast_enabled = FALSE
	snapshot = helm.ui_data()
	check("silent transponder still receives", !snapshot["beaconOnline"] && snapshot["receiverOnline"] && length(snapshot["radarBearings"]) == 1)
	local_beacon.broadcast_enabled = TRUE
	remote_beacon.broadcast_enabled = TRUE
	local_beacon.set_machine_stat(NOPOWER)
	dish.set_anchored(FALSE)
	snapshot = helm.ui_data()
	check("power and anchoring remove signal layers", !snapshot["receiverOnline"] && !snapshot["beaconOnline"] && !snapshot["tightbeamOnline"] && !map_contact(snapshot, other) && !length(snapshot["radarBearings"]))
	local_beacon.set_machine_stat(NONE)
	dish.set_anchored(TRUE)
	other.set_position(0, 0, 1000)
	contact = map_contact(helm.ui_data(), other)
	check("physical radar contact takes precedence over beacon", contact && contact["render_mode"] == "shuttle" && ("attitude" in contact))
	other.set_position(0, 0, 2000)
	remote_beacon.forceMove(locate(28, 17, remote_deck.z))
	check("transponder off hull stops reporting", !map_contact(helm.ui_data(), other))
	for(var/obj/machinery/device as anything in remote_hardware)
		qdel(device)
	other.shuttle_port = null
	qdel(other)
	helm.controlled_shuttle = null

/datum/orbital_flight_baseline/proc/test_signal_station(datum/orbital_object/shuttle/ship, datum/orbital_object/shuttle/other, obj/machinery/computer/orbital_signals/console, obj/machinery/computer/shuttle_flight/helm, obj/machinery/exoscanner/shuttle_part/radar_panel/radar, obj/machinery/orbital_signal/transponder/beacon, obj/machinery/orbital_signal/tightbeam/dish, turf/remote_deck)
	var/obj/machinery/orbital_signal/tightbeam/remote = new(remote_deck)
	if(!(remote.flags_1 & INITIALIZED_1))
		remote.Initialize(TRUE)
	remote.LateInitialize()
	var/list/steer = list("id" = REF(radar), "sector" = TRUE, "azimuth" = 90, "elevation" = 0, "revision" = 0)
	check("local panel exposes just its own device", length(radar.ui_data()["signalHardware"]) == 1 && !("beamLog" in radar.ui_data()))
	check("local transponder cannot aim radar", !ship.control_signal_device(beacon, "point_instrument", steer))
	check("radar sector selected locally", ship.control_signal_device(radar, "point_instrument", steer))
	check("stale second operator cannot overwrite aim", !console.configure_device("point_instrument", steer))
	other.set_position(0, 1500, 0)
	check("sector reaches radar boundary along Y", ship.can_track(other) && ship.radar_bearing(other.position))
	other.set_position(0, 1000, 570)
	check("sector includes 29.7 degrees", ship.resolve_contact(other.unique_id) == other)
	other.set_position(0, 1000, 580)
	check("outside 30 degrees loses track and emission", !ship.can_track(other) && !ship.radar_bearing(other.position) && !ship.set_pending_object(other.unique_id))
	var/obj/machinery/exoscanner/shuttle_part/radar_panel/second = new(get_turf(helm))
	if(!(second.flags_1 & INITIALIZED_1))
		second.Initialize(TRUE)
	second.LateInitialize()
	check("second omni panel covers the blind side", ship.can_track(other) && helm.ui_data()["radarOmni"])
	second.sector_enabled = TRUE
	second.aim.point(90, 30, 0)
	check("two sectors combine coverage", ship.can_track(other) && length(helm.ui_data()["radarSectors"]) == 2)
	qdel(second)
	check("removing second panel restores blind side", !ship.can_track(other))
	other.set_position(0, -750, 0)
	check("blind side retains built-in range", ship.can_track(other) && !ship.radar_bearing(other.position))
	steer["revision"] = radar.aim.revision
	steer["elevation"] = 91
	check("invalid elevation rejected", !console.configure_device("point_instrument", steer))
	steer["elevation"] = 90
	other.set_position(0, 0, 1400)
	check("vertical radar arc", console.configure_device("point_instrument", steer) && ship.can_track(other))
	var/list/view = helm.ui_data()
	check("pilot sees sector without controls", length(view["radarSectors"]) == 1 && !view["radarOmni"] && !("signalHardware" in view) && !("beamLog" in view))
	steer["sector"] = FALSE
	steer["revision"] = radar.aim.revision
	check("omni restored", console.configure_device("point_instrument", steer) && helm.ui_data()["radarOmni"])

	var/list/silence = list("enabled" = TRUE, "shipId" = ship.unique_id)
	var/list/pulse = list("id" = REF(dish), "revision" = 0, "message" = "Test pulse")
	var/datum/ship_radio_network/network = ship.radio_network()
	network.recorder.set_machine_stat(NOPOWER)
	check("recorder outage blocks beacon and optical TX while keeping reception", !helm.ui_data()["beaconOnline"] && helm.ui_data()["receiverOnline"] && helm.ui_data()["tightbeamOnline"] && !console.configure_device("send_tightbeam", pulse))
	network.recorder.set_machine_stat(NONE)
	check("recorder restoration restores beacon", helm.ui_data()["beaconOnline"])
	check("silent running inhibits emissions", console.configure_device("set_signal_silence", silence) && !helm.ui_data()["beaconOnline"] && !ship.radar_bearing(other.position) && !console.configure_device("send_tightbeam", pulse))
	check("silent running keeps reception", helm.ui_data()["receiverOnline"] && map_contact(helm.ui_data(), other)?["render_mode"] == "transponder")
	silence["enabled"] = FALSE
	check("local release restores configured modes", ship.control_signal_device(dish, "set_signal_silence", silence) && helm.ui_data()["beaconOnline"] && ship.can_track(other))
	other.set_position(0, 0, ORBITAL_TIGHTBEAM_RANGE)
	other.signal_silence = TRUE
	check("distant silent ship has no map lock", !map_contact(helm.ui_data(), other))
	check("beam off axis gives no receipt", console.configure_device("send_tightbeam", pulse) && !length(other.tightbeam_log))
	check("shared transmission cooldown", !console.configure_device("send_tightbeam", pulse))
	COOLDOWN_RESET(ship, tightbeam_delay)
	steer["id"] = REF(dish)
	steer["revision"] = 0
	check("manual aim with no target", console.configure_device("point_instrument", steer))
	check("stale transmit direction rejected", !console.configure_device("send_tightbeam", pulse))
	pulse["revision"] = dish.aim.revision
	pulse["message"] = "  "
	check("empty pulse rejected", !console.configure_device("send_tightbeam", pulse))
	pulse["message"] = "Проверка связи"
	check("tightbeam reaches 6000 km in silence", ship.control_signal_device(dish, "send_tightbeam", pulse) && length(other.tightbeam_log) == 1)
	var/list/received = other.tightbeam_log?[1]
	check("received text and reverse bearing only", received && received["text"] == pulse["message"] && received["elevation"] == -90 && !received["outgoing"] && length(received) == 4)
	check("antenna reads log but helm cannot", length(dish.ui_data()["beamLog"]) == 2 && !("beamLog" in helm.ui_data()))
	other.signal_silence = FALSE
	var/list/reply = list("id" = REF(remote), "revision" = 0, "message" = "Copy")
	if(received)
		remote.aim.point(received["azimuth"], received["elevation"], 0)
		reply["revision"] = remote.aim.revision
	check("return bearing enables untracked reply", other.control_signal_device(remote, "send_tightbeam", reply) && length(ship.tightbeam_log) == 3 && ship.tightbeam_log[3]["text"] == "Copy")
	check("no target identity leaked on reply", !ship.can_track(other) && !other.can_track(ship))
	other.set_position(0, 0, ORBITAL_TIGHTBEAM_RANGE + 1)
	COOLDOWN_RESET(ship, tightbeam_delay)
	check("no receipt above maximum range", console.configure_device("send_tightbeam", pulse) && length(other.tightbeam_log) == 2)
	other.set_position(176, 0, 5000)
	COOLDOWN_RESET(ship, tightbeam_delay)
	check("beam excludes 2.02 degrees", console.configure_device("send_tightbeam", pulse) && length(other.tightbeam_log) == 2)
	other.set_position(174, 0, 5000)
	COOLDOWN_RESET(ship, tightbeam_delay)
	check("beam includes 1.99 degrees", console.configure_device("send_tightbeam", pulse) && length(other.tightbeam_log) == 3)
	other.set_position(0, 0, 5000)
	remote.set_machine_stat(NOPOWER)
	COOLDOWN_RESET(ship, tightbeam_delay)
	check("dead antenna does not receive", console.configure_device("send_tightbeam", pulse) && length(other.tightbeam_log) == 3)
	check("log remains bounded", length(ship.tightbeam_log) == 6)
	remote.set_machine_stat(NONE)
	test_contact_memory(ship, other, console, helm, dish)
	dish.set_anchored(FALSE)
	COOLDOWN_RESET(ship, tightbeam_delay)
	check("loose antenna loses local and remote control", !dish.ui_data()["linkedToShuttle"] && !console.configure_device("send_tightbeam", pulse))
	dish.set_anchored(TRUE)
	other.signal_silence = FALSE
	qdel(remote)

/datum/orbital_flight_baseline/proc/test_contact_memory(datum/orbital_object/shuttle/ship, datum/orbital_object/shuttle/other, obj/machinery/computer/orbital_signals/console, obj/machinery/computer/shuttle_flight/helm, obj/machinery/orbital_signal/tightbeam/dish)
	var/start = SSsupercruise.simulation_time
	ship.reset_sensor_picture()
	other.set_position(1200, 0, 0)
	other.velocity.Set(2, -4, 6)
	helm.ui_data()
	var/list/tracked = list("id" = REF(dish), "revision" = dish.aim.revision, "trackId" = other.unique_id, "message" = "Moving contact")
	other.set_position(0, -900, 300)
	COOLDOWN_RESET(ship, tightbeam_delay)
	var/before = length(other.tightbeam_log)
	check("local dish cannot request tracking by ID", !ship.control_signal_device(dish, "send_tightbeam", tracked))
	check("tightbeam resamples a moving ship in 3D", console.configure_device("send_tightbeam", tracked))
	check("moving ship receives tracked message once", length(other.tightbeam_log) == before + 1 && other.tightbeam_log[before + 1]["text"] == tracked["message"])
	check("moving target azimuth faces negative Y", abs(dish.aim.azimuth - 270) < 0.01)
	check("moving target elevation faces positive Z", abs(dish.aim.elevation - 18.4) < 0.05)
	COOLDOWN_RESET(ship, tightbeam_delay)
	check("tracked send rejects old mount revision", !console.configure_device("send_tightbeam", tracked))
	tracked["revision"] = dish.aim.revision
	other.set_position(2000, 0, 0)
	var/list/view = console.ui_data()
	check("beacon replaces radar without stale duplicate", !length(view["lostContacts"]) && map_contact(view, other)?["render_mode"] == "transponder")
	check("visible beacon can guide an optical pulse", console.configure_device("send_tightbeam", tracked) && dish.aim.azimuth == 0)
	COOLDOWN_RESET(ship, tightbeam_delay)
	tracked["revision"] = dish.aim.revision
	other.signal_silence = TRUE
	other.set_position(0, 2500, 400)
	other.velocity.Set(55, 10, -32)
	check("lost ship cannot redirect a pending pulse", !console.configure_device("send_tightbeam", tracked) && dish.aim.azimuth == 0 && dish.aim.revision == tracked["revision"])
	SSsupercruise.simulation_time = start + 1
	view = helm.ui_data()
	var/list/mark = ship.recent_losses?[other.unique_id]
	check("only frozen observation survives a hidden burn", mark && mark["source"] == "Beacon" && mark["point"][1] == 2000 && mark["motion"][3] == 6 && !map_contact(view, other) && !ship.resolve_contact(other.unique_id))
	check("helm and signals share one loss report", length(console.ui_data()["sensorJournal"]) == 1 && length(view["lostContacts"]) == 1)
	check("unlinked map gets no observer history", !ship.star_system.get_map_data()["sensorJournal"])
	SSsupercruise.simulation_time = start + 9.9
	check("recent loss remains below ten seconds", length(helm.ui_data()["lostContacts"]) == 1)
	SSsupercruise.simulation_time = start + 10
	check("ordinary loss expires at ten seconds", !length(console.ui_data()["lostContacts"]))
	SSsupercruise.simulation_time = start + 30
	check("loss stays in journal after thirty seconds", length(helm.ui_data()["sensorJournal"]) == 1 && !length(ship.recent_losses))
	other.set_position(0, 1000, 0)
	helm.ui_data()
	other.set_position(0, 2000, 0)
	console.ui_data()
	check("new sample after reacquisition", ship.recent_losses?[other.unique_id]?["source"] == "Radar")
	other.set_position(0, 600, 0)
	check("reacquisition clears the mark immediately", !length(helm.ui_data()["lostContacts"]))
	// Force a burst beyond journal capacity, as when a busy radar goes dark.
	var/list/crowd = list()
	for(var/i in 1 to 140)
		var/datum/orbital_object/shuttle/flight_probe/probe = new(1000, i, 0, ship.star_system)
		crowd += probe
	helm.ui_data()
	ship.signal_silence = TRUE
	view = console.ui_data()
	check("radar blackout stores static marks for all 140 simultaneous losses", length(view["lostContacts"]) == 140 && length(ship.sensor_journal) == 128)
	for(var/datum/orbital_object/shuttle/probe as anything in crowd)
		qdel(probe)
	check("hidden deletion does not reveal fleet state", length(helm.ui_data()["lostContacts"]) == 140)
	SSsupercruise.simulation_time = start + 40
	view = helm.ui_data()
	check("expired fleet costs no active marks", !length(view["lostContacts"]) && length(view["sensorJournal"]) == 128)
	ship.signal_silence = FALSE
	other.velocity.Set(0, 0, 0)
	other.signal_silence = FALSE
	SSsupercruise.simulation_time = start
	ship.reset_sensor_picture()

/datum/orbital_flight_baseline/proc/test_radar_hardware(datum/orbital_object/shuttle/ship, obj/machinery/computer/shuttle_flight/helm)
	var/datum/overmap_star_system/system = ship.star_system
	var/datum/orbital_object/shuttle/flight_probe/other = new(0, 0, 1500, system)
	var/area/hull = get_area(helm)
	helm.controlled_shuttle = ship
	check("no ship outside built-in range", !map_contact(helm.ui_data(), other))
	var/obj/machinery/exoscanner/shuttle_part/radar_panel/panel = new(get_turf(helm))
	if(!(panel.flags_1 & INITIALIZED_1))
		panel.Initialize(TRUE)
	panel.LateInitialize()
	var/list/extended = helm.ui_data()
	check("powered radar reaches 1500 km in Z", extended["radarOnline"] && extended["sensorRange"] == 1500 && map_contact(extended, other))
	check("ship without radar cannot see back", !other.resolve_contact(ship.unique_id))
	other.set_position(1, 0, 1500)
	check("extended range is spherical", !ship.can_track(other))
	other.set_position(0, 0, 1000)
	check("extended contact can be selected", ship.set_pending_object(other.unique_id))
	panel.set_machine_stat(NOPOWER)
	var/list/lost = helm.ui_data()
	check("power loss hides pending marker before physics update", lost["sensorRange"] == 750 && !lost["radarOnline"] && !map_contact(lost, other) && !lost["hasPendingTarget"] && !lost["ourObject"]["hasPendingTarget"] && !lost["targetObjectId"] && isnull(lost["targetZ"]))
	ship.process(ORBITAL_PHYSICS_STEP)
	check("power loss clears track", !ship.has_pending_target && !ship.target_object_id)
	panel.set_machine_stat(BROKEN)
	check("broken radar cannot boost range", ship.sensor_range() == 750)
	panel.set_machine_stat(NONE)
	check("repair restores contact without restoring old order", ship.can_track(other) && !ship.has_pending_target)
	panel.set_anchored(FALSE)
	check("loose panel contributes nothing", ship.sensor_range() == 750)
	panel.set_anchored(TRUE)
	panel.forceMove(locate(28, 17, helm.z))
	check("panel off the hull is removed", ship.sensor_range() == 750 && !length(hull.orbital_radar_panels))
	panel.forceMove(get_turf(helm))
	check("returned panel rejoins hull", ship.sensor_range() == 1500)
	qdel(panel)
	check("panel destruction clears registry", !length(hull.orbital_radar_panels) && ship.sensor_range() == 750)
	helm.controlled_shuttle = null
	qdel(other)

/datum/orbital_flight_baseline/proc/test_sensor_contacts()
	var/datum/overmap_star_system/system = new("sensors", "Sensors", "Contact isolation")
	var/datum/overmap_star_system/elsewhere = new("remote", "Remote", "Other system")
	var/datum/orbital_object/shuttle/flight_probe/ship = new(0, 0, 0, system)
	var/datum/orbital_object/shuttle/flight_probe/other = new(450, 0, 600, system)
	var/datum/orbital_object/star/sun = new(3000, 0, 0, "Sun", system)
	ship.velocity.Set(4, 2, 3)
	other.velocity.Set(1, 14, -1)
	other.set_pending_position(100, 100, 100)
	var/list/snapshot = system.get_map_data(ship)
	var/list/contact = map_contact(snapshot, other)
	var/list/reverse = map_contact(system.get_map_data(other), ship)
	check("both sensors see the 3D boundary", contact && reverse && contact["contact_range"] == 750 && reverse["contact_range"] == 750)
	check("relative speed includes transverse velocity", contact["relative_speed"] == 13 && reverse["relative_speed"] == 13)
	check("positive closing speed on both ships", contact["closing_speed"] == 5 && reverse["closing_speed"] == 5)
	check("orders and future path are private", !("pendingTargetX" in contact) && !("autopilot_phase" in contact) && !("predicted_path" in contact) && !("position_history" in contact))
	check("own vessel stays on map without self targeting", map_contact(snapshot, ship) && !ship.set_pending_object(ship.unique_id))
	check("unlinked console gets chart only", length(system.get_map_data()["map_objects"]) == 1 && map_contact(snapshot, sun) && ship.resolve_contact(sun.unique_id) == sun)
	other.velocity.Set(7, 2, 7)
	contact = map_contact(system.get_map_data(ship), other)
	check("negative closing speed on separation", contact["relative_speed"] == 5 && contact["closing_speed"] == -5)
	other.velocity.Set(4, 2, 3)
	contact = map_contact(system.get_map_data(ship), other)
	check("formation speed is zero", contact["relative_speed"] == 0 && contact["closing_speed"] == 0)
	other.set_position(0, 0, 0)
	contact = map_contact(system.get_map_data(ship), other)
	check("coincident contacts have no radial axis", !contact["contact_range"] && isnull(contact["closing_speed"]))
	other.set_docked_at(sun)
	check("berthed ships hidden even nearby", !ship.can_track(other) && !(other in ship.get_nearby_objects()) && !map_contact(system.get_map_data(ship), other))
	other.set_docked_at(null)
	check("contact acquired for approach", ship.set_pending_object(other.unique_id))
	ship.has_pending_target = FALSE
	ship.autopilot_mode = AUTOPILOT_TRAVEL
	ship.thrust_power = 100
	ship.set_sas_mode(SAS_TARGET)
	other.set_position(450, 1, 600)
	schedule(ship, 1)
	ship.process(ORBITAL_PHYSICS_STEP)
	check("lost contact cuts thrust between guidance steps", !ship.thrust_power && !ship.applied_power && !ship.target_object_id && ship.autopilot_mode == AUTOPILOT_OFF && ship.sas_mode == SAS_OFF)
	other.set_position(0, -751, 0)
	check("hidden IDs cannot lock or match", !ship.set_pending_object(other.unique_id) && !ship.command_match_velocity(other) && !map_contact(system.get_map_data(ship), other))
	other.set_position(0, -20, 0)
	check("reacquired contact supports matching", ship.command_match_velocity(other))
	elsewhere.add_object(other)
	ship.process(ORBITAL_PHYSICS_STEP)
	check("jump cancels velocity matching", !ship.braking_active && !ship.target_object_id && !ship.can_track(other) && !ship.resolve_contact(other.unique_id))
	system.add_object(other)
	ship.set_pending_object(other.unique_id)
	qdel(other)
	ship.process(ORBITAL_PHYSICS_STEP)
	check("deletion clears pending contact", !ship.has_pending_target && !ship.target_object_id)
	qdel(elsewhere)
	qdel(system)
	return list("built_in" = ORBITAL_SENSOR_RANGE, "radar" = ORBITAL_RADAR_RANGE)
#endif
