/// Ported from CMSS13 `/obj/effect/elevator` (code/game/objects/effects/elevator.dm, AGPLv3).
/// Four copies sit on the corners of a 5x5 shaft so the 160x160 art never vanishes behind a
/// single opaque obstacle. The art is floor: it stays on the floor plane, above the pit and
/// below every object and mob standing on the raised platform.
/obj/effect/elevator
	name = "\proper empty space"
	desc = "There seems to be an awful lot of machinery down below..."
	icon = '_horizon/icons/effects/160x160.dmi'
	icon_state = "supply_elevator_lowered"
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	anchored = TRUE
	appearance_flags = KEEP_TOGETHER
	plane = FLOOR_PLANE
	layer = ABOVE_OPEN_TURF_LAYER
	blocks_emissive = EMISSIVE_BLOCK_NONE

/obj/effect/elevator/Destroy(force)
	if(!force)
		return QDEL_HINT_LETMELIVE
	return ..()

/// Don't ride a passing shuttle; the terminal owns these effects.
/obj/effect/elevator/onShuttleMove(turf/newT, turf/oldT, list/movement_force, move_dir, obj/docking_port/stationary/old_dock, obj/docking_port/mobile/moving_dock)
	return

/obj/effect/elevator/lateShuttleMove(turf/oldT, list/movement_force, move_dir)
	return

/// Carries the cargo along the slope painted on the shaft, clipped to the shaft art.
/// It must share the corners' plane: BYOND pulls a child with another plane out of the
/// KEEP_TOGETHER group, and the inset blend then has nothing to clip against. It has no
/// icon of its own, since the platform itself is already drawn by the shaft's frames.
/obj/effect/elevator/animation_overlay
	icon = null
	icon_state = null
	blend_mode = BLEND_INSET_OVERLAY
	vis_flags = VIS_INHERIT_PLANE

/// The platform's lower level: whatever rides or falls into the lift waits in here.
/obj/effect/outpost_lift_cabin
	name = "freight platform"
	icon = null
	anchored = TRUE
	invisibility = INVISIBILITY_ABSTRACT
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	blocks_emissive = EMISSIVE_BLOCK_NONE

/// Holds one rider at its pad offset while the platform is below. The offset lives here, not
/// on the rider: mobs rewrite their own pixel offsets whenever they stand, lie down or change
/// equipment, which would otherwise drag the sprite off its tile.
/obj/effect/outpost_lift_rider
	name = "freight platform"
	icon = null
	anchored = TRUE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	blocks_emissive = EMISSIVE_BLOCK_NONE
	layer = TOPDOWN_ABOVE_WATER_LAYER
	vis_flags = VIS_INHERIT_PLANE

/obj/effect/outpost_lift_rider/Destroy(force)
	if(!force)
		return QDEL_HINT_LETMELIVE
	vis_contents.Cut()
	return ..()

/// Centre of a 5x5 freight lift. The adjacent outpost trade terminal takes it over.
/obj/effect/landmark/supply_elevator
	name = "supply elevator"
	icon = '_horizon/icons/effect/landmarks.dmi'
	icon_state = "elevator"

/// Base type of the freight elevator pits. Solid while the platform is up.
/turf/open/floor/almayer/empty
	name = "\proper empty space"
	desc = "There seems to be an awful lot of machinery down below..."
	icon = '_horizon/code/modules/spaceport/floors.dmi'
	icon_state = "black"
	base_icon_state = "black"
	flags_1 = NO_SCREENTIPS_1
	overfloor_placed = FALSE
	rcd_proof = TRUE
	/// The terminal whose platform serves this tile.
	var/obj/machinery/computer/outpost_trade/lift

/// Requisitions pit.
/turf/open/floor/almayer/empty/requisitions

/turf/open/floor/almayer/empty/Initialize(mapload)
	. = ..()
	// Things created right above the pit never "enter" it.
	RegisterSignal(src, COMSIG_ATOM_AFTER_SUCCESSFUL_INITIALIZED_ON, PROC_REF(on_created_above))

/turf/open/floor/almayer/empty/Destroy()
	UnregisterSignal(src, COMSIG_ATOM_AFTER_SUCCESSFUL_INITIALIZED_ON)
	lift = null
	return ..()

/turf/open/floor/almayer/empty/proc/on_created_above(datum/source, atom/movable/created, mapload)
	SIGNAL_HANDLER
	check_fall(created)

/turf/open/floor/almayer/empty/Entered(atom/movable/arrived, atom/old_loc, list/atom/old_locs)
	. = ..()
	check_fall(arrived)

/turf/open/floor/almayer/empty/proc/check_fall(atom/movable/faller)
	if(!lift?.pit_open || faller.anchored || iseffect(faller) || isprojectile(faller) || (!isliving(faller) && !isobj(faller)))
		return
	addtimer(CALLBACK(src, PROC_REF(enter_depths), faller), 0.2 SECONDS)

/// Anything still in the air is checked again until it lands or leaves the pit.
/turf/open/floor/almayer/empty/proc/enter_depths(atom/movable/faller)
	if(QDELETED(faller) || faller.loc != src || !lift?.pit_open)
		return
	if(isliving(faller))
		var/mob/living/living_faller = faller
		if(living_faller.buckled)
			return
	if(faller.throwing || (faller.movement_type & MOVETYPES_NOT_TOUCHING_GROUND))
		check_fall(faller)
		return
	for(var/mob/living/rider as anything in faller.buckled_mobs)
		faller.unbuckle_mob(rider, force = TRUE)
		enter_depths(rider)
	faller.visible_message(span_warning("[faller] falls into the depths!"), span_userdanger("You fall into the depths!"))
	lift.catch_faller(faller, src)

// The pit cannot be dug out, tiled, wired or built over.
/turf/open/floor/almayer/empty/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	return ITEM_INTERACT_BLOCKING

/turf/open/floor/almayer/empty/crowbar_act(mob/living/user, obj/item/tool)
	return ITEM_INTERACT_BLOCKING

/turf/open/floor/almayer/empty/rcd_vals(mob/user, obj/item/construction/rcd/the_rcd)
	return FALSE

/turf/open/floor/almayer/empty/rcd_act(mob/user, obj/item/construction/rcd/the_rcd, list/rcd_data)
	return FALSE

/turf/open/floor/almayer/empty/ex_act(severity, target)
	return FALSE

/turf/open/floor/almayer/empty/make_plating(force = FALSE)
	return

/turf/open/floor/almayer/empty/break_tile()
	return

/turf/open/floor/almayer/empty/burn_tile()
	return

/turf/open/floor/almayer/empty/acid_melt()
	return

/turf/open/floor/almayer/empty/singularity_pull(atom/singularity, current_size)
	return

/turf/open/floor/almayer/empty/rust_turf(magic = FALSE)
	return FALSE

/// Ported from CMSS13 `/obj/structure/machinery/door/poddoor/railing` (code/game/machinery/doors/railing.dm).
/// A border rail on the tiles around the shaft, facing the pit. The terminal raises it before
/// the platform leaves and lowers it once the platform is docked. Nobody operates it by hand.
/obj/machinery/door/poddoor/railing
	name = "retractable railing"
	desc = "A safety rail that rises while the freight platform is away."
	icon = '_horizon/icons/obj/structures/doors/railing.dmi'
	icon_state = "railing1"
	base_icon_state = "railing"
	flags_1 = ON_BORDER_1
	opacity = FALSE
	density = TRUE
	pass_flags_self = LETPASSTHROW
	can_atmos_pass = ATMOS_PASS_YES
	layer = OPEN_DOOR_LAYER
	closingLayer = CLOSED_DOOR_LAYER
	use_power = NO_POWER_USE
	can_open_with_hands = FALSE
	can_crush = FALSE
	safe = TRUE
	show_nav_computer_icon = FALSE
	resistance_flags = INDESTRUCTIBLE | FIRE_PROOF | UNACIDABLE | ACID_PROOF
	explosion_block = 0
	max_integrity = 300
	id = "supply_elevator_railing"

/obj/machinery/door/poddoor/railing/Initialize(mapload)
	// Horizon blast doors turn themselves to match their neighbours; a rail keeps its mapped facing.
	var/mapped_dir = dir
	. = ..()
	setDir(mapped_dir)
	flags_1 &= ~PREVENT_CLICK_UNDER_1
	set_opacity(FALSE)
	if(dir == SOUTH)
		closingLayer = ABOVE_MOB_LAYER
		if(density)
			layer = closingLayer
	AddElement(/datum/element/climbable)
	var/static/list/loc_connections = list(
		COMSIG_ATOM_EXIT = PROC_REF(on_exit),
	)
	AddElement(/datum/element/connect_loc, loc_connections)

/obj/machinery/door/poddoor/railing/try_to_activate_door(mob/user, access_bypass = FALSE, bumped = FALSE)
	return FALSE

/obj/machinery/door/poddoor/railing/bumpopen(mob/user)
	return

/obj/machinery/door/poddoor/railing/update_icon_state()
	icon_state = "railing[density ? 1 : 0]"

/obj/machinery/door/poddoor/railing/update_overlays()
	return list()

/obj/machinery/door/poddoor/railing/animation_effects(animation)
	return

/// CMSS13's rail takes 1.2 seconds to drop and only then becomes passable.
/obj/machinery/door/poddoor/railing/open(forced = DEFAULT_DOOR_CHECKS, mob/living/opener)
	if(!density)
		return TRUE
	if(operating && !forced)
		return FALSE
	operating = TRUE
	if(forced)
		icon_state = "railing0"
	else
		flick("railingc0", src)
		icon_state = "railing0"
		sleep(1.2 SECONDS)
		if(QDELETED(src))
			return FALSE
	layer = initial(layer)
	set_density(FALSE)
	operating = FALSE
	return TRUE

/// CMSS13's rail becomes solid as soon as it starts rising.
/obj/machinery/door/poddoor/railing/close(forced = DEFAULT_DOOR_CHECKS)
	if(density)
		return TRUE
	if(operating && !forced)
		return FALSE
	operating = TRUE
	set_density(TRUE)
	layer = closingLayer
	if(forced)
		icon_state = "railing1"
	else
		flick("railingc1", src)
		icon_state = "railing1"
		sleep(1.2 SECONDS)
		if(QDELETED(src))
			return FALSE
	operating = FALSE
	return TRUE

/obj/machinery/door/poddoor/railing/CanAllowThrough(atom/movable/mover, border_dir)
	. = ..()
	if(!(border_dir & dir))
		return TRUE

/obj/machinery/door/poddoor/railing/CanAStarPass(to_dir, datum/can_pass_info/pass_info)
	if(!(to_dir & dir))
		return TRUE
	return ..()

/obj/machinery/door/poddoor/railing/proc/on_exit(datum/source, atom/movable/leaving, direction)
	SIGNAL_HANDLER
	if(leaving == src || !(direction & dir) || !density)
		return
	if(leaving.throwing || (leaving.movement_type & (PHASING | MOVETYPES_NOT_TOUCHING_GROUND)))
		return
	leaving.Bump(src)
	return COMPONENT_ATOM_BLOCK_EXIT

/obj/machinery/door/poddoor/railing/screwdriver_act(mob/living/user, obj/item/tool)
	return ITEM_INTERACT_BLOCKING

/obj/machinery/door/poddoor/railing/crowbar_act(mob/living/user, obj/item/tool)
	return ITEM_INTERACT_BLOCKING

/obj/machinery/door/poddoor/railing/wirecutter_act(mob/living/user, obj/item/tool)
	return ITEM_INTERACT_BLOCKING

/obj/machinery/door/poddoor/railing/welder_act(mob/living/user, obj/item/tool)
	return ITEM_INTERACT_BLOCKING

/obj/machinery/door/poddoor/railing/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	return ITEM_INTERACT_BLOCKING
