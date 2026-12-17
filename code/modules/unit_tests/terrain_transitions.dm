// [HORIZON-ADD] World-aligned terrain materials
/// Verify the shared alpha masks, not the unrelated TG connection atlas.
/datum/unit_test/terrain_transition_masks/Run()
	var/list/shapes = list()
	var/list/states = icon_states('_horizon/icons/turf/open/terrain_transition_masks.dmi')
	for(var/mask in 0 to 255)
		var/shape = terrain_transition_shape(mask)
		TEST_ASSERT_EQUAL(terrain_transition_shape(shape), shape, "Receiver mask normalization is not idempotent")
		TEST_ASSERT("mask_[shape]" in states, "Missing shared mask [shape]")
		shapes |= shape
	TEST_ASSERT_EQUAL(length(shapes), 47, "Expected 47 shapes including empty")
	TEST_ASSERT_EQUAL(terrain_transition_shape(NORTHEAST_JUNCTION), NORTHEAST_JUNCTION, "Diagonal-only contact was lost")
	TEST_ASSERT_EQUAL(terrain_transition_shape(NORTH | EAST | NORTHEAST_JUNCTION), NORTH | EAST, "Adjacent corner must be covered by the sides")

	var/list/catalog = terrain_material_catalog()
	for(var/id in catalog)
		var/datum/terrain_transition_material/definition = catalog[id]
		var/list/profiles = list(definition.mask_profile)
		for(var/target in definition.masks_to)
			TEST_ASSERT(target == "plain" || catalog[target], "Unknown target [target] for [id]")
			profiles |= definition.masks_to[target]
		for(var/profile in profiles)
			for(var/shape in shapes)
				TEST_ASSERT("[profile]_[shape]" in states, "Missing [profile] shape [shape]")
		var/list/frames = icon_states(definition.source_icon)
		var/list/unique = list()
		for(var/x in 1 to 8)
			for(var/y in 1 to 8)
				var/state = definition.state_at(x, y)
				TEST_ASSERT(state in frames, "Missing texture [state]")
				TEST_ASSERT_EQUAL(state, definition.state_at(x + 8, y), "Wrong horizontal repeat")
				TEST_ASSERT_EQUAL(state, definition.state_at(x, y + 8), "Wrong vertical repeat")
				unique |= state
		TEST_ASSERT_EQUAL(length(unique), (definition.world_states ? 64 : 1), "Incorrect frame count for [id]")

	var/datum/terrain_transition_material/material = catalog["sand_1"]
	TEST_ASSERT_EQUAL(material.state_at(1, 1), "sand_1@0", "Incorrect southwest corner")
	TEST_ASSERT_EQUAL(material.state_at(8, 8), "sand_1@63", "Incorrect northeast corner")
	TEST_ASSERT_EQUAL(material.state_at(9, 8), "sand_1@56", "Incorrect east wrap")
	TEST_ASSERT_EQUAL(material.state_at(8, 9), "sand_1@7", "Incorrect north wrap")
	var/texture = material.state_at(8, 8)
	var/icon/base = icon(material.source_icon, texture, SOUTH, 1)
	var/icon/edge = material.masked_sprite(texture, NORTH, "sand")
	TEST_ASSERT_EQUAL(edge.Width(), 32, "Unexpected transition width")
	TEST_ASSERT_EQUAL(edge.Height(), 32, "Unexpected transition height")
	var/list/edge_states = icon_states(edge)
	var/list/base_states = icon_states(base)
	TEST_ASSERT_EQUAL(length(edge_states), 1, "Transition should contain a single frame state")
	TEST_ASSERT(!edge.GetPixel(16, 1, edge_states[1]), "North transition must be transparent at south edge")
	TEST_ASSERT_EQUAL(edge.GetPixel(16, 32, edge_states[1]), base.GetPixel(16, 32, base_states[1]), "Mask changed an opaque source pixel")
	TEST_ASSERT_EQUAL(edge, material.masked_sprite(texture, NORTH, "sand"), "Sprite was not reused")
	TEST_ASSERT(edge != material.masked_sprite(material.state_at(1, 8), NORTH, "sand"), "Aliased two phases")
	var/datum/terrain_transition_material/snow = catalog["snow_2"]
	TEST_ASSERT_EQUAL(snow.profile_for("plain"), "snow", "Missing default profile")
	TEST_ASSERT_EQUAL(snow.profile_for("sand_1"), "snow_sand", "Missing snow on sand profile")
	var/snow_state = snow.state_at(3, 5)
	TEST_ASSERT(snow.masked_sprite(snow_state, NORTH, "snow") != snow.masked_sprite(snow_state, NORTH, "snow_sand"), "Aliased two profiles")
// [/HORIZON-ADD]

/// A real three-by-three turf neighbourhood exercises shared appearances and
/// removal. Restore the unit-test arena when the test ends.
/datum/unit_test/terrain_transition_runtime
	var/list/original_types = list()

/datum/unit_test/terrain_transition_runtime/Run()
	var/turf/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	TEST_ASSERT_NOTNULL(center, "Missing test center")
	for(var/turf/tile as anything in block(locate(center.x - 1, center.y - 1, center.z), locate(center.x + 1, center.y + 1, center.z)))
		original_types[tile] = tile.type
		tile.ChangeTurf(/turf/open/auto_turf/sand/layer0)
	var/turf/open/auto_turf/receiver = center
	var/turf/north = get_step(center, NORTH)
	var/turf/south = get_step(center, SOUTH)
	north.ChangeTurf(/turf/open/auto_turf/sand/layer1)
	south.ChangeTurf(/turf/open/auto_turf/sand/layer1)
	receiver.rebuild_edges()
	TEST_ASSERT_EQUAL(length(receiver.edge_overlays), 1, "Two sides of the same donor must use one overlay")
	// [HORIZON-ADD] World-aligned terrain materials
	var/list/catalog = terrain_material_catalog()
	var/datum/terrain_transition_material/sand = catalog["sand_1"]
	var/mutable_appearance/piece = new(receiver.edge_overlays[1])
	var/expected_state = sand.state_at(receiver.x, receiver.y)
	var/icon/actual = icon(piece.icon, piece.icon_state, SOUTH, 1)
	var/icon/expected = sand.masked_sprite(expected_state, NORTH | SOUTH, "sand")
	var/list/actual_states = icon_states(actual)
	var/list/expected_states = icon_states(expected)
	for(var/px in 1 to 32)
		for(var/py in 1 to 32)
			TEST_ASSERT_EQUAL(actual.GetPixel(px, py, actual_states[1]), expected.GetPixel(px, py, expected_states[1]), "Wrong destination pixel at [px], [py]")
	// [/HORIZON-ADD]
	var/list/previous = receiver.edge_overlays
	receiver.rebuild_edges()
	TEST_ASSERT_EQUAL(receiver.edge_overlays, previous, "Stable transition unnecessarily replaced its overlay list")
	south.ChangeTurf(/turf/open/auto_turf/snow/layer2)
	receiver.rebuild_edges()
	TEST_ASSERT_EQUAL(length(receiver.edge_overlays), 2, "Mixed donors require separate overlays")
	north.ChangeTurf(/turf/closed/wall)
	south.ChangeTurf(/turf/open/auto_turf/sand/layer0)
	receiver.rebuild_edges()
	TEST_ASSERT_EQUAL(length(receiver.edge_overlays), 0, "Removed donors left stale graphics")

	// [HORIZON-ADD] World-aligned terrain materials
	north.ChangeTurf(/turf/open/auto_turf/snow/layer1)
	var/turf/open/auto_turf/snow_tile = north
	var/datum/terrain_transition_material/snow = catalog["snow_1"]
	var/original_state = receiver.icon_state
	TEST_ASSERT(receiver.set_terrain_material("sand_1"), "Material assignment failed")
	TEST_ASSERT_EQUAL(receiver.type, /turf/open/auto_turf/sand/layer0, "Visual assignment changed turf type")
	TEST_ASSERT_EQUAL(receiver.bleed_layer, 0, "Visual assignment changed physical depth")
	TEST_ASSERT_EQUAL(receiver.icon_state, expected_state, "Base sampled the wrong phase")
	receiver.rebuild_edges()
	TEST_ASSERT_EQUAL(length(receiver.edge_overlays), 1, "Missing explicit same-priority transition")
	TEST_ASSERT_EQUAL(receiver.edge_overlays[1], snow.edge_appearance(receiver, "sand_1", NORTH), "Wrong pair appearance")
	TEST_ASSERT(receiver.edge_overlays[1] != snow.edge_appearance(receiver, "plain", NORTH), "Appearance cache lost receiver profile")
	snow_tile.rebuild_edges()
	TEST_ASSERT_EQUAL(length(snow_tile.edge_overlays), 0, "Reverse edge should not be painted")
	TEST_ASSERT(!receiver.set_terrain_material("invalid-terrain"), "Accepted unknown material")
	TEST_ASSERT_EQUAL(receiver.icon_state, expected_state, "Invalid override changed the tile")
	receiver.copyTurf(south)
	TEST_ASSERT_EQUAL(south.icon_state, sand.state_at(south.x, south.y), "copyTurf copied a foreign phase")
	receiver.set_terrain_material("sand_1_1")
	TEST_ASSERT_EQUAL(receiver.icon_state, "sand_1_1", "Lost legacy rocky texture")
	receiver.set_terrain_material(null)
	TEST_ASSERT_EQUAL(receiver.icon_state, original_state, "Clearing override failed")
	// [/HORIZON-ADD]

/datum/unit_test/terrain_transition_runtime/Destroy()
	for(var/turf/tile as anything in original_types)
		tile.ChangeTurf(original_types[tile])
	original_types = null
	return ..()
