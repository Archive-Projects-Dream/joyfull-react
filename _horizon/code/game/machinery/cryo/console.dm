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

/obj/machinery/computer/cryopod/proc/can_manage(mob/living/user)
	if(!istype(user) || !user.Adjacent(src) || user.incapacitated || !is_operational || QDELETED(linked_port))
		return FALSE
	var/obj/item/card/id/card = user.get_idcard(TRUE)
	return card && ((ACCESS_CAPTAIN in card.access) || (linked_port.purchaser_account_id && card.registered_account?.account_id == linked_port.purchaser_account_id))

/obj/machinery/computer/cryopod/ui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "CryoStorageConsole", name)
		ui.open()

/obj/machinery/computer/cryopod/ui_data(mob/user)
	var/list/data = list()
	if(QDELETED(linked_port) || !linked_port.registered)
		return data
	data["ship"] = linked_port.name
	data["canManage"] = can_manage(user)
	data["awakening"] = linked_port.joining_allowed
	data["cooldown"] = ceil(COOLDOWN_TIMELEFT(linked_port, job_slot_adjustment_cooldown) / 10)
	data["memo"] = linked_port.memo
	data["pods"] = length(linked_port.spawn_points)
	var/available = 0
	for(var/obj/machinery/cryopod/pod as anything in linked_port.spawn_points)
		if(pod.ready_to_receive())
			available++
	data["available"] = available
	data["jobs"] = list()
	for(var/title in linked_port.job_slots)
		data["jobs"] += list(list(
			"name" = title,
			"slots" = linked_port.job_slots[title],
			"locked" = title == JOB_CAPTAIN,
		))
	return data

/obj/machinery/computer/cryopod/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(. || !can_manage(ui.user) || !linked_port.registered)
		return
	switch(action)
		if("toggleAwakening")
			linked_port.joining_allowed = !linked_port.joining_allowed
		if("setMemo")
			if(!istext(params["newName"]))
				return FALSE
			linked_port.memo = trim(copytext_char(params["newName"], 1, 201))
		if("adjustJobSlot")
			return linked_port.adjust_cryo_slot(params["toAdjust"], params["delta"])
		else
			return FALSE
	return TRUE

/obj/docking_port/mobile/shiphorizon/proc/adjust_cryo_slot(title, delta)
	if(!istext(title) || !(title in job_slots) || title == JOB_CAPTAIN || (delta != 1 && delta != -1))
		return FALSE
	var/remaining = job_slots[title] + delta
	if(!ISINRANGE(remaining, 0, 4) || !COOLDOWN_FINISHED(src, job_slot_adjustment_cooldown))
		return FALSE
	job_slots[title] = remaining
	COOLDOWN_START(src, job_slot_adjustment_cooldown, 2 MINUTES)
	return TRUE
