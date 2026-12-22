/obj/item/circuitboard/computer/orbital_signals
	name = "Orbital Signals Console"
	greyscale_colors = CIRCUIT_COLOR_ENGINEERING
	build_path = /obj/machinery/computer/orbital_signals

/// A second station on the same orbital map. It has no flight command handlers.
/obj/machinery/computer/orbital_signals
	name = "orbital signals console"
	desc = "Controls the ship's radar, beacons and directional antenna. Recovered black boxes read here. Right-click to release them."
	icon_screen = "comm_monitor"
	icon_keyboard = "generic_key"
	circuit = /obj/item/circuitboard/computer/orbital_signals
	var/obj/docking_port/mobile/linked_port
	var/obj/item/blackbox/loaded_archive

/obj/machinery/computer/orbital_signals/proc/connected_ship()
	if(!anchored || !isturf(loc) || !is_operational || panel_open)
		return null
	if(QDELETED(linked_port) || !linked_port.registered || !linked_port.is_in_shuttle_bounds(src))
		linked_port = SSshuttle.get_containing_shuttle(src)
	if(!linked_port)
		return null
	var/datum/orbital_object/shuttle/ship = SSsupercruise.orbital_shuttles_by_port[linked_port]
	if(!QDELETED(ship) && ship.shuttle_port == linked_port)
		return ship

/obj/machinery/computer/orbital_signals/emag_act(mob/user, obj/item/card/emag/emag_card)
	if((obj_flags & EMAGGED) || !is_operational)
		return FALSE
	obj_flags |= EMAGGED
	if(user)
		balloon_alert(user, "frequency lock bypassed")
	return TRUE

/obj/machinery/computer/orbital_signals/ui_interact(mob/user, datum/tgui/ui)
	. = ..()
	SSsupercruise.open_map(src, user, ui)

/obj/machinery/computer/orbital_signals/ui_close(mob/user, datum/tgui/ui)
	. = ..()
	SSsupercruise.open_orbital_maps -= ui

/obj/machinery/computer/orbital_signals/Destroy()
	SStgui.close_uis(src)
	if(loaded_archive?.loc == src)
		loaded_archive.forceMove(drop_location())
	linked_port = null
	return ..()

/// Resolve the list again on every command. An old ref must not control a
/// device that has been carried off the ship, even if the panel is still open.
/datum/orbital_object/shuttle/proc/signal_devices(ready_only = FALSE)
	var/list/devices = list()
	for(var/area/hull as anything in shuttle_port?.shuttle_areas)
		for(var/obj/machinery/exoscanner/shuttle_part/radar_panel/panel as anything in hull.orbital_radar_panels)
			if(!QDELETED(panel) && isturf(panel.loc) && get_area(panel) == hull && (!ready_only || panel.is_ready()))
				devices += panel
		for(var/obj/machinery/orbital_signal/device as anything in hull.orbital_signal_hardware)
			if(!QDELETED(device) && isturf(device.loc) && get_area(device) == hull && (!ready_only || device.is_ready()))
				devices += device
	return devices

/datum/orbital_object/shuttle/proc/signal_device_state(obj/machinery/device)
	if(!device.anchored)
		return "Loose"
	if(device.panel_open)
		return "Panel open"
	if(device.machine_stat & BROKEN)
		return "Damaged"
	if(!device.is_operational)
		return (device.machine_stat & NOPOWER) ? "No power" : "Offline"
	return "Ready"

/obj/machinery/computer/orbital_signals/proc/can_tune(datum/orbital_object/shuttle/ship, obj/item/card/id/card)
	return !!(obj_flags & EMAGGED) || ship.has_command_id(card)

/obj/machinery/computer/orbital_signals/ui_data(mob/user)
	var/datum/orbital_object/shuttle/ship = connected_ship()
	var/list/data = SSsupercruise.get_orbital_map_data(ship?.star_system?.system_id, ship)
	data["signalConsole"] = TRUE
	data["linkedToShuttle"] = !!ship
	if(!ship)
		return data
	ship.add_bridge_telemetry(data)
	ship.add_signal_hardware(data, src, user)
	return data

/datum/orbital_object/shuttle/proc/add_signal_hardware(list/data, obj/machinery/source, mob/living/operator)
	var/obj/machinery/computer/orbital_signals/station = source
	// The radio fitting console is a station for the radio panels only.
	var/radio_station = istype(source, /obj/machinery/computer/ship_radio)
	var/is_station = istype(station)
	data["signalShipId"] = unique_id
	data["signalSilence"] = signal_silence
	data["tuningBypassed"] = is_station && !!(station.obj_flags & EMAGGED)
	data["canTune"] = istype(operator) && (data["tuningBypassed"] || has_command_id(operator.get_idcard(TRUE)))
	data["minChannel"] = ORBITAL_CHANNEL_MIN
	data["maxChannel"] = ORBITAL_CHANNEL_MAX
	if(is_station || radio_station || istype(source, /obj/machinery/orbital_signal/telecomms))
		var/datum/ship_radio_network/network = radio_network()
		data["shipRadio"] = network.panel_data(src, source)
		if(radio_station)
			// Key programming and the fleet offer answer live at the radio post,
			// which never sees the optical instruments.
			var/obj/machinery/computer/ship_radio/fitting = source
			data["fleetKeys"] = fitting.key_panel(src, network, istype(operator) ? operator.get_idcard(TRUE) : null)
			return
		if(is_station)
			data["canArchive"] = istype(operator) && archive_authorized(operator)
		else
			return
	if(is_station || istype(source, /obj/machinery/orbital_signal/tightbeam))
		data["beamLog"] = tightbeam_log
		data["beamCooling"] = !COOLDOWN_FINISHED(src, tightbeam_delay)
		data["beamTextLimit"] = ORBITAL_TIGHTBEAM_TEXT_LIMIT
		data["tightbeamRange"] = ORBITAL_TIGHTBEAM_RANGE
		data["isDocked"] = is_docked()
	var/list/hardware = list()
	for(var/obj/machinery/device as anything in signal_devices())
		if(!is_station && device != source)
			continue
		var/list/entry = list("id" = REF(device), "state" = signal_device_state(device))
		var/datum/orbital_aim/aim
		if(istype(device, /obj/machinery/exoscanner/shuttle_part/radar_panel))
			var/obj/machinery/exoscanner/shuttle_part/radar_panel/radar = device
			entry["kind"] = "radar"
			entry["enabled"] = radar.orbital_radar_enabled
			entry["sector"] = radar.sector_enabled
			aim = radar.aim
		else if(istype(device, /obj/machinery/orbital_signal/transponder))
			var/obj/machinery/orbital_signal/transponder/beacon = device
			entry["kind"] = "transponder"
			entry["enabled"] = beacon.broadcast_enabled
			entry["channel"] = beacon.orbital_channel
		else if(istype(device, /obj/machinery/orbital_signal/tightbeam))
			var/obj/machinery/orbital_signal/tightbeam/dish = device
			entry["kind"] = "tightbeam"
			entry["enabled"] = dish.gimbal_enabled
			aim = dish.aim
		else
			continue
		if(aim)
			entry["azimuth"] = aim.azimuth
			entry["elevation"] = aim.elevation
			entry["revision"] = aim.revision
		hardware += list(entry)
	data["signalHardware"] = hardware

/obj/machinery/computer/orbital_signals/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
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
	return configure_device(action, params, operator.get_idcard(TRUE), operator)

/// The signals console keeps the optical instruments, the archive and the radio
/// silence switch. Carrier fitting and key programming live at the radio post.
/obj/machinery/computer/orbital_signals/proc/configure_device(action, list/params, obj/item/card/id/card, mob/living/operator)
	var/datum/orbital_object/shuttle/ship = connected_ship()
	if(!ship)
		return FALSE
	return ship.control_signal_device(src, action, params, card, operator)

/datum/orbital_object/shuttle/proc/control_signal_device(obj/machinery/source, action, list/params, obj/item/card/id/card, mob/living/operator)
	var/obj/machinery/computer/orbital_signals/station = source
	var/is_station = istype(station)
	var/enabled = params["enabled"]
	if(action == "tune_ship_radio" || action == "set_ship_relay")
		return control_ship_radio(source, action, params, card)
	if(action == "set_signal_silence")
		if(params["shipId"] != unique_id || !isnum(enabled) || (enabled != TRUE && enabled != FALSE))
			return FALSE
		// A surviving local panel can release the inhibit after console loss.
		if(!is_station && (enabled || !(source in signal_devices(ready_only = TRUE))))
			return FALSE
		if(signal_silence != enabled)
			signal_silence = enabled
			archive_event(enabled ? "Radio silence enabled." : "Radio silence released.")
		return TRUE
	if(!istext(params["id"]))
		return FALSE
	for(var/obj/machinery/device as anything in signal_devices(ready_only = TRUE))
		if((!is_station && device != source) || REF(device) != params["id"])
			continue
		if(action == "tune_transponder")
			if(!istype(device, /obj/machinery/orbital_signal/transponder) || !(is_station ? station.can_tune(src, card) : has_command_id(card)))
				return FALSE
			var/obj/machinery/orbital_signal/transponder/beacon = device
			var/channel = params["channel"]
			if(params["previous"] != beacon.orbital_channel || !isnum(channel) || !ISINRANGE(channel, ORBITAL_CHANNEL_MIN, ORBITAL_CHANNEL_MAX) || round(channel) != channel)
				return FALSE
			beacon.orbital_channel = channel
			archive_event("Transponder tuned to [format_frequency(channel)] MHz.")
			return TRUE
		if(action == "point_instrument")
			if(istype(device, /obj/machinery/exoscanner/shuttle_part/radar_panel))
				var/obj/machinery/exoscanner/shuttle_part/radar_panel/radar = device
				if(!radar.orbital_radar_enabled || !isnum(params["sector"]) || !(params["sector"] in list(TRUE, FALSE)))
					return FALSE
				if(!radar.aim.point(params["azimuth"], params["elevation"], params["revision"]))
					return FALSE
				radar.sector_enabled = params["sector"]
				return TRUE
			if(istype(device, /obj/machinery/orbital_signal/tightbeam))
				var/obj/machinery/orbital_signal/tightbeam/dish = device
				return dish.gimbal_enabled && dish.aim.point(params["azimuth"], params["elevation"], params["revision"])
			return FALSE
		if(action == "send_tightbeam")
			if(!istype(device, /obj/machinery/orbital_signal/tightbeam) || (!is_station && !isnull(params["trackId"])))
				return FALSE
			if(!send_tightbeam(device, params, operator))
				if(operator)
					source.balloon_alert(operator, "transmission blocked")
				return FALSE
			return TRUE
		if(action != "set_signal_device" || !isnum(enabled) || (enabled != TRUE && enabled != FALSE))
			return FALSE
		if(istype(device, /obj/machinery/exoscanner/shuttle_part/radar_panel))
			var/obj/machinery/exoscanner/shuttle_part/radar_panel/radar = device
			radar.orbital_radar_enabled = enabled
		else if(istype(device, /obj/machinery/orbital_signal/transponder))
			var/obj/machinery/orbital_signal/transponder/beacon = device
			if(beacon.broadcast_enabled != enabled)
				archive_event(enabled ? "Transponder broadcast requested." : "Transponder broadcast disabled.")
			beacon.broadcast_enabled = enabled
		else if(istype(device, /obj/machinery/orbital_signal/tightbeam))
			var/obj/machinery/orbital_signal/tightbeam/dish = device
			dish.gimbal_enabled = enabled
		else
			return FALSE
		return TRUE
	return FALSE

/// Local controls are bound to the machine at the user's hand. These
/// wrappers never grant a helm or another module access to the ship's bus.
/proc/orbital_instrument_ship(obj/machinery/device)
	if(!isturf(device.loc))
		return null
	var/obj/docking_port/mobile/port = SSshuttle.get_containing_shuttle(device)
	if(!port)
		return null
	var/datum/orbital_object/shuttle/ship = SSsupercruise.orbital_shuttles_by_port[port]
	if(!QDELETED(ship) && ship.shuttle_port == port && (device in ship.signal_devices(ready_only = TRUE)))
		return ship

/proc/orbital_instrument_data(obj/machinery/device, mob/user)
	var/datum/orbital_object/shuttle/ship = orbital_instrument_ship(device)
	var/list/data = list("linkedToShuttle" = !!ship)
	if(ship)
		data["sensorRange"] = ship.sensor_range()
		ship.add_signal_hardware(data, device, user)
	return data

/proc/operate_orbital_instrument(obj/machinery/device, mob/living/operator, action, list/params)
	if(!istype(operator) || !operator.Adjacent(device) || operator.incapacitated)
		return FALSE
	var/datum/orbital_object/shuttle/ship = orbital_instrument_ship(device)
	return ship && ship.control_signal_device(device, action, params, operator.get_idcard(TRUE), operator)

/obj/machinery/orbital_signal/ui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "OrbitalInstrument", name)
		ui.open()

/obj/machinery/orbital_signal/ui_data(mob/user)
	return orbital_instrument_data(src, user)

/obj/machinery/orbital_signal/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(!.)
		return operate_orbital_instrument(src, ui.user, action, params)

/obj/machinery/exoscanner/shuttle_part/radar_panel/ui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "OrbitalInstrument", name)
		ui.open()

/obj/machinery/exoscanner/shuttle_part/radar_panel/ui_data(mob/user)
	return orbital_instrument_data(src, user)

/obj/machinery/exoscanner/shuttle_part/radar_panel/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(!.)
		return operate_orbital_instrument(src, ui.user, action, params)
