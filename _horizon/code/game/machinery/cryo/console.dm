/obj/machinery/computer/cryopod
	name = "cryogenic oversight console"
	desc = "Manage crew arrivals for this ship. Requires the buyer's ID or captain access."
	icon = '_horizon/icons/cryogenic.dmi'
	icon_state = "cellconsole_1"
	icon_keyboard = null
	icon_screen = null
	density = FALSE
	resistance_flags = INDESTRUCTIBLE | LAVA_PROOF | FIRE_PROOF | UNACIDABLE | ACID_PROOF
	var/obj/docking_port/mobile/shiphorizon/linked_port

/obj/machinery/computer/cryopod/connect_to_shuttle(mapload, obj/docking_port/mobile/port, obj/docking_port/stationary/dock)
	. = ..()
	linked_port = istype(port, /obj/docking_port/mobile/shiphorizon) ? port : null

/obj/machinery/computer/cryopod/update_icon_state()
	icon_state = is_operational ? initial(icon_state) : "cellconsole"
	return ..()

/obj/machinery/computer/cryopod/proc/connected_ship()
	if(QDELETED(linked_port) || !linked_port.registered)
		return null
	return SSsupercruise.orbital_shuttles_by_port[linked_port]

/obj/machinery/computer/cryopod/proc/can_manage(mob/living/user)
	var/datum/orbital_object/shuttle/ship = connected_ship()
	if(!ship || !istype(user) || !user.Adjacent(src) || user.incapacitated || !is_operational)
		return FALSE
	var/obj/item/card/id/card = user.get_idcard(TRUE)
	return card && ((ACCESS_CAPTAIN in card.access) || (ship.purchaser_account_id && card.registered_account?.account_id == ship.purchaser_account_id))

/obj/machinery/computer/cryopod/ui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "CryoStorageConsole", name)
		ui.open()

/obj/machinery/computer/cryopod/ui_data(mob/user)
	var/list/data = list()
	var/datum/orbital_object/shuttle/ship = connected_ship()
	if(!length(ship?.job_slots))
		return data
	data["ship"] = ship.name
	data["canManage"] = can_manage(user)
	data["awakening"] = ship.joining_allowed
	data["cooldown"] = ceil(COOLDOWN_TIMELEFT(ship, job_slot_adjustment_cooldown) / 10)
	data["memo"] = ship.memo
	data["pods"] = length(linked_port.spawn_points)
	var/available = 0
	for(var/obj/machinery/cryopod/pod as anything in linked_port.spawn_points)
		if(pod.ready_to_receive())
			available++
	data["available"] = available
	data["jobs"] = list()
	for(var/title in ship.job_slots)
		var/datum/ship_crew_role/role = ship.job_slots[title]
		data["jobs"] += list(list(
			"name" = title,
			"slots" = role.slots,
			"limit" = role.limit,
			"locked" = role.officer,
		))
	return data

/obj/machinery/computer/cryopod/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	var/datum/orbital_object/shuttle/ship = connected_ship()
	if(. || !length(ship?.job_slots) || !can_manage(ui.user))
		return
	switch(action)
		if("toggleAwakening")
			ship.joining_allowed = !ship.joining_allowed
		if("setMemo")
			if(!istext(params["newName"]))
				return FALSE
			ship.memo = trim(copytext_char(params["newName"], 1, 201))
		if("adjustJobSlot")
			return ship.adjust_cryo_slot(params["toAdjust"], params["delta"])
		else
			return FALSE
	return TRUE

/datum/orbital_object/shuttle/proc/adjust_cryo_slot(title, delta)
	if(!istext(title) || !(title in job_slots) || (delta != 1 && delta != -1))
		return FALSE
	var/datum/ship_crew_role/role = job_slots[title]
	if(role.officer)
		return FALSE
	var/remaining = role.slots + delta
	if(!ISINRANGE(remaining, 0, role.limit) || !COOLDOWN_FINISHED(src, job_slot_adjustment_cooldown))
		return FALSE
	role.slots = remaining
	COOLDOWN_START(src, job_slot_adjustment_cooldown, 2 MINUTES)
	return TRUE
