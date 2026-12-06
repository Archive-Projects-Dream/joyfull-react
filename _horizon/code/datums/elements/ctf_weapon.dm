/// Makes a regular ballistic gun usable in capture the flag: endless ammo, no safety, the gun is deleted on drop
/// and its projectiles only hurt the players, like the beam projectiles of the old CTF guns.
/datum/element/ctf_weapon

/datum/element/ctf_weapon/Attach(datum/target)
	. = ..()
	if(!istype(target, /obj/item/gun/ballistic))
		return ELEMENT_INCOMPATIBLE
	var/obj/item/gun/ballistic/gun = target
	gun.safety_flags &= ~GUN_SAFETY_ENABLED
	for(var/datum/action/item_action/toggle_safety/safety_action in gun.actions)
		safety_action.update_icon()
	gun.AddElement(/datum/element/delete_on_drop)
	// Spent casings should dust away instead of vanishing instantly.
	for(var/obj/item/ammo_casing/casing as anything in gun.magazine?.ammo_list())
		casing.AddElement(/datum/element/ctf_dust_casing)
	gun.chambered?.AddElement(/datum/element/ctf_dust_casing)
	RegisterSignal(gun, COMSIG_PROJECTILE_BEFORE_FIRE, PROC_REF(on_before_fire))
	RegisterSignal(gun, COMSIG_GUN_FIRED, PROC_REF(on_fired))
	gun.update_appearance()

/datum/element/ctf_weapon/Detach(datum/source)
	UnregisterSignal(source, list(COMSIG_PROJECTILE_BEFORE_FIRE, COMSIG_GUN_FIRED))
	return ..()

/datum/element/ctf_weapon/proc/on_before_fire(obj/item/gun/source, obj/projectile/projectile, atom/original)
	SIGNAL_HANDLER
	projectile.AddElement(/datum/element/ctf_projectile)

/// Gives the round back, so a class never runs out of ammo
/datum/element/ctf_weapon/proc/on_fired(obj/item/gun/ballistic/source, mob/user, atom/target, params, zone_override)
	SIGNAL_HANDLER
	var/obj/item/ammo_box/magazine/mag = source.magazine
	if(!mag || mag.ammo_count(FALSE) >= mag.max_ammo)
		return
	var/obj/item/ammo_casing/new_round = new mag.ammo_type(mag)
	new_round.AddElement(/datum/element/ctf_dust_casing)
	mag.give_round(new_round, replace_spent = TRUE)

/// Dusts a spent casing when it is ejected or dropped onto the floor.
/datum/element/ctf_dust_casing

/datum/element/ctf_dust_casing/Attach(datum/target)
	. = ..()
	if(!istype(target, /obj/item/ammo_casing))
		return ELEMENT_INCOMPATIBLE
	RegisterSignals(target, list(COMSIG_ITEM_DROPPED, COMSIG_CASING_EJECTED), PROC_REF(dust_on_drop))

/datum/element/ctf_dust_casing/Detach(datum/source)
	UnregisterSignal(source, list(COMSIG_ITEM_DROPPED, COMSIG_CASING_EJECTED))
	return ..()

/datum/element/ctf_dust_casing/proc/dust_on_drop(obj/item/ammo_casing/source)
	SIGNAL_HANDLER
	if(isturf(source.loc))
		source.dust()

/// Projectile side: the shot passes through everybody who does not play and does not damage the map. The players take the normal damage
/// of the ammo, the armor decides the rest.
/datum/element/ctf_projectile

/datum/element/ctf_projectile/Attach(datum/target)
	. = ..()
	if(!istype(target, /obj/projectile))
		return ELEMENT_INCOMPATIBLE
	RegisterSignal(target, COMSIG_PROJECTILE_SELF_PREHIT, PROC_REF(on_prehit))

/datum/element/ctf_projectile/Detach(datum/source)
	UnregisterSignal(source, COMSIG_PROJECTILE_SELF_PREHIT)
	return ..()

/datum/element/ctf_projectile/proc/on_prehit(obj/projectile/source, atom/target)
	SIGNAL_HANDLER
	if(is_ctf_target(target) || SSarena.is_fighter(target))
		return NONE
	if(isliving(target))
		return PROJECTILE_INTERRUPT_HIT_PHASE // don't hit anyone who is not playing
	source.damage = 0
	return NONE
