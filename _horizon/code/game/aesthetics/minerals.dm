/turf/closed/mineral
	icon_state = "wall"

/turf/closed/mineral/random
	icon = '_horizon/icons/turf/walls/rock/generic_rock.dmi'
	transform = TRANSLATE_MATRIX(-4, -4)
	blend_turfs = list(/turf/closed/mineral/random, /turf/closed/mineral/gibtonite)
	noblend_turfs = list()

/turf/closed/mineral/gibtonite
	transform = TRANSLATE_MATRIX(-4, -4)
	blend_turfs = list(/turf/closed/mineral/random, /turf/closed/mineral/gibtonite)
	noblend_turfs = list()

/turf/closed/mineral/random/low_chance
	icon = '_horizon/icons/turf/walls/rock/generic_rock.dmi'

// MARK: Show / Ice
/turf/closed/mineral/random/snow
	icon = '_horizon/icons/turf/walls/rock/mountain_rock.dmi'

/turf/closed/mineral/ice
	icon = '_horizon/icons/turf/walls/rock/ice_rock.dmi'

/turf/closed/mineral/random/labormineral/ice
	icon = '_horizon/icons/turf/walls/rock/ice_rock.dmi'

/turf/closed/mineral/iron/ice
	icon = '_horizon/icons/turf/walls/rock/ice_rock.dmi'

/turf/closed/mineral/plasma/ice
	icon = '_horizon/icons/turf/walls/rock/ice_rock.dmi'

/turf/closed/mineral/gibtonite/ice
	icon = '_horizon/icons/turf/walls/rock/ice_rock.dmi'

// MARK: Sand / Whitesands
/turf/closed/mineral/random/desert
	icon = '_horizon/icons/turf/walls/rock/desert_rock.dmi'

/turf/closed/mineral/iron/whitesands
	icon = '_horizon/icons/turf/walls/rock/sand_rock.dmi'

/turf/closed/mineral/uranium/whitesands
	icon = '_horizon/icons/turf/walls/rock/sand_rock.dmi'

/turf/closed/mineral/diamond/whitesands
	icon = '_horizon/icons/turf/walls/rock/sand_rock.dmi'

/turf/closed/mineral/plasma/whitesands
	icon = '_horizon/icons/turf/walls/rock/sand_rock.dmi'

/turf/closed/mineral/bscrystal/whitesands
	icon = '_horizon/icons/turf/walls/rock/sand_rock.dmi'

/turf/closed/mineral/gibtonite/whitesands
	icon = '_horizon/icons/turf/walls/rock/sand_rock.dmi'

/turf/closed/mineral/random/whitesands
	icon = '_horizon/icons/turf/walls/rock/sand_rock.dmi'

/turf/closed/mineral/random/high_chance/whitesands
	icon = '_horizon/icons/turf/walls/rock/sand_rock.dmi'

/turf/closed/mineral/random/labormineral/whitesands
	icon = '_horizon/icons/turf/walls/rock/sand_rock.dmi'

// MARK: Jungle
/turf/closed/mineral/random/jungle
	icon = '_horizon/icons/turf/walls/rock/jungle_rock.dmi'

/turf/closed/mineral/random/jungle/polluted
	icon = '_horizon/icons/turf/walls/rock/jungle_rock.dmi'

// MARK: Rock
/turf/closed/mineral/random/rockplanet
	icon = '_horizon/icons/turf/walls/rock/grey_rock.dmi'

/turf/closed/mineral/gibtonite/rockplanet
	icon = '_horizon/icons/turf/walls/rock/grey_rock.dmi'

// MARK: Waste
/turf/closed/mineral/random/wasteplanet
	icon = '_horizon/icons/turf/walls/rock/waste_rock.dmi'

// MARK: Shrouded
/turf/closed/mineral/random/shrouded
	icon = '_horizon/icons/turf/walls/rock/shrouded_rock.dmi'

// MARK: Moon
/turf/closed/mineral/random/moon
	icon = '_horizon/icons/turf/walls/rock/moon_rock.dmi'

// MARK: Volcanic
/turf/closed/mineral/random/volcanic
	icon = '_horizon/icons/turf/walls/rock/volcanic_rock.dmi'

/turf/closed/mineral/random/high_chance/volcanic
	icon = '_horizon/icons/turf/walls/rock/volcanic_rock.dmi'

/turf/closed/mineral/random/labormineral/volcanic
	icon = '_horizon/icons/turf/walls/rock/volcanic_rock.dmi'

/turf/closed/mineral/iron/volcanic
	icon = '_horizon/icons/turf/walls/rock/volcanic_rock.dmi'

/turf/closed/mineral/uranium/volcanic
	icon = '_horizon/icons/turf/walls/rock/volcanic_rock.dmi'

/turf/closed/mineral/diamond/volcanic
	icon = '_horizon/icons/turf/walls/rock/volcanic_rock.dmi'

/turf/closed/mineral/gold/volcanic
	icon = '_horizon/icons/turf/walls/rock/volcanic_rock.dmi'

/turf/closed/mineral/silver/volcanic
	icon = '_horizon/icons/turf/walls/rock/volcanic_rock.dmi'

/turf/closed/mineral/titanium/volcanic
	icon = '_horizon/icons/turf/walls/rock/volcanic_rock.dmi'

/turf/closed/mineral/plasma/volcanic
	icon = '_horizon/icons/turf/walls/rock/volcanic_rock.dmi'

/turf/closed/mineral/bananium/volcanic
	icon = '_horizon/icons/turf/walls/rock/volcanic_rock.dmi'

/turf/closed/mineral/bscrystal/volcanic
	icon = '_horizon/icons/turf/walls/rock/volcanic_rock.dmi'

/turf/closed/mineral/gibtonite/volcanic
	icon = '_horizon/icons/turf/walls/rock/volcanic_rock.dmi'

// Red
/turf/closed/mineral/random/volcanic/red_rock
	icon = '_horizon/icons/turf/walls/rock/mars_rock.dmi'

/turf/closed/mineral/gibtonite/volcanic/red_rock
	icon = '_horizon/icons/turf/walls/rock/mars_rock.dmi'

// Black
/turf/closed/mineral/random/volcanic/shale
	icon = '_horizon/icons/turf/walls/rock/blackstone_rock.dmi'

/turf/closed/mineral/gibtonite/volcanic/shale
	icon = '_horizon/icons/turf/walls/rock/blackstone_rock.dmi'

// ============================================================================
// MARK: MINERAL WALLS
// ============================================================================

/// Lunar rock: titanium-rich, airless pockets behind it.
/turf/closed/mineral/random/moon
	name = "moonrock wall"
	defer_change = TRUE
	turf_type = /turf/open/misc/asteroid/moon
	baseturfs = /turf/open/misc/asteroid/moon
	initial_gas_mix = AIRLESS_ATMOS
	wall_icon_state = "rock"

/turf/closed/mineral/random/moon/mineral_chances()
	return list(
		/obj/item/stack/ore/iron = 25,
		/obj/item/stack/ore/titanium = 15,
		/obj/item/stack/ore/silver = 8,
		/obj/item/stack/ore/gold = 5,
		/obj/item/stack/ore/uranium = 3,
		/obj/item/stack/ore/bluespace_crystal = 1,
	)

/// Dense packed sand of shrouded worlds; hides uranium and plasma.
/turf/closed/mineral/random/shrouded
	name = "packed sand wall"
	defer_change = TRUE
	turf_type = /turf/open/misc/asteroid/shrouded
	baseturfs = /turf/open/misc/asteroid/shrouded
	initial_gas_mix = "o2=14;n2=82;co2=4;TEMP=248.15"
	wall_icon_state = "rock"

/turf/closed/mineral/random/shrouded/mineral_chances()
	return list(
		/obj/item/stack/ore/uranium = 15,
		/obj/item/stack/ore/plasma = 12,
		/obj/item/stack/ore/iron = 20,
		/obj/item/stack/ore/titanium = 6,
		/obj/item/stack/ore/gold = 5,
		/obj/item/stack/ore/bluespace_crystal = 2,
	)

/// Saturated rock of the aqua worlds; floods reveal water, not air.
/turf/closed/mineral/random/waterplanet
	name = "waterlogged rock"
	defer_change = TRUE
	turf_type = /turf/open/misc/asteroid/wateryrock
	baseturfs = /turf/open/misc/asteroid/wateryrock
	initial_gas_mix = "o2=22;n2=82;TEMP=255.37"
	wall_icon_state = "wateryrock"

/turf/closed/mineral/random/waterplanet/mineral_chances()
	return list(
		/obj/item/stack/ore/iron = 25,
		/obj/item/stack/ore/plasma = 15,
		/obj/item/stack/ore/titanium = 6,
		/obj/item/stack/ore/gold = 5,
		/obj/item/stack/ore/uranium = 4,
		/obj/item/stack/ore/bluespace_crystal = 1,
	)
