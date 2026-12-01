// Arena: team matches on reservation-loaded maps (team fight and CTF)

#define ARENA_TEAM_RED "red"
#define ARENA_TEAM_BLUE "blue"

#define ARENA_MODE_TEAMFIGHT "teamfight"
#define ARENA_MODE_CTF "ctf"

#define ARENA_STAGE_LOADING "loading"
#define ARENA_STAGE_FREEZE "freeze"
#define ARENA_STAGE_ACTIVE "active"
#define ARENA_STAGE_ENDING "ending"
#define ARENA_STAGE_CLEANUP "cleanup"
#define ARENA_STAGE_DONE "done"

#define ARENA_MIN_PLAYERS 2
#define ARENA_QUEUE_TEAM_A "a"
#define ARENA_QUEUE_TEAM_B "b"
#define ARENA_QUEUE_AUTO "auto"
#define CTF_ARENA_GAME_ID "arena_mode"
/// Pause between the end of a match and the loading of the next map
#define ARENA_INTERMISSION (15 SECONDS)
/// Time given to fill both sides before a match is locked in
#define ARENA_READY_COUNTDOWN (20 SECONDS)
/// Time at the start of a team fight round, players pick a class and cannot move
#define ARENA_FREEZE_TIME (15 SECONDS)
/// Time after which a match ends in a draw (or by the alive count in a team fight)
#define ARENA_TEAMFIGHT_TIME (4 MINUTES)
#define ARENA_CTF_TIME (20 MINUTES)

#define ARENA_TRAIT "arena"
#define TRAIT_ARENA_PLAYER "arena_player"

/// from /datum/ctf_controller/victory(): (winning_team)
#define COMSIG_CTF_VICTORY "ctf_victory"
