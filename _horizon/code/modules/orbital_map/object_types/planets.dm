/datum/orbital_object/planet/rocky
        map_name = "Rocky Wastes"  // the map this world generates
        supercruise_color = "#8B7355"  // Brown
        description = "A barren rocky world with a thin, cold atmosphere and scattered rocks."
        map_generator_type = /datum/map_generator/planet_generator/rocky
        baseturf_type = /turf/open/misc/asteroid

/datum/orbital_object/planet/ice
        map_name = "Frozen Wastes"  // the map this world generates
        supercruise_color = "#B0E0E6"  // Light blue
        description = "A frozen ice world with an extremely cold atmosphere and ice formations."
        map_generator_type = /datum/map_generator/planet_generator/ice
        baseturf_type = /turf/open/space/basic

/datum/orbital_object/planet/gas
        map_name = "Gas Giant"  // the map this world generates
        supercruise_color = "#FFA07A"  // Light orange
        radius = 94
        planet_surface = "gas_giant"
        description = "A massive gas giant. Landing is impossible."
        landable = FALSE
        map_generator_type = null // No landing

/datum/orbital_object/planet/lava
        map_name = "Volcanic World"  // the map this world generates
        supercruise_color = "#FF4500"  // Red-orange
        description = "A volcanic hellscape with extreme heat, toxic fumes, and flowing lava."
        map_generator_type = /datum/map_generator/planet_generator/lava
        baseturf_type = /turf/open/lava/smooth

/datum/orbital_object/planet/oceanic
        map_name = "Beach World"  // the map this world generates
        supercruise_color = "#4682B4"  // Steel blue
        radius = 68
        planet_surface = "oceanic"
        description = "A world covered in vast oceans with sandy beaches and a breathable atmosphere."
        map_generator_type = /datum/map_generator/planet_generator/beach
        baseturf_type = /turf/open/space/basic

/datum/orbital_object/planet/desert
        map_name = "Desert Dunes"  // the map this world generates
        supercruise_color = "#DEB887"  // Burlywood
        description = "An arid desert planet with scorching heat, dry air, and endless sand dunes."
        map_generator_type = /datum/map_generator/planet_generator/desert
        baseturf_type = /turf/open/misc/asteroid

/datum/orbital_object/planet/forest
        map_name = "Jungle World"  // the map this world generates
        supercruise_color = "#228B22"  // Forest green
        radius = 68
        planet_surface = "oceanic"
        description = "A lush green world with dense jungle vegetation, exotic flora, and humid air."
        map_generator_type = /datum/map_generator/planet_generator/jungle
        baseturf_type = /turf/open/misc/grass

/datum/orbital_object/planet/toxic
        map_name = "Wasteland"  // the map this world generates
        supercruise_color = "#9B59B6"  // Purple
        description = "A toxic wasteland filled with hazardous gases, radiation, and industrial ruins."
        map_generator_type = /datum/map_generator/planet_generator/wasteland
        baseturf_type = /turf/open/misc/asteroid

/datum/orbital_object/planet/moon
        map_name = "Moon"  // the map this world generates
        supercruise_color = "#D1C3C3"  // Pale gray
        description = "A terrestrial satellite. Airless regolith plains, cratered highlands and titanium-rich tunnels below."
        map_generator_type = /datum/map_generator/planet_generator/moon
        baseturf_type = /turf/open/misc/asteroid/moon

/datum/orbital_object/planet/shrouded
        map_name = "Shrouded World"  // the map this world generates
        supercruise_color = "#783CA4"  // Dark violet
        description = "A world shrouded in a perpetual storm of bizarre particles that absorb almost all waves on the electromagnetic spectrum."
        map_generator_type = /datum/map_generator/planet_generator/shrouded
        baseturf_type = /turf/open/misc/asteroid/shrouded

/datum/orbital_object/planet/water
        map_name = "Water World"  // the map this world generates
        supercruise_color = "#1B364D"  // Murky deep blue
        radius = 68
        planet_surface = "oceanic"
        description = "A planet entirely covered in stormy water, with cave systems below hiding dry oxygen pockets."
        map_generator_type = /datum/map_generator/planet_generator/waterplanet
        baseturf_type = /turf/open/water/stormy_planet

/datum/orbital_object/planet/asteroid
        map_name = "Asteroid Field"  // the map this world generates
        supercruise_color = "#9A8C7A"  // Coarse gray-brown
        radius = 42
        description = "A scattered field of mineral-rich asteroids. No gravity worth the name, and the hollows crawl with carp."
        map_generator_type = /datum/map_generator/planet_generator/asteroid
        baseturf_type = /turf/open/misc/asteroid/field

/datum/orbital_object/planet/whitesands
        map_name = "White Sands"  // the map this world generates
        supercruise_color = "#EEEEEE"  // Salted white
        description = "A cold salt-desert world: mushroom dunes, purple grass strips with strange pines, and volcanic tunnels below."
        map_generator_type = /datum/map_generator/planet_generator/whitesands
        baseturf_type = /turf/open/misc/asteroid/whitesands

/datum/orbital_object/planet/rockplanet
        map_name = "Iron Wastes"  // the map this world generates
        supercruise_color = "#A0522D"  // Rust red
        description = "A rust-red iron world: russet stones, maguaro cacti, arid gardens and wetland cottongrass over cracked-iron caves."
        map_generator_type = /datum/map_generator/planet_generator/rockplanet
        baseturf_type = /turf/open/misc/asteroid/rockplanet

// ============================================================================
// PORTED PLANET TYPES
// ============================================================================

/datum/orbital_object/planet/vc_snow
        map_name = "Frozen Pines"  // the map this world generates
        supercruise_color = "#DCE0E8"  // Pale frost
        description = "A frozen Voidcrew world: pine forests, windswept arctic flats and frozen lakes stalked by wolf packs, with christmas-tree groves hiding presents."
        map_generator_type = /datum/map_generator/planet_generator/vc_snow
        baseturf_type = /turf/open/misc/asteroid/snow

/datum/orbital_object/planet/vc_lava
        map_name = "Ashen Plains"  // the map this world generates
        supercruise_color = "#C1440E"  // Ember orange
        description = "A volcanic Voidcrew world: flat basalt plains under constant ashfall, where megafauna and goliath nests rule the tunnels below."
        map_generator_type = /datum/map_generator/planet_generator/vc_lava
        baseturf_type = /turf/open/misc/asteroid/basalt/lava_land_surface

/datum/orbital_object/planet/vc_beach
        map_name = "Tropic Isles"  // the map this world generates
        supercruise_color = "#40C4A8"  // Tropical teal
        radius = 68
        planet_surface = "oceanic"
        description = "A tropical Voidcrew world: palm shores, beach chairs and ocean carp, with lush jungles inland and glowing caves beneath."
        map_generator_type = /datum/map_generator/planet_generator/vc_beach
        baseturf_type = /turf/open/misc/beach/sand

/datum/orbital_object/planet/vc_jungle
        map_name = "Deep Jungle"  // the map this world generates
        supercruise_color = "#2E7D32"  // Deep jungle green
        radius = 68
        planet_surface = "oceanic"
        description = "A jungle Voidcrew world: monkeys and gorillas in a dense canopy, mudland tarantulas and bright underground gardens."
        map_generator_type = /datum/map_generator/planet_generator/vc_jungle
        baseturf_type = /turf/open/misc/grass/jungle

/datum/orbital_object/planet/vc_wasteland
        map_name = "Dead Wasteland"  // the map this world generates
        supercruise_color = "#8A7A5A"  // Dusty brown
        description = "A wasteland Voidcrew world: dead forests, rusted ruins, minefields and glowing nuclear zones with ancient goliaths in the caves."
        map_generator_type = /datum/map_generator/planet_generator/vc_wasteland
        baseturf_type = /turf/open/misc/ashplanet

// ============================================================================
// MYCELIAL ABYSS (full Voidcrew2 planets-branch port, worldgen v2)
// ============================================================================

/datum/orbital_object/planet/mycelial
        map_name = "Mycelial Abyss"  // the map this world generates
        supercruise_color = "#54D8C4"  // Glowing fungal teal
        radius = 68
        planet_surface = "oceanic"
        description = "A layered fungal world cut by deep bioluminescent chasms, with root terraces and a glowing abyss beneath the canopy."
        map_generator_type = /datum/map_generator/planet_generator/mycelial
        baseturf_type = /turf/open/misc/mycelial/canopy_loam
        planet_size = 123
