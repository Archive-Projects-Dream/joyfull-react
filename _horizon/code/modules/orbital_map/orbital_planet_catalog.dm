#define ORBITAL_PLANET_CATALOG_VERSION 1

/datum/overmap_star_system/proc/load_or_generate_planets(num_planets)
	if(!central_star)
		central_star = new star_type(star_x, star_y, star_z, "[system_name] Star", src)
	if(length(get_planets()))
		return TRUE

	var/path = "data/orbital_planets_[system_id].json"
	var/pending_path = "[path].pending"
	var/list/records = read_planet_catalog(path)
	if(!records)
		if(fexists(pending_path))
			records = read_planet_catalog(pending_path)
			if(!records)
				log_world("Supercruise: cannot recover the planet catalog for [system_id] from [pending_path].")
				return FALSE
		else if(fexists(path))
			log_world("Supercruise: invalid planet catalog at [path]; preserving it for recovery.")
			return FALSE
		else
			records = generate_planet_records(num_planets)
			var/payload = json_encode(list(
				"version" = ORBITAL_PLANET_CATALOG_VERSION,
				"system_id" = system_id,
				"planets" = records,
			), JSON_PRETTY_PRINT)
			rustg_file_write(payload, pending_path)
			if(file2text(pending_path) != payload)
				log_world("Supercruise: could not write the planet catalog to [pending_path].")
				return FALSE
			records = read_planet_catalog(pending_path)
			if(!records)
				log_world("Supercruise: generated an invalid planet catalog at [pending_path].")
				return FALSE

		// Keep the verified source until publication completes so a restart can recover an interrupted write.
		if(!fcopy(pending_path, path) || file2text(path) != file2text(pending_path))
			log_world("Supercruise: could not publish [path]; the catalog is available at [pending_path].")
		else
			fdel(pending_path)

	for(var/i in 1 to length(records))
		var/list/record = records[i]
		var/planet_type = text2path(record["type"])
		var/datum/orbital_object/planet/planet = new planet_type(star_x, star_y, star_z, record["name"], planet_type, src)
		planet.unique_id = "planet_[system_id]_[i]"
		planet.radius = record["radius"]
		planet.supercruise_color = record["color"]
		planet.planet_surface = record["surface"]
		planet.surface_seed = record["surface_seed"]
		planet.setup_orbit(central_star, record["orbit_radius"], record["inclination"], record["ascension"], record["angular_speed"], record["initial_angle"])
	log_world("Supercruise: loaded [length(records)] permanent planets in [system_id].")
	return TRUE

/datum/overmap_star_system/proc/read_planet_catalog(path)
	if(!fexists(path))
		return null
	var/list/catalog
	try
		catalog = json_decode(file2text(path))
	catch(var/exception/error)
		log_world("Supercruise: could not read [path]: [error].")
		return null
	if(!islist(catalog) || catalog["version"] != ORBITAL_PLANET_CATALOG_VERSION || catalog["system_id"] != system_id)
		return null

	var/list/records = catalog["planets"]
	if(!islist(records) || !length(records))
		return null
	var/static/regex/hex_color = regex(@"^#[0-9A-Fa-f]{6}$")
	for(var/i in 1 to length(records))
		var/list/record = records[i]
		if(!islist(record) || !istext(record["name"]) || !length(record["name"]) || !istext(record["type"]) || !(text2path(record["type"]) in GLOB.planet_types))
			return null
		if(!istext(record["color"]) || !hex_color.Find(record["color"]) || !(record["surface"] in list("rocky", "oceanic", "gas_giant")))
			return null
		if(!IS_FINITE(record["surface_seed"]) || !IS_FINITE(record["radius"]) || record["radius"] <= 0 || !IS_FINITE(record["orbit_radius"]) || record["orbit_radius"] <= record["radius"])
			return null
		if(!IS_FINITE(record["inclination"]) || !IS_FINITE(record["ascension"]) || !IS_FINITE(record["initial_angle"]) || !IS_FINITE(record["angular_speed"]))
			return null
	return records

#undef ORBITAL_PLANET_CATALOG_VERSION
