/**
 * ## Violence gear shop
 *
 * TGUI host datum for the violence loadout shop, replacing the legacy
 * /mob/dead/new_player/proc/violence_choices() which built an inline HTML
 * document and used `usr << browse()` + Topic hrefs to handle clicks.
 *
 * The shop is opened from new_player mobs during the inter-round prep
 * window. Players spend currency (₽) on gear loadouts; purchases are
 * stored on /datum/violence_player and equipped by SSviolence when the
 * next round begins.
 */
/datum/violence_shop
        /// The ckey of the player this shop is for. Set when opened.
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
        // The shop is opened for both /mob/dead/new_player (between-round lobby
        // arrivals) AND /mob/living/carbon/human combatants (survivors who were
        // relocated to their team landmark by new_round()). The previous
        // new_player_state gating would close the UI the moment a survivor tried
        // to buy gear because they're a human, not a new_player. always_state
        // lets both kinds of mob interact with the shop, and the shop is only
        // ever opened by SSviolence code so there's no risk of misuse.
        return GLOB.always_state

/datum/violence_shop/ui_static_data(mob/user)
        var/list/data = list()

        // Snapshot the gear catalog. This only changes between rounds when
        // generate_violence_gear() rebuilds GLOB.violence_gear_categories, so
        // we can safely send it as static data.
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
                // No player datum yet — show an empty shop so the UI doesn't crash.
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
                        // [HORIZON-ADD] Если игрок уже живой комбатант (т.е. раунд идёт и он
                        // на арене, а не в лобби) — выдать купленный предмет НЕМЕДЛЕННО,
                        // не класть в loadout_items. Раньше покупка сохранялась только в
                        // loadout_items и выдавалась в СЛЕДУЮЩЕМ раунде через equip_everything
                        // в new_round() — это и был баг 'не закупает тут же выдавая'.
                        // Игроки в лобби (new_player) покупку не получают сразу — она будет
                        // выдана им при спавне через equip_combatant_late.
                        var/mob/living/carbon/human/buyer = usr
                        if(istype(buyer) && (buyer.mind?.has_antag_datum(/datum/antagonist/combatant/red) || buyer.mind?.has_antag_datum(/datum/antagonist/combatant/blue)))
                                // Живой боец — выдаём сразу.
                                var/list/items_to_give = list()
                                if(VG.random_type)
                                        items_to_give += pick(subtypesof(VG.random_type))
                                for(var/item_path in VG.items)
                                        items_to_give += item_path
                                for(var/item_path in items_to_give)
                                        var/obj/item/O = new item_path(get_turf(buyer))
                                        if(!buyer.equip_to_appropriate_slot(O, FALSE, TRUE) && !buyer.put_in_hands(O))
                                                // Слот занят или руки заняты — кладём в рюкзак если есть, иначе на turf.
                                                var/obj/item/storage/B = (locate() in buyer)
                                                if(B)
                                                        O.forceMove(B)
                                to_chat(usr, span_notice("Куплено и выдано: [VG.name] (-[VG.cost]₽). Остаток: [VP.money]₽."))
                        else
                                // Игрок в лобби — оставляем в loadout_items, выдадим при спавне.
                                VP.loadout_items += VG
                                to_chat(usr, span_notice("Куплено: [VG.name] (-[VG.cost]₽). Остаток: [VP.money]₽. Будет выдано при спавне."))
                        return TRUE

                if("join")
                        // Player has finished buying — close the UI and let the round start.
                        SStgui.close_uis(src)
                        return TRUE

        return FALSE
