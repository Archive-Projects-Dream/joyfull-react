// Arena: a standalone team mode. A series of rounds on reservation-loaded maps (team fight and CTF).

#define ARENA_TEAM_RED "red"
#define ARENA_TEAM_BLUE "blue"
/// Names of the teams of the CTF controllers, the defines of ctf_game.dm are undefined at the end of that file
#define ARENA_CTF_RED "Red"
#define ARENA_CTF_BLUE "Blue"

#define ARENA_MODE_TEAMFIGHT "teamfight"
#define ARENA_MODE_CTF "ctf"

/// Automatic map selection categories. Deathmatch currently uses the TeamFight ruleset.
#define ARENA_MAP_CATEGORY_ALL "all"
#define ARENA_MAP_CATEGORY_CTF "ctf"
#define ARENA_MAP_CATEGORY_DEATHMATCH "deathmatch"

#define ARENA_STAGE_WAITING "waiting"
#define ARENA_STAGE_LOADING "loading"
#define ARENA_STAGE_PREP "prep"
#define ARENA_STAGE_ACTIVE "active"
#define ARENA_STAGE_ENDING "ending"
#define ARENA_STAGE_DONE "done"
#define ARENA_STAGE_OVER "over"

/// Rounds in a series, after the last one the server round ends
#define ARENA_SERIES_ROUNDS 10
/// A team is closed for new players if it would get more players than the other one by this amount
#define ARENA_MAX_TEAM_DIFF 1
/// Pause between the rounds: players can join, spawn and pick the class
#define ARENA_PREP_TIME (10 SECONDS)
#define ARENA_ROUND_TIME (3 MINUTES)
#define ARENA_CTF_ROUND_TIME (6 MINUTES)
#define ARENA_ENDING_TIME (8 SECONDS)
/// A hit counts as a kill if the victim died within this time after it
#define ARENA_KILL_CREDIT_TIME (10 SECONDS)
#define ARENA_KILLFEED_TIME (8 SECONDS)
#define ARENA_KILLFEED_LINES 6
/// Parameter of the server start that runs the arena: DreamDaemon -params "arena=1"
/// map_name of _maps/map_jsons/arena_hub.json
#define ARENA_HUB_MAP_NAME "Arena Hub"
/// Free turfs around the map on the levels of a multi-Z stack, the cordon is placed on the first of them
#define ARENA_STACK_BORDER 2
#define ARENA_LAUNCH_PARAMETER "arena"
#define ARENA_DEFAULT_CLASS "ak"
#define ARENA_FIGHTER_MAX_HEALTH 100
#define ARENA_WEAPON_DROP_TIMEOUT (60 SECONDS)

#define ARENA_MUSIC_PHASE_LOBBY "lobby"
#define ARENA_MUSIC_PHASE_HUB "hub"
#define ARENA_MUSIC_PHASE_COMBAT "combat"
#define ARENA_MUSIC_BASE_VOLUME 35
#define ARENA_MUSIC_CROSSFADE_TIME (3 SECONDS)

/// Spent casings stay on the floor this long, and no more than the limit of them at the same time
#define ARENA_CASING_LIFETIME (20 SECONDS)
#define ARENA_CASING_LIMIT 150

#define ARENA_TRAIT "arena"

/// from /datum/ctf_controller/victory(): (winning_team)
#define COMSIG_CTF_VICTORY "ctf_victory"

#define COMSIG_KB_ARENA_SCOREBOARD_DOWN "keybinding_arena_scoreboard_down"

#define HUD_GHOST_ARENA "ghost_arena"
#define ui_ghost_arena "SOUTH:6,CENTER+4:24"
