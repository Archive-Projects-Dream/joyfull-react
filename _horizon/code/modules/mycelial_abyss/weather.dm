// =============================================================================
// SPORE SQUALL — MYCELIAL ABYSS SURFACE WEATHER (Z3 Canopy Shelf; Z2/Z1 Sheltered)
// =============================================================================

/// Bioluminescent spore wind sweeping the Z3 Canopy Shelf.
/// Underground Root Terraces (Z2) and Mycelial Abyss (Z1) are outdoors = FALSE and
/// automatically shelter crews; masks, internals, or a Spore-Filter Poultice also protect.
/datum/weather/spore_squall
	name = "spore squall"
	desc = "Dense clouds of luminous airborne spores sweep across the canopy."

	telegraph_message = span_warning("A warm wind rises across the canopy. Glowing spores begin drifting past.")
	telegraph_duration = 30 SECONDS
	telegraph_overlay = "spore_squall_low"
	telegraph_sound = 'sound/mycelial_abyss/squall_telegraph.ogg'
	telegraph_sound_vol = 60

	weather_message = span_userdanger("<i>A dense squall of glowing spores sweeps the canopy! Get underground, board the ship, or mask up!</i>")
	weather_duration_lower = 1 MINUTES
	weather_duration_upper = 2 MINUTES
	weather_overlay = "spore_squall_high"
	weather_sound = 'sound/mycelial_abyss/squall_loop.ogg'

	end_message = span_notice("The glowing spore gusts thin out and settle back into the moss.")
	end_duration = 20 SECONDS
	end_overlay = "spore_squall_low"
	end_sound = 'sound/mycelial_abyss/squall_end.ogg'
	end_sound_vol = 55

	area_type = /area/planet
	target_trait = ZTRAIT_SPORE_SQUALL
	immunity_type = TRAIT_SPORE_SQUALL_IMMUNE
	probability = 90
	weather_color = null
	use_glow = TRUE

	// Surface (outdoors = TRUE) only -> Z2 Root Terraces & Z1 Abyss are sheltered automatically.
	weather_flags = (WEATHER_MOBS | WEATHER_BAROMETER)
	protected_areas = list()

/// Use our modular Spore Squall sprite sheet instead of editing upstream weather_effects.dmi.
/datum/weather/spore_squall/generate_overlay_cache()
        if(stage == END_STAGE)
                return list()

        var/weather_state = ""
        switch(stage)
                if(STARTUP_STAGE)
                        weather_state = telegraph_overlay
                if(MAIN_STAGE)
                        weather_state = weather_overlay
                if(WIND_DOWN_STAGE)
                        weather_state = end_overlay
        if(!weather_state)
                return list()

        var/list/gen_overlay_cache = list()
        for(var/offset in 0 to SSmapping.max_plane_offset)
                if(use_glow)
                        var/mutable_appearance/glow_overlay = mutable_appearance(
                                'icons/mycelial_abyss/effects/spore_squall.dmi',
                                weather_state,
                                overlay_layer,
                                null,
                                WEATHER_GLOW_PLANE,
                                100 / 255 * weather_alpha,
                                offset_const = offset,
                        )
                        glow_overlay.color = weather_color
                        gen_overlay_cache += glow_overlay

                for(var/overlay_plane in overlay_planes)
                        var/mutable_appearance/base_overlay = mutable_appearance(
                                'icons/mycelial_abyss/effects/spore_squall.dmi',
                                weather_state,
                                overlay_layer,
                                plane = overlay_plane,
                                alpha = weather_alpha,
                                offset_const = offset,
                        )
                        base_overlay.color = weather_color
                        gen_overlay_cache += base_overlay

        return gen_overlay_cache

/datum/weather/spore_squall/recursive_weather_protection_check(atom/to_check)
	. = ..()
	if(.)
		return TRUE
	if(isliving(to_check) && is_spore_protected_mob(to_check))
		return TRUE
	return FALSE

/datum/weather/spore_squall/weather_act_mob(mob/living/victim)
	if(is_spore_protected_mob(victim))
		return
	victim.adjustToxLoss(1.25)
	if(iscarbon(victim))
		var/mob/living/carbon/carbon_victim = victim
		carbon_victim.reagents?.add_reagent(/datum/reagent/mycelial_spore_haze, 1.5)
		carbon_victim.set_eye_blur_if_lower(2.5 SECONDS)
	return ..()
