// CTF presets with the gunbuild weapons (hd_gun). Guns come with endless ammo, see /datum/element/ctf_weapon.
// The shielded vests of the old CTF are replaced by the marine armor, the jumpsuit has the color of the team.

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

// SOLO

/datum/outfit/ctf/hd
	uniform = /obj/item/clothing/under/color/white
	suit = /obj/item/clothing/suit/armor/vest/marine
	head = /obj/item/clothing/head/helmet/marine
	l_hand = null
	l_pocket = null
	r_pocket = null
	belt = null
	ctf_sidearm = /obj/item/gun/ballistic/automatic/pistol/hd_gun/glock17
	nodrop_slots = list(ITEM_SLOT_OCLOTHING, ITEM_SLOT_GLOVES, ITEM_SLOT_FEET, ITEM_SLOT_ICLOTHING, ITEM_SLOT_EARS, ITEM_SLOT_HEAD)

/datum/outfit/ctf/hd/ak
	name = "CTF AK-545 (Solo)"
	ctf_primary = /obj/item/gun/ballistic/automatic/hd_gun/rifle/assault_545/ak
	icon_state = "ctf_rifleman"
	class_description = "General purpose combat class. Armed with an AK-545 and a Glock 17."

/datum/outfit/ctf/hd/combat
	name = "CTF Combat Shotgun (Solo)"
	ctf_primary = /obj/item/gun/ballistic/shotgun/automatic/hd_gun/combat
	icon_state = "ctf_assaulter"
	class_description = "Close combat class. Armed with a semi-automatic shotgun and a Glock 17."

/datum/outfit/ctf/hd/svd
	name = "CTF SVD (Solo)"
	ctf_primary = /obj/item/gun/ballistic/automatic/hd_gun/rifle/svd
	icon_state = "ctf_marksman"
	class_description = "Long range class. Armed with an SVD and a Glock 17."

/datum/outfit/ctf/hd/ppsh
	name = "CTF PPSh (Solo)"
	ctf_primary = /obj/item/gun/ballistic/automatic/hd_gun/smg/ppsh
	icon_state = "ctf_rifleman"
	class_description = "Fast skirmisher. Armed with a PPSh and a Glock 17."

// RED

/datum/outfit/ctf/red/hd
	uniform = /obj/item/clothing/under/color/red
	suit = /obj/item/clothing/suit/armor/vest/marine
	head = /obj/item/clothing/head/helmet/marine
	l_hand = null
	l_pocket = null
	r_pocket = null
	belt = null
	ctf_sidearm = /obj/item/gun/ballistic/automatic/pistol/hd_gun/glock17
	nodrop_slots = list(ITEM_SLOT_OCLOTHING, ITEM_SLOT_GLOVES, ITEM_SLOT_FEET, ITEM_SLOT_ICLOTHING, ITEM_SLOT_EARS, ITEM_SLOT_HEAD)

/datum/outfit/ctf/red/hd/ak
	name = "CTF AK-545 (Red)"
	ctf_primary = /obj/item/gun/ballistic/automatic/hd_gun/rifle/assault_545/ak
	icon_state = "ctf_rifleman"
	class_description = "General purpose combat class. Armed with an AK-545 and a Glock 17."

/datum/outfit/ctf/red/hd/combat
	name = "CTF Combat Shotgun (Red)"
	ctf_primary = /obj/item/gun/ballistic/shotgun/automatic/hd_gun/combat
	icon_state = "ctf_assaulter"
	class_description = "Close combat class. Armed with a semi-automatic shotgun and a Glock 17."

/datum/outfit/ctf/red/hd/svd
	name = "CTF SVD (Red)"
	ctf_primary = /obj/item/gun/ballistic/automatic/hd_gun/rifle/svd
	icon_state = "ctf_marksman"
	class_description = "Long range class. Armed with an SVD and a Glock 17."

/datum/outfit/ctf/red/hd/ppsh
	name = "CTF PPSh (Red)"
	ctf_primary = /obj/item/gun/ballistic/automatic/hd_gun/smg/ppsh
	icon_state = "ctf_rifleman"
	class_description = "Fast skirmisher. Armed with a PPSh and a Glock 17."

// BLUE

/datum/outfit/ctf/blue/hd
	uniform = /obj/item/clothing/under/color/blue
	suit = /obj/item/clothing/suit/armor/vest/marine
	head = /obj/item/clothing/head/helmet/marine
	l_hand = null
	l_pocket = null
	r_pocket = null
	belt = null
	ctf_sidearm = /obj/item/gun/ballistic/automatic/pistol/hd_gun/glock17
	nodrop_slots = list(ITEM_SLOT_OCLOTHING, ITEM_SLOT_GLOVES, ITEM_SLOT_FEET, ITEM_SLOT_ICLOTHING, ITEM_SLOT_EARS, ITEM_SLOT_HEAD)

/datum/outfit/ctf/blue/hd/ak
	name = "CTF AK-545 (Blue)"
	ctf_primary = /obj/item/gun/ballistic/automatic/hd_gun/rifle/assault_545/ak
	icon_state = "ctf_rifleman"
	class_description = "General purpose combat class. Armed with an AK-545 and a Glock 17."

/datum/outfit/ctf/blue/hd/combat
	name = "CTF Combat Shotgun (Blue)"
	ctf_primary = /obj/item/gun/ballistic/shotgun/automatic/hd_gun/combat
	icon_state = "ctf_assaulter"
	class_description = "Close combat class. Armed with a semi-automatic shotgun and a Glock 17."

/datum/outfit/ctf/blue/hd/svd
	name = "CTF SVD (Blue)"
	ctf_primary = /obj/item/gun/ballistic/automatic/hd_gun/rifle/svd
	icon_state = "ctf_marksman"
	class_description = "Long range class. Armed with an SVD and a Glock 17."

/datum/outfit/ctf/blue/hd/ppsh
	name = "CTF PPSh (Blue)"
	ctf_primary = /obj/item/gun/ballistic/automatic/hd_gun/smg/ppsh
	icon_state = "ctf_rifleman"
	class_description = "Fast skirmisher. Armed with a PPSh and a Glock 17."

// GREEN

/datum/outfit/ctf/green/hd
	uniform = /obj/item/clothing/under/color/green
	suit = /obj/item/clothing/suit/armor/vest/marine
	head = /obj/item/clothing/head/helmet/marine
	l_hand = null
	l_pocket = null
	r_pocket = null
	belt = null
	ctf_sidearm = /obj/item/gun/ballistic/automatic/pistol/hd_gun/glock17
	nodrop_slots = list(ITEM_SLOT_OCLOTHING, ITEM_SLOT_GLOVES, ITEM_SLOT_FEET, ITEM_SLOT_ICLOTHING, ITEM_SLOT_EARS, ITEM_SLOT_HEAD)

/datum/outfit/ctf/green/hd/ak
	name = "CTF AK-545 (Green)"
	ctf_primary = /obj/item/gun/ballistic/automatic/hd_gun/rifle/assault_545/ak
	icon_state = "ctf_rifleman"
	class_description = "General purpose combat class. Armed with an AK-545 and a Glock 17."

/datum/outfit/ctf/green/hd/combat
	name = "CTF Combat Shotgun (Green)"
	ctf_primary = /obj/item/gun/ballistic/shotgun/automatic/hd_gun/combat
	icon_state = "ctf_assaulter"
	class_description = "Close combat class. Armed with a semi-automatic shotgun and a Glock 17."

/datum/outfit/ctf/green/hd/svd
	name = "CTF SVD (Green)"
	ctf_primary = /obj/item/gun/ballistic/automatic/hd_gun/rifle/svd
	icon_state = "ctf_marksman"
	class_description = "Long range class. Armed with an SVD and a Glock 17."

/datum/outfit/ctf/green/hd/ppsh
	name = "CTF PPSh (Green)"
	ctf_primary = /obj/item/gun/ballistic/automatic/hd_gun/smg/ppsh
	icon_state = "ctf_rifleman"
	class_description = "Fast skirmisher. Armed with a PPSh and a Glock 17."

// YELLOW

/datum/outfit/ctf/yellow/hd
	uniform = /obj/item/clothing/under/color/yellow
	suit = /obj/item/clothing/suit/armor/vest/marine
	head = /obj/item/clothing/head/helmet/marine
	l_hand = null
	l_pocket = null
	r_pocket = null
	belt = null
	ctf_sidearm = /obj/item/gun/ballistic/automatic/pistol/hd_gun/glock17
	nodrop_slots = list(ITEM_SLOT_OCLOTHING, ITEM_SLOT_GLOVES, ITEM_SLOT_FEET, ITEM_SLOT_ICLOTHING, ITEM_SLOT_EARS, ITEM_SLOT_HEAD)

/datum/outfit/ctf/yellow/hd/ak
	name = "CTF AK-545 (Yellow)"
	ctf_primary = /obj/item/gun/ballistic/automatic/hd_gun/rifle/assault_545/ak
	icon_state = "ctf_rifleman"
	class_description = "General purpose combat class. Armed with an AK-545 and a Glock 17."

/datum/outfit/ctf/yellow/hd/combat
	name = "CTF Combat Shotgun (Yellow)"
	ctf_primary = /obj/item/gun/ballistic/shotgun/automatic/hd_gun/combat
	icon_state = "ctf_assaulter"
	class_description = "Close combat class. Armed with a semi-automatic shotgun and a Glock 17."

/datum/outfit/ctf/yellow/hd/svd
	name = "CTF SVD (Yellow)"
	ctf_primary = /obj/item/gun/ballistic/automatic/hd_gun/rifle/svd
	icon_state = "ctf_marksman"
	class_description = "Long range class. Armed with an SVD and a Glock 17."

/datum/outfit/ctf/yellow/hd/ppsh
	name = "CTF PPSh (Yellow)"
	ctf_primary = /obj/item/gun/ballistic/automatic/hd_gun/smg/ppsh
	icon_state = "ctf_rifleman"
	class_description = "Fast skirmisher. Armed with a PPSh and a Glock 17."
