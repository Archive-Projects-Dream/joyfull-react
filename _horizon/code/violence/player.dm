/datum/violence_player
	// деньги игрока, может быть отрицательное значение
	var/money = 0
	// команда игрока
	var/team = "white"
	// название роли, которую вам выбрала игра
	var/role_name = null
	// убийства, может быть отрицательное значение
	var/kills = 0
	// смерти, НЕ может быть отрицательное значение
	var/deaths = 0
	// купленные предметы, которые будут выданы при появлении
	var/list/loadout_items = list()
	// предметы из прошлого раунда переносятся в следующий, если игрок выжил
	var/list/saved_items = list()

/datum/violence_player/proc/equip_everything(mob/living/carbon/human/H)
	var/list/full_of_items = list()
	for(var/datum/violence_gear/VG as anything in loadout_items)
		if(VG.random_type)
			LAZYADD(full_of_items, pick(subtypesof(VG.random_type)))
		// возможно тут нужен else, но по идее оставим так как фичу
		for(var/item in VG.items)
			LAZYADD(full_of_items, item)
	LAZYADD(full_of_items, saved_items)
	for(var/item in full_of_items)
		var/obj/item/O = new item(get_turf(H))
		if(H.equip_to_appropriate_slot(O, FALSE, TRUE))
			continue
		// put_in_hands expects the item INSTANCE, not the typepath
		// (code/modules/mob/inventory.dm:231)
		if(H.put_in_hands(O))
			continue
		// locate() needs an explicit type — without one it returns the
		// first movable in the mob's contents (uniform, radio, etc.)
		var/obj/item/storage/B = locate(/obj/item/storage) in H
		if(B)
			// Modern TG storage lives in the atom_storage component;
			// attempt_insert runs size/signal checks instead of the
			// raw forceMove the old code used.
			B.atom_storage?.attempt_insert(O, H, override = TRUE, messages = FALSE)
	saved_items = list()
	loadout_items = list()

/proc/vp_get_player(suggested_ckey)
	if(!suggested_ckey)
		return null
	var/datum/violence_player/VP = SSviolence.players?[suggested_ckey]
	if(!VP)
		VP = SSviolence.players[suggested_ckey] = new /datum/violence_player
	return VP
