GLOBAL_LIST_EMPTY(spaceport_cryopods)

/// Offer each compatible rank separately, including multiple roles with the same base job.
/mob/dead/new_player/proc/cryo_destinations(rank)
	var/list/options = list("Spaceport" = null)
	var/list/arrivals = GLOB.jobspawn_overrides[rank]
	if(!length(arrivals) || !istype(arrivals[1], /obj/effect/landmark/outpost/arrival))
		return options
	for(var/obj/docking_port/mobile/shiphorizon/port in SSsupercruise.orbital_shuttles_by_port)
		var/datum/orbital_object/shuttle/ship = SSsupercruise.orbital_shuttles_by_port[port]
		if(!ship.joining_allowed)
			continue
		for(var/title in ship.job_slots)
			var/datum/ship_crew_role/role = ship.job_slots[title]
			if(role.base_job == rank && role.available_pod())
				var/label = "[ship.name] - [role.name]"
				if(ship.memo)
					label += " - [ship.memo]"
				options[label] = role
	return options

/datum/mind
	/// A seat follows its holder even when they depart through another ship's pod.
	var/datum/ship_crew_role/cryo_role

/datum/ship_crew_role/proc/claim(mob/living/crew)
	var/obj/machinery/cryopod/pod = crew.loc
	var/datum/orbital_object/shuttle/ship = ship_ref.resolve()
	if(!ship || !istype(pod) || pod.occupant != crew || pod.linked_ship != ship.shuttle_port)
		return FALSE
	if(!slots || crew.mind?.assigned_role?.title != base_job || crew.mind.cryo_role)
		return FALSE
	slots--
	crew.mind.cryo_role = src
	return TRUE

/datum/mind/proc/release_cryo_seat()
	if(cryo_role)
		cryo_role.slots = min(cryo_role.slots + 1, cryo_role.limit)
		cryo_role = null

/obj/machinery/cryopod
	name = "cryogenic freezer"
	desc = "Crew awaken here. Enter voluntarily to end your shift, or move to cancel the cycle."
	icon = '_horizon/icons/cryogenic.dmi'
	icon_state = "cryopod-open"
	density = FALSE
	anchored = TRUE
	state_open = TRUE
	use_power = NO_POWER_USE
	resistance_flags = INDESTRUCTIBLE | LAVA_PROOF | FIRE_PROOF | UNACIDABLE | ACID_PROOF
	var/obj/docking_port/mobile/shiphorizon/linked_ship
	var/cycle_timer
	var/arrival_reserved = FALSE

/obj/machinery/cryopod/connect_to_shuttle(mapload, obj/docking_port/mobile/port, obj/docking_port/stationary/dock)
	. = ..()
	if(linked_ship)
		linked_ship.spawn_points -= src
	linked_ship = istype(port, /obj/docking_port/mobile/shiphorizon) ? port : null
	if(linked_ship)
		linked_ship.spawn_points |= src

/obj/machinery/cryopod/Destroy()
	if(linked_ship)
		linked_ship.spawn_points -= src
		linked_ship = null
	if(occupant)
		open_machine()
	return ..()

/obj/machinery/cryopod/hub/Initialize(mapload)
	. = ..()
	GLOB.spaceport_cryopods += src

/obj/machinery/cryopod/hub/Destroy()
	GLOB.spaceport_cryopods -= src
	return ..()

/// Keep the original floor arrivals as overflow during a crowded round start.
/obj/effect/landmark/outpost/arrival/JoinPlayerHere(mob/joining_mob, buckle)
	if(ispath(joining_mob, /mob/living/carbon/human))
		for(var/obj/machinery/cryopod/hub/pod as anything in GLOB.spaceport_cryopods)
			if(pod.z == z && pod.ready_to_receive())
				return pod.JoinPlayerHere(joining_mob, buckle)
	return ..()

/obj/machinery/cryopod/proc/ready_to_receive()
	return anchored && is_operational && state_open && !occupant && !arrival_reserved

/obj/machinery/cryopod/JoinPlayerHere(mob/joining_mob, buckle)
	if(!ready_to_receive())
		return ..()
	arrival_reserved = TRUE
	// JoinPlayerHere can receive a type path. Its return value is the newly created body.
	var/mob/living/crew = ..()
	arrival_reserved = FALSE
	if(isliving(crew) && !occupant)
		close_machine(crew)
		if(occupant == crew)
			if(crew.client)
				start_awakening(crew)
			else
				RegisterSignal(crew, COMSIG_MOB_LOGIN, PROC_REF(start_awakening))
				cycle_timer = addtimer(CALLBACK(src, PROC_REF(open_machine)), 30 SECONDS, TIMER_STOPPABLE)
	return crew

/obj/machinery/cryopod/proc/start_awakening(mob/living/crew)
	SIGNAL_HANDLER
	if(crew != occupant)
		return
	UnregisterSignal(crew, COMSIG_MOB_LOGIN)
	if(cycle_timer)
		deltimer(cycle_timer)
	to_chat(crew, span_boldnotice("You are waking from cryosleep. Move to open the pod."))
	crew.Sleeping(1 SECONDS)
	cycle_timer = addtimer(CALLBACK(src, PROC_REF(open_machine)), 5 SECONDS, TIMER_STOPPABLE)

/obj/machinery/cryopod/update_icon_state()
	icon_state = state_open ? initial(icon_state) : "cryopod"
	return ..()

/obj/machinery/cryopod/Exited(atom/movable/gone, direction)
	if(occupant == gone)
		UnregisterSignal(gone, list(COMSIG_MOB_LOGIN, COMSIG_MOB_LOGOUT, COMSIG_MOB_INCAPACITATE_CHANGED))
		if(cycle_timer)
			deltimer(cycle_timer)
			cycle_timer = null
		state_open = TRUE
		set_density(FALSE)
	return ..()

/obj/machinery/cryopod/container_resist_act(mob/living/user)
	if(user != occupant)
		return
	user.visible_message(span_notice("[user] emerges from [src]!"), span_notice("You climb out of [src]."))
	open_machine()

/obj/machinery/cryopod/relaymove(mob/living/user, direction)
	container_resist_act(user)

/obj/machinery/cryopod/interact(mob/user)
	if(!ishuman(user))
		return ..()
	add_fingerprint(user)
	request_return(user)
	return TRUE

/obj/machinery/cryopod/mouse_drop_receive(atom/dropped, mob/user, params)
	if(dropped == user && ishuman(user))
		request_return(user)

/// The same player must still be able to consent when the grace period ends.
/obj/machinery/cryopod/proc/can_return(mob/living/carbon/human/user)
	if(QDELETED(user) || !user.client || !user.mind || IS_UNCONSCIOUS_OR_CRIT(user) || user.incapacitated)
		return FALSE
	if(user.handcuffed || user.buckled || user.has_buckled_mobs())
		return FALSE
	for(var/mob/living/passenger in user.get_all_contents())
		if(passenger != user)
			return FALSE
	return TRUE

/obj/machinery/cryopod/proc/request_return(mob/living/carbon/human/user)
	if(!ready_to_receive() || !isturf(user.loc) || !user.Adjacent(src) || !can_return(user))
		balloon_alert(user, "cannot enter cryosleep")
		return
	var/datum/mind/leaver = user.mind
	if(tgui_alert(user, "Leave this shift and release your position? Your equipment will be left at the pod and you will become an observer. Move or resist within 15 seconds to cancel.", "Return to cryosleep", list("End shift", "Cancel")) != "End shift")
		return
	if(QDELETED(src) || !ready_to_receive() || !can_return(user) || user.mind != leaver || !isturf(user.loc) || !user.Adjacent(src))
		return
	begin_return(user)

/obj/machinery/cryopod/proc/begin_return(mob/living/carbon/human/user)
	close_machine(user)
	if(occupant != user)
		return
	RegisterSignals(user, list(COMSIG_MOB_LOGOUT, COMSIG_MOB_INCAPACITATE_CHANGED), PROC_REF(cancel_return))
	cycle_timer = addtimer(CALLBACK(src, PROC_REF(finish_return), user, user.mind), 15 SECONDS, TIMER_STOPPABLE)
	to_chat(user, span_boldwarning("Cryosleep in 15 seconds. Move or resist now to cancel."))

/obj/machinery/cryopod/proc/cancel_return(mob/living/user)
	SIGNAL_HANDLER
	if(occupant == user)
		open_machine()

/obj/machinery/cryopod/proc/finish_return(mob/living/carbon/human/user, datum/mind/leaver)
	if(occupant != user || QDELETED(user) || user.loc != src)
		return
	cycle_timer = null
	open_machine()
	if(!can_return(user) || user.mind != leaver)
		return
	// Respect the server's normal respawn rules. Never delete a player whose transfer failed.
	SStgui.close_user_uis(user)
	if(!user.ghostize(FALSE))
		return
	log_game("[leaver.key] / [user.real_name] ended their shift via [src] at [AREACOORD(src)].")
	leaver.release_cryo_seat()
	var/datum/job/job = leaver.assigned_role
	if((leaver in SSticker.minds) && job && job.title == user.job && (job in SSjob.joinable_occupations))
		job.current_positions = max(0, job.current_positions - 1)
		// Names can change or be shared. Match the original manifest entry by mind.
		for(var/datum/record/crew/record as anything in GLOB.manifest.general)
			var/datum/record/locked/original = locate(record.lock_ref) in GLOB.manifest.locked
			if(original?.mind_ref?.resolve() == leaver)
				qdel(record)
				break
	user.unequip_everything()
	qdel(user)
