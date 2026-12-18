// Pre-rendered map layers, based on Voidcrew's ship preview asset pipeline:
// https://github.com/voidcrew/Voidcrew/blob/a8f36735c93b8945e658a177aa9704cb09607124/voidcrew/modules/ship_upgrades/ship_preview_assets.dm
// AGPL-3.0. Generate the images with tools/ship_previews/generate_ship_previews.py.
#define HORIZON_SHIP_PREVIEW_DIR "_horizon/assets/ship_previews/"

/datum/asset/simple/horizon_ship_previews
	/// Map paths are server-side lookup keys. Only registered asset names leave DM.
	var/list/manifest = list()

/datum/asset/simple/horizon_ship_previews/register()
	assets = list()
	manifest = list()
	var/metadata = file2text(HORIZON_SHIP_PREVIEW_DIR + "manifest.json")
	if(!metadata || !rustg_json_is_valid(metadata))
		log_asset("Shipyard: missing or invalid preview manifest.")
		return ..()
	var/list/entries = json_decode(metadata)
	if(!islist(entries))
		return ..()
	for(var/map_path in entries)
		var/list/entry = entries[map_path]
		if(!islist(entry))
			continue
		var/asset_name = entry["png"]
		if(!istext(asset_name) || findtext(asset_name, "ship-preview-") != 1 || !endswith(asset_name, ".png") || findtext(asset_name, "/") || findtext(asset_name, "\\"))
			continue
		var/image_path = HORIZON_SHIP_PREVIEW_DIR + asset_name
		if(!fexists(image_path))
			log_asset("Shipyard: missing preview image [asset_name].")
			continue
		assets[asset_name] = file(image_path)
		manifest[map_path] = entry
	return ..()

/datum/asset/simple/horizon_ship_previews/proc/preview_for(datum/map_template/template)
	var/list/entry = manifest[template.mappath]
	if(!entry || entry["width"] != template.width || entry["height"] != template.height)
		return null
	if(entry["source_md5"] != rustg_hash_file(RUSTG_HASH_MD5, template.mappath))
		log_mapping("Shipyard: outdated preview for [template.mappath]. Regenerate ship previews.")
		return null
	return entry["png"]

#undef HORIZON_SHIP_PREVIEW_DIR
