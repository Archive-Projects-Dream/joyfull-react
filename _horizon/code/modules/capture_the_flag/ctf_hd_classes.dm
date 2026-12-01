// CTF presets with the gunbuild weapons (hd_gun). Guns come with endless ammo, see /datum/element/ctf_weapon.

/datum/outfit/ctf
	/// Primary hd_gun weapon, put into the hands
	var/ctf_primary
	/// Sidearm hd_gun weapon, put on the belt
	var/ctf_sidearm

/datum/outfit/ctf/proc/give_hd_weapons(mob/living/carbon/human/human_to_equip)
	if(ctf_primary)
		var/obj/item/gun/ballistic/primary = new ctf_primary(human_to_equip)
		primary.AddElement(/datum/element/ctf_weapon)
		human_to_equip.put_in_hands(primary)
	if(ctf_sidearm)
		var/obj/item/gun/ballistic/sidearm = new ctf_sidearm(human_to_equip)
		sidearm.AddElement(/datum/element/ctf_weapon)
		human_to_equip.equip_to_slot_or_del(sidearm, ITEM_SLOT_BELT)

// WHITE

/datum/outfit/ctf/hd/ak
	name = "CTF AK-545 (Solo)"
	l_hand = null
	l_pocket = null
	r_pocket = null
	belt = null
	ctf_primary = /obj/item/gun/ballistic/automatic/hd_gun/rifle/assault_545/ak
	ctf_sidearm = /obj/item/gun/ballistic/automatic/pistol/hd_gun/glock17
	icon_state = "ctf_rifleman"
	class_description = "General purpose combat class. Armed with an AK-545 and a Glock 17."

/datum/outfit/ctf/hd/combat
	name = "CTF Combat Shotgun (Solo)"
	l_hand = null
	l_pocket = null
	r_pocket = null
	belt = null
	suit = /obj/item/clothing/suit/armor/vest/ctf/light
	ctf_primary = /obj/item/gun/ballistic/shotgun/automatic/hd_gun/combat
	ctf_sidearm = /obj/item/gun/ballistic/automatic/pistol/hd_gun/glock17
	icon_state = "ctf_assaulter"
	class_description = "Close combat class. Armed with a semi-automatic shotgun and a Glock 17. Lighter shield."

/datum/outfit/ctf/hd/svd
	name = "CTF SVD (Solo)"
	l_hand = null
	l_pocket = null
	r_pocket = null
	belt = null
	ctf_primary = /obj/item/gun/ballistic/automatic/hd_gun/rifle/svd
	ctf_sidearm = /obj/item/gun/ballistic/automatic/pistol/hd_gun/glock17
	icon_state = "ctf_marksman"
	class_description = "Long range class. Armed with an SVD and a Glock 17."

/datum/outfit/ctf/hd/ppsh
	name = "CTF PPSh (Solo)"
	l_hand = null
	l_pocket = null
	r_pocket = null
	belt = null
	suit = /obj/item/clothing/suit/armor/vest/ctf/light
	ctf_primary = /obj/item/gun/ballistic/automatic/hd_gun/smg/ppsh
	ctf_sidearm = /obj/item/gun/ballistic/automatic/pistol/hd_gun/glock17
	icon_state = "ctf_rifleman"
	class_description = "Fast skirmisher. Armed with a PPSh and a Glock 17. Lighter shield."

// RED

/datum/outfit/ctf/red/hd/ak
	name = "CTF AK-545 (Red)"
	l_hand = null
	l_pocket = null
	r_pocket = null
	belt = null
	ctf_primary = /obj/item/gun/ballistic/automatic/hd_gun/rifle/assault_545/ak
	ctf_sidearm = /obj/item/gun/ballistic/automatic/pistol/hd_gun/glock17
	icon_state = "ctf_rifleman"
	class_description = "General purpose combat class. Armed with an AK-545 and a Glock 17."

/datum/outfit/ctf/red/hd/combat
	name = "CTF Combat Shotgun (Red)"
	l_hand = null
	l_pocket = null
	r_pocket = null
	belt = null
	suit = /obj/item/clothing/suit/armor/vest/ctf/light/red
	ctf_primary = /obj/item/gun/ballistic/shotgun/automatic/hd_gun/combat
	ctf_sidearm = /obj/item/gun/ballistic/automatic/pistol/hd_gun/glock17
	icon_state = "ctf_assaulter"
	class_description = "Close combat class. Armed with a semi-automatic shotgun and a Glock 17. Lighter shield."

/datum/outfit/ctf/red/hd/svd
	name = "CTF SVD (Red)"
	l_hand = null
	l_pocket = null
	r_pocket = null
	belt = null
	ctf_primary = /obj/item/gun/ballistic/automatic/hd_gun/rifle/svd
	ctf_sidearm = /obj/item/gun/ballistic/automatic/pistol/hd_gun/glock17
	icon_state = "ctf_marksman"
	class_description = "Long range class. Armed with an SVD and a Glock 17."

/datum/outfit/ctf/red/hd/ppsh
	name = "CTF PPSh (Red)"
	l_hand = null
	l_pocket = null
	r_pocket = null
	belt = null
	suit = /obj/item/clothing/suit/armor/vest/ctf/light/red
	ctf_primary = /obj/item/gun/ballistic/automatic/hd_gun/smg/ppsh
	ctf_sidearm = /obj/item/gun/ballistic/automatic/pistol/hd_gun/glock17
	icon_state = "ctf_rifleman"
	class_description = "Fast skirmisher. Armed with a PPSh and a Glock 17. Lighter shield."

// BLUE

/datum/outfit/ctf/blue/hd/ak
	name = "CTF AK-545 (Blue)"
	l_hand = null
	l_pocket = null
	r_pocket = null
	belt = null
	ctf_primary = /obj/item/gun/ballistic/automatic/hd_gun/rifle/assault_545/ak
	ctf_sidearm = /obj/item/gun/ballistic/automatic/pistol/hd_gun/glock17
	icon_state = "ctf_rifleman"
	class_description = "General purpose combat class. Armed with an AK-545 and a Glock 17."

/datum/outfit/ctf/blue/hd/combat
	name = "CTF Combat Shotgun (Blue)"
	l_hand = null
	l_pocket = null
	r_pocket = null
	belt = null
	suit = /obj/item/clothing/suit/armor/vest/ctf/light/blue
	ctf_primary = /obj/item/gun/ballistic/shotgun/automatic/hd_gun/combat
	ctf_sidearm = /obj/item/gun/ballistic/automatic/pistol/hd_gun/glock17
	icon_state = "ctf_assaulter"
	class_description = "Close combat class. Armed with a semi-automatic shotgun and a Glock 17. Lighter shield."

/datum/outfit/ctf/blue/hd/svd
	name = "CTF SVD (Blue)"
	l_hand = null
	l_pocket = null
	r_pocket = null
	belt = null
	ctf_primary = /obj/item/gun/ballistic/automatic/hd_gun/rifle/svd
	ctf_sidearm = /obj/item/gun/ballistic/automatic/pistol/hd_gun/glock17
	icon_state = "ctf_marksman"
	class_description = "Long range class. Armed with an SVD and a Glock 17."

/datum/outfit/ctf/blue/hd/ppsh
	name = "CTF PPSh (Blue)"
	l_hand = null
	l_pocket = null
	r_pocket = null
	belt = null
	suit = /obj/item/clothing/suit/armor/vest/ctf/light/blue
	ctf_primary = /obj/item/gun/ballistic/automatic/hd_gun/smg/ppsh
	ctf_sidearm = /obj/item/gun/ballistic/automatic/pistol/hd_gun/glock17
	icon_state = "ctf_rifleman"
	class_description = "Fast skirmisher. Armed with a PPSh and a Glock 17. Lighter shield."

// GREEN

/datum/outfit/ctf/green/hd/ak
	name = "CTF AK-545 (Green)"
	l_hand = null
	l_pocket = null
	r_pocket = null
	belt = null
	ctf_primary = /obj/item/gun/ballistic/automatic/hd_gun/rifle/assault_545/ak
	ctf_sidearm = /obj/item/gun/ballistic/automatic/pistol/hd_gun/glock17
	icon_state = "ctf_rifleman"
	class_description = "General purpose combat class. Armed with an AK-545 and a Glock 17."

/datum/outfit/ctf/green/hd/combat
	name = "CTF Combat Shotgun (Green)"
	l_hand = null
	l_pocket = null
	r_pocket = null
	belt = null
	suit = /obj/item/clothing/suit/armor/vest/ctf/light/green
	ctf_primary = /obj/item/gun/ballistic/shotgun/automatic/hd_gun/combat
	ctf_sidearm = /obj/item/gun/ballistic/automatic/pistol/hd_gun/glock17
	icon_state = "ctf_assaulter"
	class_description = "Close combat class. Armed with a semi-automatic shotgun and a Glock 17. Lighter shield."

/datum/outfit/ctf/green/hd/svd
	name = "CTF SVD (Green)"
	l_hand = null
	l_pocket = null
	r_pocket = null
	belt = null
	ctf_primary = /obj/item/gun/ballistic/automatic/hd_gun/rifle/svd
	ctf_sidearm = /obj/item/gun/ballistic/automatic/pistol/hd_gun/glock17
	icon_state = "ctf_marksman"
	class_description = "Long range class. Armed with an SVD and a Glock 17."

/datum/outfit/ctf/green/hd/ppsh
	name = "CTF PPSh (Green)"
	l_hand = null
	l_pocket = null
	r_pocket = null
	belt = null
	suit = /obj/item/clothing/suit/armor/vest/ctf/light/green
	ctf_primary = /obj/item/gun/ballistic/automatic/hd_gun/smg/ppsh
	ctf_sidearm = /obj/item/gun/ballistic/automatic/pistol/hd_gun/glock17
	icon_state = "ctf_rifleman"
	class_description = "Fast skirmisher. Armed with a PPSh and a Glock 17. Lighter shield."

// YELLOW

/datum/outfit/ctf/yellow/hd/ak
	name = "CTF AK-545 (Yellow)"
	l_hand = null
	l_pocket = null
	r_pocket = null
	belt = null
	ctf_primary = /obj/item/gun/ballistic/automatic/hd_gun/rifle/assault_545/ak
	ctf_sidearm = /obj/item/gun/ballistic/automatic/pistol/hd_gun/glock17
	icon_state = "ctf_rifleman"
	class_description = "General purpose combat class. Armed with an AK-545 and a Glock 17."

/datum/outfit/ctf/yellow/hd/combat
	name = "CTF Combat Shotgun (Yellow)"
	l_hand = null
	l_pocket = null
	r_pocket = null
	belt = null
	suit = /obj/item/clothing/suit/armor/vest/ctf/light/yellow
	ctf_primary = /obj/item/gun/ballistic/shotgun/automatic/hd_gun/combat
	ctf_sidearm = /obj/item/gun/ballistic/automatic/pistol/hd_gun/glock17
	icon_state = "ctf_assaulter"
	class_description = "Close combat class. Armed with a semi-automatic shotgun and a Glock 17. Lighter shield."

/datum/outfit/ctf/yellow/hd/svd
	name = "CTF SVD (Yellow)"
	l_hand = null
	l_pocket = null
	r_pocket = null
	belt = null
	ctf_primary = /obj/item/gun/ballistic/automatic/hd_gun/rifle/svd
	ctf_sidearm = /obj/item/gun/ballistic/automatic/pistol/hd_gun/glock17
	icon_state = "ctf_marksman"
	class_description = "Long range class. Armed with an SVD and a Glock 17."

/datum/outfit/ctf/yellow/hd/ppsh
	name = "CTF PPSh (Yellow)"
	l_hand = null
	l_pocket = null
	r_pocket = null
	belt = null
	suit = /obj/item/clothing/suit/armor/vest/ctf/light/yellow
	ctf_primary = /obj/item/gun/ballistic/automatic/hd_gun/smg/ppsh
	ctf_sidearm = /obj/item/gun/ballistic/automatic/pistol/hd_gun/glock17
	icon_state = "ctf_rifleman"
	class_description = "Fast skirmisher. Armed with a PPSh and a Glock 17. Lighter shield."
