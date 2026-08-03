/// Глобальный датум, описывающий калибр и его совместимость.
/datum/caliber
	/// Отображаемое имя (для экзамайна)
	var/name = "generic"
	/// "Семейство" калибров. Патроны одного семейства физически влезают в пушку.
	var/family = "generic"
	/// Если TRUE — патрон идеально подходит. Если FALSE — может заклинить.
	var/is_standard = TRUE
	/// Шанс заклинивания (0-100), если патрон не стандартный.
	var/misfeed_chance = 0
	/// Насколько увеличивается износ пушки при выстреле этим патроном.
	var/integrity_damage = 0
	/// Если патрон нестандартный, насколько быстрее растет шанс осечки.
	var/misfire_increment = 0

/// Проверяет, может ли этот калибр физически использоваться в оружии с заданным калибром.
/datum/caliber/proc/can_fit(datum/caliber/other_caliber)
	if(!istype(other_caliber))
		return FALSE
	// Патроны должны быть одного семейства, чтобы вообще поместиться в магазин
	return family == other_caliber.family

/// Проверяет, будут ли проблемы при стрельбе.
/datum/caliber/proc/check_misfeed()
	if(!is_standard && prob(misfeed_chance))
		return TRUE
	return FALSE
