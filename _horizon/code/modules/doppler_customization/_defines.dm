// Doppler customization port: defines
// Ported from DopplerShift modular_doppler/modular_customization + ~doppler_defines
// [HORIZON-EDIT] DOPPLER_CUSTOMIZATION

// ~color source defines for sprite accessories (Doppler scheme)
#define USE_ONE_COLOR "one_color"
#define USE_MATRIXED_COLORS "matrixed_colors"

// ~matrix colors for being husked
#define HUSK_COLOR_LIST list(list(0.64, 0.64, 0.64, 0), list(0.64, 0.64, 0.64, 0), list(0.64, 0.64, 0.64, 0), list(0, 0, 0, 1))

// ~default feature colors
#define DEFAULT_MATRIXED_FEATURE_COLORS list("#ffffff", "#ffffff", "#ffffff")

// ~default color markers for sprite accessories
#define DEFAULT_PRIMARY 1
#define DEFAULT_SECONDARY 2
#define DEFAULT_TERTIARY 3
#define DEFAULT_MATRIXED 4 // Uses all three colors for a matrix
#define DEFAULT_SKIN_OR_PRIMARY 5 // Uses skin tone color if the character uses one, otherwise primary

// ~mutant accessory layering affix
#define MUTANT_ACCESSORY_NO_AFFIX "mutant_accessory_no_affix"

// ~variant keys (which animal type an organ/accessory belongs to)
#define NO_VARIATION "none"
#define ALIEN "alien"
#define ETHEREAL "ethereal"
#define BIRD "bird"
#define BUG "bug"
#define BUNNY "bunny"
#define CAT "cat"
#define CARP "carp"
#define CYBERNETIC "cybernetic"
#define DEER "deer"
#define DOG "dog"
#define FISH "fish"
#define FOX "fox"
#define FROG "frog"
#define HUMANOID "humanoid"
#define LIZARD "lizard"
#define MONKEY "monkey"
#define MOUSE "mouse"
#define MOTH "moth"
#define ROACH "roach"
#define SKINTONE "skintone"
#define TESHARI "teshari"
#define LIZARED "lizarded"

// ~extra external organ slots
#define ORGAN_SLOT_EXTERNAL_BREASTS "breasts"
#define ORGAN_SLOT_EXTERNAL_FLUFF "fluff"
#define ORGAN_SLOT_EXTERNAL_TAUR "taur"

// ~organ visibility modes
#define ORGAN_VISIBILITY_MODE_NORMAL "Normal"
#define ORGAN_VISIBILITY_MODE_ALWAYS_SHOW "Always Show"

// ~underwear visibility flags (module verbs/human.dm)
#define UNDERWEAR_HIDE_SOCKS (1<<0)
#define UNDERWEAR_HIDE_SHIRT (1<<1)
#define UNDERWEAR_HIDE_UNDIES (1<<2)
#define UNDERWEAR_HIDE_BRA (1<<3)
#define UNDERWEAR_HIDE_ALL (UNDERWEAR_HIDE_SOCKS | UNDERWEAR_HIDE_SHIRT | UNDERWEAR_HIDE_UNDIES | UNDERWEAR_HIDE_BRA)

// ~preview preferences
#define PREVIEW_PREF_JOB "Job"
#define PREVIEW_PREF_LOADOUT "Loadout"
#define PREVIEW_PREF_UNDERWEAR "Underwear"
#define PREVIEW_PREF_NAKED "Naked"

// ~extra DNA feature keys (ported)
#define FEATURE_EARS_LIZARD "ears_lizard"
#define FEATURE_EARS_FOX "ears_fox"
#define FEATURE_EARS_DOG "ears_dog"
#define FEATURE_EARS_BUNNY "ears_bunny"
#define FEATURE_EARS_BIRD "ears_bird"
#define FEATURE_EARS_MOUSE "ears_mouse"
#define FEATURE_EARS_MONKEY "ears_monkey"
#define FEATURE_EARS_DEER "ears_deer"
#define FEATURE_EARS_FISH "ears_fish"
#define FEATURE_EARS_BUG "ears_bug"
#define FEATURE_EARS_HUMANOID "ears_humanoid"
#define FEATURE_EARS_CYBERNETIC "ears_cybernetic"
#define FEATURE_EARS_ALIEN "ears_alien"
#define FEATURE_EARS_TESHARI "ears_teshari"
#define FEATURE_EARS_COLORS "ears_colors"
#define FEATURE_TAIL_DOG "tail_dog"
#define FEATURE_TAIL_FOX "tail_fox"
#define FEATURE_TAIL_BUNNY "tail_bunny"
#define FEATURE_TAIL_ETHEREAL "tail_ethereal"
#define FEATURE_TAIL_BIRD "tail_bird"
#define FEATURE_TAIL_DEER "tail_deer"
#define FEATURE_TAIL_BUG "tail_bug"
#define FEATURE_TAIL_CYBERNETIC "tail_cybernetic"
#define FEATURE_TAIL_HUMANOID "tail_humanoid"
#define FEATURE_TAIL_ALIEN "tail_alien"
#define FEATURE_TAIL_TESHARI "tail_teshari"
#define FEATURE_TAIL_OTHER "tail_other"
#define FEATURE_MARKINGS_COLORS "markings_colors"
#define FEATURE_FRILLS_COLORS "frills_colors"
#define FEATURE_HORNS_COLORS "horns_colors"
#define FEATURE_MOTH_MARKS_COLORS "moth_marksings_colors"
#define FEATURE_ANTENNAE_COLORS "antennae_colors"
#define FEATURE_SNOUT_COLORS "snout_colors"
#define FEATURE_WINGS_COLORS "wings_colors"
#define FEATURE_TAIL_COLORS "tail_colors"
#define FEATURE_BREASTS "breasts"
#define FEATURE_BREASTS_COLORS "breasts_colors"
#define FEATURE_TAUR "taur"
#define FEATURE_TAUR_COLORS "taur_colors"
#define FEATURE_FLUFF "fluff"
#define FEATURE_FLUFF_COLORS "fluff_colors"
#define FEATURE_POD_HAIR_COLORS "pod_hair_colors"
#define FEATURE_SYNTHETIC_CHARGING_METHOD "synthetic_charging_method"

// ~extra external overlay bitflags (module markings)
#define EXTERNAL_ADJACENT_2 (1 << 2)
#define EXTERNAL_ADJACENT_3 (1 << 3)
#define EXTERNAL_HAND (1 << 5)
#define EXTERNAL_BODY_FRONT_UNDER_CLOTHES (1 << 6)

// ~extra mutation sources
#define MUTATION_SOURCE_ORGAN "organ"

// ~markings category (TGUI preference grouping)
#define PREFERENCE_CATEGORY_MARKINGS "markings"

// ~markings list length
#define MARKING_LIST_LEN 24

// ~synthetic stomach charging
#define CHARGING_METHOD_STANDARD "Standard"
#define CHARGING_METHOD_SYNDIE "Syndicate"


// ~dna feature marking list item locations (ported markings system)
#define MARKING_HEAD 1
#define MARKING_HEAD2 2
#define MARKING_HEAD3 3
#define MARKING_CHEST 4
#define MARKING_CHEST2 5
#define MARKING_CHEST3 6
#define MARKING_RARM 7
#define MARKING_RARM2 8
#define MARKING_RARM3 9
#define MARKING_LARM 10
#define MARKING_LARM2 11
#define MARKING_LARM3 12
#define MARKING_LHAND 13
#define MARKING_LHAND2 14
#define MARKING_LHAND3 15
#define MARKING_RHAND 16
#define MARKING_RHAND2 17
#define MARKING_RHAND3 18
#define MARKING_LLEG 19
#define MARKING_LLEG2 20
#define MARKING_LLEG3 21
#define MARKING_RLEG 22
#define MARKING_RLEG2 23
#define MARKING_RLEG3 24

// [HORIZON-EDIT] DOPPLER_CUSTOMIZATION
// ~extra body layer (between BODY_FRONT_LAYER 2.5 and HANDS_LAYER 3 in this codebase)
#define BODY_FRONT_UNDER_CLOTHES_LAYER 2.6
// [/HORIZON-EDIT]

// ~taur body shapes (ported taurs system)
#define BODYSHAPE_TAUR (1<<7)
#define BODYSHAPE_TAUR_SNAKE (1<<8)
#define BODYSHAPE_TAUR_HOOF (1<<9)
#define BODYSHAPE_TAUR_PAW (1<<10)
#define BODYSHAPE_TAUR_ALL (BODYSHAPE_TAUR_SNAKE|BODYSHAPE_TAUR_HOOF|BODYSHAPE_TAUR_PAW)
#define BODYSHAPE_HIDE_SHOES (1<<11)
// ~taur bodytype flag (next free bit in this codebase)
#define BODYTYPE_TAUR (1<<10)
// ~taur bodypart icon + limb id
#define BODYPART_ICON_TAUR 'icons/mob/human/bodyparts.dmi'
#define LIMBS_TAUR "taur"
// ~taur clothing clipping mask
#define DEFAULT_TAUR_CLIPPING_MASK "taur"

// ~missing defines located during compile fixes
#define BAT "bat"
#define TRAIT_ANIMALISTIC "animalistic"
#define CONSCIOUS 0




// ~charging stomach defines (adapted port)
#define CHARGING_STOMACH_CHARGE_FULL (2000000)
#define CHARGING_STOMACH_CHARGE_START CHARGING_STOMACH_CHARGE_FULL
#define CHARGING_STOMACH_REVIVAL_CHARGE (CHARGING_STOMACH_CHARGE_FULL / 10)
#define CHARGING_STOMACH_DISCHARGE_RATE (CHARGING_STOMACH_CHARGE_FULL / 2000)
#define CHARGING_STOMACH_EMP_DISCHARGE (CHARGING_STOMACH_DISCHARGE_RATE * 30)

