/obj/structure/flora/tree/cherry
	name = "cherry tree"
	desc = "A cherry tree that has been bio-engineered to keep its pink flowers year-round."
	icon = '_horizon/icons/obj/flora/cherry.dmi'
	icon_state = "cherry"
	pixel_x = -68
	pixel_y = -20

	var/leaves_particle_type = /particles/leaves/cherry
	var/leaves_hit_particle_type = /particles/leaves/cherry/hit
	var/atom/movable/tree_shadow/tree_shadow = /atom/movable/tree_shadow/cherry
	stump_type = /obj/structure/flora/tree/stump/cherry

/obj/structure/flora/tree/cherry/Destroy(force)
	. = ..()
	tree_shadow?.Destroy()

/obj/structure/flora/cherry_leaf
	name = "cherry leaf"
	desc = "The beautiful pink leaves of a cherry tree."
	icon = '_horizon/icons/obj/flora/cherry.dmi'
	icon_state = "cherry_leaf"
	plane = FLOOR_PLANE
	layer = TURF_DECAL_LAYER
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	pixel_x = -68
	pixel_y = -20

/obj/structure/flora/tree/stump/cherry
	icon = '_horizon/icons/obj/flora/cherry.dmi'
	icon_state = "cherry_stump"
	pixel_x = -68
	pixel_y = -20

// Lazy method rotate and pixel shifting
/obj/structure/flora/tree/cherry/Initialize(mapload)
	. = ..()
	var/obj/structure/flora/cherry_leaf/leaf = new(loc)
	if(dir > SOUTH)
		pixel_x = -28
		leaf.pixel_x = -28
		leaf.setDir(dir)

	new /obj/effect/abstract/particle_holder(src, leaves_particle_type, PARTICLE_FADEOUT)

	tree_shadow = new tree_shadow(null, src)
	vis_contents += tree_shadow

/obj/structure/flora/tree/cherry/take_damage()
	. = ..()
	var/turf/T = get_turf(src)
	if(!T)
		return

	new /obj/effect/abstract/particle_holder(T, leaves_hit_particle_type, PARTICLE_FADEOUT|PARTICLE_FLICK)
	Shake(2, 1, 0.2 SECONDS, 0.001 SECONDS)

/atom/movable/tree_shadow
	name = "shadow"
	icon_state = "shadow"
	anchored = TRUE
	plane = GAME_PLANE
	layer = BELOW_CLOSED_TURF_LAYER
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	vis_flags = VIS_INHERIT_DIR

/atom/movable/tree_shadow/cherry
	icon = '_horizon/icons/obj/flora/cherry.dmi'
	icon_state = "cherry_shadow"

// ============================================================
// MARK: ASH GARDENS (harvestable seed caches)
// ============================================================

/// Lush garden - the plain temperate one
/obj/structure/flora/ash/garden
	name = "lush garden"
	desc = "In the soil and shade, something softly grows."
	icon = '_horizon/icons/obj/flora/ash_flora.dmi'
	icon_state = "garden"
	base_icon_state = "garden"
	number_of_variants = 1 // no random suffix; keeps state "garden" intact
	gender = NEUTER
	harvested_name = "lush garden"
	harvested_desc = "In the soil and shade, something softly grew. It seems some industrious scavenger already passed by."
	harvest_with_hands = TRUE
	harvest_amount_low = 1
	harvest_amount_high = 1
	harvest_message_low = "You discover something nestled away in the growing bough."
	harvest_message_med = "You discover something nestled away in the growing bough."
	harvest_message_high = "You discover something nestled away in the growing bough."
	regrowth_time_low = 55 MINUTES
	regrowth_time_high = 60 MINUTES // good luck farming this
	light_power = 0.5
	light_range = 1

/obj/structure/flora/ash/garden/get_potential_products()
	return list(/obj/effect/spawner/random/food_or_drink/seed = 1)

/// Rock garden - arid variant
/obj/structure/flora/ash/garden/arid
	name = "rock garden"
	desc = "Beneath a bluff of soft silicate, a sheltered grove slumbers."
	icon_state = "gardenarid"
	base_icon_state = "gardenarid"
	harvested_name = "rock garden"
	harvested_desc = "Beneath a bluff of soft silicate, a sheltered grove slumbered. Some desert wanderer seems to have picked it clean."

/// Chilly garden - frigid variant
/obj/structure/flora/ash/garden/frigid
	name = "chilly garden"
	desc = "A delicate layer of frost covers hardy brush."
	icon_state = "gardencold"
	base_icon_state = "gardencold"
	harvested_name = "chilly garden"
	harvested_desc = "A delicate layer of frost covers hardy brush. Someone came with the blizzard, and left with any prize this might contain."

/// Sickly garden - wasteplanet variant
/obj/structure/flora/ash/garden/waste
	name = "sickly garden"
	desc = "Polluted water wells up from the cracked earth, feeding a patch of something curious."
	icon_state = "gardensick"
	base_icon_state = "gardensick"
	harvested_name = "sickly garden"
	harvested_desc = "Polluted water wells up from the cracked earth, where it once fed a patch of something curious. Now only wilted leaves remain."

/// Seaweed patch - floats on waterplanet oceans
/obj/structure/flora/ash/garden/seaweed
	name = "seaweed patch"
	desc = "A patch of seaweed, floating on the surface of the water."
	icon_state = "seaweed"
	base_icon_state = "seaweed"
	harvested_name = "seaweed patch"
	harvested_desc = "A patch of seaweed, floating on the surface of the water. It seems someone has already searched through this."

// ============================================================
// MARK: ASH FLORA (puce crystals, glowshrooms, cave ferns)
// ============================================================

/// Pucestal growth - crystal flora of the whitesands
/obj/structure/flora/ash/whitesands/puce
	name = "pucestal growth"
	desc = "A collection of puce colored crystal growths."
	icon_state = "pucetal"
	base_icon_state = "pucetal"
	number_of_variants = 1
	harvested_name = "pucestal fragments"
	harvested_desc = "A few pucestal fragments, slowly regrowing."
	harvest_with_hands = FALSE
	harvest_amount_high = 6
	harvest_message_low = "You work a crystal free."
	harvest_message_med = "You cut a number of crystals free, leaving a few small ones."
	harvest_message_high = "You cut free quite a lot of crystals."
	regrowth_time_low = 10 MINUTES
	regrowth_time_high = 20 MINUTES

/obj/structure/flora/ash/whitesands/puce/get_potential_products()
	return list(/obj/item/stack/ore/plasma = 1)

/// Glowshroom colony - radiovoric decontaminators
/obj/structure/flora/ash/glowshroom
	name = "glowshroom colony"
	desc = "A small, hardy patch of radiovoric glowshrooms, busying themselves in their attempts to decontaminate the soil."
	icon_state = "glowshroom"
	base_icon_state = "glowshroom"
	number_of_variants = 1
	harvested_name = "glowshroom colony"
	harvested_desc = "A small, hardy patch of radiovoric glowshrooms. Someone seems to have come by and picked all the larger ones."
	harvest_amount_high = 6
	harvest_amount_low = 1
	harvest_message_low = "You only find a single intact stalk, discarding a number of stunted or rotted shrooms."
	harvest_message_med = "You collect a bundle of glowing fungi."
	harvest_message_high = "You manage to find several proudly-glowing shrooms of impressive size."
	regrowth_time_low = 10 MINUTES
	regrowth_time_high = 20 MINUTES
	light_power = 0.5
	light_range = 3
	light_color = "#11fa25"

/obj/structure/flora/ash/glowshroom/get_potential_products()
	return list(/obj/item/food/grown/mushroom/glowshroom = 1)

/// Cave fern - fibrous cave greenery
/obj/structure/flora/ash/fern
	name = "cave fern"
	desc = "A species of fern with highly fibrous leaves."
	icon_state = "cavefern"
	base_icon_state = "cavefern"
	number_of_variants = 1
	harvested_name = "cave fern stems"
	harvested_desc = "A few cave fern stems, missing their leaves."
	harvest_with_hands = TRUE
	harvest_amount_high = 4
	harvest_message_low = "You clip a single, suitable leaf."
	harvest_message_med = "You clip a number of leaves, leaving a few unsuitable ones."
	harvest_message_high = "You clip quite a lot of suitable leaves."
	regrowth_time_low = 5 MINUTES
	regrowth_time_high = 9 MINUTES

/obj/structure/flora/ash/fern/get_potential_products()
	return list(/obj/item/food/grown/ash_flora/mushroom_leaf = 1)

/obj/structure/flora/ash/garden/Initialize(mapload)
	. = ..()
	base_icon_state = initial(icon_state)
	icon_state = base_icon_state

/obj/structure/flora/ash/whitesands/puce/Initialize(mapload)
	. = ..()
	base_icon_state = initial(icon_state)
	icon_state = base_icon_state

/obj/structure/flora/ash/glowshroom/Initialize(mapload)
	. = ..()
	base_icon_state = initial(icon_state)
	icon_state = base_icon_state

/obj/structure/flora/ash/fern/Initialize(mapload)
	. = ..()
	base_icon_state = initial(icon_state)
	icon_state = base_icon_state

// ============================================================
// MARK: ROCKS (lava, asteroid, beach, rockplanet)
// ============================================================

/// Lavatic rock - glows with inner fire
/obj/structure/flora/rock/lava
	name = "lavatic rock"
	desc = "A volcanic rock. Lava is gushing from it."
	icon = '_horizon/icons/obj/flora/lavarocks.dmi'
	icon_state = "basalt1"
	base_icon_state = "basalt"
	light_color = "#ab4907"
	light_power = 1
	light_range = 2
	can_uproot = FALSE

/obj/structure/flora/rock/lava/Initialize(mapload)
	. = ..()
	icon_state = "basalt[rand(1, 3)]"
	update_appearance()

/obj/structure/flora/rock/lava/get_potential_products()
	return list(/obj/item/stack/ore/glass/basalt = 1)

/// Volcanic rock shards
/obj/structure/flora/rock/pile/lava
	name = "rock shards"
	desc = "Jagged shards of volcanic rock protuding from the ground."
	icon = '_horizon/icons/obj/flora/lavarocks.dmi'
	icon_state = "lavarocks1"
	base_icon_state = "lavarocks"
	density = FALSE
	gender = PLURAL

/// Asteroid pebbles - moon and asteroid fields
/obj/structure/flora/rock/asteroid
	name = "pebbles"
	desc = "Some small pebbles, sheared off a larger rock."
	icon = '_horizon/icons/obj/flora/rocks.dmi'
	icon_state = "asteroid0"
	base_icon_state = "asteroid"
	//number_of_variants = 0 // manual rand(0,9) below
	density = FALSE
	gender = PLURAL

/obj/structure/flora/rock/asteroid/Initialize(mapload)
	. = ..()
	icon_state = "asteroid[rand(0, 9)]"

/obj/structure/flora/rock/asteroid/get_potential_products()
	return list(/obj/item/stack/ore/glass = 1)

/// Sea stack - beach column rock
/obj/structure/flora/rock/beach
	name = "sea stack"
	desc = "A column of rock, formed by wave erosion."

/// Russet stone - rockplanet surface
/obj/structure/flora/rock/rockplanet
	name = "russet stone"
	desc = "A raised knurl of red rock."
	icon = '_horizon/icons/obj/flora/rocks.dmi'
	icon_state = "redrock1"
	base_icon_state = "redrock"

/obj/structure/flora/rock/rockplanet/get_potential_products()
	return list(/obj/item/stack/ore/glass/basalt = 1)

/// Russet stones - rockplanet pile
/obj/structure/flora/rock/pile/rockplanet
	name = "russet stones"
	desc = "A pile of rust-red rocks."
	icon = '_horizon/icons/obj/flora/rocks.dmi'
	icon_state = "redrocks1"
	base_icon_state = "redrocks"
	density = FALSE

/obj/structure/flora/rock/pile/rockplanet/get_potential_products()
	return list(/obj/item/stack/ore/glass/basalt = 1)

// ============================================================
// MARK: GRASS (rockplanet cottongrass)
// ============================================================

/// Cottongrass - hardy rockplanet prarie grass
/obj/structure/flora/grass/rockplanet
	name = "cottongrass"
	desc = "A variety of cold-loving prarie grass. This variety seems to thrive in the frigid rockworld enviroment, so long as water can be found nearby."
	icon = '_horizon/icons/obj/flora/grass-sticks.dmi'
	icon_state = "tall_grass_1"
	base_icon_state = "tall_grass"

/obj/structure/flora/grass/rockplanet/Initialize(mapload)
	. = ..()
	icon_state = "tall_grass_[rand(1, 2)]"

/// Dry cottongrass - the dead variant
/obj/structure/flora/grass/rockplanet/dead
	name = "dry cottongrass"
	desc = "This patch seems to have run dry on life-giving water."
	icon_state = "dry_grass_1"
	base_icon_state = "dry_grass"

/obj/structure/flora/grass/rockplanet/dead/Initialize(mapload)
	. = ..()
	icon_state = "dry_grass_[rand(1, 2)]"

// ============================================================
// MARK: TREES (dead pines, tall dead trees, whitesands pines,
//       cacti, petrified trunks)
// ============================================================

/// Dead pine - stripped conifer
/obj/structure/flora/tree/dead_pine
	name = "dead pine"
	desc = "A dead pine tree, its leaves stripped away."
	icon = '_horizon/icons/obj/flora/bigtrees.dmi'
	icon_state = "med_pine_dead"
	pixel_x = -16

/// Tall dead tree - lavaland skeleton
/obj/structure/flora/tree/dead/tall
	name = "dead tall tree"
	desc = "The last vestiges of an once majestic tree."
	icon = '_horizon/icons/obj/flora/tall_trees.dmi'
	icon_state = "tree_1"
	base_icon_state = "tree"
	pixel_x = -16
	resistance_flags = FIRE_PROOF | LAVA_PROOF

/obj/structure/flora/tree/dead/tall/Initialize(mapload)
	. = ..()
	icon_state = "tree_[rand(1, 3)]"

/// Petrified trunk - the grey carbonized one
/obj/structure/flora/tree/dead/tall/grey
	name = "petrified trunk"
	desc = "An ancient tree was carbonized in fire and ash. Only a skeleton remains."
	icon = '_horizon/icons/obj/flora/tall_trees_dead.dmi'

/// Whitesands pine - tall purple pine
/obj/structure/flora/tree/tall
	icon = '_horizon/icons/obj/flora/tall_trees.dmi'
	desc = "A remarkably tall tree."
	icon_state = "pine_1"

/obj/structure/flora/tree/tall/whitesands
	name = "whitesands pine"
	color = "#846996"
	icon_state = "pine_1"

/obj/structure/flora/tree/tall/whitesands/Initialize(mapload)
	. = ..()
	color = pick("#846996", "#7b4e99", "#924fab")
	icon_state = "pine_[rand(1, 2)]"

/// Maguaro cactus - frigid tundra cactus
/obj/structure/flora/tree/cactus
	name = "maguaro cactus"
	desc = "A hardy species of modified Saguaro cacti, originating from the Sol system. Initially planted on Mars to help prevent soil erosion, it can now be found on frigid tundras across known space."
	icon = '_horizon/icons/obj/flora/bigtrees.dmi'
	icon_state = "cactus1"
	density = TRUE

/obj/structure/flora/tree/cactus/Initialize(mapload)
	. = ..()
	icon_state = "cactus[rand(1, 4)]"

/// Petrified tree - barren purplish trunk
/obj/structure/flora/tree/dead/barren
	name = "petrified tree"
	desc = "An ancient trunk, mummified by the passage of time. This one still has some purple to it."
	color = "#846996"
	icon = '_horizon/icons/obj/flora/barren_tree.dmi'
	icon_state = "barren_large"

/obj/structure/flora/tree/dead/barren/Initialize(mapload)
	. = ..()
	color = pick("#846996", "#7b4e99", "#924fab")
	icon_state = "barren_large"

// ============================================================
// MARK: DRIFTWOOD (beach debris)
// ============================================================

/// Driftwood sticks
/obj/structure/flora/driftwood
	name = "driftwood"
	desc = "Flotsam, jetsam, all molded down in the unforgiving sea."
	icon = '_horizon/icons/obj/flora/grass-sticks.dmi'
	icon_state = "stick2"
	base_icon_state = "stick"
	density = FALSE

/obj/structure/flora/driftwood/Initialize(mapload)
	. = ..()
	icon_state = "stick[rand(1, 4)]"

/// Driftwood log - the big one
/obj/structure/flora/driftlog
	name = "driftwood log"
	desc = "Better log this one in the database."
	icon = '_horizon/icons/obj/flora/grass-sticks.dmi'
	icon_state = "dry_log"
	density = FALSE

// ============================================================
// MARK: SNOW ROCK (dense ice boulder)
// ============================================================

/// Snow-covered rock - the ice moon boulder
/obj/structure/flora/rock/snow
	name = "snowy rock"
	desc = "A large rock covered in a layer of snow."
	icon = '_horizon/icons/obj/flora/rocks.dmi'
	icon_state = "snowrock_2"
	base_icon_state = "snowrock"
	//number_of_variants = 0 // manual rand(1,4) below

/obj/structure/flora/rock/snow/Initialize(mapload)
	. = ..()
	icon_state = "snowrock_[rand(1, 4)]"

/obj/structure/flora/rock/snow/get_potential_products()
	return list(/obj/item/stack/sheet/mineral/snow = 1)

/obj/structure/flora/rock/pile/lava/Initialize(mapload)
	. = ..()
	icon_state = "lavarocks[rand(1, 3)]"
	update_appearance()
