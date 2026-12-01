/// Checks that Arena team preferences and auto-balance produce two usable teams.
/datum/unit_test/arena_team_assignment

/datum/unit_test/arena_team_assignment/Run()
	var/datum/lazy_template/arena/test_template = GLOB.lazy_templates["arena_training_ground"]
	TEST_ASSERT(istype(test_template, /datum/lazy_template/arena/teamfight/training_ground), "The Arena training map template should be registered.")
	var/list/test_roster = list(
		"arena_test_a" = ARENA_QUEUE_TEAM_A,
		"arena_test_b" = ARENA_QUEUE_TEAM_B,
		"arena_test_auto_1" = ARENA_QUEUE_AUTO,
		"arena_test_auto_2" = ARENA_QUEUE_AUTO,
		"arena_test_auto_3" = ARENA_QUEUE_AUTO,
	)
	var/datum/arena_match/test_match = new(test_template, test_roster)

	TEST_ASSERT(test_match.assign_teams(), "A valid two-team Arena map should accept team assignment.")
	var/red_count = length(test_match.team_ckeys[ARENA_TEAM_RED])
	var/blue_count = length(test_match.team_ckeys[ARENA_TEAM_BLUE])
	TEST_ASSERT(red_count > 0, "The first Arena team should receive players.")
	TEST_ASSERT(blue_count > 0, "The second Arena team should receive players.")
	TEST_ASSERT(abs(red_count - blue_count) <= 1, "Auto-balance should keep team sizes within one player.")
	TEST_ASSERT("arena_test_a" in test_match.team_ckeys[ARENA_TEAM_RED], "Team A preference should map to the first map team.")
	TEST_ASSERT("arena_test_b" in test_match.team_ckeys[ARENA_TEAM_BLUE], "Team B preference should map to the second map team.")

	// HD CTF weapons use is_ctf_target() to filter hits. Team Fight bodies must pass
	// that same filter without receiving the CTF respawn component.
	var/mob/living/carbon/human/arena_dummy = allocate(/mob/living/carbon/human/consistent)
	ADD_TRAIT(arena_dummy, TRAIT_ARENA_PLAYER, ARENA_TRAIT)
	TEST_ASSERT(is_ctf_target(arena_dummy), "Arena Team Fight players should be valid HD weapon targets.")
	REMOVE_TRAIT(arena_dummy, TRAIT_ARENA_PLAYER, ARENA_TRAIT)
	qdel(arena_dummy)

	qdel(test_match)
