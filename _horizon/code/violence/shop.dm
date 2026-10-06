/datum/violence_shop
	var/owner_ckey

/datum/violence_shop/New(ckey)
	owner_ckey = ckey

/datum/violence_shop/Destroy()
	owner_ckey = null
	return ..()

/datum/violence_shop/ui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "ViolenceShop")
		ui.open()

/datum/violence_shop/ui_state(mob/user)
	return GLOB.always_state

/datum/violence_shop/ui_static_data(mob/user)
	var/list/data = list()

	var/list/categories = list()
	for(var/cat_name in GLOB.violence_gear_categories)
		var/datum/violence_gear_category/VC = GLOB.violence_gear_categories[cat_name]
		var/list/gear_entries = list()
		for(var/gear_name in VC.gear)
			var/datum/violence_gear/VG = VC.gear[gear_name]
			gear_entries += list(list(
				"name" = VG.name,
				"cost" = VG.cost,
				"category" = VC.cat,
			))
		categories += list(list(
			"name" = VC.cat,
			"gear" = gear_entries,
		))
	data["categories"] = categories

	return data

/datum/violence_shop/ui_data(mob/user)
	var/datum/violence_player/VP = vp_get_player(owner_ckey)
	if(!VP)
		return list(
			"money" = 0,
			"loadout" = list(),
		)

	var/list/loadout = list()
	for(var/datum/violence_gear/VG as anything in VP.loadout_items)
		loadout += list(list(
			"name" = VG.name,
			"cost" = VG.cost,
			"category" = VG.cat,
		))

	return list(
		"money" = VP.money,
		"loadout" = loadout,
	)

/datum/violence_shop/ui_act(action, params, datum/tgui/ui)
	if(..())
		return

	var/datum/violence_player/VP = vp_get_player(owner_ckey)
	if(!VP)
		return

	switch(action)
		if("buy")
			var/gear_name = params["name"]
			if(!gear_name)
				return
			var/datum/violence_gear/VG = GLOB.violence_gear_datums?[gear_name]
			if(!VG)
				return
			if(VG.cost > VP.money)
				to_chat(usr, span_warning("Недостаточно ₽ для [gear_name]!"))
				return
			VP.money -= VG.cost
			VP.loadout_items += VG
			to_chat(usr, span_notice("Куплено: [VG.name] (-[VG.cost]₽). Остаток: [VP.money]₽. Нажмите ПОГНАЛИ! чтобы получить."))
			return TRUE

		if("remove_from_loadout")
			var/gear_name = params["name"]
			if(!gear_name)
				return
			for(var/datum/violence_gear/VG as anything in VP.loadout_items)
				if(VG.name == gear_name)
					VP.loadout_items -= VG
					VP.money += VG.cost
					to_chat(usr, span_notice("Возврат: [VG.name] (+[VG.cost]₽). Остаток: [VP.money]₽."))
					return TRUE
			return

		if("join")
			var/mob/living/carbon/human/buyer = usr
			if(istype(buyer) && (buyer.mind?.has_antag_datum(/datum/antagonist/combatant/red) || buyer.mind?.has_antag_datum(/datum/antagonist/combatant/blue)))
				// Живой боец — выдаём все loadout_items сразу.
				VP.equip_everything(buyer)
				to_chat(usr, span_notice("Снаряжение выдано. Удачи!"))
			SStgui.close_uis(src)
			return TRUE

	return FALSE
