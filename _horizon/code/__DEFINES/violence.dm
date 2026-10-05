/// Final round index (1-based). After VIOLENCE_FINAL_ROUND the mode ends.
#define VIOLENCE_FINAL_ROUND 11

/// Playmode constants — picked at the start of every round if not forced by admins.
#define VIOLENCE_PLAYMODE_TEAMFIGHT "стенка на стенку"
#define VIOLENCE_PLAYMODE_TAG "тэг-тим"
#define VIOLENCE_PLAYMODE_PVE "выживание"

/// Visual / audio theme for the arena, drives music + ambient effects.
#define VIOLENCE_THEME_STD "std"
#define VIOLENCE_THEME_HOTLINE "hotline"
#define VIOLENCE_THEME_WARFARE "warfare"
#define VIOLENCE_THEME_CYBER "cyber"

// Job titles unique to Horizon-Dream (combatant TDM gamemode + legacy roles).
// All TG core job defines live in code/__DEFINES/jobs.dm and must NOT be redefined here.
#define JOB_INTERN "Intern"
#define JOB_BOMJ "Bomj"
#define JOB_COMBATANT_RED "Combantant: Red"
#define JOB_COMBATANT_BLUE "Combantant: Blue"
#define JOB_FREELANCER "Freelancer"
#define JOB_RUST_ENJOYER "Rust Survivor"
//Security
#define JOB_FIELD_MEDIC "Field Medic"
#define JOB_SPECIALIST "Specialist"
#define JOB_RUSSIAN_OFFICER "Russian Officer"
#define JOB_VETERAN "Veteran"
//Engineering
#define JOB_MECHANIC "Mechanic"
//Medical
#define JOB_VIROLOGIST "Virologist"
//Science
#define JOB_HACKER "Hacker"
//Supply
#define JOB_RANGER "Exploration Crew"
#define JOB_HUNTER "Hunter"
#define JOB_TRADER "Trader"

// Experience categories used by SSviolence to group combatant jobs for the spawn menu.
// These are Horizon-Dream-specific extensions; the standard EXP_TYPE_* set lives in code/__DEFINES/jobs.dm.
#define EXP_TYPE_COMBATANT_RED (1<<20)
#define EXP_TYPE_COMBATANT_BLUE (1<<21)

/// Atom flags_1 bit: marks atoms that should survive SSviolence's clean_arena() sweep.
/// Set on roundstart fixtures so they are not qdel'd between rounds.
#define KEEP_ON_ARENA_1 (1<<19)
