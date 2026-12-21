// [HORIZON-EDIT] DOPPLER_CUSTOMIZATION
// Module globals (must be included after __globals.dm — lives in _horizon_dream.dme)

/// This list gets read by the dropdown pref when a player chooses what type of sprite accessory to access
GLOBAL_LIST_INIT(mutant_variations, list(
	ALIEN,
	ETHEREAL,
	BIRD,
	BUG,
	BUNNY,
	CAT,
	CYBERNETIC,
	DEER,
	DOG,
	FISH,
	FOX,
	HUMANOID,
	LIZARD,
	MONKEY,
	MOUSE,
))

/// This list gets read by the animalistic preference for genemod and anthros
GLOBAL_LIST_INIT(genemod_variations, list(
	BIRD,
	BUG,
	BUNNY,
	CAT,
	CARP,
	DEER,
	DOG,
	FISH,
	FOX,
	FROG,
	LIZARD,
	MONKEY,
	MOUSE,
	ROACH,
	BAT,
	NO_VARIATION,
))

/// Cached chat colors, keyed by mob name (chat color module)
GLOBAL_LIST_INIT(chat_colors_by_mob_name, list(
	"Unknown" = list("#ffffff", "#d8d8d8"),
))

/// Synth Charging Methods (Stomach Types)
GLOBAL_LIST_INIT(synth_charging_method_options, list(
	"Power Cord" = /obj/item/organ/stomach/charging/power_cord,
))
// [/HORIZON-EDIT]
