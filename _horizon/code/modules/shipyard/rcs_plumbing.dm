/// A low-profile, refillable input gate. Only fresh ship templates start with water.
/obj/machinery/plumbing/input/rcs
	name = "RCS water reservoir"
	desc = "A recessed water reservoir feeding the ship's maneuvering jets. Pour water into the inlet to refill it."
	density = FALSE
	buffer = 400
	use_power = NO_POWER_USE

/obj/machinery/plumbing/input/rcs/Initialize(mapload, layer)
	. = ..()
	if(mapload)
		reagents.add_reagent(/datum/reagent/water, buffer)

MAPPING_DIRECTIONAL_HELPERS(/obj/machinery/plumbing/input/rcs, 0)

/// Follow the same areas as mobile ports, including hulls assembled after map load.
/area
	var/list/orbital_rcs_pods

/// The red inlet is behind the nozzle. Use the regular plumbing graph and its
/// supplier rules, but only request propellant for an actual flight impulse.
/datum/component/plumbing/orbital_rcs
	demand_connects = NORTH

/datum/component/plumbing/orbital_rcs/enable()
	. = ..()
	STOP_PROCESSING(SSplumbing, src)

/datum/component/plumbing/orbital_rcs/RegisterWithParent()
	. = ..()
	var/obj/structure/pod = parent
	pod.become_area_sensitive(type)
	RegisterSignal(pod, COMSIG_ENTER_AREA, PROC_REF(register_rcs_area))
	RegisterSignal(pod, COMSIG_EXIT_AREA, PROC_REF(unregister_rcs_area))
	register_rcs_area(pod, get_area(pod))

/datum/component/plumbing/orbital_rcs/UnregisterFromParent()
	var/obj/structure/pod = parent
	unregister_rcs_area(pod, get_area(pod))
	UnregisterSignal(pod, list(COMSIG_ENTER_AREA, COMSIG_EXIT_AREA))
	pod.lose_area_sensitivity(type)
	return ..()

/datum/component/plumbing/orbital_rcs/proc/register_rcs_area(datum/source, area/new_area)
	SIGNAL_HANDLER
	if(new_area)
		LAZYOR(new_area.orbital_rcs_pods, src)

/datum/component/plumbing/orbital_rcs/proc/unregister_rcs_area(datum/source, area/old_area)
	SIGNAL_HANDLER
	if(old_area)
		LAZYREMOVE(old_area.orbital_rcs_pods, src)

/datum/component/plumbing/orbital_rcs/on_examine(atom/movable/source, mob/user, list/examine_list)
	. = ..()
	if(!source.anchored || !iswallturf(source.loc))
		examine_list += span_warning("Mount the nozzle on a hull wall.")
	else if(water_supply())
		examine_list += span_notice("RCS water supply online.")
	else
		examine_list += span_warning("No water supply. Connect a fluid duct on the [dir2text(demand_connects)] side to a water source.")

/// Return the fraction of requested output supplied. A zero request is a
/// read-only readiness check for guidance, the console and examination.
/datum/component/plumbing/orbital_rcs/proc/water_supply(amount = 0)
	var/obj/structure/pod = parent
	if(QDELETED(pod) || !pod.anchored || !iswallturf(pod.loc))
		return 0
	var/datum/ductnet/net = ducts["[demand_connects]"]
	if(!length(net?.ducts))
		return 0
	if(!amount)
		for(var/datum/component/plumbing/supplier as anything in net.suppliers)
			if(supplier.can_give(CHEMICAL_VOLUME_ROUNDING, /datum/reagent/water, net))
				return 1
		return 0

	// Shared reservoirs may run dry between jets. Only water actually delivered
	// by plumbing can produce an impulse. The nozzle stores no reserve.
	if(!process_request(amount, /datum/reagent/water, demand_connects))
		return 0
	var/delivered = reagents.get_reagent_amount(/datum/reagent/water)
	reagents.clear_reagents()
	return min(1, delivered / amount)
