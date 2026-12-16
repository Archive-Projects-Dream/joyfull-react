
#define GRAVITATIONAL_CONSTANT 1

//Once the acceleration towards this object is smaller than this value, it will be ignored.
#define MINIMUM_EFFECTIVE_GRAVITATIONAL_ACCEELRATION 0.0001

#define ORBITAL_UPDATE_RATE (1 SECONDS)	//10 stupidseconds
#define ORBITAL_UPDATE_RATE_SECONDS 1	//1 second
#define ORBITAL_UPDATES_PER_SECOND 1	//1 per second

#define PRIMARY_ORBITAL_MAP "primary"

//Orbital map collision detection
//Objects cannot have a radius greater than this value /3 without refactoring.
#define ORBITAL_MAP_ZONE_SIZE 600		//The size of a collision detection zone on an orbital map.

//Vector position updates
#define MOVE_ORBITAL_BODY(body_to_move, new_x, new_y) \
	do {\
		var/prev_x = body_to_move.position.x;\
		var/prev_y = body_to_move.position.y;\
		body_to_move.position.x = new_x;\
		body_to_move.position.y = new_y;\
		var/datum/orbital_map/attached_map = SSorbits.orbital_maps[body_to_move.orbital_map_index];\
		attached_map.on_body_move(body_to_move, prev_x, prev_y);\
	} while (FALSE)

//Collision flags
#define COLLISION_UNDEFINED (1 << 0) //Default flag
#define COLLISION_SHUTTLES (1 << 1)	//Shuttle collision flag
#define COLLISION_Z_LINKED (1 << 2)	//Z linked collision flag
#define COLLISION_METEOR (1 << 3) //Meteor collisions

//Render modes
//These are defined in OrbitalMapSvg.js
//Its much better to have the defines on the javascript so we don't have to constantly send it across every update.
#define RENDER_MODE_DEFAULT "default"			//Classic white circle with a velocity line
#define RENDER_MODE_PLANET "planet"				//Filled circle
#define RENDER_MODE_BEACON "beacon"				//Some kind of beacon type thing?
#define RENDER_MODE_SHUTTLE "shuttle"			//Maybe a green square with heading line + line indicating where it came from
#define RENDER_MODE_PROJECTILE "projectile"		//No circle, just a straight, short velocity line.
/// Generated terrain layers, ordered from the dungeon at the bottom to the surface.
#define PLANET_TERRAIN_Z_LEVELS 4

/// Side of the world from the very start, in turfs. The world is square, and every z-level shares this size.
#define WORLD_BASE_SIDE 500

/// Generated sites share a pool of inert tiles, separate from live template reservations.
#define ZTRAIT_PLANET_POOL "planet_pool"
#define PLANET_STACK_FREE "free"
#define PLANET_STACK_RESERVED "reserved"
#define PLANET_STACK_LOADING "loading"
#define PLANET_STACK_INITIALIZING "initializing"
#define PLANET_STACK_ACTIVE "active"
#define PLANET_STACK_UNLOADING "unloading"
/// Most ticks have no pending loads. Avoid a virtual-level lookup in that case.
#define PLANET_LEVEL_HELD(virtual_id) (length(GLOB.inactive_planet_levels) && GLOB.inactive_planet_levels[virtual_id])

/// Planet view phases on a virtual level, independent of the ship's navigation state.
#define ORBITAL_VIEW_CRUISE "cruise"
#define ORBITAL_VIEW_ENTRY "entry"
#define ORBITAL_VIEW_EXIT "exit"
#define ORBITAL_VIEW_DESCENT "descent"
#define ORBITAL_VIEW_ASCENT "ascent"
#define ORBITAL_ENTRY_TIME (0.8 SECONDS)
#define ORBITAL_EXIT_TIME (0.8 SECONDS)
#define ORBITAL_DESCENT_TIME (6 SECONDS)
#define ORBITAL_ASCENT_TIME (5 SECONDS)
#define ORBITAL_ASCENT_WARMUP (0.8 SECONDS)
#define ORBITAL_DESCENT_HEAT_START (0.3 SECONDS)
#define ORBITAL_DESCENT_HEAT_TIME (1.7 SECONDS)
#define ORBITAL_DESCENT_PREVIEW_START (1.3 SECONDS)
#define ORBITAL_DESCENT_GROUND_LEAD (0.3 SECONDS)
#define ORBITAL_ASCENT_GROUND_END (3.4 SECONDS)
#define ORBITAL_PREVIEW_FADE (0.8 SECONDS)
#define COMSIG_VIRTUAL_LEVEL_ORBITAL_VIEW_CHANGED "virtual_level_orbital_view_changed"
