#define SHIP_ARCHIVE_LIMIT 4096
#define SHIP_ARCHIVE_SEGMENT 256
#define SHIP_ARCHIVE_PAGE 40

GLOBAL_LIST_EMPTY(loaded_ship_archives)
GLOBAL_LIST_EMPTY(dirty_ship_archives)

/// Only media with pending writes participate in periodic persistence.
/proc/flush_ship_archives()
	for(var/id in GLOB.dirty_ship_archives.Copy())
		var/obj/item/blackbox/disk = GLOB.dirty_ship_archives[id]?.resolve()
		if(!disk)
			GLOB.dirty_ship_archives -= id
			continue
		disk.flush_records()

/// Persistent identifiers are server-generated and never accepted from TGUI.
/proc/valid_ship_archive_uuid(value)
	var/static/regex/uuid = regex(@"^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$")
	return istext(value) && uuid.Find(value) == 1

/// The flight recorder media: a rugged flight data module, not a removable cassette.
/obj/item/blackbox
	name = "black box"
	desc = "A rugged flight data module holding the ship communications archive. Read it in a black box reader."
	icon = 'icons/obj/devices/circuitry_n_data.dmi'
	icon_state = "tape_yellow"
	w_class = WEIGHT_CLASS_SMALL
	/// Persistent media identity, independent of shuttle, name or runtime reference.
	var/archive_id
	var/storage_loaded = FALSE
	var/storage_fault = FALSE
	var/next_sequence = 1
	/// Chronological bounded buffer. Protected payloads are exclusively server-side.
	var/list/records = list()
	var/list/pending_records = list()

/obj/item/blackbox/Initialize(mapload)
	. = ..()
	prepare_storage()

/obj/item/blackbox/Destroy()
	flush_records()
	if(archive_id && IS_WEAKREF_OF(src, GLOB.loaded_ship_archives[archive_id]))
		GLOB.loaded_ship_archives -= archive_id
	return ..()

/obj/item/blackbox/proc/storage_path()
	return "data/ship_archive_[archive_id]/"

/obj/item/blackbox/proc/serial_label()
	return archive_id ? "BB-[copytext(archive_id, 1, 9)]" : "Uninitialized"

/obj/item/blackbox/proc/valid_record(list/entry)
	if(!islist(entry) || !(entry["kind"] in list("fleet", "crew", "beam", "event")) || !istext(entry["text"]) || length_char(entry["text"]) > MAX_BROADCAST_LEN)
		return FALSE
	if(entry["kind"] == "fleet")
		return valid_ship_archive_uuid(entry["edition"]) && isnum(entry["version"]) && entry["version"] >= 1
	return !entry["edition"]

/obj/item/blackbox/examine(mob/user)
	. = ..()
	. += span_notice("[serial_label()] · [length(records)] / [SHIP_ARCHIVE_LIMIT] records.")

/// Only one live physical item may mount a persistent media identity.
/obj/item/blackbox/proc/prepare_storage()
	if(storage_loaded)
		return !storage_fault
	storage_loaded = TRUE
	if(!archive_id)
		archive_id = rustg_generate_uuid_v4()
	if(!valid_ship_archive_uuid(archive_id))
		storage_fault = TRUE
		return FALSE
	var/obj/item/blackbox/existing = GLOB.loaded_ship_archives[archive_id]?.resolve()
	if(existing && existing != src)
		storage_fault = TRUE
		return FALSE
	GLOB.loaded_ship_archives[archive_id] = WEAKREF(src)
	var/path = storage_path()
	var/list/chunks = list()
	for(var/filename in flist(path))
		if(!endswith(filename, ".jsonl"))
			continue
		var/id = text2num(copytext(filename, 1, -6))
		if(!isnum(id) || id < 0 || round(id) != id || filename != "[id].jsonl")
			continue
		chunks += id
	// At most seventeen segments survive normal operation, including the current one.
	sortTim(chunks, GLOBAL_PROC_REF(cmp_numeric_asc))
	for(var/chunk in chunks)
		var/list/lines = splittext(file2text("[path][chunk].jsonl"), "\n")
		for(var/line in lines)
			if(!length(line))
				continue
			var/list/entry
			try
				entry = json_decode(line)
			catch
				storage_fault = TRUE
				return FALSE
			if(!valid_record(entry) || !isnum(entry["sequence"]) || entry["sequence"] < next_sequence)
				storage_fault = TRUE
				return FALSE
			next_sequence = entry["sequence"] + 1
			records += list(entry)
			if(length(records) > SHIP_ARCHIVE_LIMIT)
				records.Cut(1, 2)
	return TRUE

/obj/item/blackbox/proc/append_record(list/entry)
	if(!prepare_storage() || !valid_record(entry))
		return FALSE
	// Commit to the mounted physical cartridge before emitting. Batch file IO
	// to keep the shared game thread responsive during radio traffic.
	if(length(pending_records) >= 64 && !flush_records())
		return FALSE
	var/sequence = next_sequence
	entry["sequence"] = sequence
	entry["time"] = time2text(world.realtime, "YYYY-MM-DD hh:mm:ss", TIMEZONE_UTC)
	next_sequence++
	records += list(entry)
	if(length(records) > SHIP_ARCHIVE_LIMIT)
		records.Cut(1, 2)
	pending_records += list(entry)
	GLOB.dirty_ship_archives[archive_id] = WEAKREF(src)
	return TRUE

/obj/item/blackbox/proc/flush_records()
	if(storage_fault)
		return FALSE
	if(!length(pending_records))
		return TRUE
	var/path = storage_path()
	var/list/chunks = list()
	var/first_sequence = pending_records[1]["sequence"]
	var/last_sequence = pending_records[length(pending_records)]["sequence"]
	for(var/list/entry as anything in pending_records)
		var/chunk = "[floor((entry["sequence"] - 1) / SHIP_ARCHIVE_SEGMENT)]"
		LAZYADD(chunks[chunk], json_encode(entry))
	for(var/chunk in chunks)
		var/list/lines = chunks[chunk]
		if(length(rustg_file_append("[lines.Join("\n")]\n", "[path][chunk].jsonl")))
			storage_fault = TRUE
			GLOB.dirty_ship_archives -= archive_id
			log_world("Ship archive: failed to persist [serial_label()]. External transmission inhibited.")
			return FALSE
	pending_records.Cut()
	GLOB.dirty_ship_archives -= archive_id
	var/first_obsolete = max(0, floor((first_sequence - SHIP_ARCHIVE_LIMIT - 1) / SHIP_ARCHIVE_SEGMENT))
	var/last_obsolete = floor((last_sequence - SHIP_ARCHIVE_LIMIT) / SHIP_ARCHIVE_SEGMENT) - 1
	if(last_obsolete >= first_obsolete)
		for(var/obsolete in first_obsolete to last_obsolete)
			fdel("[path][obsolete].jsonl")
	return TRUE

/// Keep the same credential comparison for archives after a fleet rotation.
/obj/item/blackbox/proc/page_data(obj/item/encryptionkey/ship/key, mob/living/user, filter, page)
	var/list/rows = list()
	var/matches = 0
	var/start = page * SHIP_ARCHIVE_PAGE
	for(var/i = length(records); i >= 1; i--)
		var/list/record = records[i]
		if(filter != "all" && record["kind"] != filter)
			continue
		matches++
		if(matches <= start || length(rows) >= SHIP_ARCHIVE_PAGE)
			continue
		var/locked = record["kind"] == "fleet" && key?.edition?.credential_id != record["edition"]
		var/list/row = list(
			"sequence" = record["sequence"],
			"time" = record["time"],
			"kind" = record["kind"],
			"direction" = record["direction"],
			"frequency" = record["frequency"],
			"bearing" = record["bearing"],
			"version" = record["version"],
			"locked" = locked,
		)
		if(!locked)
			var/message = record["text"]
			var/language_name = record["language"]
			var/language_path = istext(language_name) ? text2path(language_name) : null
			if(ispath(language_path, /datum/language) && istype(user) && !user.has_language(language_path))
				var/datum/language/language = GLOB.language_datum_instances[language_path]
				if(language)
					message = language.scramble_paragraph(message, user.get_partially_understood_languages())
			row["text"] = message
			row["source"] = record["source"]
			row["faction"] = record["faction"]
		rows += list(row)
	return list("rows" = rows, "total" = matches, "page" = page, "pageSize" = SHIP_ARCHIVE_PAGE)

/// The recorder uses the physical ship bus and server; the black box survives dismantling.
/obj/machinery/blackbox_recorder
	name = "ship black box recorder"
	desc = "Records onboard communications. Insert a black box module or right-click to release it."
	icon = 'icons/obj/machines/telecomms.dmi'
	icon_state = "processor"
	density = FALSE
	circuit = /obj/item/circuitboard/machine/telecomms/server/ship_recorder
	var/obj/item/blackbox/media
	var/start_loaded = FALSE

/obj/machinery/blackbox_recorder/mapped
	start_loaded = TRUE

/obj/machinery/blackbox_recorder/Initialize(mapload)
	. = ..()
	if(start_loaded)
		media = new(src)
		media.prepare_storage()

/obj/machinery/blackbox_recorder/Destroy()
	if(media?.loc == src)
		media.forceMove(drop_location())
	return ..()

/obj/machinery/blackbox_recorder/Exited(atom/movable/gone, direction)
	. = ..()
	if(gone == media)
		media.flush_records()
		media = null

/// Area registration keeps the recorder visible to the ship radio network scan.
/obj/machinery/blackbox_recorder/on_enter_area(datum/source, area/hull)
	. = ..()
	LAZYOR(hull.orbital_signal_hardware, src)

/obj/machinery/blackbox_recorder/on_exit_area(datum/source, area/hull)
	. = ..()
	LAZYREMOVE(hull.orbital_signal_hardware, src)

/obj/machinery/blackbox_recorder/proc/is_ready()
	return anchored && is_operational && !panel_open

/obj/machinery/blackbox_recorder/proc/recording_ready()
	return is_ready() && !QDELETED(media) && media.loc == src && media.prepare_storage()

/obj/machinery/blackbox_recorder/proc/write_record(list/entry)
	return recording_ready() && media.append_record(entry)

/obj/machinery/blackbox_recorder/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	if(!istype(tool, /obj/item/blackbox))
		return ..()
	var/obj/item/blackbox/disk = tool
	if(media || !user.Adjacent(src) || user.incapacitated || !disk.prepare_storage() || !user.transferItemToLoc(disk, src))
		return ITEM_INTERACT_BLOCKING
	media = disk
	write_record(list("kind" = "event", "text" = "Black box module mounted. Recording resumed."))
	balloon_alert(user, "black box inserted")
	return ITEM_INTERACT_SUCCESS

/obj/machinery/blackbox_recorder/attack_hand_secondary(mob/living/user, list/modifiers)
	if(!media)
		return ..()
	if(user.Adjacent(src) && !user.incapacitated)
		write_record(list("kind" = "event", "text" = "Black box module released."))
		user.put_in_hands(media)
	return SECONDARY_ATTACK_CANCEL_ATTACK_CHAIN

/obj/machinery/blackbox_recorder/examine(mob/user)
	. = ..()
	. += span_notice(recording_ready() ? "Recording to [media.serial_label()]. Right-click to eject." : "Recording unavailable.")

/obj/item/circuitboard/machine/telecomms/server/ship_recorder
	name = "Ship Black Box"
	build_path = /obj/machinery/blackbox_recorder

/datum/ship_radio_network/proc/archive_ready()
	return internal_ready() && recorder?.recording_ready()

/datum/ship_radio_network/proc/store_archive(kind, direction, message, frequency, datum/fleet_edition/edition, sender, language, bearing)
	if(!archive_ready())
		return FALSE
	return recorder.write_record(list(
		"kind" = kind,
		"direction" = direction,
		"frequency" = frequency,
		"bearing" = bearing,
		"version" = edition?.version,
		"edition" = edition?.credential_id,
		"faction" = edition?.faction,
		"source" = sender,
		"language" = language ? "[language]" : null,
		"text" = copytext_char(message, 1, MAX_BROADCAST_LEN + 1),
	))

/datum/orbital_object/shuttle/proc/archive_event(message)
	var/datum/ship_radio_network/network = radio_network()
	network.store_archive("event", null, message)

/// Common read-only interface for the signals station and portable-media console.
/obj/machinery/computer/proc/archive_authorized(mob/living/user)
	return FALSE

/obj/machinery/computer/proc/archive_recorder()
	return null

/obj/machinery/computer/proc/archive_local_available()
	return FALSE

/obj/machinery/computer/proc/archive_cartridge()
	return null

/obj/machinery/computer/proc/archive_key()
	return null

/obj/machinery/computer/proc/open_archive(mob/living/user)
	var/datum/ship_archive_view/existing = user.active_ship_archive_view?.resolve()
	if(existing && existing.host_ref?.resolve() == src)
		existing.ui_interact(user)
		return
	if(existing)
		SStgui.close_uis(existing)
	var/datum/ship_archive_view/view = new(src, user)
	user.active_ship_archive_view = WEAKREF(view)
	view.ui_interact(user)

/mob/living
	var/datum/weakref/active_ship_archive_view

/datum/ship_archive_view
	var/datum/weakref/host_ref
	var/datum/weakref/user_ref
	var/page = 0
	var/filter = "all"
	var/recovered = FALSE

/datum/ship_archive_view/New(obj/machinery/computer/host, mob/living/user)
	host_ref = WEAKREF(host)
	user_ref = WEAKREF(user)
	recovered = !!host.archive_cartridge() || !host.archive_recorder()

/datum/ship_archive_view/ui_host(mob/user)
	return host_ref?.resolve()

/datum/ship_archive_view/ui_interact(mob/user, datum/tgui/ui)
	if(!host_ref?.resolve() || user != user_ref?.resolve())
		return
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "ShipArchive", "Black Box Archive")
		ui.open()

/datum/ship_archive_view/ui_close(mob/user)
	qdel(src)

/datum/ship_archive_view/ui_data(mob/user)
	var/obj/machinery/computer/host = host_ref?.resolve()
	if(!host || user != user_ref?.resolve())
		return list()
	var/mob/living/operator = user
	var/allowed = istype(operator) && host.archive_authorized(operator)
	var/obj/machinery/blackbox_recorder/recorder = host.archive_recorder()
	var/obj/item/blackbox/disk = host.archive_cartridge()
	var/obj/item/encryptionkey/ship/key = host.archive_key()
	var/local_available = host.archive_local_available()
	var/obj/item/blackbox/source = recovered ? disk : (local_available ? recorder?.media : null)
	if(!allowed)
		source = null
	var/list/data = list(
		"authorized" = allowed,
		"hasRecorder" = !!recorder,
		"recording" = local_available && !!recorder?.recording_ready(),
		"localMedia" = recorder?.media?.serial_label(),
		"recoveredMedia" = disk?.serial_label(),
		"keyLabel" = key?.label(),
		"keySerial" = key?.serial,
		"recovered" = recovered,
		"filter" = filter,
		"source" = source?.serial_label(),
		"fault" = !!source?.storage_fault,
		"capacity" = SHIP_ARCHIVE_LIMIT,
		"used" = length(source?.records),
	)
	if(source && (source.prepare_storage() || length(source.records)))
		data["history"] = source.page_data(key, operator, filter, page)
	if(data["history"] && page && !length(data["history"]["rows"]))
		page = 0
		data["history"] = source.page_data(key, operator, filter, page)
	return data

/datum/ship_archive_view/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	var/obj/machinery/computer/host = host_ref?.resolve()
	var/mob/living/user = ui.user
	if(!host || !istype(user) || user != user_ref?.resolve() || !host.archive_authorized(user))
		return FALSE
	switch(action)
		if("archive_source")
			if(!isnum(params["recovered"]) || !(params["recovered"] in list(TRUE, FALSE)))
				return FALSE
			recovered = params["recovered"]
			page = 0
		if("archive_filter")
			if(!(params["filter"] in list("all", "crew", "fleet", "beam", "event")))
				return FALSE
			filter = params["filter"]
			page = 0
		if("archive_page")
			var/next_page = params["page"]
			if(!isnum(next_page) || round(next_page) != next_page || !ISINRANGE(next_page, 0, ceil(SHIP_ARCHIVE_LIMIT / SHIP_ARCHIVE_PAGE) - 1))
				return FALSE
			page = next_page
		if("archive_eject_media")
			var/obj/item/blackbox/disk = host.archive_cartridge()
			if(!disk || params["serial"] != disk.serial_label())
				return FALSE
			user.put_in_hands(disk)
			page = 0
		if("archive_eject_key")
			var/obj/item/encryptionkey/ship/key = host.archive_key()
			if(!key || params["serial"] != key.serial)
				return FALSE
			user.put_in_hands(key)
		else
			return FALSE
	return TRUE

/// Faction reading station. A physical machine beside the fleet terminal:
/// insert a recovered black box and a personal fleet key, present a fleet
/// command ID, and read the hull's recorded history.
/obj/machinery/blackbox_reader
	name = "black box reader"
	desc = "Accepts a recovered black box module and a personal fleet key. Requires command credentials."
	icon = 'icons/obj/machines/telecomms.dmi'
	icon_state = "comm_server"
	density = TRUE
	circuit = /obj/item/circuitboard/machine/blackbox_reader
	breakable_without_circuit = TRUE
	var/command_card
	var/obj/item/blackbox/loaded_archive
	var/obj/item/encryptionkey/ship/loaded_key

/obj/machinery/blackbox_reader/nanotrasen
	name = "Nanotrasen black box reader"
	command_card = /obj/item/card/id/fleet_command/nanotrasen

/obj/machinery/blackbox_reader/syndicate
	name = "Syndicate black box reader"
	command_card = /obj/item/card/id/fleet_command/syndicate

/obj/machinery/blackbox_reader/nanotrasen/runtime
	use_power = NO_POWER_USE

/obj/machinery/blackbox_reader/syndicate/runtime
	use_power = NO_POWER_USE

/obj/machinery/blackbox_reader/proc/reader_authorized(mob/living/user)
	if(!user || user.incapacitated || !user.Adjacent(src) || !is_operational || !anchored || !isturf(loc) || panel_open)
		return FALSE
	var/obj/item/card/id/card = user.get_idcard(TRUE)
	return card && card.type == command_card

// The shared archive view interface checks these procs on /obj/machinery/computer;
// blackbox_reader is a machine, so bridge them with the same contract.
/obj/machinery/blackbox_reader/archive_authorized(mob/living/user)
	return reader_authorized(user)

/obj/machinery/blackbox_reader/archive_cartridge()
	return loaded_archive?.loc == src ? loaded_archive : null

/obj/machinery/blackbox_reader/archive_key()
	return loaded_key?.loc == src ? loaded_key : null

/obj/machinery/blackbox_reader/ui_interact(mob/user, datum/tgui/ui)
	if(isliving(user) && user.Adjacent(src))
		open_archive(user)

/obj/machinery/blackbox_reader/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	if(!istype(tool, /obj/item/blackbox) && !istype(tool, /obj/item/encryptionkey/ship))
		return ..()
	if(!reader_authorized(user))
		return ITEM_INTERACT_BLOCKING
	if(istype(tool, /obj/item/blackbox))
		var/obj/item/blackbox/disk = tool
		if(loaded_archive || !disk.prepare_storage() || !user.transferItemToLoc(disk, src))
			return ITEM_INTERACT_BLOCKING
		loaded_archive = disk
	else
		if(loaded_key || !user.transferItemToLoc(tool, src))
			return ITEM_INTERACT_BLOCKING
		loaded_key = tool
	return ITEM_INTERACT_SUCCESS

/obj/machinery/blackbox_reader/Exited(atom/movable/gone, direction)
	. = ..()
	if(gone == loaded_archive)
		loaded_archive = null
	if(gone == loaded_key)
		loaded_key = null

/obj/machinery/blackbox_reader/attack_hand_secondary(mob/living/user, list/modifiers)
	if(!loaded_archive && !loaded_key)
		return ..()
	if(user.Adjacent(src) && !user.incapacitated)
		user.put_in_hands(loaded_archive ? loaded_archive : loaded_key)
	return SECONDARY_ATTACK_CANCEL_ATTACK_CHAIN

/obj/machinery/blackbox_reader/Destroy()
	if(loaded_archive?.loc == src)
		loaded_archive.forceMove(drop_location())
	if(loaded_key?.loc == src)
		loaded_key.forceMove(drop_location())
	return ..()

/obj/item/circuitboard/machine/blackbox_reader
	name = "Black Box Reader"
	build_path = /obj/machinery/blackbox_reader

/obj/machinery/computer/orbital_signals/archive_authorized(mob/living/user)
	var/datum/orbital_object/shuttle/ship = connected_ship()
	return ship && user && !user.incapacitated && user.Adjacent(src) && ship.has_command_id(user.get_idcard(TRUE))

/obj/machinery/computer/orbital_signals/archive_recorder()
	var/datum/orbital_object/shuttle/ship = connected_ship()
	var/datum/ship_radio_network/network = ship?.radio_network()
	return network?.recorder

/obj/machinery/computer/orbital_signals/archive_local_available()
	var/datum/orbital_object/shuttle/ship = connected_ship()
	var/datum/ship_radio_network/network = ship?.radio_network()
	return network?.internal_ready() && network.recorder?.is_ready()

/obj/machinery/computer/orbital_signals/archive_cartridge()
	return loaded_archive?.loc == src ? loaded_archive : null

/obj/machinery/computer/orbital_signals/archive_key()
	return loaded_key?.loc == src ? loaded_key : null

#undef SHIP_ARCHIVE_LIMIT
#undef SHIP_ARCHIVE_SEGMENT
#undef SHIP_ARCHIVE_PAGE
