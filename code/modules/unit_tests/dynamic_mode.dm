/datum/unit_test/dynamic
	var/datum/gamemode/dynamic/dynamic_mode
	var/datum/dynamic_ruleset/ruleset
	var/ruletype

// Sets up a dynamic round. Subtypes call this first and stop if it returns FALSE.
/datum/unit_test/dynamic/start()
	ticker.mode = new /datum/gamemode/dynamic
	dynamic_mode = ticker.mode
	if(ruletype)
		ruleset = new ruletype
	TEST_ASSERT(dynamic_mode.can_start(), "dynamic can't start")
	TEST_ASSERT(dynamic_mode.Setup(), "dynamic failed to set up")
	TEST_ASSERT(dynamic_mode.roundstart_rules.len, "dynamic has no roundstart rules")
	TEST_ASSERT(dynamic_mode.midround_rules.len, "dynamic has no midround rules")
	TEST_ASSERT(dynamic_mode.latejoin_rules.len, "dynamic has no latejoin rules")
	return TRUE

/datum/unit_test/dynamic/noplayers/start()
	if(!..())
		return
	TEST_ASSERT_EQUAL(dynamic_mode.roundstart_pop_ready, 0, "Dynamic counted ready players when there are none.")

/datum/unit_test/dynamic/players/start()
	var/list/new_players = list()
	for(var/i in 1 to 5)
		var/mob/new_player/N = new()
		N.mind = new("fgsfds[i]")
		if(i <= 3)
			N.ready = 1
		new_players += N
	player_list += new_players
	. = ..()
	player_list -= new_players
	QDEL_LIST(new_players)
	if(!.)
		return
	TEST_ASSERT_EQUAL(dynamic_mode.roundstart_pop_ready, 3, "Dynamic did not count the three ready players out of five.")

/datum/unit_test/dynamic/enemy_jobs
	var/dead_dont_count = FALSE

/datum/unit_test/dynamic/enemy_jobs/start()
	if(!..())
		return
	// no need to check roundstart rules in the dead check, not used there
	var/list/rules2check = dead_dont_count ? dynamic_mode.latejoin_rules + dynamic_mode.midround_rules : dynamic_mode.roundstart_rules + dynamic_mode.latejoin_rules + dynamic_mode.midround_rules
	for(var/n in 1 to 10)
		dynamic_mode.threat_level = (n-1)*10
		for(var/datum/dynamic_ruleset/DR in rules2check)
			var/mob/M
			var/enemies_count = 0
			for(var/j in 1 to max(DR.required_pop[n],DR.required_enemies[n]))
				M = new()
				M.mind = new("fgsfds[n]")
				if(j <= DR.required_enemies[n])
					M.mind.assigned_role = pick(DR.enemy_jobs)
					enemies_count++
				if(DR.midround)
					dynamic_mode.living_players += M
					if(dead_dont_count)
						M.stat = DEAD
				else
					dynamic_mode.candidates += M
			dynamic_mode.roundstart_pop_ready = dynamic_mode.candidates.len
			var/old_game_state = ticker.current_state
			if(!DR.midround) // make roundstart act like it for the proc
				ticker.current_state = GAME_STATE_SETTING_UP
			var/result = DR.check_enemy_jobs(DR.midround,FALSE)
			var/tocheck = !(dead_dont_count && DR.midround && DR.required_enemies[n]) // only if there is actual enemy jobs here
			ticker.current_state = old_game_state // and back again
			if(result != tocheck)
				TEST_FAIL("enemy job test failed. expected [tocheck], got [result] on rule [DR.name] with a threat of [dynamic_mode.threat_level] with [enemies_count] out of [DR.required_enemies[n]] enemies[!DR.midround ? " and [!DR.midround ? dynamic_mode.roundstart_pop_ready : dynamic_mode.living_players.len] out of [DR.required_pop[n]] candidates" : ""]")
			QDEL_LIST_CUT(dynamic_mode.living_players)
			QDEL_LIST_CUT(dynamic_mode.candidates)

/datum/unit_test/dynamic/enemy_jobs/dead_dont_count
	dead_dont_count = TRUE

/datum/unit_test/dynamic/can_spend
	var/high_pop = FALSE

/datum/unit_test/dynamic/can_spend/start()
	if(!..())
		return
	var/list/rules2check = dynamic_mode.roundstart_rules + dynamic_mode.latejoin_rules + dynamic_mode.midround_rules
	for(var/i in 1 to 10)
		dynamic_mode.threat_level = (i-1)*10
		dynamic_mode.midround_threat_level = dynamic_mode.threat_level
		dynamic_mode.threat = dynamic_mode.threat_level
		dynamic_mode.midround_threat = dynamic_mode.threat_level
		for(var/datum/dynamic_ruleset/DR in rules2check)
			if(dynamic_mode.threat < DR.cost)
				if(DR.acceptable())
					TEST_FAIL("threat spending acceptability test failed. expected 0, got 1 on rule [DR.name] with [!DR.midround ? dynamic_mode.threat : dynamic_mode.midround_threat] threat out of [DR.cost] rule cost.")
				continue
			if(high_pop)
				for(var/j in 1 to dynamic_mode.high_pop_limit)
					player_list.Add(list("fgsfds" = null))
				if(dynamic_mode.threat_level >= DR.high_population_requirement)
					if(!DR.acceptable())
						TEST_FAIL("threat spending acceptability test failed. expected 1, got 0 on rule [DR.name] with [dynamic_mode.high_pop_limit] players and [!DR.midround ? dynamic_mode.threat_level : dynamic_mode.midround_threat_level] threat out of [DR.high_population_requirement] required.")
				else if(DR.acceptable())
					TEST_FAIL("threat spending acceptability test failed. expected 0, got 1 on rule [DR.name] with [dynamic_mode.high_pop_limit] players and [!DR.midround ? dynamic_mode.threat_level : dynamic_mode.midround_threat_level] threat out of [DR.high_population_requirement] required.")
				player_list.Cut()
			else
				var/pop2check
				for(var/j in 1 to 10)
					pop2check = (j-1)*5
					for(var/k in 1 to pop2check)
						dynamic_mode.living_players.Add(list("fgsfds" = null))
					dynamic_mode.roundstart_pop_ready = pop2check
					if(dynamic_mode.threat_level >= DR.requirements[j])
						if(!DR.acceptable())
							TEST_FAIL("threat spending acceptability test failed. expected 1, got 0 on rule [DR.name] with [pop2check] players and [!DR.midround ? dynamic_mode.threat_level : dynamic_mode.midround_threat_level] threat out of [DR.requirements[j]] required.")
					else if(DR.acceptable())
						TEST_FAIL("threat spending acceptability test failed. expected 0, got 1 on rule [DR.name] with [pop2check] players and [!DR.midround ? dynamic_mode.threat_level : dynamic_mode.midround_threat_level] threat out of [DR.requirements[j]] required.")
					dynamic_mode.living_players.Cut()

/datum/unit_test/dynamic/can_spend/high_pop
	high_pop = TRUE

/// A forced run with no eligible candidates must not charge threat: ready() spends the cost before execute() can bail out.
/datum/unit_test/dynamic/forced_midround_without_candidates/start()
	if(!..())
		return
	dynamic_mode.threat = 50
	dynamic_mode.living_players.Cut()

	var/datum/dynamic_ruleset/midround/autotraitor/rule = new()
	// With the threat to pay for it, a refusal can only come from the empty candidate list.
	TEST_ASSERT(rule.cost <= dynamic_mode.threat, "the autotraitor rule costs [rule.cost], more than the [dynamic_mode.threat] threat this test gives it, so the test proves nothing")

	var/result = dynamic_mode.picking_specific_rule(rule, 1)

	TEST_ASSERT_EQUAL(result, 0, "A forced autotraitor with no candidates was picked.")
	TEST_ASSERT_EQUAL(dynamic_mode.threat, 50, "A forced autotraitor with no candidates spent threat.")

/// Dynamic has to let go of a deleted mob in all of its lists, whatever became of the ruleset that holds them.
/datum/unit_test/dynamic/deleted_mob/start()
	if(!..())
		return
	// Picking a ruleset moves it out of the list it came from
	var/datum/dynamic_ruleset/midround/executed = dynamic_mode.midround_rules[1]
	dynamic_mode.midround_rules -= executed
	dynamic_mode.executed_rules += executed
	dynamic_mode.forced_latejoin_rule = new /datum/dynamic_ruleset/latejoin/infiltrator
	var/list/rules = dynamic_mode.roundstart_rules + dynamic_mode.latejoin_rules + dynamic_mode.midround_rules + executed + dynamic_mode.forced_latejoin_rule

	var/mob/player = allocate(/mob/living/carbon/human)
	var/list/holders = list(
		"the living players" = dynamic_mode.living_players,
		"the living antags" = dynamic_mode.living_antags,
		"the dead players" = dynamic_mode.dead_players,
		"the observers" = dynamic_mode.list_observers,
		"the ready players" = dynamic_mode.candidates,
	)
	for(var/datum/dynamic_ruleset/rule in rules)
		holders["the assigned players of [rule.type]"] = rule.assigned
		holders["the applicants of [rule.type]"] = rule.applicants
		var/datum/dynamic_ruleset/midround/midround_rule = rule
		if(!istype(midround_rule))
			holders["the candidates of [rule.type]"] = rule.candidates
			continue
		holders["the living players of [rule.type]"] = midround_rule.living_players
		holders["the living antags of [rule.type]"] = midround_rule.living_antags
		holders["the dead players of [rule.type]"] = midround_rule.dead_players
		holders["the observers of [rule.type]"] = midround_rule.list_observers
		if(istype(rule, /datum/dynamic_ruleset/midround/malf)) // Its trim_candidates() makes it a plain list
			holders["the candidates of [rule.type]"] = rule.candidates
			continue
		for(var/group in list(CURRENT_LIVING_PLAYERS, CURRENT_LIVING_ANTAGS, CURRENT_DEAD_PLAYERS, CURRENT_OBSERVERS))
			rule.candidates[group] = list()
			holders["the [group] candidates of [rule.type]"] = rule.candidates[group]
	for(var/name in holders)
		holders[name] += player

	qdel(player)
	for(var/name in holders)
		if(player in holders[name])
			TEST_FAIL("A deleted mob is still in [name].")

/// Applications stay open for longer than the garbage collector waits, so nothing may hold on to the polled mobs until then.
/datum/unit_test/dynamic/polled_mobs
	ruletype = /datum/dynamic_ruleset/midround/from_ghosts/ninja

/datum/unit_test/dynamic/polled_mobs/start()
	if(!..())
		return
	var/mob/player = allocate(/mob/dead/observer)
	var/references = refcount(player)
	var/datum/dynamic_ruleset/midround/from_ghosts/ghost_rule = ruleset
	ghost_rule.send_applications(list(player))
	TEST_ASSERT(ghost_rule.searching, "The ruleset isn't taking applications, so this test proves nothing.")
	TEST_ASSERT_EQUAL(refcount(player), references, "references to a mob that was offered a ghost role")

/// Becoming a grue or a pulse demon deletes the latejoiner's old body. Not a latejoin subtype, as every Dynamic round would get it.
/datum/dynamic_ruleset/body_swap_test
	name = "Body Swap Test"
	repeatable = TRUE // Stays in the latejoin rulesets while it runs, like those two

/datum/dynamic_ruleset/body_swap_test/execute()
	qdel(pick(assigned))
	return 1

/datum/unit_test/dynamic/latejoin_body_swap/start()
	if(!..())
		return
	var/datum/dynamic_ruleset/body_swap_test/rule = new
	dynamic_mode.latejoin_rules += rule
	rule.assigned += allocate(/mob/living/carbon/human)
	TEST_ASSERT(dynamic_mode.picking_latejoin_rule(list(rule)), "A latejoin ruleset that replaces the latejoiner's body did not go through.")
	TEST_ASSERT(rule in dynamic_mode.executed_rules, "A latejoin ruleset that replaces the latejoiner's body was not counted as executed.")
