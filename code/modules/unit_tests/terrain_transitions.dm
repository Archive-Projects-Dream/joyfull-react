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

	var/datum/terrain_transition_material/sand/material = new
	var/icon/base = icon(material.source_icon, "sand_1", SOUTH, 1)
	var/icon/edge = material.masked_sprite("sand_1", NORTH)
	TEST_ASSERT_EQUAL(edge.Width(), 32, "Unexpected transition width")
	TEST_ASSERT_EQUAL(edge.Height(), 32, "Unexpected transition height")
	var/list/edge_states = icon_states(edge)
	var/list/base_states = icon_states(base)
	TEST_ASSERT_EQUAL(length(edge_states), 1, "Transition should contain a single frame state")
	TEST_ASSERT(!edge.GetPixel(16, 1, edge_states[1]), "North transition must be transparent at south edge")
	TEST_ASSERT_EQUAL(edge.GetPixel(16, 32, edge_states[1]), base.GetPixel(16, 32, base_states[1]), "Mask changed an opaque source pixel")
	TEST_ASSERT_EQUAL(edge, material.masked_sprite("sand_1", NORTH), "Sprite was not reused")
	qdel(material)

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
	var/turf/open/receiver = center
	var/turf/north = get_step(center, NORTH)
	var/turf/south = get_step(center, SOUTH)
	north.ChangeTurf(/turf/open/auto_turf/sand/layer1)
	south.ChangeTurf(/turf/open/auto_turf/sand/layer1)
	receiver.rebuild_edges()
	TEST_ASSERT_EQUAL(length(receiver.edge_overlays), 1, "Two sides of the same donor must use one overlay")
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

/datum/unit_test/terrain_transition_runtime/Destroy()
	for(var/turf/tile as anything in original_types)
		tile.ChangeTurf(original_types[tile])
	original_types = null
	return ..()
