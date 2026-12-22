/// Breathable cool twilight fungal cavern atmosphere shared uniformly across Z3, Z2, Z1,
/// openspace shafts, and spore water so zero gas-mix boundary churn occurs across chasms.
#define MYCELIAL_ABYSS_ATMOS (GAS_O2 + "=22;" + GAS_N2 + "=82;TEMP=288.15")

// Worldgen v2 symbolic plan cell IDs (shared by /datum/worldgen_v2 and unit tests)
#define WG2_OPEN 0

#define WG2_Z3_LOAM 1
#define WG2_Z3_MOSS 2
#define WG2_Z3_STONE 3
#define WG2_Z3_WATER 4
#define WG2_Z3_AMBER 5

#define WG2_Z2_HUMUS 10
#define WG2_Z2_LICHEN 11
#define WG2_Z2_WATER 12
#define WG2_Z2_WALL 13
#define WG2_Z2_BRIDGE_WATER 14
#define WG2_Z2_BRIDGE_OPEN 15
#define WG2_Z2_CRYSTAL 16

#define WG2_Z1_BASALT 20
#define WG2_Z1_CARPET 21
#define WG2_Z1_SANCTUM 22
#define WG2_Z1_WATER 23
#define WG2_Z1_WALL 24

// Waterfall overlay kinds stored per plan tile
#define WG2_WF_NONE 0
#define WG2_WF_LIP 1
#define WG2_WF_CURTAIN 2
#define WG2_WF_PLUNGE 3
#define WG2_WF_WALL_ENTRY 4
#define WG2_WF_BRINK_MIST 5

// Weather & spore immunity traits for Mycelial Abyss
#define TRAIT_SPORE_SQUALL_IMMUNE "spore_squall_immune"
#define TRAIT_SOVEREIGN_BLOOM_IMMUNE "sovereign_bloom_immune"
#define MYCELIAL_POULTICE_TRAIT "mycelial_poultice"

// ─── joyfull port extras ─────────────────────────────────────────────────────

/// Layered mycelial ambience (paths remapped for this codebase).
#define PLANET_MYCELIAL_CANOPY_AMBIENCE list( \
	'sound/mycelial_abyss/ambience_canopy_1.ogg', \
	'sound/mycelial_abyss/ambience_canopy_2.ogg', \
	'sound/ambience/misc/ambiodd.ogg', \
	'sound/ambience/misc/ambimystery.ogg')
#define PLANET_MYCELIAL_TERRACES_AMBIENCE list( \
	'sound/mycelial_abyss/ambience_terraces_1.ogg', \
	'sound/ambience/lavaland/ambicave.ogg', \
	'sound/ambience/misc/ambimystery.ogg')
#define PLANET_MYCELIAL_ABYSS_AMBIENCE list( \
	'sound/mycelial_abyss/ambience_abyss_1.ogg', \
	'sound/mycelial_abyss/ambience_abyss_2.ogg', \
	'sound/ambience/lavaland/ambicave.ogg', \
	'sound/ambience/misc/ambiodd.ogg')

/// Smoothing groups (string-keyed; joyfull's highest turf group is 69).
#define SMOOTH_GROUP_MYCELIAL_LOAM S_TURF(70)
#define SMOOTH_GROUP_MYCELIAL_STONE S_TURF(71)
#define SMOOTH_GROUP_MYCELIAL_MOSS S_TURF(72)
#define SMOOTH_GROUP_MYCELIAL_HUMUS S_TURF(73)
#define SMOOTH_GROUP_MYCELIAL_LICHEN S_TURF(74)
#define SMOOTH_GROUP_MYCELIAL_BRIDGE S_TURF(75)
#define SMOOTH_GROUP_MYCELIAL_TERRACE_WALL S_TURF(76)
#define SMOOTH_GROUP_MYCELIAL_BASALT S_TURF(77)
#define SMOOTH_GROUP_MYCELIAL_SANCTUM S_TURF(78)
#define SMOOTH_GROUP_MYCELIAL_CARPET S_TURF(79)
#define SMOOTH_GROUP_MYCELIAL_ABYSS_WALL S_TURF(80)
#define SMOOTH_GROUP_MYCELIAL_VEIN S_TURF(81)
#define SMOOTH_GROUP_MYCELIAL_AMBER_MEADOW S_TURF(82)
#define SMOOTH_GROUP_MYCELIAL_CRYSTAL_TERRACE S_TURF(83)

/// Z-trait the spore squall weather keys off of.
#define ZTRAIT_SPORE_SQUALL "spore_squall"

/// Voidcrew zone bands (kept so landmark scaling ports unchanged).
#define ZONE_GREEN "green"
#define ZONE_YELLOW "yellow"
#define ZONE_RED "red"

/// Voidcrew2 bandage finish sound, remapped to this codebase's gauze set.
#define SFX_BANDAGE_END pick('sound/items/gauze/bandage_end1.ogg', 'sound/items/gauze/bandage_end2.ogg', 'sound/items/gauze/bandage_end3.ogg')
