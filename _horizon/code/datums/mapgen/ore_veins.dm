/**
 * # Ore Veins
 *
 * Deep subsurface ore deposits for drill missions and exploration. Unlike
 * plain mineral walls a vein keeps yielding while a drill works it, and
 * defends itself by opening bug breaches around the drill site.
 */

GLOBAL_LIST_EMPTY(ore_veins)

// ============================================================================
// MARK: BASE VEIN
// ============================================================================

/obj/structure/vein
	name = "ore vein"
	desc = "A mostly subsurface ore deposit."
	icon = 'icons/obj/mining_zones/terrain.dmi'
	icon_state = "geyser"
	anchored = TRUE
	layer = LOW_ITEM_LAYER
	move_resist = INFINITY
	resistance_flags = INDESTRUCTIBLE | LAVA_PROOF | FIRE_PROOF | UNACIDABLE | ACID_PROOF

	/// Can a mining scanner locate this vein?
	var/detectable = TRUE

	/// How many ore lodes we have.
	var/mining_charges = 6
	/// How much to vary lodes by on init, + or - base.
	var/mining_charge_variance = 2
	/// Difficulty class - 1 to 4, with 4 being setpiece-only. Determines number of spawns and ore yields.
	var/vein_class = 1
	/// Weighted list of ores to pick to spawn in a vein.
	var/list/ore_list = list(
		/obj/item/stack/ore/iron = 20,
		/obj/item/stack/ore/plasma = 20)
	/// Rolled vein contents.
	var/list/vein_contents = list()
	var/drop_rate_amount_min = 15
	var/drop_rate_amount_max = 20
	var/ore_types_min = 1
	var/ore_types_max = 1

	// MOB SPAWNING
	/// How many mobs EACH spawner is allowed to have out at once.
	var/max_mobs = 3
	/// Time between spawns.
	var/spawn_time = 10 SECONDS
	/// Weighted list of mobs to roll from.
	var/list/mob_types = list(
		/mob/living/basic/mining/goliath = 60,
		/mob/living/basic/mining/legion = 20,
		/mob/living/basic/mining/brimdemon = 20)
	var/spawn_text = "emerges from"
	/// Inherited from /atom/movable; listed here only to set the default.
	faction = list(FACTION_HOSTILE, FACTION_MINING)
	var/spawn_sound = 'sound/effects/break_stone.ogg'
	/// Minimum distance a spawner can place a mob from itself.
	var/spawner_distance_min = 1
	/// Maximum distance a spawner can place a mob from itself.
	var/spawner_distance_max = 1
	/// Minimum distance a vein can place a spawner from itself.
	var/spawn_distance_min = 4
	/// Maximum distance a vein can place a spawner from itself.
	var/spawn_distance_max = 6	/// Are we currently spawning mobs?
	var/currently_spawning = FALSE
	/// Our active spawner effects.
	var/list/active_spawners = list()

	var/waves_per_break = 3
	var/wave_tally = 0
	var/wave_length = 45 SECONDS
	var/wave_downtime = 1 MINUTES
	/// Wave timer cooldown handle.
	COOLDOWN_DECLARE(wave_timer)

	/// Global mult on dig time.
	var/mine_time_multiplier = 1

/obj/structure/vein/Initialize(mapload)
	. = ..()
	mining_charges = rand(round(mining_charges - mining_charge_variance), mining_charges + mining_charge_variance)
	if(!LAZYLEN(vein_contents))
		var/ore_type_amount = rand(ore_types_min, ore_types_max)
		for(var/ore_count in 1 to ore_type_amount)
			var/picked = pick_weight(ore_list)
			vein_contents.Add(picked)
			ore_list.Remove(picked)
			if(!LAZYLEN(ore_list))
				break
	GLOB.ore_veins += src

/obj/structure/vein/examine(mob/user)
	. = ..()
	if(!detectable)
		. += span_notice("This vein has been marked as a site of no interest, and will not show up on deep core scans.")

/obj/structure/vein/Destroy()
	destroy_effect()
	GLOB.ore_veins -= src
	return ..()

/obj/structure/vein/proc/begin_spawning()
	if(currently_spawning)
		return
	currently_spawning = TRUE
	START_PROCESSING(SSprocessing, src)

/obj/structure/vein/proc/stop_spawning()
	if(currently_spawning)
		currently_spawning = FALSE
		STOP_PROCESSING(SSprocessing, src)
		COOLDOWN_RESET(src, wave_timer)

/obj/structure/vein/process(seconds_per_tick)
	if(!currently_spawning)
		return
	try_spawning_spawner()

/// Every wave_length, open up to vein_class breaches around the vein.
/obj/structure/vein/proc/try_spawning_spawner()
	if(!COOLDOWN_FINISHED(src, wave_timer))
		return
	COOLDOWN_START(src, wave_timer, wave_length)
	if(!increment_wave_tally())
		return
	var/breaches_to_spawn = clamp(vein_class, 1, vein_class - length(active_spawners))
	for(var/mob_index in 1 to breaches_to_spawn)
		if(length(active_spawners) >= vein_class)
			return
		var/turf/open/spawning_tile = pick_tile()
		if(!spawning_tile)
			continue
		var/obj/effect/drill_spawner/bug_breach = new(spawning_tile)
		bug_breach.spawn_mob_types = mob_types
		bug_breach.spawn_interval = spawn_time
		bug_breach.spawn_faction = faction
		bug_breach.spawn_flavor_text = spawn_text
		bug_breach.spawn_max_mobs = max_mobs
		bug_breach.spawn_sound_effect = spawn_sound
		bug_breach.spawn_min_distance = spawner_distance_min
		bug_breach.spawn_max_distance = spawner_distance_max
		bug_breach.breach_lifetime = wave_length - 5 SECONDS
		bug_breach.setup_spawner()
		active_spawners += bug_breach
		RegisterSignal(bug_breach, COMSIG_QDELETING, PROC_REF(clear_spawner))

/// Pick an open, non-dense tile near the vein for a breach.
/obj/structure/vein/proc/pick_tile()
	var/list/peel = turf_peel(spawn_distance_max, spawn_distance_min, src, view_based = TRUE, reject_dense = TRUE)
	if(length(peel))
		return pick(peel)
	return null

/obj/structure/vein/proc/clear_spawner(datum/source)
	SIGNAL_HANDLER
	active_spawners -= source

/obj/structure/vein/proc/increment_wave_tally()
	wave_tally += 1
	if(wave_tally > waves_per_break)
		wave_tally = 0
		return FALSE
	return TRUE

/// Pulls a random ore from the vein list per vein_class.
/obj/structure/vein/proc/drop_ore(multiplier = 1, atom/drop_location)
	if(!isturf(drop_location))
		drop_location = loc
	for(var/vein_content_count in 1 to vein_class)
		var/picked = pick(vein_contents)
		new picked(drop_location, round(rand(drop_rate_amount_min, drop_rate_amount_max) * multiplier, 1))

/obj/structure/vein/proc/destroy_effect()
	playsound(loc, 'sound/effects/explosion/explosionfar.ogg', 200, TRUE)
	visible_message(span_boldannounce("[src] collapses!"))

// ============================================================================
// MARK: DRILL SPAWNER EFFECT
// ============================================================================

/// A temporary breach that pours defending mobs out while the drill works.
/obj/effect/drill_spawner
	name = "bug breach"
	desc = "Something is digging its way out of the ground."
	icon = 'icons/obj/mining_zones/terrain.dmi'
	icon_state = "geyser"
	anchored = TRUE
	layer = ABOVE_OPEN_TURF_LAYER
	/// Params pushed through to the spawner component.
	var/list/spawn_mob_types
	var/spawn_interval
	var/list/spawn_faction
	var/spawn_flavor_text
	var/spawn_max_mobs
	var/spawn_sound_effect
	var/spawn_min_distance
	var/spawn_max_distance
	/// How long the breach stays open before sealing itself.
	var/breach_lifetime = 40 SECONDS

/obj/effect/drill_spawner/Initialize(mapload)
	. = ..()
	// The breach closes again once a spawning wave has passed.
	QDEL_IN(src, breach_lifetime)

/// Wires the collected spawn parameters into the spawner component.
/obj/effect/drill_spawner/proc/setup_spawner()
	if(!length(spawn_mob_types))
		qdel(src, TRUE)
		return
	AddComponent( \
		/datum/component/spawner, \
		spawn_types = spawn_mob_types, \
		spawn_time = spawn_interval, \
		max_spawned = spawn_max_mobs, \
		faction = spawn_faction, \
		spawn_text = spawn_flavor_text, \
		sound_effect = spawn_sound_effect, \
		spawn_distance = rand(spawn_min_distance, spawn_max_distance), \
	)

// ============================================================================
// MARK: PLANETARY SUBTYPES
// ============================================================================

// ------------------------------ LAVA-CLASS ---------------------------------

/// Class 1.
/obj/structure/vein/lavaland
	ore_types_max = 2
	mob_types = list(
		/mob/living/basic/mining/goliath = 60,
		/mob/living/basic/mining/legion = 20,
		/mob/living/basic/mining/brimdemon = 20)

/// Class 2.
/obj/structure/vein/lavaland/classtwo
	mining_charges = 8
	vein_class = 2
	ore_types_max = 3
	ore_list = list(
		/obj/item/stack/ore/iron = 10,
		/obj/item/stack/ore/plasma = 10,
		/obj/item/stack/ore/gold = 1)
	max_mobs = 2
	mob_types = list(
		/mob/living/basic/mining/goliath = 60,
		/mob/living/basic/mining/legion = 30,
		/mob/living/basic/mining/brimdemon = 20)

/// Class 3.
/obj/structure/vein/lavaland/classthree
	mining_charges = 10
	vein_class = 3
	ore_types_max = 3
	ore_list = list(
		/obj/item/stack/ore/iron = 6,
		/obj/item/stack/ore/plasma = 6,
		/obj/item/stack/ore/gold = 1)
	spawn_time = 8 SECONDS
	mob_types = list(
		/mob/living/basic/mining/goliath = 60,
		/mob/living/basic/mining/legion = 30,
		/mob/living/basic/mining/brimdemon = 20)

// ------------------------------- ICE-CLASS ---------------------------------

/// Class 1.
/obj/structure/vein/ice
	ore_types_min = 3
	ore_types_max = 5
	ore_list = list( // better ore chance, these are harder
		/obj/item/stack/ore/iron = 20,
		/obj/item/stack/ore/gold = 5,
		/obj/item/stack/ore/titanium = 15,
		/obj/item/stack/ore/plasma = 10,
		/obj/item/stack/ore/silver = 10,
		/obj/item/stack/ore/uranium = 10)
	mob_types = list(
		/mob/living/basic/mining/wolf = 40,
		/mob/living/basic/bear/snow = 40,
		/mob/living/basic/mining/legion = 20,
		/mob/living/basic/mining/ice_demon = 5,
		/mob/living/basic/mining/ice_whelp = 1,
		/mob/living/basic/mining/lobstrosity = 25)

/// Class 2.
/obj/structure/vein/ice/classtwo
	mining_charges = 8
	vein_class = 2
	ore_list = list(
		/obj/item/stack/ore/iron = 15,
		/obj/item/stack/ore/gold = 5,
		/obj/item/stack/ore/titanium = 5,
		/obj/item/stack/ore/plasma = 5,
		/obj/item/stack/ore/silver = 10,
		/obj/item/stack/ore/uranium = 5)
	mob_types = list(
		/mob/living/basic/mining/wolf = 40,
		/mob/living/basic/bear/snow = 40,
		/mob/living/basic/mining/legion = 20,
		/mob/living/basic/mining/ice_demon = 10,
		/mob/living/basic/mining/ice_whelp = 3,
		/mob/living/basic/mining/lobstrosity = 25)

/// Class 3.
/obj/structure/vein/ice/classthree
	mining_charges = 10
	vein_class = 3
	ore_types_min = 4
	ore_types_max = 7
	ore_list = list(
		/obj/item/stack/ore/iron = 2,
		/obj/item/stack/ore/gold = 2,
		/obj/item/stack/ore/titanium = 5,
		/obj/item/stack/ore/plasma = 5,
		/obj/item/stack/ore/silver = 5,
		/obj/item/stack/ore/uranium = 5)
	max_mobs = 6
	spawn_time = 8 SECONDS
	mob_types = list(
		/mob/living/basic/mining/wolf = 40,
		/mob/living/basic/bear/snow = 40,
		/mob/living/basic/mining/legion = 20,
		/mob/living/basic/mining/ice_demon = 15,
		/mob/living/basic/mining/ice_whelp = 5,
		/mob/living/basic/mining/lobstrosity = 30)

// ------------------------------ JUNGLE-CLASS -------------------------------

/// Class 1.
/obj/structure/vein/jungle
	ore_types_min = 2
	ore_types_max = 4
	ore_list = list(
		/obj/item/stack/ore/iron = 50,
		/obj/item/stack/ore/gold = 5,
		/obj/item/stack/ore/silver = 15,
		/obj/item/stack/ore/uranium = 10,
		/obj/item/stack/ore/titanium = 1)
	mob_types = list( // easy surface mobs
		/mob/living/basic/mining/wolf = 50,
		/mob/living/basic/bear = 30,
		/mob/living/basic/spider/giant = 5,
		/mob/living/basic/spider/giant/tarantula = 1)

/// Class 2.
/obj/structure/vein/jungle/classtwo
	mining_charges = 8
	vein_class = 2
	ore_types_min = 2
	ore_types_max = 4
	ore_list = list(
		/obj/item/stack/ore/iron = 50,
		/obj/item/stack/ore/gold = 5,
		/obj/item/stack/ore/silver = 10,
		/obj/item/stack/ore/uranium = 10,
		/obj/item/stack/ore/titanium = 4)
	max_mobs = 2
	spawn_time = 15 SECONDS // some big mobs can come out of these! take it easy
	mob_types = list(
		/mob/living/basic/mining/wolf = 75,
		/mob/living/basic/bear = 60,
		/mob/living/basic/spider/giant = 45,
		/mob/living/basic/spider/giant/tarantula = 20)

// ------------------------------- MOON-CLASS --------------------------------

/// Class 1.
/obj/structure/vein/moon
	ore_types_min = 2
	ore_types_max = 3
	ore_list = list(
		/obj/item/stack/ore/iron = 40,
		/obj/item/stack/ore/titanium = 20,
		/obj/item/stack/ore/gold = 2,
		/obj/item/stack/ore/plasma = 2,
		/obj/item/stack/ore/uranium = 2)
	mob_types = list( // space mob variety hour
		/mob/living/basic/mining/goliath = 5,
		/mob/living/basic/mining/basilisk = 30,
		/mob/living/basic/mining/hivelord = 30,
		/mob/living/basic/mining/brimdemon = 20,
		/mob/living/basic/carp = 20)

/// Class 2.
/obj/structure/vein/moon/classtwo
	mining_charges = 8
	vein_class = 2
	ore_list = list(
		/obj/item/stack/ore/iron = 30,
		/obj/item/stack/ore/titanium = 10,
		/obj/item/stack/ore/gold = 5,
		/obj/item/stack/ore/plasma = 5,
		/obj/item/stack/ore/uranium = 5)
	mob_types = list(
		/mob/living/basic/mining/goliath = 10,
		/mob/living/basic/mining/basilisk = 30,
		/mob/living/basic/mining/hivelord = 30,
		/mob/living/basic/mining/brimdemon = 20,
		/mob/living/basic/carp = 20,
		/mob/living/basic/carp/mega = 15)

/// Class 3.
/obj/structure/vein/moon/classthree
	mining_charges = 10
	vein_class = 3
	ore_list = list(
		/obj/item/stack/ore/iron = 5,
		/obj/item/stack/ore/titanium = 10,
		/obj/item/stack/ore/gold = 20,
		/obj/item/stack/ore/uranium = 10)
	spawn_time = 8 SECONDS
	mob_types = list(
		/mob/living/basic/mining/goliath = 10,
		/mob/living/basic/mining/basilisk = 30,
		/mob/living/basic/mining/hivelord = 30,
		/mob/living/basic/mining/brimdemon = 20,
		/mob/living/basic/carp/mega = 20)

// ----------------------------- SHROUDED-CLASS ------------------------------

/// Class 1.
/obj/structure/vein/shrouded
	mining_charges = 8 // better - these are hard
	ore_types_min = 3
	ore_types_max = 5
	ore_list = list(
		/obj/item/stack/ore/uranium = 30,
		/obj/item/stack/ore/plasma = 25,
		/obj/item/stack/ore/iron = 20,
		/obj/item/stack/ore/bluespace_crystal = 10,
		/obj/item/stack/ore/titanium = 6,
		/obj/item/stack/ore/gold = 5,
		/obj/item/stack/ore/diamond = 1)
	max_mobs = 3
	spawn_time = 5 SECONDS
	/// Chance that this vein becomes much, much harder.
	var/greed_chance = 20
	mob_types = list( // scary...
		/mob/living/basic/alien/sentinel = 50,
		/mob/living/basic/alien = 5,
		/mob/living/basic/alien/drone = 5)

/obj/structure/vein/shrouded/Initialize(mapload)
	. = ..()
	if(prob(greed_chance))
		max_mobs = 15
		spawn_time -= 1

/// Class 2.
/obj/structure/vein/shrouded/classtwo
	mining_charges = 10
	vein_class = 2
	ore_list = list(
		/obj/item/stack/ore/uranium = 20,
		/obj/item/stack/ore/plasma = 15,
		/obj/item/stack/ore/bluespace_crystal = 10,
		/obj/item/stack/ore/gold = 5,
		/obj/item/stack/ore/diamond = 1)
	spawn_time = 8 SECONDS
	greed_chance = 30
	mob_types = list(
		/mob/living/basic/alien/sentinel = 30,
		/mob/living/basic/alien = 5,
		/mob/living/basic/alien/drone = 5)

/// Class 3.
/obj/structure/vein/shrouded/classthree
	mining_charges = 12
	vein_class = 3
	ore_types_min = 1
	ore_types_max = 3
	ore_list = list(
		/obj/item/stack/ore/uranium = 10,
		/obj/item/stack/ore/bluespace_crystal = 10,
		/obj/item/stack/ore/diamond = 5)
	spawn_time = 6 SECONDS
	greed_chance = 40
	mob_types = list(
		/mob/living/basic/alien/sentinel = 10,
		/mob/living/basic/alien = 5,
		/mob/living/basic/alien/drone = 5)

// ----------------------------- ASTEROID-CLASS ------------------------------

/// Class 1.
/obj/structure/vein/asteroid
	ore_types_min = 1
	ore_types_max = 4
	ore_list = list(
		/obj/item/stack/ore/plasma = 40,
		/obj/item/stack/ore/iron = 65,
		/obj/item/stack/ore/titanium = 5,
		/obj/item/stack/ore/gold = 4,
		/obj/item/stack/ore/uranium = 3,
		/obj/item/stack/ore/bluespace_crystal = 1)
	mob_types = list(
		/mob/living/basic/mining/goliath = 60,
		/mob/living/basic/mining/basilisk = 30,
		/mob/living/basic/mining/hivelord = 30,
		/mob/living/basic/mining/brimdemon = 20,
		/mob/living/basic/carp = 20)

/// Class 2.
/obj/structure/vein/asteroid/classtwo
	mining_charges = 8
	vein_class = 2
	ore_types_min = 3
	ore_types_max = 5
	ore_list = list(
		/obj/item/stack/ore/plasma = 30,
		/obj/item/stack/ore/iron = 55,
		/obj/item/stack/ore/titanium = 7,
		/obj/item/stack/ore/gold = 5,
		/obj/item/stack/ore/uranium = 5,
		/obj/item/stack/ore/bluespace_crystal = 3)
	mob_types = list(
		/mob/living/basic/mining/goliath = 60,
		/mob/living/basic/mining/basilisk = 30,
		/mob/living/basic/mining/hivelord = 30,
		/mob/living/basic/mining/brimdemon = 20,
		/mob/living/basic/carp = 20,
		/mob/living/basic/carp/mega = 15)

/// Class 3.
/obj/structure/vein/asteroid/classthree
	mining_charges = 10
	vein_class = 3
	ore_list = list(
		/obj/item/stack/ore/plasma = 15,
		/obj/item/stack/ore/iron = 30,
		/obj/item/stack/ore/titanium = 10,
		/obj/item/stack/ore/gold = 7,
		/obj/item/stack/ore/uranium = 7,
		/obj/item/stack/ore/bluespace_crystal = 5)
	mob_types = list(
		/mob/living/basic/mining/goliath = 60,
		/mob/living/basic/mining/basilisk = 30,
		/mob/living/basic/mining/hivelord = 30,
		/mob/living/basic/mining/brimdemon = 20,
		/mob/living/basic/carp/mega = 20,
		/mob/living/basic/mining/goliath/ancient = 10)

/// Rare class 2: a single rich mineral, generously paid out.
/obj/structure/vein/asteroid/classtwo/rare
	drop_rate_amount_min = 30
	drop_rate_amount_max = 40
	ore_types_min = 1
	ore_types_max = 1
	ore_list = list(
		/obj/item/stack/ore/diamond = 10)

/// Rare class 3: same single-mineral jackpot, with more charges.
/obj/structure/vein/asteroid/classthree/rare
	mining_charges = 12
	drop_rate_amount_min = 30
	drop_rate_amount_max = 40
	ore_types_min = 1
	ore_types_max = 1
	ore_list = list(
		/obj/item/stack/ore/diamond = 10)

// ------------------------------- AQUA-CLASS --------------------------------

/// Class 1.
/obj/structure/vein/waterplanet
	ore_types_min = 3
	ore_types_max = 5
	ore_list = list(
		/obj/item/stack/ore/plasma = 40,
		/obj/item/stack/ore/iron = 65,
		/obj/item/stack/ore/titanium = 5,
		/obj/item/stack/ore/gold = 4,
		/obj/item/stack/ore/uranium = 3,
		/obj/item/stack/ore/bluespace_crystal = 1)
	mob_types = list(
		/mob/living/basic/bear = 60,
		/mob/living/basic/carp = 40,
		/mob/living/basic/mining/lobstrosity = 20,
		/mob/living/basic/spider/giant/tarantula = 10,
		/mob/living/basic/spider/giant/hunter = 8,
		/mob/living/basic/spider/giant/viper = 1)

/// Class 2.
/obj/structure/vein/waterplanet/classtwo
	mining_charges = 8
	vein_class = 2
	ore_list = list(
		/obj/item/stack/ore/plasma = 30,
		/obj/item/stack/ore/iron = 55,
		/obj/item/stack/ore/titanium = 7,
		/obj/item/stack/ore/gold = 5,
		/obj/item/stack/ore/uranium = 5,
		/obj/item/stack/ore/bluespace_crystal = 3)
	max_mobs = 3
	spawn_time = 10 SECONDS
	mob_types = list(
		/mob/living/basic/bear = 50,
		/mob/living/basic/carp = 30,
		/mob/living/basic/mining/lobstrosity = 30,
		/mob/living/basic/spider/giant/tarantula = 15,
		/mob/living/basic/spider/giant/hunter = 10,
		/mob/living/basic/spider/giant/viper = 1)

/// Class 3.
/obj/structure/vein/waterplanet/classthree
	mining_charges = 10
	vein_class = 3
	ore_list = list(
		/obj/item/stack/ore/plasma = 15,
		/obj/item/stack/ore/iron = 30,
		/obj/item/stack/ore/titanium = 10,
		/obj/item/stack/ore/gold = 7,
		/obj/item/stack/ore/uranium = 7,
		/obj/item/stack/ore/bluespace_crystal = 5)
	max_mobs = 3
	spawn_time = 8 SECONDS
	mob_types = list(
		/mob/living/basic/bear = 10,
		/mob/living/basic/carp = 20,
		/mob/living/basic/mining/lobstrosity = 10,
		/mob/living/basic/spider/giant/tarantula = 40,
		/mob/living/basic/spider/giant/hunter = 25,
		/mob/living/basic/spider/giant/viper = 5)

// ------------------------------ SAND-CLASS ---------------------------------
/// Whitesands ore veins.

/// Class 1.
/obj/structure/vein/sand
	ore_types_max = 2
	mob_types = list(
		/mob/living/basic/mining/goliath = 50,
		/mob/living/basic/mining/basilisk = 40,
		/mob/living/basic/mining/legion = 30)

/// Class 2.
/obj/structure/vein/sand/classtwo
	mining_charges = 8
	vein_class = 2
	ore_types_max = 3
	ore_list = list(
		/obj/item/stack/ore/iron = 10,
		/obj/item/stack/ore/plasma = 10,
		/obj/item/stack/ore/gold = 1)
	max_mobs = 2
	mob_types = list(
		/mob/living/basic/mining/goliath = 50,
		/mob/living/basic/mining/basilisk = 40,
		/mob/living/basic/mining/legion = 30)

/// Class 3.
/obj/structure/vein/sand/classthree
	mining_charges = 10
	vein_class = 3
	ore_types_max = 3
	ore_list = list(
		/obj/item/stack/ore/iron = 6,
		/obj/item/stack/ore/plasma = 6,
		/obj/item/stack/ore/gold = 2)
	spawn_time = 8 SECONDS
	mob_types = list(
		/mob/living/basic/mining/goliath = 50,
		/mob/living/basic/mining/basilisk = 40,
		/mob/living/basic/mining/legion = 30)

/// Rare class 2 - deep sand deposits.
/obj/structure/vein/sand/classtwo/rare
	ore_list = list(
		/obj/item/stack/ore/gold = 5,
		/obj/item/stack/ore/uranium = 3)

/// Rare class 3 - deep sand deposits.
/obj/structure/vein/sand/classthree/rare
	ore_list = list(
		/obj/item/stack/ore/gold = 4,
		/obj/item/stack/ore/uranium = 3,
		/obj/item/stack/ore/diamond = 1)

// ---------------------------- ROCKPLANET-CLASS ------------------------------
/// Rockplanet ore veins.

/// Class 1.
/obj/structure/vein/rockplanet
	ore_types_max = 2
	mob_types = list(
		/mob/living/basic/mining/goliath = 30,
		/mob/living/basic/mining/watcher = 50,
		/mob/living/basic/wumborian_fugu = 20)

/// Class 2.
/obj/structure/vein/rockplanet/classtwo
	mining_charges = 8
	vein_class = 2
	ore_types_max = 3
	ore_list = list(
		/obj/item/stack/ore/iron = 10,
		/obj/item/stack/ore/titanium = 6,
		/obj/item/stack/ore/silver = 3)
	max_mobs = 2
	mob_types = list(
		/mob/living/basic/mining/goliath = 30,
		/mob/living/basic/mining/watcher = 50,
		/mob/living/basic/wumborian_fugu = 20)

/// Class 3.
/obj/structure/vein/rockplanet/classthree
	mining_charges = 10
	vein_class = 3
	ore_types_max = 3
	ore_list = list(
		/obj/item/stack/ore/iron = 8,
		/obj/item/stack/ore/titanium = 6,
		/obj/item/stack/ore/uranium = 4)
	spawn_time = 8 SECONDS
	mob_types = list(
		/mob/living/basic/mining/goliath = 30,
		/mob/living/basic/mining/watcher = 50,
		/mob/living/basic/wumborian_fugu = 20)

/// Rare class 3 - the get-out-of-here-stalker prize.
/obj/structure/vein/rockplanet/classthree/rare
	ore_list = list(
		/obj/item/stack/ore/uranium = 5,
		/obj/item/stack/ore/diamond = 2)
