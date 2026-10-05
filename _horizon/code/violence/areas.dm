/area/violence
	name = "Насилие"
	icon_state = "yellow"
	requires_power = FALSE
	static_lighting = FALSE
	base_lighting_color = COLOR_LIGHT_GRAYISH_RED
	base_lighting_alpha = 255
	default_gravity = STANDARD_GRAVITY
	flags_1 = NONE

// оверрайт прока для правильного вывода темы
/area/violence/Entered(atom/movable/arrived, area/old_area)
	set waitfor = FALSE
	SEND_SIGNAL(src, COMSIG_AREA_ENTERED, arrived, old_area)
	if(!LAZYACCESS(arrived.important_recursive_contents, RECURSIVE_CONTENTS_AREA_SENSITIVE))
		return
	for(var/atom/movable/recipient as anything in arrived.important_recursive_contents[RECURSIVE_CONTENTS_AREA_SENSITIVE])
		SEND_SIGNAL(recipient, COMSIG_ENTER_AREA, src)

	if(!isliving(arrived))
		return

	var/mob/living/L = arrived
	if(!L.ckey)
		return

	// L?.hud_used?.update_parallax_pref(L) // Не уверен в том что теперь нужно

	var/S
	switch(SSviolence.theme)
		if(VIOLENCE_THEME_STD)
			switch(SSviolence.current_round)
				if(1 to 2)
					S = '_horizon/sound/violence/battle_small.ogg'
				if(3 to 5)
					S = '_horizon/sound/violence/battle_mid.ogg'
				if(6 to 8)
					S = '_horizon/sound/violence/battle_hi.ogg'
				if(9 to 10)
					S = '_horizon/sound/violence/battle_fuck.ogg'
		if(VIOLENCE_THEME_HOTLINE)
			switch(SSviolence.current_round)
				if(1)
					S = '_horizon/sound/violence/hotline1.ogg'
				if(2)
					S = '_horizon/sound/violence/hotline2.ogg'
				if(3)
					S = '_horizon/sound/violence/hotline3.ogg'
				if(4)
					S = '_horizon/sound/violence/hotline4.ogg'
				if(5)
					S = '_horizon/sound/violence/hotline5.ogg'
				if(6)
					S = '_horizon/sound/violence/hotline6.ogg'
				if(7)
					S = '_horizon/sound/violence/hotline7.ogg'
				if(8)
					S = '_horizon/sound/violence/hotline8.ogg'
				if(9)
					S = '_horizon/sound/violence/hotline9.ogg'
				if(10)
					S = '_horizon/sound/violence/hotline10.ogg'
		if(VIOLENCE_THEME_CYBER)
			switch(SSviolence.current_round)
				if(1 to 2)
					S = '_horizon/sound/violence/cyberjockey.ogg'
				if(3 to 4)
					S = '_horizon/sound/violence/hn1.ogg'
				if(5 to 6)
					S = '_horizon/sound/violence/hn2.ogg'
				if(7 to 8)
					S = '_horizon/sound/violence/hn3.ogg'
				if(9 to 10)
					S = '_horizon/sound/violence/hn4.ogg'
		if(VIOLENCE_THEME_WARFARE)
			switch(SSviolence.current_round)
				if(1 to 2)
					S = '_horizon/sound/violence/tar1.ogg'
				if(3 to 4)
					S = '_horizon/sound/violence/tar2.ogg'
				if(5 to 6)
					S = '_horizon/sound/violence/tar3.ogg'
				if(7 to 8)
					S = '_horizon/sound/violence/tar4.ogg'
				if(9 to 10)
					S = '_horizon/sound/violence/tar5.ogg'

	if(S)
		SEND_SOUND(L, sound(S, repeat = 1, wait = 0, volume = 10, channel = CHANNEL_EVENT_MUSIC))
