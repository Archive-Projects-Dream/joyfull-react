/datum/weapon_sounds
	/// Основной звук выстрела
	var/fire_sound = 'sound/items/weapons/gun/pistol/shot.ogg'
	var/vary_fire_sound = TRUE
	var/fire_sound_volume = 50

	/// Осечки (когда нет патронов)
	var/dry_fire_sound = 'sound/items/weapons/gun/general/dry_fire.ogg'
	var/dry_fire_sound_volume = 30

	/// Глушитель
	var/suppressed_sound = 'sound/items/weapons/gun/general/heavy_shot_suppressed.ogg'
	var/suppressed_volume = 60

/datum/weapon_sounds/proc/play_fire_sound(obj/item/gun/owner)
	if(owner.suppressed)
		playsound(owner, suppressed_sound, suppressed_volume, vary_fire_sound, ignore_walls = FALSE, extrarange = SILENCED_SOUND_EXTRARANGE, falloff_distance = 0)
	else
		playsound(owner, fire_sound, fire_sound_volume, vary_fire_sound)

/// Lazy: playsound(src, dry_fire_sound, 30, TRUE)
/datum/weapon_sounds/proc/play_dry_fire_sound(obj/item/gun/owner, dry_fire_sound, dry_fire_sound_volume, vary_fire_sound)
	playsound(owner, dry_fire_sound, dry_fire_sound_volume, vary_fire_sound)

/datum/weapon_sounds/ballistic
	var/click_on_low_ammo = TRUE
	var/ballistic_click_sound = 'sound/items/weapons/gun/general/ballistic_click.ogg'

/datum/weapon_sounds/ballistic/play_fire_sound(obj/item/gun/owner)
	var/obj/item/gun/ballistic/ballistic_gun = owner
	var/max_ammo = ballistic_gun.magazine?.max_ammo || initial(ballistic_gun.spawn_magazine_type.max_ammo)
	var/current_ammo = ballistic_gun.get_ammo()

	if(!max_ammo)
		max_ammo = 1

	var/frequency_to_use = sin((90 / max_ammo) * current_ammo)
	var/click_frequency_to_use = 1 - frequency_to_use * 0.75
	var/play_click = round(sqrt(max_ammo * 2)) > current_ammo

	if(ballistic_gun.suppressed)
		playsound(ballistic_gun, suppressed_sound, suppressed_volume, vary_fire_sound, ignore_walls = FALSE, extrarange = SILENCED_SOUND_EXTRARANGE, falloff_distance = 0)
		if(play_click && click_on_low_ammo)
			playsound(ballistic_gun, ballistic_click_sound, suppressed_volume, vary_fire_sound, ignore_walls = FALSE, extrarange = SILENCED_SOUND_EXTRARANGE, falloff_distance = 0, frequency = click_frequency_to_use)
	else
		playsound(ballistic_gun, fire_sound, fire_sound_volume, vary_fire_sound)
		if(play_click && click_on_low_ammo)
			playsound(ballistic_gun, ballistic_click_sound, fire_sound_volume, vary_fire_sound, frequency = click_frequency_to_use)

/datum/weapon_sounds/energy/play_fire_sound(obj/item/gun/owner)
	var/obj/item/gun/energy/energy_gun = owner
	var/pitch_to_use = 1

	if(energy_gun.cell && energy_gun.ammo_type.len)
		var/obj/item/ammo_casing/energy/shot = energy_gun.ammo_type[energy_gun.select]
		var/shot_cost_percent = round(clamp(shot.e_cost / energy_gun.cell.maxcharge, 0, 1) * 100)
		if(shot_cost_percent > 0 && shot_cost_percent < 100)
			var/max_shots = round(100/shot_cost_percent) - 1
			var/shots_left = round((round(clamp(energy_gun.cell.charge / energy_gun.cell.maxcharge, 0, 1) * 100))/shot_cost_percent) - 1
			pitch_to_use = LERP(1, 0.3, (1 - (shots_left/max_shots)) ** 2)

	var/current_sound = get_current_fire_sound(owner)
	var/sound/playing_sound = sound(energy_gun.suppressed ? suppressed_sound : current_sound)
	playing_sound.pitch = pitch_to_use

	if(energy_gun.suppressed)
		playsound(energy_gun, playing_sound, suppressed_volume, vary_fire_sound, ignore_walls = FALSE, extrarange = SILENCED_SOUND_EXTRARANGE, falloff_distance = 0)
	else
		playsound(energy_gun, playing_sound, fire_sound_volume, vary_fire_sound)

/datum/weapon_sounds/energy/proc/get_current_fire_sound(obj/item/gun/owner)
	var/obj/item/gun/energy/energy_gun = owner
	// А есть ли звуки у ammo_type?
	if(energy_gun.ammo_type && energy_gun.ammo_type.len)
		var/obj/item/ammo_casing/energy/shot = energy_gun.ammo_type[energy_gun.select]
		if(shot?.fire_sound)
			return shot.fire_sound
	return fire_sound

/datum/weapon_sounds/magic
	fire_sound = 'sound/items/weapons/emitter.ogg'

/datum/weapon_sounds/magic/play_fire_sound(obj/item/gun/owner)
	var/obj/item/gun/magic/magic_gun = owner
	var/pitch_to_use = 1

	if(magic_gun.max_charges > 1)
		pitch_to_use = LERP(1, 0.4, (1 - (magic_gun.charges/magic_gun.max_charges)) ** 2)

	var/sound/playing_sound = sound(magic_gun.suppressed ? suppressed_sound : fire_sound)
	playing_sound.pitch = pitch_to_use

	if(magic_gun.suppressed)
		playsound(magic_gun, playing_sound, suppressed_volume, vary_fire_sound, ignore_walls = FALSE, extrarange = SILENCED_SOUND_EXTRARANGE, falloff_distance = 0)
	else
		playsound(magic_gun, playing_sound, fire_sound_volume, vary_fire_sound)
