// [HORIZON-EDIT] DOPPLER_CUSTOMIZATION
// Species support for the ported customization module.

/// Species that never receive generic mutant organs (ported from DopplerShift).
GLOBAL_LIST_INIT(species_blacklist_no_mutant, list(
	/datum/species/human,
))

/// Species that never receive humanoid-form organs (ported from DopplerShift).
GLOBAL_LIST_INIT(species_blacklist_no_humanoid, list(
	/datum/species/golem,
))

/**
 * Determines if we're allowed to regenerate a mutant appearance/organ
 * associated with the feature key. By default, returns FALSE if we can't
 * have mutant organs.
 */
/datum/species/proc/can_regenerate_mutant_feature(feature_key)
	if (type in GLOB.species_blacklist_no_mutant)
		return FALSE
	return TRUE
// [/HORIZON-EDIT]
