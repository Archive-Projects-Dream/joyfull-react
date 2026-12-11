/**
 * # Orbital Shuttle Docker
 *
 * Camera-based docking console for visual landing spot selection.
 * Created dynamically when a shuttle attempts to land on a planet.
 */
/obj/machinery/computer/camera_advanced/shuttle_docker/orbital
	name = "orbital navigation computer"
	desc = "Used to designate a precise landing location on a planet."
	lock_override = NONE
	designate_time = 0 // Убрано время ожидания, которое вызывало прерывание
	zlink_range = 0
	shuttlePortName = "landing zone"
	should_supress_view_changes = FALSE
	add_usb_port = FALSE
	see_hidden = TRUE
	locked_traits = list(ZTRAIT_CENTCOM) // Разрешаем посадку на Z-уровнях планет (которые могут иметь RESERVED)

	var/obj/machinery/computer/shuttle_flight/flight_console
	var/datum/planet_landing_site/landing_site
	var/docking_initiated = FALSE
	var/descending = FALSE
	var/owns_landing_hold = FALSE

// The parent shuttle_docker/Initialize already adds the rotate/place actions
// and the nav_computer_icon element, so duplicating them here caused a double
// COMSIG_SHUTTLE_NAV_COMPUTER_IMAGE_REQUESTED registration (override warning)
// and doubled camera actions.
// The parent's get_containing_shuttle(src) call is now null-safe because
// is_in_shuttle_bounds guards against atoms without a turf (this computer is
// created in nullspace and positioned by launch()).
/obj/machinery/computer/camera_advanced/shuttle_docker/orbital/Initialize(mapload)
	. = ..()
	whitelist_turfs = typecacheof(list(/turf/open, /turf/closed))

/obj/machinery/computer/camera_advanced/shuttle_docker/orbital/Destroy()
	if(owns_landing_hold)
		release_landing_hold()
	flight_console = null
	landing_site = null
	return ..()

/obj/machinery/computer/camera_advanced/shuttle_docker/orbital/can_use(mob/living/user)
	if(!user?.client)
		return FALSE
	if(user.stat)
		return FALSE
	if(!flight_console || QDELETED(flight_console) || !flight_console.controlled_shuttle)
		return FALSE
	if(QDELETED(landing_site) || QDELETED(landing_site.landing_level))
		return FALSE
	return TRUE

// Переопределяем CreateEye, чтобы использовать наш кастомный глаз камеры, который не вылетает за края
/obj/machinery/computer/camera_advanced/shuttle_docker/orbital/CreateEye()
	shuttle_port = SSshuttle.getShuttle(shuttleId)
	if(QDELETED(shuttle_port))
		shuttle_port = null
		return

	eyeobj = new /mob/eye/camera/remote/shuttle_docker/orbital(null, src)
	var/mob/eye/camera/remote/shuttle_docker/the_eye = eyeobj
	the_eye.setDir(shuttle_port.dir)
	var/turf/origin = locate(shuttle_port.x + x_offset, shuttle_port.y + y_offset, shuttle_port.z)
	for(var/area/shuttle_area as anything in shuttle_port.shuttle_areas)
		for (var/list/zlevel_turfs as anything in shuttle_area.get_zlevel_turf_lists())
			for(var/turf/shuttle_turf as anything in zlevel_turfs)
				if(shuttle_turf.z != origin.z)
					continue
				var/image/I = image('icons/effects/alphacolors.dmi', origin, "red")
				var/x_off = shuttle_turf.x - origin.x
				var/y_off = shuttle_turf.y - origin.y
				I.loc = locate(origin.x + x_off, origin.y + y_off, origin.z)
				I.layer = ABOVE_NORMAL_TURF_LAYER
				SET_PLANE(I, ABOVE_GAME_PLANE, shuttle_turf)
				I.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
				the_eye.placement_images[I] = list(x_off, y_off)
	gatherNavComputerIcons()

	return TRUE

/obj/machinery/computer/camera_advanced/shuttle_docker/orbital/checkLandingTurf(turf/T, list/overlappers)
	if(!T || T.x <= 10 || T.y <= 10 || T.x >= world.maxx - 10 || T.y >= world.maxy - 10)
		return SHUTTLE_DOCKER_BLOCKED

	// Жестко блокируем посадку на неразрушимый край карты
	if(istype(T, /turf/closed/indestructible/edge))
		return SHUTTLE_DOCKER_BLOCKED

	if(!landing_site?.landing_level || T.get_virtual_level() != landing_site.landing_level)
		return SHUTTLE_DOCKER_BLOCKED

	// Проверяем пересечения с другими доками
	for(var/i in 1 to overlappers.len)
		var/obj/docking_port/port = overlappers[i]
		if(port == my_port)
			continue
		var/list/overlap = overlappers[port]
		var/list/xs = overlap[1]
		var/list/ys = overlap[2]
		if(xs["[T.x]"] && ys["[T.y]"])
			var/port_hidden = !see_hidden && port.hidden
			if(port_hidden)
				return SHUTTLE_DOCKER_BLOCKED_BY_HIDDEN_PORT
			return SHUTTLE_DOCKER_BLOCKED

	return SHUTTLE_DOCKER_LANDING_CLEAR

/obj/machinery/computer/camera_advanced/shuttle_docker/orbital/placeLandingSpot()
	if(descending)
		return
	. = ..()
	if(!.)
		return

	var/mob/user = current_user
	if(!user || docking_initiated || !my_port)
		return

	var/datum/orbital_object/shuttle/orbital_shuttle = flight_console?.controlled_shuttle
	if(!orbital_shuttle?.shuttle_port)
		to_chat(user, span_warning("ERROR: Shuttle connection lost!"))
		return

	var/datum/orbital_object/planet/planet = landing_site?.planet
	if(!owns_landing_hold || QDELETED(planet) || orbital_shuttle.landing_site != landing_site || orbital_shuttle.is_docked() || orbital_shuttle.star_system != planet.star_system || orbital_shuttle.shuttle_port.mode != SHUTTLE_IDLE)
		to_chat(user, span_warning("Shuttle is unavailable or outside landing range."))
		qdel(my_port, TRUE)
		my_port = null
		return

	to_chat(user, span_notice("Initiating landing at designated coordinates..."))

	descending = TRUE
	var/obj/docking_port/stationary/berth = my_port
	// After committing the berth the pilot watches the approach from the ship.
	remove_eye_control(user)
	var/ready_to_land = orbital_shuttle.play_planet_descent(berth)
	if(QDELETED(src))
		return
	descending = FALSE
	if(!ready_to_land || !owns_landing_hold)
		finish_landing_control(user)
		return
	var/docking_result = orbital_shuttle.shuttle_port.initiate_docking(berth)
	if(QDELETED(orbital_shuttle))
		finish_landing_control(user)
		return

	if(docking_result != DOCKING_SUCCESS)
		to_chat(user, span_warning("ERROR: Landing failed! Error code: [docking_result]"))
		qdel(my_port, TRUE)
		my_port = null
		finish_landing_control(user)
		return

	docking_initiated = TRUE

	orbital_shuttle.update_planet_landing_position()
	orbital_shuttle.set_docked_at(planet)
	orbital_shuttle.play_planet_touchdown()
	orbital_shuttle.clear_pending_target()
	orbital_shuttle.reset_flight_state()

	to_chat(user, span_boldnotice("Landing successful! Welcome to [landing_site.name]."))
	finish_landing_control(user)

/obj/machinery/computer/camera_advanced/shuttle_docker/orbital/remove_eye_control(mob/living/user)
	. = ..()
	if(!descending)
		finish_landing_control(user)

/obj/machinery/computer/camera_advanced/shuttle_docker/orbital/proc/finish_landing_control(mob/living/user)
	release_landing_hold()
	if(!docking_initiated && user)
		to_chat(user, span_notice("Landing procedure cancelled."))

	if(flight_console && !QDELETED(flight_console) && user?.client)
		flight_console.ui_interact(user)

	QDEL_IN(src, 1 SECONDS)

/obj/machinery/computer/camera_advanced/shuttle_docker/orbital/proc/release_landing_hold()
	if(!owns_landing_hold)
		return
	owns_landing_hold = FALSE
	var/datum/orbital_object/shuttle/shuttle = flight_console?.controlled_shuttle
	if(!QDELETED(shuttle) && shuttle.landing_site == landing_site)
		shuttle.end_planet_landing(docking_initiated ? null : "Landing cancelled")

/obj/machinery/computer/camera_advanced/shuttle_docker/orbital/proc/launch(mob/user, obj/machinery/computer/shuttle_flight/console, datum/planet_landing_site/site)
	if(!user?.client || !console?.controlled_shuttle?.shuttle_port || !site?.landing_level)
		return FALSE

	flight_console = console
	landing_site = site
	shuttle_port = console.controlled_shuttle.shuttle_port
	shuttleId = shuttle_port.shuttle_id
	shuttlePortId = "[shuttleId]_orbital_landing"
	z_lock = list(site.landing_level.z_value)
	var/turf/start_loc
	for(var/obj/docking_port/stationary/dock as anything in site.berths)
		if(QDELETED(dock))
			continue
		if(!start_loc)
			start_loc = get_turf(dock)
		if(dock.shuttle_id)
			add_jumpable_port(dock.shuttle_id)
	if(!start_loc || !CreateEye())
		to_chat(user, span_warning("Failed to initialize the landing camera."))
		return FALSE

	SStgui.close_user_uis(user, console)
	give_eye_control(user)
	eyeobj.setLoc(start_loc, TRUE)
	owns_landing_hold = TRUE

	to_chat(user, span_notice("Navigation camera active over [site.name]."))
	to_chat(user, span_info("Use the Place action to designate a landing zone."))
	to_chat(user, span_info("Green = clear, Red = blocked. Use Rotate to align your shuttle."))

	return TRUE

// Кастомный глаз камеры, который блокирует выход за края карты
/mob/eye/camera/remote/shuttle_docker/orbital
	use_visibility = FALSE

/mob/eye/camera/remote/shuttle_docker/orbital/setLoc(turf/destination, force_update = FALSE)
	var/obj/machinery/computer/camera_advanced/shuttle_docker/orbital/docker = origin_ref?.resolve()
	if(!docker?.landing_site?.landing_level || destination?.get_virtual_level() != docker.landing_site.landing_level || istype(destination, /turf/closed/indestructible/edge))
		return FALSE
	return ..()
