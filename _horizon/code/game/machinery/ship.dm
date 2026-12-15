/obj/machinery/rnd/server/ship

/obj/docking_port/mobile/shiphorizon
        var/list/obj/machinery/cryopod/spawn_points = list()

/obj/docking_port/mobile/shiphorizon/delta
        name = "Delta-class Frigate"
        area_type = /area/shuttle/horizon/delta
        port_direction = WEST
        preferred_direction = EAST

/area/shuttle/horizon/delta/airlock/port
        name = "Port Airlock"
        icon_state = "porthall"
/area/shuttle/horizon/delta/airlock/starboard
        name = "Starboard Airlock"
        icon_state = "starboardmaint"
/area/shuttle/horizon/delta/bridge
        name = "Bridge"
        icon_state = "bridge"
/area/shuttle/horizon/delta/cafe
        name = "Cafeteria"
        icon_state = "cafeteria"
/area/shuttle/horizon/delta/cargo
        name = "Cargo Bay"
        icon_state = "cargo_bay"
/area/shuttle/horizon/delta/dorms
        name = "Dormitories"
        icon_state = "dorms"
/area/shuttle/horizon/delta/engineering
        name = "Engineering"
        icon_state = "engine"
/area/shuttle/horizon/delta/hallway/central
        name = "Central Primary Hallway"
        icon_state = "centralhall"
/area/shuttle/horizon/delta/medbay
        name = "Medbay"
        icon_state = "medbay"

/// Templates describe roles. Each purchased ship gets its own vacancies and recruitment settings.
/datum/map_template/shuttle/horizon
        var/list/job_slots = list()
        /// Short class name for the shipyard catalog (Voidcrew's short_name): "BOX" for Box-class.
        var/short_name

/datum/map_template/shuttle/horizon/delta
        name = "Delta-class Frigate"
        prefix = "_maps/_horizon/shuttle/"
        port_id = "ship"
        suffix = "delta"
        who_can_purchase = null

        // The key is the ship's displayed rank. Several ranks can share the same station job.
        job_slots = list(
                "Captain" = list(
                        "job" = JOB_CAPTAIN,
                        "officer" = TRUE,
                        "outfit" = /datum/outfit/job/captain,
                        "slots" = 1,
                ),
                "Quartermaster" = list(
                        "job" = JOB_QUARTERMASTER,
                        "outfit" = /datum/outfit/job/quartermaster,
                        "slots" = 1,
                ),
                "Medical Doctor" = list(
                        "job" = JOB_MEDICAL_DOCTOR,
                        "outfit" = /datum/outfit/job/doctor,
                        "slots" = 1,
                ),
                "Station Engineer" = list(
                        "job" = JOB_STATION_ENGINEER,
                        "outfit" = /datum/outfit/job/engineer,
                        "slots" = 1,
                ),
                "Shaft Miner" = list(
                        "job" = JOB_SHAFT_MINER,
                        "outfit" = /datum/outfit/job/miner,
                        "slots" = 2,
                ),
                "Assistant" = list(
                        "job" = JOB_ASSISTANT,
                        "outfit" = /datum/outfit/job/assistant,
                        "slots" = 3,
                ),
        )

/datum/orbital_object/shuttle
        var/list/datum/ship_crew_role/job_slots
        var/joining_allowed = FALSE
        var/memo = ""
        var/purchaser_account_id
        COOLDOWN_DECLARE(job_slot_adjustment_cooldown)

/datum/orbital_object/shuttle/proc/setup_crew(datum/map_template/shuttle/horizon/template, datum/bank_account/buyer)
        if(job_slots || !istype(template) || !length(template.job_slots))
                return
        job_slots = list()
        purchaser_account_id = buyer?.account_id
        for(var/title in template.job_slots)
                var/list/spec = template.job_slots[title]
                if(!SSjob.get_job(spec["job"]) || !ispath(spec["outfit"], /datum/outfit) || !isnum(spec["slots"]) || spec["slots"] < 0)
                        stack_trace("Invalid crew role [title] on [template.name]")
                        continue
                job_slots[title] = new /datum/ship_crew_role(src, title, spec)

/datum/ship_crew_role
        var/datum/weakref/ship_ref
        var/name
        /// Eligibility checks, pay and station staffing still use this job.
        var/base_job
        var/outfit
        var/officer
        var/slots
        var/limit

/datum/ship_crew_role/New(datum/orbital_object/shuttle/ship, title, list/spec)
        ship_ref = WEAKREF(ship)
        name = title
        base_job = spec["job"]
        outfit = spec["outfit"]
        officer = !!spec["officer"]
        slots = spec["slots"]
        limit = officer ? slots : max(slots, 4)

/// A local title changes the label, never the access granted by the outfit's trim.
/datum/ship_crew_role/proc/apply_rank(mob/living/carbon/human/crew)
        if(name == base_job)
                return
        var/obj/item/card/id/card = crew.get_idcard(FALSE)
        if(card)
                card.assignment = name
                card.update_label()
        var/obj/item/modular_computer/pda/pda = crew.get_item_by_slot(ITEM_SLOT_BELT)
        if(istype(pda))
                pda.imprint_id(crew.real_name, name)
                pda.UpdateDisplay()
        to_chat(crew, span_notice("Your shipboard position is [name]."))

/datum/ship_crew_role/proc/available_pod()
        var/datum/orbital_object/shuttle/ship = ship_ref.resolve()
        var/obj/docking_port/mobile/shiphorizon/port = ship?.shuttle_port
        if(!slots || !istype(port) || !port.registered || !ship.joining_allowed || ship.is_docking)
                return null
        if(SSsupercruise.orbital_shuttles_by_port[port] != ship || ship.job_slots[name] != src)
                return null
        for(var/obj/machinery/cryopod/pod as anything in port.spawn_points)
                if(pod.linked_ship == port && pod.ready_to_receive() && (get_area(pod) in port.shuttle_areas))
                        return pod
        return null
