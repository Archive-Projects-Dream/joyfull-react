// MARK: Equipment at the beacon
// In the CTF rounds the class is not chosen in the menu: the team's beacon (the CTF controller) offers it, alive or as a ghost waiting for the respawn.

/obj/machinery/ctf/spawner/attack_hand(mob/living/user, list/modifiers)
	if(SSarena.mode_active)
		select_arena_loadout(user)
		return TRUE
	return ..()

/obj/machinery/ctf/spawner/proc/select_arena_loadout(mob/user)
	if(!SSarena.mode_active || !user?.client)
		return FALSE
	var/datum/arena_player/player = SSarena.get_player(user.ckey)
	if(!player || arena_ctf_team(player.team) != team)
		to_chat(user, span_warning("Pick your equipment at the beacon of your own team."), type = MESSAGE_TYPE_INFO)
		return FALSE
	var/list/choices = list()
	var/list/class_ids = list()
	for(var/class_id in SSarena.class_names)
		var/class_name = SSarena.class_names[class_id]
		var/datum/outfit/arena/class = arena_class_outfit(class_id, player.team)
		var/datum/radial_menu_choice/option = new
		option.image = image(icon = initial(class.icon), icon_state = initial(class.icon_state))
		option.info = span_boldnotice("[initial(class.class_description)]")
		choices[class_name] = option
		class_ids[class_name] = class_id
	var/choice = show_radial_menu(user, src, choices, require_near = TRUE, radius = 38)
	if(!choice || QDELETED(src) || QDELETED(user) || !SSarena.mode_active || SSarena.get_player(user.ckey) != player)
		return FALSE
	if(isobserver(user))
		player.class = class_ids[choice]
		to_chat(user, span_notice("You will respawn with [choice]."), type = MESSAGE_TYPE_INFO)
		return TRUE
	if(player.body != user || user.stat == DEAD)
		return FALSE
	if(locate(/obj/item/ctf_flag) in user.get_all_contents())
		to_chat(user, span_warning("Drop the flag first."), type = MESSAGE_TYPE_INFO)
		return FALSE
	player.class = class_ids[choice]
	SSarena.match?.change_class(player)
	to_chat(user, span_notice("You take the [choice] equipment."), type = MESSAGE_TYPE_INFO)
	return TRUE

// MARK: Respawn countdown
/// Shown to a dead CTF player until they respawn.
/atom/movable/screen/arena_respawn_timer
	name = "Respawn"
	screen_loc = "CENTER:-140,TOP:-96"
	maptext_width = 340
	maptext_height = 32
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	layer = SCREENTIP_LAYER

/atom/movable/screen/arena_respawn_timer/proc/set_remaining(seconds_left)
	var/text = seconds_left > 0 ? "Возрождение через [seconds_left] с" : "Возрождение..."
	maptext = MAPTEXT_PIXELLARI("<center>[text]</center>")

/datum/controller/subsystem/arena/proc/start_ctf_respawn_timer(ckey, respawn_at)
	if(!ckey)
		return
	ctf_respawn_end_times[ckey] = respawn_at
	update_ctf_respawn_timers()

/datum/controller/subsystem/arena/proc/clear_ctf_respawn_timer(ckey)
	ctf_respawn_end_times -= ckey
	var/atom/movable/screen/arena_respawn_timer/timer = ctf_respawn_screens[ckey]
	if(!timer)
		return
	var/client/player_client = GLOB.directory[ckey]
	if(player_client)
		player_client.screen -= timer
	ctf_respawn_screens -= ckey
	qdel(timer)

/datum/controller/subsystem/arena/proc/clear_all_ctf_respawn_timers()
	for(var/ckey in ctf_respawn_end_times.Copy())
		clear_ctf_respawn_timer(ckey)

/datum/controller/subsystem/arena/proc/update_ctf_respawn_timers()
	for(var/ckey in ctf_respawn_end_times)
		var/client/player_client = GLOB.directory[ckey]
		if(!player_client)
			continue
		var/atom/movable/screen/arena_respawn_timer/timer = ctf_respawn_screens[ckey]
		if(!timer)
			timer = new
			ctf_respawn_screens[ckey] = timer
		player_client.screen |= timer
		timer.set_remaining(max(0, round((ctf_respawn_end_times[ckey] - world.time) / 10, 1)))
