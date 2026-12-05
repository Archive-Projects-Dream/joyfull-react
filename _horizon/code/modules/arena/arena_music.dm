/// Arena soundtrack state. CHANNEL_ARENA_MUSIC_ALT is an internal crossfade channel;
/// both channels use the single "Arena Music" volume-mixer slider.
/datum/controller/subsystem/arena
	var/music_phase
	var/music_track_file
	var/music_track_title
	var/music_track_started = 0
	var/music_track_duration = 0
	var/music_channel = CHANNEL_ARENA_MUSIC
	var/previous_music_file
	var/previous_music_started = 0
	var/previous_music_channel
	var/music_transition_start = 0
	var/music_transition_end = 0
	var/music_revision = 0
	var/last_music_file

/datum/controller/subsystem/arena/proc/get_music_phase()
	if(!match)
		return round_number ? ARENA_MUSIC_PHASE_HUB : ARENA_MUSIC_PHASE_LOBBY
	if(match.stage == ARENA_STAGE_ACTIVE)
		return ARENA_MUSIC_PHASE_COMBAT
	return ARENA_MUSIC_PHASE_HUB

/// Playlists are grouped by both the round phase and the selected map mode.
/datum/controller/subsystem/arena/proc/get_music_playlist(phase)
	if(phase == ARENA_MUSIC_PHASE_LOBBY) // Лобби
		return list(
			list("file" = "_horizon/sound/music/Main Menu - Lobby/rp0.ogg", "title" = "RP-0"),
			list("file" = "_horizon/sound/music/Main Menu - Lobby/stingen1.ogg", "title" = "Stingen 1"),
		)
	if(phase == ARENA_MUSIC_PHASE_HUB) // Хаб
		return list(
			list("file" = "_horizon/sound/music/Hub - Rellax/Depth of the Void (Deep Sky Derelicts).ogg", "title" = "Depth of the Void (Deep Sky Derelicts)"),
			list("file" = "_horizon/sound/music/Hub - Rellax/Heynong Man.ogg", "title" = "Heynong Man (DEADBOLT)"),
			list("file" = "_horizon/sound/music/Hub - Rellax/knocknock.ogg", "title" = "Knocknock (DEADBOLT)"),
			list("file" = "_horizon/sound/music/Hub - Rellax/Thrill of the Ascent (Dungeon of the Endless).ogg", "title" = "Thrill of the Ascent (Dungeon of the Endless)"),
			list("file" = "_horizon/sound/music/Hub - Rellax/converter.ogg", "title" = "Converter (Mega Drive)"),
			list("file" = "_horizon/sound/music/Hub - Rellax/sevenfortyfour - FTL Remix Project - 13 Oxygen Critical (Lanius).ogg", "title" = "Oxygen Critical (FTL Remix Project)"),
			list("file" = "_horizon/sound/music/Hub - Rellax/Training Ground.ogg", "title" = "Training Ground (Sanabi)"),
			list("file" = "_horizon/sound/music/Hub - Rellax/Unethical Experiments.ogg", "title" = "Unethical Experiments (Casualties Unknown)")
		)
	if(match?.template.mode == ARENA_MODE_CTF) // CTF
		return list(
			list("file" = "_horizon/sound/music/Combat - Round/Castle_Crashers_All_for_One_and_One_for_All_OC_ReMix.ogg", "title" = "All for One and One for All - (Castle Crashers - OC ReMix)"),
			list("file" = "_horizon/sound/music/Combat - Round/ThunderZone-v2.ogg", "title" = "Thunderzone 2 (Waterflame)"),
			list("file" = "_horizon/sound/music/Combat - Round/killingpool.ogg", "title" = "Killing Pool (Fixions)"),
			list("file" = "_horizon/sound/music/Combat - Round/sanabi.ogg", "title" = "The Long Voyage (Sanabi)"), // Санаби боевой бот
			list("file" = "_horizon/sound/music/Combat - Round/selectedfaces.ogg", "title" = "Selected Faces (Gesaffelstein)"),
			list("file" = "_horizon/sound/music/Combat - Round/Madness-Combat-7-OST-Full.ogg", "title" = "Full Force (Madness Combat 7)"),
		) // После DM
	return list(
		list("file" = "_horizon/sound/music/Combat - Round/EndRound - New Beggining - WBA.ogg", "title" = "New Beginning (WBA)"),
		list("file" = "_horizon/sound/music/Combat - Round/Rise.ogg", "title" = "Rise of the Centaur (Fixions)"),
		list("file" = "_horizon/sound/music/Combat - Round/Look Behind The Watery Shadows.ogg", "title" = "Look Behind The Watery Shadows (DEADBOLT)"),
		list("file" = "_horizon/sound/music/Combat - Round/netflixandkill.ogg", "title" = "Netflix and Kill (Locknar)"),
		list("file" = "_horizon/sound/music/Combat - Round/Through the Clouds Part.ogg", "title" = "Through the Clouds Part (Sanabi)"),
		list("file" = "_horizon/sound/music/Combat - Round/Through the Clouds Part 2.ogg", "title" = "Through the Clouds Part 2 (Sanabi)"),
	)

/datum/controller/subsystem/arena/proc/pick_music_track(phase)
	var/list/playlist = get_music_playlist(phase)
	if(!length(playlist))
		return null
	var/list/choices = list()
	for(var/list/candidate as anything in playlist)
		if(candidate["file"] != last_music_file)
			choices += list(candidate)
	if(!length(choices))
		choices = playlist
	return pick(choices)

/datum/controller/subsystem/arena/proc/get_music_duration(file_path)
	if(!RUST_G)
		return 3 MINUTES
	var/duration = SSsounds.get_sound_length(file_path)
	return duration > 0 ? duration : 3 MINUTES

/datum/controller/subsystem/arena/proc/get_music_volume(client/listener, base_volume)
	. = calculate_mixed_volume(listener, base_volume, CHANNEL_ARENA_MUSIC)
	var/list/channel_settings = listener?.prefs?.channel_volume
	var/lobby_music_volume
	if(channel_settings)
		lobby_music_volume = channel_settings["[CHANNEL_LOBBYMUSIC]"]
	if(!isnull(lobby_music_volume))
		. *= lobby_music_volume * 0.01

/datum/controller/subsystem/arena/proc/play_music_sound(client/listener, file_path, channel, base_volume, offset = 0)
	if(!listener || !file_path)
		return
	var/final_volume = get_music_volume(listener, base_volume)
	if(final_volume <= 0)
		return
	var/sound/track = sound(file_path, repeat = 0, wait = 0, volume = final_volume, channel = channel)
	if(offset > 0)
		track.offset = offset
	SEND_SOUND(listener, track)

/datum/controller/subsystem/arena/proc/update_music_channel_volume(client/listener, channel, base_volume)
	if(!listener || !channel)
		return
	var/final_volume = get_music_volume(listener, base_volume)
	var/sound/volume_update = sound(null, repeat = 0, wait = 0, volume = final_volume, channel = channel)
	volume_update.status = SOUND_UPDATE
	SEND_SOUND(listener, volume_update)

/datum/controller/subsystem/arena/proc/stop_music_channels(client/listener)
	if(!listener)
		return
	if(listener.mob)
		listener.mob.stop_sound_channel(CHANNEL_ARENA_MUSIC)
		listener.mob.stop_sound_channel(CHANNEL_ARENA_MUSIC_ALT)
	else
		SEND_SOUND(listener, sound(null, repeat = 0, wait = 0, channel = CHANNEL_ARENA_MUSIC))
		SEND_SOUND(listener, sound(null, repeat = 0, wait = 0, channel = CHANNEL_ARENA_MUSIC_ALT))

/// Synchronizes a client to the current track, including its position and any active crossfade.
/// Muting the Arena Music mixer channel stops only this soundtrack and hides its chat notification.
/datum/controller/subsystem/arena/proc/sync_music_client(client/listener, force = FALSE)
	if(!listener || !music_track_file)
		return
	var/audible_volume = get_music_volume(listener, ARENA_MUSIC_BASE_VOLUME)
	if(audible_volume <= 0)
		stop_music_channels(listener)
		listener.arena_music_revision = music_revision
		listener.arena_music_notified_track = null
		return
	if(!force && listener.arena_music_revision == music_revision)
		return

	if(music_transition_end > world.time && previous_music_file && previous_music_channel)
		var/progress = clamp((world.time - music_transition_start) / (music_transition_end - music_transition_start), 0, 1)
		var/old_offset = max(0, world.time - previous_music_started) / (1 SECONDS)
		var/new_offset = max(0, world.time - music_track_started) / (1 SECONDS)
		play_music_sound(listener, previous_music_file, previous_music_channel, ARENA_MUSIC_BASE_VOLUME * max(0.01, 1 - progress), old_offset)
		play_music_sound(listener, music_track_file, music_channel, ARENA_MUSIC_BASE_VOLUME * max(0.01, progress), new_offset)
	else
		stop_music_channels(listener)
		var/offset = max(0, world.time - music_track_started) / (1 SECONDS)
		play_music_sound(listener, music_track_file, music_channel, ARENA_MUSIC_BASE_VOLUME, offset)

	listener.arena_music_revision = music_revision
	if(listener.arena_music_notified_track != music_track_title)
		if(listener.mob)
			to_chat(listener.mob, span_info("♪ Now playing: [music_track_title]"), type = MESSAGE_TYPE_INFO)
		listener.arena_music_notified_track = music_track_title

/datum/controller/subsystem/arena/proc/finish_music_transition()
	if(!music_transition_end)
		return
	for(var/client/listener as anything in GLOB.clients)
		if(previous_music_channel && listener.mob)
			listener.mob.stop_sound_channel(previous_music_channel)
	previous_music_file = null
	previous_music_started = 0
	previous_music_channel = null
	music_transition_start = 0
	music_transition_end = 0

/// Smoothly fades the old track out while fading the next one in.
/datum/controller/subsystem/arena/proc/update_music_fade()
	if(!music_transition_end || !previous_music_channel)
		return
	var/fade_duration = max(1, music_transition_end - music_transition_start)
	var/progress = clamp((world.time - music_transition_start) / fade_duration, 0, 1)
	for(var/client/listener as anything in GLOB.clients)
		if(get_music_volume(listener, ARENA_MUSIC_BASE_VOLUME) <= 0)
			continue
		if(listener.arena_music_revision != music_revision)
			sync_music_client(listener)
		else
			update_music_channel_volume(listener, previous_music_channel, ARENA_MUSIC_BASE_VOLUME * (1 - progress))
			update_music_channel_volume(listener, music_channel, ARENA_MUSIC_BASE_VOLUME * progress)
	if(world.time >= music_transition_end)
		finish_music_transition()
		return
	addtimer(CALLBACK(src, PROC_REF(update_music_fade)), 0.5 SECONDS, TIMER_UNIQUE | TIMER_OVERRIDE)

/datum/controller/subsystem/arena/proc/start_music_track(list/track, phase)
	if(!track)
		return
	if(music_transition_end)
		finish_music_transition()
	if(track["file"] == music_track_file)
		music_phase = phase
		return

	if(!music_track_file)
		music_phase = phase
		music_track_file = track["file"]
		music_track_title = track["title"]
		music_track_started = world.time
		music_track_duration = get_music_duration(music_track_file)
		music_channel = CHANNEL_ARENA_MUSIC
		last_music_file = music_track_file
		music_revision++
		for(var/client/listener as anything in GLOB.clients)
			sync_music_client(listener, TRUE)
		return

	previous_music_file = music_track_file
	previous_music_started = music_track_started
	previous_music_channel = music_channel
	music_channel = music_channel == CHANNEL_ARENA_MUSIC ? CHANNEL_ARENA_MUSIC_ALT : CHANNEL_ARENA_MUSIC
	music_phase = phase
	music_track_file = track["file"]
	music_track_title = track["title"]
	music_track_started = world.time
	music_track_duration = get_music_duration(music_track_file)
	last_music_file = music_track_file
	music_transition_start = world.time
	music_transition_end = world.time + min(ARENA_MUSIC_CROSSFADE_TIME, max(5, round(music_track_duration / 4)))
	music_revision++
	for(var/client/listener as anything in GLOB.clients)
		sync_music_client(listener, TRUE)
	update_music_fade()

/datum/controller/subsystem/arena/proc/process_music()
	if(!mode_active)
		return
	var/phase = get_music_phase()
	if(!music_track_file || phase != music_phase)
		start_music_track(pick_music_track(phase), phase)
	else if(!music_transition_end)
		var/fade_duration = min(ARENA_MUSIC_CROSSFADE_TIME, max(5, round(music_track_duration / 4)))
		if(world.time >= music_track_started + music_track_duration - fade_duration)
			start_music_track(pick_music_track(phase), phase)

	for(var/client/listener as anything in GLOB.clients)
		if(listener.arena_music_revision != music_revision)
			sync_music_client(listener)
