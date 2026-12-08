/// Ensures wall-shadow atoms receive their multiz plane offset when created on a lower Z level.
/datum/unit_test/plane_shadow_offset

/datum/unit_test/plane_shadow_offset/Run()
	var/turf/test_turf = run_loc_floor_bottom_left
	TEST_ASSERT_NOTNULL(test_turf, "Unit-test floor turf is missing")

	// Simulate a lower Z layer without needing a dedicated multiz test map.
	var/old_z_offset = SSmapping.z_level_to_plane_offset[test_turf.z]
	var/old_max_plane_offset = SSmapping.max_plane_offset
	var/test_z_offset = 1
	SSmapping.max_plane_offset = max(old_max_plane_offset, test_z_offset)
	SSmapping.z_level_to_plane_offset[test_turf.z] = test_z_offset

	var/obj/machinery/door/airlock/instant/test_door = allocate(/obj/machinery/door/airlock/instant, test_turf)
	var/expected_plane = GET_NEW_PLANE(ATOMS_FOV_SHADOWS_PLANE, test_z_offset)

	SSmapping.z_level_to_plane_offset[test_turf.z] = old_z_offset
	SSmapping.max_plane_offset = old_max_plane_offset

	TEST_ASSERT_NOTNULL(test_door.shadow, "Solid airlock did not create its wall shadow")
	TEST_ASSERT_EQUAL(test_door.shadow.plane, expected_plane, "Door shadow kept the unoffset base plane after creation on a lower Z layer")
