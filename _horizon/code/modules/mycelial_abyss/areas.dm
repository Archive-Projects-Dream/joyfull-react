// =============================================================================
// MYCELIAL ABYSS AREAS (ported from Voidcrew2; adapted to joyfull areas)
// =============================================================================

/// Z3 Canopy Shelf - twilight bioluminescent highland plateau (ambient lit, open sky).
/area/planet/mycelial_canopy
        name = "\improper Mycelial Canopy Shelf"
        icon_state = "green"
        sound_environment = SOUND_ENVIRONMENT_FOREST
        ambientsounds = PLANET_MYCELIAL_CANOPY_AMBIENCE
        outdoors = TRUE
        static_lighting = FALSE
        base_lighting_color = "#6E98A8"
        base_lighting_alpha = 185
        area_flags = CAVES_ALLOWED | FLORA_ALLOWED | MOB_SPAWN_ALLOWED

/// Z2 Root Terraces - shaded subterranean terraces beneath the canopy overhangs.
/area/planet/mycelial_terraces
        name = "\improper Root Terraces"
        icon_state = "yellow"
        sound_environment = SOUND_ENVIRONMENT_CAVE
        ambientsounds = PLANET_MYCELIAL_TERRACES_AMBIENCE
        outdoors = FALSE
        static_lighting = TRUE
        base_lighting_color = "#426270"
        base_lighting_alpha = 96
        area_flags = CAVES_ALLOWED | FLORA_ALLOWED | MOB_SPAWN_ALLOWED

/// Z1 Mycelial Abyss - deep bioluminescent caverns woven with pulsing spore veins.
/area/planet/mycelial_abyss
        name = "\improper Mycelial Abyss"
        icon_state = "purple"
        sound_environment = SOUND_ENVIRONMENT_CAVE
        ambientsounds = PLANET_MYCELIAL_ABYSS_AMBIENCE
        outdoors = FALSE
        static_lighting = TRUE
        base_lighting_color = "#3A2C54"
        base_lighting_alpha = 60
        area_flags = CAVES_ALLOWED | FLORA_ALLOWED | MOB_SPAWN_ALLOWED

/// Z1 Sovereign Sanctum - vaulted obsidian chamber at the heart of the Abyss.
/area/planet/mycelial_sanctum
        name = "\improper Sovereign Sanctum"
        icon_state = "purple"
        sound_environment = SOUND_ENVIRONMENT_AUDITORIUM
        ambientsounds = PLANET_MYCELIAL_ABYSS_AMBIENCE
        outdoors = FALSE
        static_lighting = TRUE
        base_lighting_color = "#4A3660"
        base_lighting_alpha = 72
        area_flags = HIDDEN_AREA | NOTELEPORT | CAVES_ALLOWED | FLORA_ALLOWED | MOB_SPAWN_ALLOWED
